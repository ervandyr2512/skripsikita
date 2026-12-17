// REPOSITORY: FirestoreWellnessRepository (PB-07)
// Catatan mood disimpan di users/{uid}/moods/{epochMs}. Konten latihan
// wellness tetap statis dari aplikasi.

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../models/mood_log.dart';
import '../wellness_repository.dart';
import 'firestore_mappers.dart';

class FirestoreWellnessRepository extends WellnessRepository {
  final FirebaseFirestore _db;
  StreamSubscription<String?>? _uidSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _dataSub;
  String? _uid;

  FirestoreWellnessRepository(this._db, Stream<String?> uidChanges)
      : super(withSampleData: false) {
    _uidSub = uidChanges.listen(_bind);
  }

  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('moods');

  void _bind(String? uid) {
    if (uid == _uid) return;
    _dataSub?.cancel();
    _uid = uid;
    replaceAll(const []);
    if (uid == null) return;
    _dataSub = _col(uid).snapshots().listen(
          (snap) => replaceAll(snap.docs.map((d) => moodFromMap(d.data()))),
          onError: (Object e) => debugPrint('Gagal memuat mood: $e'),
        );
  }

  void _write(
      Future<void> Function(CollectionReference<Map<String, dynamic>>) op) {
    final uid = _uid;
    if (uid == null) return;
    op(_col(uid))
        .catchError((Object e) => debugPrint('Gagal menyimpan mood: $e'));
  }

  @override
  MoodLog logMood(Mood mood, {String? note}) {
    final log = super.logMood(mood, note: note);
    _write((c) => c.doc(moodDocId(log.loggedAt)).set(moodToMap(log)));
    return log;
  }

  @override
  void deleteLog(DateTime loggedAt) {
    super.deleteLog(loggedAt);
    _write((c) => c.doc(moodDocId(loggedAt)).delete());
  }

  @override
  void dispose() {
    _dataSub?.cancel();
    _uidSub?.cancel();
    super.dispose();
  }
}
