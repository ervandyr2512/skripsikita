// VIEWMODEL: WellnessViewModel
// Mengelola state & logic terkait kesejahteraan mental (mood, konten).

import 'package:flutter/foundation.dart';

import '../models/mood_log.dart';
import '../repositories/wellness_repository.dart';

class WellnessViewModel extends ChangeNotifier {
  final WellnessRepository _repository;

  WellnessViewModel(this._repository) {
    // Mood bisa berubah dari luar (snapshot Firestore, perangkat lain).
    _repository.addListener(notifyListeners);
  }

  @override
  void dispose() {
    _repository.removeListener(notifyListeners);
    super.dispose();
  }

  // ====== STATE ======
  Mood? _selectedMood;
  Mood? get selectedMood => _selectedMood;

  // ====== READS ======
  List<MoodLog> get moodHistory => _repository.getAll();
  double get averageScore => _repository.getAverageScore(lastDays: 7);

  /// false jika belum ada mood dalam 7 hari terakhir. averageScore tetap 3.0
  /// (netral) untuk memilih nada pesan, tetapi angkanya jangan ditampilkan.
  bool get hasRecentMood => _repository.getLast(7).isNotEmpty;
  MoodLog? get todayMood => _repository.getToday();
  List<Map<String, dynamic>> get wellnessContent =>
      _repository.getWellnessContent();

  // ====== ACTIONS ======
  void selectMood(Mood mood) {
    _selectedMood = mood;
    notifyListeners();
  }

  /// Dipakai kartu "Mood hari ini" di Beranda: sekali ketuk langsung tercatat.
  void setTodayMood(Mood mood) {
    _repository.setTodayMood(mood);
    notifyListeners();
  }

  bool logSelectedMood({String? note}) {
    if (_selectedMood == null) return false;
    _repository.logMood(_selectedMood!, note: note);
    _selectedMood = null;
    notifyListeners();
    return true;
  }
}
