// REPOSITORY: SquadRepository
// Operasi untuk Squad (kelompok mahasiswa satu pembimbing) dan aktivitasnya.
// Versi dasar menyimpan data di memori (mode demo). Versi cloud ada di
// firebase/firestore_squad_repository.dart: squad dibagikan antarakun lewat
// kode undangan, dan rencana harian anggota tampil secara langsung.

import 'dart:math';

import 'package:flutter/foundation.dart';

import '../data/mock_data.dart';
import '../models/squad.dart';

class SquadRepository extends ChangeNotifier {
  /// Batas anggota sesuai rancangan squad (lihat kartu "Tentang Squad").
  static const maxMembers = 6;

  /// Huruf kode undangan tanpa karakter yang mirip (O/0, I/1).
  static const _codeChars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  Squad? _currentSquad;
  final List<SquadActivity> _activities;

  SquadRepository({bool withSampleData = true})
      : _currentSquad = withSampleData ? MockData.currentSquad() : null,
        _activities = withSampleData ? MockData.squadActivities() : [];

  /// ID anggota "saya". Mode demo memakai nama akun demo; mode cloud uid.
  String? get myId => 'Rina P.';

  /// Undangan lewat email hanya ada di mode demo. Mode cloud memakai kode
  /// squad karena mengirim email butuh server tambahan.
  bool get supportsEmailInvite => true;

  @protected
  void setSquad(Squad? squad) {
    _currentSquad = squad;
    notifyListeners();
  }

  @protected
  void setActivities(Iterable<SquadActivity> items) {
    _activities
      ..clear()
      ..addAll(items);
    notifyListeners();
  }

  static String newInviteCode([Random? random]) {
    final r = random ?? Random.secure();
    return List.generate(6, (_) => _codeChars[r.nextInt(_codeChars.length)])
        .join();
  }

  static String normalizeCode(String code) =>
      code.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  // READ
  Squad? getCurrentSquad() => _currentSquad;

  SquadMember? getMe() {
    final id = myId;
    for (final m in _currentSquad?.members ?? const <SquadMember>[]) {
      if (m.id == id) return m;
    }
    return null;
  }

  int getCheckedInCount() =>
      _currentSquad?.activeMembers.where((m) => m.checkedInToday).length ?? 0;

  List<SquadActivity> getActivities() =>
      List.unmodifiable(_activities..sort((a, b) => b.at.compareTo(a.at)));

  void addActivity(SquadActivity activity) => _activities.insert(0, activity);

  // CREATE
  /// Membuat squad baru dengan [me] sebagai anggota pertama.
  /// Mengembalikan pesan galat, atau null jika berhasil.
  Future<String?> createSquad({
    required String name,
    required String description,
    required String supervisor,
    required SquadMember me,
  }) async {
    final self = SquadMember(
      memberId: myId,
      name: me.name,
      prodi: me.prodi,
      avatar: me.avatar,
      currentChapter: me.currentChapter,
      colorValue: me.colorValue,
    );
    _currentSquad = Squad(
      id: 'lokal',
      name: name,
      description: description,
      supervisor: supervisor,
      inviteCode: newInviteCode(),
      defenseWindow: 16,
      members: [self],
    );
    _activities.clear();
    addActivity(_activity(self, 'membuat ${_currentSquad!.name}'));
    notifyListeners();
    return null;
  }

  /// Bergabung ke squad lewat kode undangan. Mengembalikan pesan galat,
  /// atau null jika berhasil.
  Future<String?> joinByCode(String code, SquadMember me) async {
    final squad = _currentSquad;
    if (squad != null &&
        normalizeCode(squad.inviteCode) == normalizeCode(code)) {
      return 'Kamu sudah bergabung di ${squad.name}.';
    }
    return 'Kode squad tidak ditemukan. Periksa lagi kodenya.';
  }

  // UPDATE
  /// Membagikan rencana hari ini; langsung muncul di aktivitas squad.
  void shareTodayPlan(String plan, {String? chapter}) {
    final squad = _currentSquad;
    final me = getMe();
    if (squad == null || me == null) return;
    _currentSquad = squad.copyWith(
      members: squad.members
          .map((m) => m.id == me.id
              ? m.copyWith(
                  checkedInToday: true,
                  todayPlan: plan,
                  currentChapter: chapter)
              : m)
          .toList(),
    );
    addActivity(_activity(me, 'berbagi rencana: "$plan"'));
  }

  void addMember(SquadMember member) {
    final squad = _currentSquad;
    if (squad == null) return;
    _currentSquad = squad.copyWith(members: [...squad.members, member]);
  }

  /// Mengundang teman satu pembimbing lewat email kampus (mode demo).
  void inviteByEmail(String email) {
    final me = getMe();
    final handle = email.split('@').first.split(RegExp(r'[._]')).first;
    final name = handle.isEmpty
        ? email
        : '${handle[0].toUpperCase()}${handle.substring(1)}';
    addMember(SquadMember(
      name: name,
      prodi: email,
      avatar: name[0].toUpperCase(),
      invited: true,
    ));
    if (me != null) addActivity(_activity(me, 'mengundang $name ke squad'));
  }

  // DELETE
  void removeMember(String memberId) {
    final squad = _currentSquad;
    if (squad == null) return;
    _currentSquad = squad.copyWith(
      members: squad.members.where((m) => m.id != memberId).toList(),
    );
  }

  Future<void> leaveSquad() async {
    _currentSquad = null;
    _activities.clear();
    notifyListeners();
  }

  SquadActivity _activity(SquadMember who, String action) => SquadActivity(
        name: who.name,
        avatar: who.avatar,
        colorValue: who.colorValue,
        action: action,
        at: DateTime.now(),
      );
}
