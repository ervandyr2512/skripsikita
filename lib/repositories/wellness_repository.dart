// REPOSITORY: WellnessRepository
// Operasi CRUD untuk mood log + akses konten wellness.
// Versi dasar menyimpan mood di memori (mode demo). Versi cloud ada di
// firebase/firestore_wellness_repository.dart dengan API yang sama.

import 'package:flutter/foundation.dart';

import '../data/mock_data.dart';
import '../models/mood_log.dart';

class WellnessRepository extends ChangeNotifier {
  final List<MoodLog> _moodLogs;

  /// Mode cloud memakai [withSampleData] = false agar akun baru mulai dengan
  /// riwayat mood kosong.
  WellnessRepository({bool withSampleData = true})
      : _moodLogs = withSampleData ? [...MockData.moodHistory()] : [];

  /// Mengganti seluruh isi cache, dipakai saat data baru datang dari server.
  @protected
  void replaceAll(Iterable<MoodLog> logs) {
    _moodLogs
      ..clear()
      ..addAll(logs)
      ..sort((a, b) => a.loggedAt.compareTo(b.loggedAt));
    notifyListeners();
  }

  /// Waktu dibulatkan ke milidetik agar sama dengan yang tersimpan di server.
  @protected
  DateTime now() => DateTime.fromMillisecondsSinceEpoch(
      DateTime.now().millisecondsSinceEpoch);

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
  MoodLog logMood(Mood mood, {String? note}) {
    final log = MoodLog(loggedAt: now(), mood: mood, note: note);
    _moodLogs.add(log);
    return log;
  }

  // UPSERT: satu check-in per hari dari kartu Beranda; mengganti yang lama.
  void setTodayMood(Mood mood) {
    final today = getToday();
    if (today != null) deleteLog(today.loggedAt);
    logMood(mood, note: today?.note);
  }

  // DELETE
  void deleteLog(DateTime loggedAt) {
    _moodLogs.removeWhere((m) => m.loggedAt == loggedAt);
  }
}
