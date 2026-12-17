// REPOSITORY: ConsultationRepository
// Operasi CRUD untuk sesi bimbingan dengan dosen pembimbing.
// Versi dasar menyimpan data di memori (mode demo). Versi cloud ada di
// firebase/firestore_consultation_repository.dart dengan API yang sama.
// Repository memberi tahu ViewModel saat data berubah dari luar (snapshot
// Firestore), seperti MilestoneRepository.

import 'package:flutter/foundation.dart';

import '../data/mock_data.dart';
import '../models/consultation.dart';

class ConsultationRepository extends ChangeNotifier {
  final List<Consultation> _items;

  /// Mode cloud memakai [withSampleData] = false agar akun baru tidak
  /// melihat jadwal bimbingan contoh.
  ConsultationRepository({bool withSampleData = true})
      : _items = withSampleData ? MockData.consultations() : [];

  /// Mengganti seluruh isi cache, dipakai saat data baru datang dari server.
  @protected
  void replaceAll(Iterable<Consultation> items) {
    _items
      ..clear()
      ..addAll(items)
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    notifyListeners();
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

  /// Sesi aktif (belum selesai) yang waktunya beririsan dengan [start] selama
  /// [minutes] menit. Sesi yang berakhir tepat saat sesi lain mulai tidak
  /// dianggap bentrok.
  Consultation? findConflict(DateTime start, int minutes, {String? ignoreId}) {
    final end = start.add(Duration(minutes: minutes));
    for (final c in getUpcoming()) {
      if (c.id == ignoreId) continue;
      if (start.isBefore(c.endsAt) && c.scheduledAt.isBefore(end)) return c;
    }
    return null;
  }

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
