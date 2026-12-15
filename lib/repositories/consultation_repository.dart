// REPOSITORY: ConsultationRepository
// Operasi CRUD untuk sesi bimbingan dengan dosen pembimbing.

import '../data/mock_data.dart';
import '../models/consultation.dart';

class ConsultationRepository {
  late final List<Consultation> _items;

  /// Mode cloud memakai [withSampleData] = false agar akun baru tidak
  /// melihat jadwal bimbingan contoh (bimbingan pindah ke Firestore di Sprint 2).
  ConsultationRepository({bool withSampleData = true}) {
    _items = withSampleData ? MockData.consultations() : [];
  }

  // READ - All
  List<Consultation> getAll() => List.unmodifiable(_items);

  List<Consultation> getUpcoming() => _items.where((c) => !c.completed).toList()
    ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));

  /// Sesi yang sudah lewat tetapi belum ada catatan hasilnya.
  List<Consultation> getNeedsNotes() =>
      getUpcoming().where((c) => c.needsNotes).toList();

  List<Consultation> getByMilestone(String milestoneId) =>
      _items.where((c) => c.milestoneId == milestoneId).toList()
        ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));

  List<Consultation> getPast() => _items.where((c) => c.completed).toList()
    ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));

  // CREATE
  void add(Consultation consultation) {
    _items.add(consultation);
    _items.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
  }

  // UPDATE
  void completeWithNotes(String id, String notes) {
    final idx = _items.indexWhere((c) => c.id == id);
    if (idx == -1) return;
    _items[idx].completed = true;
    _items[idx].notes = notes;
  }

  // DELETE
  void delete(String id) {
    _items.removeWhere((c) => c.id == id);
  }
}
