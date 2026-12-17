// ============================================================================
// UNIT TEST: FirestoreWellnessRepository — Sprint 2, PB-07
// ============================================================================
//
//  - catatan mood tersimpan di users/{uid}/moods/{epochMs}
//  - check-in harian dari Beranda mengganti catatan hari yang sama
//  - mood dari perangkat lain masuk lewat snapshot ke ViewModel
//
// Pola: Arrange-Act-Assert (AAA)
// ============================================================================

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skripsikita/models/mood_log.dart';
import 'package:skripsikita/repositories/firebase/firestore_mappers.dart';
import 'package:skripsikita/repositories/firebase/firestore_wellness_repository.dart';
import 'package:skripsikita/viewmodels/wellness_viewmodel.dart';

Future<void> _settle() => Future.delayed(const Duration(milliseconds: 20));

void main() {
  late FakeFirebaseFirestore db;
  late StreamController<String?> uid;
  late FirestoreWellnessRepository repo;

  CollectionReference<Map<String, dynamic>> col(String u) =>
      db.collection('users').doc(u).collection('moods');

  setUp(() async {
    db = FakeFirebaseFirestore();
    uid = StreamController<String?>.broadcast();
    repo = FirestoreWellnessRepository(db, uid.stream);
    uid.add('mhs-1');
    await _settle();
  });

  tearDown(() async {
    repo.dispose();
    await uid.close();
  });

  test('akun baru mulai dengan riwayat mood kosong', () {
    expect(repo.getAll(), isEmpty);
  });

  test('logMood() menyimpan mood dan catatannya', () async {
    final log = repo.logMood(Mood.happy, note: 'BAB 2 selesai');
    await _settle();

    final doc = await col('mhs-1').doc(moodDocId(log.loggedAt)).get();
    expect(doc['mood'], 'happy');
    expect(doc['note'], 'BAB 2 selesai');
    expect(repo.getAll().single.mood, Mood.happy);
  });

  test('check-in harian mengganti mood hari yang sama, bukan menambah',
      () async {
    repo.setTodayMood(Mood.sad);
    await _settle();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    repo.setTodayMood(Mood.veryHappy);
    await _settle();

    final docs = (await col('mhs-1').get()).docs;
    expect(docs, hasLength(1));
    expect(docs.single['mood'], 'veryHappy');
    expect(repo.getToday()?.mood, Mood.veryHappy);
  });

  test('mood dari perangkat lain masuk ke ViewModel lewat snapshot', () async {
    final vm = WellnessViewModel(repo);
    final at = DateTime.now().subtract(const Duration(hours: 2));
    await col('mhs-1').doc(moodDocId(at)).set({
      'loggedAt': Timestamp.fromDate(at),
      'mood': 'neutral',
    });
    await _settle();

    expect(vm.moodHistory.single.mood, Mood.neutral);
    expect(vm.hasRecentMood, isTrue);
    vm.dispose();
  });

  test('keluar akun mengosongkan riwayat mood', () async {
    repo.logMood(Mood.happy);
    await _settle();
    uid.add(null);
    await _settle();
    expect(repo.getAll(), isEmpty);
  });
}
