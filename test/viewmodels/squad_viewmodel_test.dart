// Unit test: SquadViewModel (rekomendasi UT #7)

import 'package:flutter_test/flutter_test.dart';
import 'package:skripsikita/repositories/squad_repository.dart';
import 'package:skripsikita/viewmodels/squad_viewmodel.dart';

void main() {
  group('SquadViewModel — berbagi rencana', () {
    test(
        'rencana langsung muncul paling atas di aktivitas dan menaikkan hitungan',
        () {
      final vm = SquadViewModel(SquadRepository());
      final before = vm.checkedInCount;
      vm.submitCheckIn('Tulis sub-bab 2.3');
      expect(vm.hasCheckedInToday, isTrue);
      expect(vm.checkedInCount, before + 1);
      expect(vm.activities.first.action, contains('Tulis sub-bab 2.3'));
    });
  });

  group('SquadViewModel — undang anggota', () {
    test('anggota undangan tercatat sebagai diundang dan tidak dihitung aktif',
        () {
      final vm = SquadViewModel(SquadRepository());
      final active = vm.squad!.activeMembers.length;
      vm.inviteMember('andre.putra@student.uc.ac.id');
      final m = vm.members.last;
      expect(m.invited, isTrue);
      expect(m.name, 'Andre');
      expect(vm.squad!.activeMembers.length, active);
      expect(vm.activities.first.action, contains('mengundang Andre'));
    });
  });
}
