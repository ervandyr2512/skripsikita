// ============================================================================
// UNIT TEST: Milestone.refreshOverdue() — Sprint 1, PB-01
// ============================================================================
//
// Status "lewat tenggat" berubah otomatis berdasarkan tanggal:
//  - belum selesai + tenggat sudah lewat  -> overdue
//  - tenggat hari ini                     -> belum dianggap terlambat
//  - selesai                              -> tetap selesai
//  - overdue lalu tenggat dimundurkan     -> kembali todo
//
// Pola: Arrange-Act-Assert (AAA)
// ============================================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:skripsikita/models/milestone.dart';
import 'package:skripsikita/repositories/milestone_repository.dart';

Milestone _m(DateTime due, MilestoneStatus status) => Milestone(
      id: 'x',
      title: 'Uji',
      chapter: 'BAB 1',
      description: '',
      dueDate: due,
      status: status,
    );

void main() {
  final now = DateTime(2026, 12, 14, 10);

  group('Milestone.refreshOverdue()', () {
    test('todo yang tenggatnya kemarin menjadi overdue', () {
      final m = _m(DateTime(2026, 12, 13), MilestoneStatus.todo);
      m.refreshOverdue(now);
      expect(m.status, MilestoneStatus.overdue);
    });

    test('inProgress yang tenggatnya lewat juga menjadi overdue', () {
      final m = _m(DateTime(2026, 12, 1), MilestoneStatus.inProgress);
      m.refreshOverdue(now);
      expect(m.status, MilestoneStatus.overdue);
    });

    test('tenggat hari ini (jam berapa pun) belum dianggap terlambat', () {
      final m = _m(DateTime(2026, 12, 14, 8), MilestoneStatus.todo);
      m.refreshOverdue(now);
      expect(m.status, MilestoneStatus.todo);
    });

    test('milestone selesai tidak berubah meski tenggatnya lewat', () {
      final m = _m(DateTime(2026, 11, 1), MilestoneStatus.done);
      m.refreshOverdue(now);
      expect(m.status, MilestoneStatus.done);
    });

    test('overdue kembali menjadi todo jika tenggat dimundurkan', () {
      final m = _m(DateTime(2026, 12, 20), MilestoneStatus.overdue);
      m.refreshOverdue(now);
      expect(m.status, MilestoneStatus.todo);
    });
  });

  group('MilestoneRepository — status otomatis', () {
    test('milestone baru dengan tenggat lewat langsung tampil overdue', () {
      final repo = MilestoneRepository(seed: []);
      repo.add(_m(DateTime.now().subtract(const Duration(days: 3)),
          MilestoneStatus.todo));
      expect(repo.getAll().single.status, MilestoneStatus.overdue);
    });

    test('mengubah status ke todo pada milestone lewat tenggat tetap overdue',
        () {
      final repo = MilestoneRepository(seed: [
        _m(DateTime.now().subtract(const Duration(days: 3)),
            MilestoneStatus.done),
      ]);
      repo.updateStatus('x', MilestoneStatus.todo);
      expect(repo.getAll().single.status, MilestoneStatus.overdue);
    });
  });
}
