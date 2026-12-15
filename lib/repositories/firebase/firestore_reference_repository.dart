// REPOSITORY: FirestoreReferenceRepository
// Data referensi disimpan di Firestore: users/{uid}/references/{id}.
// Berkas PDF artikel:
//  - jika Cloud Storage aktif (paket Blaze): diunggah ke
//    users/{uid}/references/{id}.pdf
//  - jika belum: disalin ke folder dokumen aplikasi di perangkat,
//    references/{uid}/{id}.pdf, dan lokasinya dicatat di Firestore

import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../models/reference_item.dart';
import '../reference_repository.dart';
import 'firestore_mappers.dart';

class FirestoreReferenceRepository extends ReferenceRepository {
  final FirebaseFirestore _db;
  final FirebaseStorage? _storage;
  final Future<Directory> Function() _documentsDir;
  StreamSubscription<String?>? _uidSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _dataSub;
  String? _uid;

  /// [storage] diisi hanya jika Cloud Storage aktif. Tanpa itu, PDF disimpan
  /// di perangkat. [documentsDir] bisa diganti saat pengujian.
  FirestoreReferenceRepository(
    this._db,
    Stream<String?> uidChanges, {
    FirebaseStorage? storage,
    Future<Directory> Function()? documentsDir,
  })  : _storage = storage,
        _documentsDir = documentsDir ?? getApplicationDocumentsDirectory,
        super(seed: []) {
    _uidSub = uidChanges.listen(_bind);
  }

  String? get uid => _uid;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('references');

  void _bind(String? uid) {
    if (uid == _uid) return;
    _dataSub?.cancel();
    _uid = uid;
    replaceAll(const []);
    if (uid == null) return;
    _dataSub = _col(uid).snapshots().listen(
      (snap) {
        // Referensi terbaru tampil paling atas.
        final docs = snap.docs.toList()
          ..sort((a, b) => _created(b).compareTo(_created(a)));
        replaceAll(docs.map((d) => referenceFromMap(d.id, d.data())));
      },
      onError: (Object e) => debugPrint('Gagal memuat referensi: $e'),
    );
  }

  static int _created(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final v = d.data()['createdAt'];
    return v is Timestamp ? v.millisecondsSinceEpoch : 0;
  }

  void _write(
      Future<void> Function(CollectionReference<Map<String, dynamic>>) op) {
    final uid = _uid;
    if (uid == null) return;
    op(_col(uid))
        .catchError((Object e) => debugPrint('Gagal menyimpan referensi: $e'));
  }

  @override
  void add(ReferenceItem reference) {
    super.add(reference);
    // Ditulis dengan merge dan tanpa field kosong. Di Android plugin Firestore
    // menjalankan tiap penulisan di thread pool, sehingga penulisan ini bisa
    // tiba setelah attachPdf menulis localPath. Tanpa merge, localPath itu
    // tertimpa null dan PDF kehilangan jejaknya.
    final data = referenceToMap(reference)..removeWhere((_, v) => v == null);
    _write((c) => c.doc(reference.id).set({
          ...data,
          'createdAt': Timestamp.now(),
        }, SetOptions(merge: true)));
  }

  @override
  Future<bool> attachPdf(String id,
      {required String fileName, required String path}) async {
    final uid = _uid;
    final ref = findById(id);
    if (uid == null || ref == null) return false;
    final storage = _storage;
    if (storage == null) {
      return _savePdfOnDevice(uid, ref, fileName: fileName, path: path);
    }
    final storagePath = 'users/$uid/references/$id.pdf';
    try {
      final object = storage.ref(storagePath);
      await object.putFile(
        File(path),
        SettableMetadata(
          contentType: 'application/pdf',
          customMetadata: {'fileName': fileName},
        ),
      );
      final url = await object.getDownloadURL();
      ref
        ..fileName = fileName
        ..fileUrl = url
        ..storagePath = storagePath;
      await _col(uid).doc(id).set({
        'fileName': fileName,
        'fileUrl': url,
        'storagePath': storagePath,
      }, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('Gagal mengunggah PDF: $e');
      return false;
    }
  }

  Future<bool> _savePdfOnDevice(String uid, ReferenceItem ref,
      {required String fileName, required String path}) async {
    final localPath = 'references/$uid/${ref.id}.pdf';
    try {
      final docs = await _documentsDir();
      final target = File('${docs.path}/$localPath');
      await target.parent.create(recursive: true);
      await File(path).copy(target.path);
      ref
        ..fileName = fileName
        ..localPath = localPath;
      await _col(uid).doc(ref.id).set({
        'fileName': fileName,
        'localPath': localPath,
      }, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('Gagal menyimpan PDF di perangkat: $e');
      return false;
    }
  }

  @override
  void toggleStar(String id) {
    super.toggleStar(id);
    final ref = findById(id);
    if (ref == null) return;
    _write((c) => c.doc(id).update({'starred': ref.starred}));
  }

  @override
  void update(ReferenceItem reference) {
    super.update(reference);
    _write((c) => c
        .doc(reference.id)
        .set(referenceToMap(reference), SetOptions(merge: true)));
  }

  @override
  void delete(String id) {
    final ref = findById(id);
    final storagePath = ref?.storagePath;
    final localPath = ref?.localPath;
    super.delete(id);
    _write((c) => c.doc(id).delete());
    if (storagePath != null && _storage != null) {
      _storage
          .ref(storagePath)
          .delete()
          .catchError((Object e) => debugPrint('Gagal menghapus PDF: $e'));
    }
    if (localPath != null) _deleteLocalPdf(localPath);
  }

  Future<void> _deleteLocalPdf(String localPath) async {
    try {
      final docs = await _documentsDir();
      final file = File('${docs.path}/$localPath');
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugPrint('Gagal menghapus PDF: $e');
    }
  }

  @override
  void dispose() {
    _dataSub?.cancel();
    _uidSub?.cancel();
    super.dispose();
  }
}
