// REPOSITORY: SquadRepository
// Operasi CRUD untuk data Squad (kelompok mahasiswa) dan aktivitasnya.

import '../data/mock_data.dart';
import '../models/squad.dart';

class SquadRepository {
  late Squad _currentSquad;
  late final List<SquadActivity> _activities;

  SquadRepository() {
    _currentSquad = MockData.currentSquad();
    _activities = MockData.squadActivities();
  }

  // READ
  Squad getCurrentSquad() => _currentSquad;

  int getCheckedInCount() =>
      _currentSquad.activeMembers.where((m) => m.checkedInToday).length;

  List<SquadActivity> getActivities() =>
      List.unmodifiable(_activities..sort((a, b) => b.at.compareTo(a.at)));

  // CREATE - join squad (placeholder for future)
  void joinSquad(Squad squad) {
    _currentSquad = squad;
  }

  void addActivity(SquadActivity activity) => _activities.insert(0, activity);

  // UPDATE
  void addMember(SquadMember member) {
    _currentSquad =
        _currentSquad.copyWith(members: [..._currentSquad.members, member]);
  }

  void markCheckedIn(String memberName) {
    _currentSquad = _currentSquad.copyWith(
      members: _currentSquad.members
          .map((m) =>
              m.name == memberName ? m.copyWith(checkedInToday: true) : m)
          .toList(),
    );
  }

  // DELETE
  void removeMember(String memberName) {
    _currentSquad = _currentSquad.copyWith(
      members:
          _currentSquad.members.where((m) => m.name != memberName).toList(),
    );
  }
}
