// ============================================================================
// UNIT TEST: Bimbingan — Sprint 2, PB-04 & PB-05
// ============================================================================
//
//  - jadwal yang bentrok ditolak, yang bersebelahan tetap boleh
//  - jadwal dan catatan bimbingan tersimpan di users/{uid}/consultations
//  - catatan bimbingan per milestone ikut tersinkron
//  - perubahan dari perangkat lain masuk lewat snapshot ke ViewModel
//
// Pola: Arrange-Act-Assert (AAA)
// ============================================================================

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skripsikita/models/consultation.dart';
import 'package:skripsikita/repositories/consultation_repository.dart';
import 'package:skripsikita/repositories/firebase/firestore_consultation_repository.dart';
import 'package:skripsikita/viewmodels/consultation_viewmodel.dart';

Future<void> _settle() => Future.delayed(const Duration(milliseconds: 20));

final _base = DateTime.now().add(const Duration(days: 3));
DateTime _at(int hour, [int minute = 0]) =>
    DateTime(_base.year, _base.month, _base.day, hour, minute);

Consultation _session(String id, DateTime at,
        {int minutes = 30, String? milestoneId}) =>
    Consultation(
      id: id,
      scheduledAt: at,
      durationMinutes: minutes,
      agenda: '1. Bahas BAB 2',
      supervisorName: 'Dr. Andi',
      milestoneId: milestoneId,
    );

void main() {
  group('PB-04 — jadwal bentrok', () {
    late ConsultationViewModel vm;

    setUp(() {
      vm = ConsultationViewModel(ConsultationRepository(withSampleData: false));
      vm.scheduleConsultation(_session('a', _at(10), minutes: 60)); // 10–11
    });

    test('jadwal yang beririsan ditolak dan sesi yang bentrok dikembalikan',
        () {
      final clash = vm.scheduleConsultation(_session('b', _at(10, 30)));
      expect(clash?.id, 'a');
      expect(vm.upcoming.map((c) => c.id), ['a']);
    });

    test('jadwal yang mulai tepat saat sesi lain selesai tetap diterima', () {
      final clash = vm.scheduleConsultation(_session('b', _at(11)));
      expect(clash, isNull);
      expect(vm.upcoming.map((c) => c.id), ['a', 'b']);
    });

    test('jadwal yang menutupi seluruh sesi lain juga ditolak', () {
      final clash =
          vm.scheduleConsultation(_session('b', _at(9), minutes: 180));
      expect(clash?.id, 'a');
    });

    test('sesi yang sudah selesai tidak dihitung bentrok', () {
      vm.completeConsultation('a', 'Revisi tabel 2.1');
      expect(vm.scheduleConsultation(_session('b', _at(10, 15))), isNull);
    });
  });

  group('PB-04/PB-05 — Firestore', () {
    late FakeFirebaseFirestore db;
    late StreamController<String?> uid;
    late FirestoreConsultationRepository repo;

    CollectionReference<Map<String, dynamic>> col(String u) =>
        db.collection('users').doc(u).collection('consultations');

    setUp(() async {
      db = FakeFirebaseFirestore();
      uid = StreamController<String?>.broadcast();
      repo = FirestoreConsultationRepository(db, uid.stream);
      uid.add('mhs-1');
      await _settle();
    });

    tearDown(() async {
      repo.dispose();
      await uid.close();
    });

    test('akun baru mulai tanpa jadwal contoh', () {
      expect(repo.getAll(), isEmpty);
    });

    test('jadwal tersimpan di users/{uid}/consultations', () async {
      repo.add(_session('k1', _at(13), milestoneId: 'm-bab2'));
      await _settle();

      final doc = await col('mhs-1').doc('k1').get();
      expect(doc.exists, isTrue);
      expect(doc['agenda'], '1. Bahas BAB 2');
      expect(doc['milestoneId'], 'm-bab2');
      expect(doc['completed'], isFalse);
      expect((doc['scheduledAt'] as Timestamp).toDate(), _at(13));
    });

    test('catatan hasil bimbingan tersimpan dan terlihat per milestone',
        () async {
      repo.add(_session('k1', _at(13), milestoneId: 'm-bab2'));
      await _settle();
      repo.completeWithNotes('k1', 'Perbaiki rumusan masalah');
      await _settle();

      final doc = await col('mhs-1').doc('k1').get();
      expect(doc['completed'], isTrue);
      expect(doc['notes'], 'Perbaiki rumusan masalah');
      expect(repo.getByMilestone('m-bab2').single.notes,
          'Perbaiki rumusan masalah');
    });

    test('catatan yang tiba lebih dulu tidak tertimpa penulisan awal',
        () async {
      // Di Android penulisan bisa tiba tidak berurutan.
      await col('mhs-1').doc('k9').set({'completed': true, 'notes': 'Oke'});
      repo.add(_session('k9', _at(15)));
      await _settle();

      final doc = await col('mhs-1').doc('k9').get();
      expect(doc['notes'], 'Oke');
      expect(doc['agenda'], '1. Bahas BAB 2');
    });

    test('jadwal dari perangkat lain masuk ke ViewModel lewat snapshot',
        () async {
      final vm = ConsultationViewModel(repo);
      var notified = 0;
      vm.addListener(() => notified++);

      await col('mhs-1').doc('lain').set({
        'scheduledAt': Timestamp.fromDate(_at(9)),
        'durationMinutes': 45,
        'agenda': 'Dari iPad',
        'supervisorName': 'Dr. Andi',
        'completed': false,
      });
      await _settle();

      expect(vm.upcoming.single.agenda, 'Dari iPad');
      expect(vm.upcoming.single.durationMinutes, 45);
      expect(notified, greaterThan(0));
      vm.dispose();
    });

    test('jadwal akun lain tidak ikut terbaca', () async {
      await col('mhs-2').doc('x').set({
        'scheduledAt': Timestamp.fromDate(_at(9)),
        'agenda': 'Punya orang lain',
      });
      await _settle();
      expect(repo.getAll(), isEmpty);
    });

    test('delete() menghapus dokumen', () async {
      repo.add(_session('k1', _at(13)));
      await _settle();
      repo.delete('k1');
      await _settle();
      expect((await col('mhs-1').doc('k1').get()).exists, isFalse);
    });
  });
}
