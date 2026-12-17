// ============================================================================
// UNIT TEST: Pengingat H-1 — Sprint 2, PB-09
// ============================================================================
//
//  - milestone: pukul 09.00 sehari sebelum tenggat; yang selesai dilewati
//  - bimbingan: 24 jam sebelum sesi; yang sudah selesai dilewati
//  - pengingat yang waktunya sudah lewat tidak dijadwalkan
//  - urut waktu, dibatasi jumlahnya, ID tetap untuk data yang sama
//  - ReminderViewModel menjadwalkan ulang saat data berubah dan menghormati
//    pengaturan aktif/nonaktif
//
// Pola: Arrange-Act-Assert (AAA)
// ============================================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skripsikita/models/consultation.dart';
import 'package:skripsikita/models/milestone.dart';
import 'package:skripsikita/repositories/consultation_repository.dart';
import 'package:skripsikita/repositories/milestone_repository.dart';
import 'package:skripsikita/services/reminder_service.dart';
import 'package:skripsikita/viewmodels/consultation_viewmodel.dart';
import 'package:skripsikita/viewmodels/reminder_viewmodel.dart';
import 'package:skripsikita/viewmodels/timeline_viewmodel.dart';

final _now = DateTime(2026, 12, 17, 8, 0);

Milestone _ms(String id, DateTime due,
        {MilestoneStatus status = MilestoneStatus.todo}) =>
    Milestone(
      id: id,
      title: 'Selesaikan $id',
      chapter: 'BAB 2',
      description: '',
      dueDate: due,
      status: status,
    );

Consultation _cs(String id, DateTime at, {bool completed = false}) =>
    Consultation(
      id: id,
      scheduledAt: at,
      durationMinutes: 30,
      agenda: '1. Revisi tabel 2.1\n2. ',
      supervisorName: 'Dr. Andi',
      completed: completed,
    );

void main() {
  group('buildReminders', () {
    test('milestone diingatkan pukul 09.00 sehari sebelum tenggat', () {
      final r = buildReminders(
        milestones: [_ms('bab2', DateTime(2026, 12, 20, 23, 59))],
        consultations: const [],
        now: _now,
      ).single;
      expect(r.at, DateTime(2026, 12, 19, 9));
      expect(r.title, contains('Besok tenggat BAB 2'));
      expect(r.body, contains('Selesaikan bab2'));
    });

    test('bimbingan diingatkan 24 jam sebelumnya dengan agenda pertama', () {
      final r = buildReminders(
        milestones: const [],
        consultations: [_cs('k1', DateTime(2026, 12, 22, 10, 30))],
        now: _now,
      ).single;
      expect(r.at, DateTime(2026, 12, 21, 10, 30));
      expect(r.title, 'Besok bimbingan pukul 10:30 📅');
      expect(r.body, 'Agenda pertama: Revisi tabel 2.1');
    });

    test('yang selesai atau waktunya sudah lewat tidak dijadwalkan', () {
      final list = buildReminders(
        milestones: [
          _ms('selesai', DateTime(2026, 12, 25), status: MilestoneStatus.done),
          _ms('besok', DateTime(2026, 12, 18)), // H-1 = 17 Des 09.00 > 08.00
          _ms('hari-ini', DateTime(2026, 12, 17)), // H-1 sudah lewat
        ],
        consultations: [
          _cs('lewat', DateTime(2026, 12, 18, 7)), // H-1 = 17 Des 07.00
          _cs('beres', DateTime(2026, 12, 24, 9), completed: true),
        ],
        now: _now,
      );
      expect(list.map((r) => r.body),
          ['Selesaikan besok. Cicil sedikit hari ini supaya tidak menumpuk.']);
    });

    test('urut berdasarkan waktu dan dibatasi jumlahnya', () {
      final list = buildReminders(
        milestones: [
          for (var i = 10; i > 0; i--) _ms('m$i', DateTime(2026, 12, 20 + i)),
        ],
        consultations: const [],
        now: _now,
        limit: 3,
      );
      expect(list.map((r) => r.at.day), [20, 21, 22]);
    });

    test('ID pengingat tetap untuk data yang sama dan berbeda antardata', () {
      expect(stableReminderId('m:a'), stableReminderId('m:a'));
      expect(stableReminderId('m:a'), isNot(stableReminderId('c:a')));
      expect(stableReminderId('m:a'), greaterThanOrEqualTo(0));
      expect(stableReminderId('m:a'), lessThan(1 << 31));
    });
  });

  group('ReminderViewModel', () {
    late MemoryReminderScheduler scheduler;
    late TimelineViewModel timeline;
    late ConsultationViewModel consultations;
    late ReminderViewModel vm;

    Future<void> settle() => Future<void>.delayed(Duration.zero);

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      scheduler = MemoryReminderScheduler();
      timeline = TimelineViewModel(MilestoneRepository(seed: []));
      consultations =
          ConsultationViewModel(ConsultationRepository(withSampleData: false));
      vm = ReminderViewModel(scheduler, timeline, consultations,
          clock: () => _now);
      await settle();
    });

    tearDown(() {
      vm.dispose();
      timeline.dispose();
      consultations.dispose();
    });

    test('menambah milestone dan bimbingan langsung menjadwalkan pengingat',
        () async {
      timeline.addMilestone(_ms('bab3', DateTime(2026, 12, 30)));
      consultations.scheduleConsultation(_cs('k1', DateTime(2026, 12, 23, 13)));
      await settle();

      expect(scheduler.scheduled.map((r) => r.at), [
        DateTime(2026, 12, 22, 13),
        DateTime(2026, 12, 29, 9),
      ]);
    });

    test('mematikan pengingat mengosongkan jadwal di perangkat', () async {
      timeline.addMilestone(_ms('bab3', DateTime(2026, 12, 30)));
      await settle();
      expect(scheduler.scheduled, hasLength(1));

      await vm.setEnabled(false);
      await settle();
      expect(scheduler.scheduled, isEmpty);
      expect(vm.upcoming, isEmpty);
    });

    test('izin notifikasi hanya diminta sekali', () async {
      await vm.askPermissionOnce();
      await vm.askPermissionOnce();
      expect(scheduler.permissionRequests, 1);
      expect(vm.permissionGranted, isTrue);
    });

    test('pengingat contoh muncul 5 detik lagi dan meminta izin bila perlu',
        () async {
      timeline.addMilestone(_ms('bab3', DateTime(2026, 12, 30)));
      await settle();

      expect(await vm.sendSample(), isTrue);

      expect(scheduler.permissionRequests, 1);
      final sample = scheduler.samples.single;
      expect(sample.id, sampleReminderId);
      expect(sample.at, _now.add(const Duration(seconds: 5)));
      expect(sample.title, scheduler.scheduled.first.title);
      expect(scheduler.scheduled, hasLength(1));
    });

    test('pengingat contoh tidak dikirim bila izin ditolak', () async {
      scheduler.granted = false;
      expect(await vm.sendSample(), isFalse);
      expect(scheduler.samples, isEmpty);
      expect(vm.permissionGranted, isFalse);
    });

    test('pengaturan nonaktif tetap tersimpan saat aplikasi dibuka lagi',
        () async {
      await vm.setEnabled(false);
      final again = ReminderViewModel(
          MemoryReminderScheduler(), timeline, consultations,
          clock: () => _now);
      await settle();
      await settle();
      expect(again.enabled, isFalse);
      again.dispose();
    });
  });
}
