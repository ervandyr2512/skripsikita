// REPOSITORY: FirestoreReferenceRepository
// Data referensi disimpan di Firestore: users/{uid}/references/{id}.
// Berkas PDF artikel diunggah ke Cloud Storage: users/{uid}/references/{id}.pdf.

import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../../models/reference_item.dart';
import '../reference_repository.dart';
import 'firestore_mappers.dart';

class FirestoreReferenceRepository extends ReferenceRepository {
  final FirebaseFirestore _db;
  final FirebaseStorage _storage;
  StreamSubscription<String?>? _uidSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _dataSub;
  String? _uid;

  FirestoreReferenceRepository(
      this._db, this._storage, Stream<String?> uidChanges)
      : super(seed: []) {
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
    _write((c) => c.doc(reference.id).set({
          ...referenceToMap(reference),
          'createdAt': Timestamp.now(),
        }));
  }

  @override
  Future<bool> attachPdf(String id,
      {required String fileName, required String path}) async {
    final uid = _uid;
    final ref = findById(id);
    if (uid == null || ref == null) return false;
    final storagePath = 'users/$uid/references/$id.pdf';
    try {
      final object = _storage.ref(storagePath);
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
    final storagePath = findById(id)?.storagePath;
    super.delete(id);
    _write((c) => c.doc(id).delete());
    if (storagePath != null) {
      _storage
          .ref(storagePath)
          .delete()
          .catchError((Object e) => debugPrint('Gagal menghapus PDF: $e'));
    }
  }

  @override
  void dispose() {
    _dataSub?.cancel();
    _uidSub?.cancel();
    super.dispose();
  }
}
