// VIEWMODEL: SquadViewModel
// Mengelola state & logic terkait Squad (komunitas mahasiswa satu pembimbing).

import 'package:flutter/foundation.dart';

import '../models/squad.dart';
import '../repositories/squad_repository.dart';

class SquadViewModel extends ChangeNotifier {
  final SquadRepository _repository;

  SquadViewModel(this._repository) {
    // Rencana dan aktivitas anggota lain datang langsung dari Firestore.
    _repository.addListener(notifyListeners);
  }

  @override
  void dispose() {
    _repository.removeListener(notifyListeners);
    super.dispose();
  }

  /// Warna avatar anggota, dipilih tetap dari nama agar konsisten.
  static const _palette = [
    0xFF3B5BFE,
    0xFF06B6D4,
    0xFFFB7185,
    0xFFF59E0B,
    0xFF10B981,
    0xFF8B5CF6,
  ];

  static int colorFor(String name) =>
      _palette[name.codeUnits.fold<int>(0, (a, b) => a + b) % _palette.length];

  // ====== STATE ======
  bool _busy = false;
  bool get busy => _busy;

  // ====== READS ======
  bool get hasSquad => _repository.getCurrentSquad() != null;
  Squad? get squad => _repository.getCurrentSquad();
  int get checkedInCount => _repository.getCheckedInCount();
  List<SquadMember> get members => squad?.members ?? const [];
  List<SquadActivity> get activities => _repository.getActivities();
  bool get supportsEmailInvite => _repository.supportsEmailInvite;

  SquadMember? get me => _repository.getMe();
  bool isMe(SquadMember member) => member.id == _repository.myId;

  bool get hasCheckedInToday => me?.todayPlan != null;
  String? get todayCheckIn => me?.todayPlan;

  // ====== ACTIONS ======
  /// Membuat squad baru. Mengembalikan pesan galat, atau null jika berhasil.
  Future<String?> createSquad({
    required String name,
    required String description,
    required String supervisor,
    required SquadMember me,
  }) =>
      _run(() => _repository.createSquad(
            name: name.trim(),
            description: description.trim(),
            supervisor: supervisor,
            me: me,
          ));

  /// Bergabung lewat kode undangan. Mengembalikan pesan galat atau null.
  Future<String?> joinSquad(String code, SquadMember me) =>
      _run(() => _repository.joinByCode(code, me));

  Future<void> leaveSquad() => _run(() async {
        await _repository.leaveSquad();
        return null;
      });

  /// Berbagi rencana hari ini; langsung muncul di aktivitas squad.
  void submitCheckIn(String target, {String? chapter}) {
    _repository.shareTodayPlan(target, chapter: chapter);
    notifyListeners();
  }

  /// Mengundang teman satu pembimbing lewat email kampus (mode demo).
  void inviteMember(String email) {
    _repository.inviteByEmail(email);
    notifyListeners();
  }

  void addMember(SquadMember member) {
    _repository.addMember(member);
    notifyListeners();
  }

  void removeMember(String id) {
    _repository.removeMember(id);
    notifyListeners();
  }

  Future<String?> _run(Future<String?> Function() op) async {
    _busy = true;
    notifyListeners();
    try {
      return await op();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
