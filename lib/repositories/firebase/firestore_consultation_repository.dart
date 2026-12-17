// REPOSITORY: FirestoreConsultationRepository (PB-04, PB-05)
// Jadwal dan catatan bimbingan disimpan di users/{uid}/consultations/{id}.
// Polanya sama dengan FirestoreMilestoneRepository: cache lokal di kelas induk
// diperbarui langsung, lalu snapshot Firestore menyamakan isinya.

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../models/consultation.dart';
import '../consultation_repository.dart';
import 'firestore_mappers.dart';

class FirestoreConsultationRepository extends ConsultationRepository {
  final FirebaseFirestore _db;
  StreamSubscription<String?>? _uidSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _dataSub;
  String? _uid;

  FirestoreConsultationRepository(this._db, Stream<String?> uidChanges)
      : super(withSampleData: false) {
    _uidSub = uidChanges.listen(_bind);
  }

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('consultations');

  void _bind(String? uid) {
    if (uid == _uid) return;
    _dataSub?.cancel();
    _uid = uid;
    replaceAll(const []);
    if (uid == null) return;
    _dataSub = _col(uid).snapshots().listen(
          (snap) => replaceAll(
              snap.docs.map((d) => consultationFromMap(d.id, d.data()))),
          onError: (Object e) => debugPrint('Gagal memuat bimbingan: $e'),
        );
  }

  void _write(
      Future<void> Function(CollectionReference<Map<String, dynamic>>) op) {
    final uid = _uid;
    if (uid == null) return;
    op(_col(uid))
        .catchError((Object e) => debugPrint('Gagal menyimpan bimbingan: $e'));
  }

  @override
  void add(Consultation consultation) {
    super.add(consultation);
    // merge: di Android penulisan bisa tiba tidak berurutan, jadi penulisan
    // awal tidak boleh menimpa catatan yang mungkin sudah tersimpan.
    final data = consultationToMap(consultation)
      ..removeWhere((_, v) => v == null);
    _write((c) => c
        .doc(consultation.id)
        .set({...data, 'createdAt': Timestamp.now()}, SetOptions(merge: true)));
  }

  @override
  void completeWithNotes(String id, String notes) {
    super.completeWithNotes(id, notes);
    _write((c) => c.doc(id).set({
          'completed': true,
          'notes': notes,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true)));
  }

  @override
  void delete(String id) {
    super.delete(id);
    _write((c) => c.doc(id).delete());
  }

  @override
  void dispose() {
    _dataSub?.cancel();
    _uidSub?.cancel();
    super.dispose();
  }
}
