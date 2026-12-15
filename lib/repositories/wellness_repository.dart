// REPOSITORY: WellnessRepository
// Operasi CRUD untuk mood log + akses konten wellness.

import '../data/mock_data.dart';
import '../models/mood_log.dart';

class WellnessRepository {
  late final List<MoodLog> _moodLogs;

  /// Mode cloud memakai [withSampleData] = false agar akun baru mulai dengan
  /// riwayat mood kosong (mood pindah ke Firestore di Sprint 2).
  WellnessRepository({bool withSampleData = true}) {
    _moodLogs = withSampleData ? [...MockData.moodHistory()] : [];
  }

  // READ
  List<MoodLog> getAll() => List.unmodifiable(_moodLogs);

  List<MoodLog> getLast(int days) {
    final cutoff = DateTime.now().subtract(Duration(days: days));
    return _moodLogs.where((m) => m.loggedAt.isAfter(cutoff)).toList();
  }

  double getAverageScore({int lastDays = 7}) {
    final list = getLast(lastDays);
    if (list.isEmpty) return 3.0;
    return list.map((m) => m.score).reduce((a, b) => a + b) / list.length;
  }

  List<Map<String, dynamic>> getWellnessContent() => MockData.wellnessContent();

  /// Mood yang dicatat hari ini (null jika belum check-in).
  MoodLog? getToday() {
    final now = DateTime.now();
    for (final m in _moodLogs.reversed) {
      if (m.loggedAt.year == now.year &&
          m.loggedAt.month == now.month &&
          m.loggedAt.day == now.day) {
        return m;
      }
    }
    return null;
  }

  // CREATE
  void logMood(Mood mood, {String? note}) {
    _moodLogs.add(MoodLog(loggedAt: DateTime.now(), mood: mood, note: note));
  }

  // UPSERT: satu check-in per hari dari kartu Beranda; mengganti yang lama.
  void setTodayMood(Mood mood) {
    final today = getToday();
    if (today != null) _moodLogs.remove(today);
    logMood(mood, note: today?.note);
  }

  // DELETE
  void deleteLog(DateTime loggedAt) {
    _moodLogs.removeWhere((m) => m.loggedAt == loggedAt);
  }
}
