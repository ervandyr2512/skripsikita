// REPOSITORY: FirestoreMilestoneRepository
// Milestone disimpan di Firestore: users/{uid}/milestones/{id}.
// Cache lokal di kelas induk tetap dipakai agar API-nya sinkron seperti versi
// demo. Perubahan ditulis ke Firestore, lalu snapshot dari server (atau dari
// cache offline Firestore) memperbarui cache dan memberi tahu ViewModel.

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../models/milestone.dart';
import '../milestone_repository.dart';
import 'firestore_mappers.dart';

class FirestoreMilestoneRepository extends MilestoneRepository {
  final FirebaseFirestore _db;
  StreamSubscription<String?>? _uidSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _dataSub;
  String? _uid;

  FirestoreMilestoneRepository(this._db, Stream<String?> uidChanges)
      : super(seed: []) {
    _uidSub = uidChanges.listen(_bind);
  }

  String? get uid => _uid;

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('milestones');

  void _bind(String? uid) {
    if (uid == _uid) return;
    _dataSub?.cancel();
    _uid = uid;
    replaceAll(const []);
    if (uid == null) return;
    _dataSub = _col(uid).snapshots().listen(
          (snap) => replaceAll(
              snap.docs.map((d) => milestoneFromMap(d.id, d.data()))),
          onError: (Object e) => debugPrint('Gagal memuat milestone: $e'),
        );
  }

  void _write(
      Future<void> Function(CollectionReference<Map<String, dynamic>>) op) {
    final uid = _uid;
    if (uid == null) return;
    op(_col(uid))
        .catchError((Object e) => debugPrint('Gagal menyimpan milestone: $e'));
  }

  @override
  void add(Milestone milestone) {
    super.add(milestone);
    _write((c) => c.doc(milestone.id).set(milestoneToMap(milestone)));
  }

  @override
  void updateStatus(String id, MilestoneStatus status) {
    super.updateStatus(id, status);
    _write((c) => c.doc(id).update({
          'status': status.name,
          'updatedAt': FieldValue.serverTimestamp(),
        }));
  }

  @override
  void update(Milestone milestone) {
    super.update(milestone);
    _write((c) => c.doc(milestone.id).set(milestoneToMap(milestone)));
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
