// ============================================================================
// UNIT TEST: FirestoreMilestoneRepository — Sprint 1, PB-01 & PB-02
// ============================================================================
//
// Memakai FakeFirebaseFirestore (tanpa server). Yang diuji:
//  - data milestone tersimpan di users/{uid}/milestones
//  - perubahan dari luar (perangkat lain) masuk lewat snapshot
//  - data pengguna lain tidak ikut terbaca
//  - saat keluar akun, cache dikosongkan
//  - TimelineViewModel ikut memberi tahu tampilan saat snapshot berubah
//
// Pola: Arrange-Act-Assert (AAA)
// ============================================================================

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skripsikita/models/milestone.dart';
import 'package:skripsikita/repositories/firebase/firestore_milestone_repository.dart';
import 'package:skripsikita/viewmodels/timeline_viewmodel.dart';

Future<void> _settle() => Future.delayed(const Duration(milliseconds: 20));

Milestone _milestone(String id, {int inDays = 5, String chapter = 'BAB 2'}) =>
    Milestone(
      id: id,
      title: 'Milestone $id',
      chapter: chapter,
      description: 'Deskripsi',
      dueDate: DateTime.now().add(Duration(days: inDays)),
    );

void main() {
  late FakeFirebaseFirestore db;
  late StreamController<String?> uid;
  late FirestoreMilestoneRepository repo;

  CollectionReference<Map<String, dynamic>> col(String u) =>
      db.collection('users').doc(u).collection('milestones');

  setUp(() async {
    db = FakeFirebaseFirestore();
    uid = StreamController<String?>.broadcast();
    repo = FirestoreMilestoneRepository(db, uid.stream);
    uid.add('mhs-1');
    await _settle();
  });

  tearDown(() async {
    repo.dispose();
    await uid.close();
  });

  test('akun baru mulai tanpa data contoh', () {
    expect(repo.getAll(), isEmpty);
  });

  test('add() menyimpan milestone ke users/{uid}/milestones', () async {
    repo.add(_milestone('m1'));
    await _settle();

    final doc = await col('mhs-1').doc('m1').get();
    expect(doc.exists, isTrue);
    expect(doc.data()!['title'], 'Milestone m1');
    expect(doc.data()!['status'], 'todo');
    expect(repo.getAll().single.id, 'm1');
  });

  test('updateStatus() dan delete() tersimpan di Firestore', () async {
    repo.add(_milestone('m1'));
    await _settle();

    repo.updateStatus('m1', MilestoneStatus.done);
    await _settle();
    expect((await col('mhs-1').doc('m1').get()).data()!['status'], 'done');

    repo.delete('m1');
    await _settle();
    expect((await col('mhs-1').doc('m1').get()).exists, isFalse);
    expect(repo.getAll(), isEmpty);
  });

  test('perubahan dari perangkat lain masuk lewat snapshot', () async {
    await col('mhs-1').doc('remote').set({
      'title': 'Ditambah dari HP lain',
      'chapter': 'BAB 3',
      'description': '',
      'dueDate':
          Timestamp.fromDate(DateTime.now().add(const Duration(days: 2))),
      'status': 'inProgress',
      'priority': 1,
    });
    await _settle();

    final m = repo.getAll().single;
    expect(m.title, 'Ditambah dari HP lain');
    expect(m.status, MilestoneStatus.inProgress);
  });

  test('tidak membaca milestone milik pengguna lain', () async {
    await col('mhs-2').doc('lain').set({
      'title': 'Punya orang lain',
      'chapter': 'BAB 1',
      'description': '',
      'dueDate': Timestamp.now(),
      'status': 'todo',
      'priority': 2,
    });
    await _settle();
    expect(repo.getAll(), isEmpty);
  });

  test('keluar akun mengosongkan cache, masuk lagi memuat ulang', () async {
    repo.add(_milestone('m1'));
    await _settle();

    uid.add(null);
    await _settle();
    expect(repo.getAll(), isEmpty);

    uid.add('mhs-1');
    await _settle();
    expect(repo.getAll().single.id, 'm1');
  });

  test('milestone dari cloud yang tenggatnya lewat tampil overdue', () async {
    await col('mhs-1').doc('telat').set({
      'title': 'Telat',
      'chapter': 'BAB 2',
      'description': '',
      'dueDate':
          Timestamp.fromDate(DateTime.now().subtract(const Duration(days: 2))),
      'status': 'todo',
      'priority': 2,
    });
    await _settle();
    expect(repo.getAll().single.status, MilestoneStatus.overdue);
  });

  test('TimelineViewModel menghitung progres per BAB dari data cloud',
      () async {
    final vm = TimelineViewModel(repo);
    var notified = 0;
    vm.addListener(() => notified++);

    await col('mhs-1').doc('a').set({
      'title': 'A',
      'chapter': 'BAB 2',
      'description': '',
      'dueDate':
          Timestamp.fromDate(DateTime.now().add(const Duration(days: 1))),
      'status': 'done',
      'priority': 1,
    });
    await col('mhs-1').doc('b').set({
      'title': 'B',
      'chapter': 'BAB 2',
      'description': '',
      'dueDate':
          Timestamp.fromDate(DateTime.now().add(const Duration(days: 4))),
      'status': 'todo',
      'priority': 2,
    });
    await _settle();

    expect(notified, greaterThan(0));
    expect(vm.chapterProgress['BAB 2'], 0.5);
    expect(vm.upcomingMilestones.first.id, 'b');
    vm.dispose();
  });
}
