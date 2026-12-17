// ============================================================================
// UNIT TEST: FirestoreSquadRepository — Sprint 2, PB-10
// ============================================================================
//
// Dua akun memakai satu Firestore palsu yang sama untuk meniru dua ponsel:
//  - membuat squad menyimpan squad, kode undangan, anggota, dan penanda
//  - akun lain bergabung dengan kode (huruf kecil/spasi tetap diterima)
//  - rencana harian yang dibagikan langsung terlihat di ponsel lain
//  - kode salah dan squad penuh ditolak dengan pesan yang jelas
//
// Pola: Arrange-Act-Assert (AAA)
// ============================================================================

import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skripsikita/models/squad.dart';
import 'package:skripsikita/repositories/firebase/firestore_squad_repository.dart';
import 'package:skripsikita/repositories/squad_repository.dart';
import 'package:skripsikita/viewmodels/squad_viewmodel.dart';

Future<void> _settle() => Future.delayed(const Duration(milliseconds: 30));

SquadMember _me(String name, {String chapter = 'BAB 2'}) => SquadMember(
      name: name,
      prodi: 'S1 Informatika',
      avatar: name[0],
      currentChapter: chapter,
    );

class _Phone {
  final StreamController<String?> uid = StreamController.broadcast();
  late final FirestoreSquadRepository repo;
  late final SquadViewModel vm;

  _Phone(FakeFirebaseFirestore db, String id) {
    repo = FirestoreSquadRepository(db, uid.stream);
    vm = SquadViewModel(repo);
    uid.add(id);
  }

  Future<void> close() async {
    vm.dispose();
    repo.dispose();
    await uid.close();
  }
}

void main() {
  late FakeFirebaseFirestore db;
  late _Phone rina;
  late _Phone dimas;

  setUp(() async {
    db = FakeFirebaseFirestore();
    rina = _Phone(db, 'uid-rina');
    dimas = _Phone(db, 'uid-dimas');
    await _settle();
  });

  tearDown(() async {
    await rina.close();
    await dimas.close();
  });

  Future<String> createSquad() async {
    final error = await rina.vm.createSquad(
      name: 'Squad Bimbingan Andi',
      description: 'Teman satu pembimbing',
      supervisor: 'Dr. Andi Wijaya',
      me: _me('Rina P.'),
    );
    expect(error, isNull);
    await _settle();
    return rina.vm.squad!.inviteCode;
  }

  test('akun baru belum punya squad', () {
    expect(rina.vm.hasSquad, isFalse);
    expect(rina.vm.supportsEmailInvite, isFalse);
  });

  test('membuat squad menyimpan squad, kode, anggota, dan penanda', () async {
    final code = await createSquad();
    final squad = rina.vm.squad!;

    expect(code, matches(RegExp(r'^[A-Z2-9]{6}$')));
    expect(squad.name, 'Squad Bimbingan Andi');
    expect(squad.members.single.name, 'Rina P.');
    expect(rina.vm.isMe(squad.members.single), isTrue);

    final codeDoc = await db.collection('squadCodes').doc(code).get();
    expect(codeDoc['squadId'], squad.id);
    final meta = await db.doc('users/uid-rina/meta/squad').get();
    expect(meta['squadId'], squad.id);
    expect(rina.vm.activities.first.action, contains('membuat'));
  });

  test('akun lain bergabung dengan kode dan melihat anggota yang sama',
      () async {
    final code = await createSquad();

    final error = await dimas.vm.joinSquad(
        ' ${code.toLowerCase()} ', _me('Dimas A.', chapter: 'BAB 3'));
    await _settle();

    expect(error, isNull);
    expect(dimas.vm.squad?.id, rina.vm.squad!.id);
    expect(dimas.vm.members.map((m) => m.name), ['Dimas A.', 'Rina P.']);
    // Ponsel Rina ikut diperbarui tanpa memuat ulang.
    expect(rina.vm.members, hasLength(2));
    expect(rina.vm.activities.first.action, contains('bergabung'));
  });

  test('rencana harian langsung terlihat di ponsel anggota lain', () async {
    final code = await createSquad();
    await dimas.vm.joinSquad(code, _me('Dimas A.'));
    await _settle();

    dimas.vm.submitCheckIn('Tulis sub-bab 3.2', chapter: 'BAB 3');
    await _settle();

    final seenByRina = rina.vm.members.firstWhere((m) => m.name == 'Dimas A.');
    expect(seenByRina.checkedInToday, isTrue);
    expect(seenByRina.todayPlan, 'Tulis sub-bab 3.2');
    expect(seenByRina.currentChapter, 'BAB 3');
    expect(rina.vm.checkedInCount, 1);
    expect(rina.vm.activities.first.action, contains('Tulis sub-bab 3.2'));
    expect(dimas.vm.hasCheckedInToday, isTrue);
  });

  test('rencana kemarin tidak dihitung sebagai rencana hari ini', () async {
    final code = await createSquad();
    await dimas.vm.joinSquad(code, _me('Dimas A.'));
    await _settle();
    final squadId = rina.vm.squad!.id;
    await db
        .doc('squads/$squadId/members/uid-dimas')
        .update({'plan': 'Rencana lama', 'planDate': '2020-01-01'});
    await _settle();

    final m = rina.vm.members.firstWhere((m) => m.name == 'Dimas A.');
    expect(m.checkedInToday, isFalse);
    expect(m.todayPlan, isNull);
  });

  test('kode yang salah ditolak', () async {
    await createSquad();
    final error = await dimas.vm.joinSquad('ZZZZZZ', _me('Dimas A.'));
    expect(error, contains('tidak ditemukan'));
    expect(dimas.vm.hasSquad, isFalse);
  });

  test('kode yang panjangnya salah ditolak sebelum dicek ke server', () async {
    final error = await dimas.vm.joinSquad('AB1', _me('Dimas A.'));
    expect(error, contains('6 huruf'));
  });

  test('squad yang sudah berisi 6 orang menolak anggota baru', () async {
    final code = await createSquad();
    final squadId = rina.vm.squad!.id;
    for (var i = 0; i < SquadRepository.maxMembers - 1; i++) {
      await db
          .doc('squads/$squadId/members/uid-$i')
          .set({'name': 'Anggota $i', 'code': code});
    }

    final error = await dimas.vm.joinSquad(code, _me('Dimas A.'));
    await _settle();

    expect(error, contains('penuh'));
    expect(dimas.vm.hasSquad, isFalse);
    expect((await db.doc('squads/$squadId/members/uid-dimas').get()).exists,
        isFalse);
  });

  test('keluar dari squad menghapus keanggotaan', () async {
    final code = await createSquad();
    await dimas.vm.joinSquad(code, _me('Dimas A.'));
    await _settle();

    await dimas.vm.leaveSquad();
    await _settle();

    expect(dimas.vm.hasSquad, isFalse);
    expect(rina.vm.members.map((m) => m.name), ['Rina P.']);
  });
}
