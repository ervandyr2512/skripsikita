// VIEWMODEL: ConsultationViewModel
// Mengelola state & logic terkait sesi bimbingan dengan dosen pembimbing.

import 'package:flutter/foundation.dart';

import '../models/consultation.dart';
import '../repositories/consultation_repository.dart';

class ConsultationViewModel extends ChangeNotifier {
  final ConsultationRepository _repository;

  ConsultationViewModel(this._repository) {
    // Data bisa berubah dari luar (snapshot Firestore, perangkat lain).
    _repository.addListener(notifyListeners);
  }

  @override
  void dispose() {
    _repository.removeListener(notifyListeners);
    super.dispose();
  }

  // ====== STATE / READS ======
  List<Consultation> get allConsultations => _repository.getAll();
  List<Consultation> get upcoming => _repository.getUpcoming();
  List<Consultation> get past => _repository.getPast();
  List<Consultation> get needsNotes => _repository.getNeedsNotes();

  /// Jadwal yang belum lewat (untuk daftar "Jadwal Mendatang").
  List<Consultation> get scheduled =>
      upcoming.where((c) => !c.needsNotes).toList();

  List<Consultation> forMilestone(String milestoneId) =>
      _repository.getByMilestone(milestoneId);

  /// Sesi lain yang bentrok dengan waktu ini, atau null jika jadwal kosong.
  Consultation? conflictWith(DateTime start, int minutes) =>
      _repository.findConflict(start, minutes);

  // ====== CRUD ======
  /// Menyimpan jadwal baru. Jika bentrok dengan sesi lain, jadwal ditolak
  /// dan sesi yang bentrok dikembalikan agar tampilan bisa menjelaskannya.
  Consultation? scheduleConsultation(Consultation consultation) {
    final clash = _repository.findConflict(
        consultation.scheduledAt, consultation.durationMinutes);
    if (clash != null) return clash;
    _repository.add(consultation);
    notifyListeners();
    return null;
  }

  void completeConsultation(String id, String notes) {
    _repository.completeWithNotes(id, notes);
    notifyListeners();
  }

  void deleteConsultation(String id) {
    _repository.delete(id);
    notifyListeners();
  }
}
