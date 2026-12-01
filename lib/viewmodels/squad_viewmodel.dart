// VIEWMODEL: SquadViewModel
// Mengelola state & logic terkait Squad (komunitas mahasiswa).

import 'package:flutter/foundation.dart';

import '../models/squad.dart';
import '../repositories/squad_repository.dart';

class SquadViewModel extends ChangeNotifier {
  final SquadRepository _repository;

  SquadViewModel(this._repository);

  /// Nama pengguna saat ini di squad (akun demo).
  static const me = 'Rina P.';

  // ====== STATE ======
  String? _todayCheckIn;
  bool get hasCheckedInToday => _todayCheckIn != null;
  String? get todayCheckIn => _todayCheckIn;

  // ====== READS ======
  Squad get squad => _repository.getCurrentSquad();
  int get checkedInCount => _repository.getCheckedInCount();
  List<SquadMember> get members => squad.members;
  List<SquadActivity> get activities => _repository.getActivities();

  // ====== ACTIONS ======
  /// Berbagi rencana hari ini; langsung muncul di aktivitas squad.
  void submitCheckIn(String target) {
    _todayCheckIn = target;
    _repository.markCheckedIn(me);
    _repository.addActivity(SquadActivity(
      name: me,
      avatar: 'R',
      colorValue: 0xFF3B5BFE,
      action: 'berbagi rencana: "$target"',
      at: DateTime.now(),
    ));
    notifyListeners();
  }

  void resetCheckIn() {
    _todayCheckIn = null;
    notifyListeners();
  }

  /// Mengundang teman satu pembimbing lewat email kampus.
  void inviteMember(String email) {
    final handle = email.split('@').first.split(RegExp(r'[._]')).first;
    final name = handle.isEmpty
        ? email
        : '${handle[0].toUpperCase()}${handle.substring(1)}';
    _repository.addMember(SquadMember(
      name: name,
      prodi: email,
      avatar: name[0].toUpperCase(),
      invited: true,
    ));
    _repository.addActivity(SquadActivity(
      name: me,
      avatar: 'R',
      colorValue: 0xFF3B5BFE,
      action: 'mengundang $name ke squad',
      at: DateTime.now(),
    ));
    notifyListeners();
  }

  void addMember(SquadMember member) {
    _repository.addMember(member);
    notifyListeners();
  }

  void removeMember(String name) {
    _repository.removeMember(name);
    notifyListeners();
  }
}
