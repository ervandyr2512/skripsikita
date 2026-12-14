// REPOSITORY: MilestoneRepository
// Operasi CRUD untuk Milestone (target/tugas skripsi).
// Implementasi dasar ini menyimpan data di memori (data contoh). Versi cloud
// ada di firebase/firestore_milestone_repository.dart dan memakai API yang sama,
// sehingga ViewModel tidak perlu tahu dari mana data berasal.
//
// Repository memanggil notifyListeners() saat data berubah dari luar
// (misalnya snapshot Firestore), dan ViewModel ikut memperbarui tampilan.

import 'package:flutter/foundation.dart';

import '../data/mock_data.dart';
import '../models/milestone.dart';

class MilestoneRepository extends ChangeNotifier {
  final List<Milestone> _items;

  MilestoneRepository({List<Milestone>? seed})
      : _items = seed ?? MockData.milestones();

  /// Mengganti seluruh isi cache, dipakai saat data baru datang dari server.
  @protected
  void replaceAll(Iterable<Milestone> items) {
    _items
      ..clear()
      ..addAll(items)
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    notifyListeners();
  }

  /// Status "lewat tenggat" dihitung ulang setiap kali data dibaca.
  void _refreshStatuses() {
    final now = DateTime.now();
    for (final m in _items) {
      m.refreshOverdue(now);
    }
  }

  // READ - All
  List<Milestone> getAll() {
    _refreshStatuses();
    return List.unmodifiable(_items);
  }

  // READ - By chapter
  List<Milestone> getByChapter(String chapter) {
    _refreshStatuses();
    return _items.where((m) => m.chapter == chapter).toList();
  }

  // READ - Upcoming
  List<Milestone> getUpcoming() {
    _refreshStatuses();
    final now = DateTime.now();
    return _items
        .where((m) =>
            m.status != MilestoneStatus.done &&
            m.dueDate.isAfter(now.subtract(const Duration(days: 1))))
        .toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
  }

  Milestone? findById(String id) {
    for (final m in _items) {
      if (m.id == id) return m;
    }
    return null;
  }

  // CREATE
  void add(Milestone milestone) {
    milestone.refreshOverdue();
    _items.add(milestone);
    _items.sort((a, b) => a.dueDate.compareTo(b.dueDate));
  }

  // UPDATE
  void updateStatus(String id, MilestoneStatus status) {
    final idx = _items.indexWhere((m) => m.id == id);
    if (idx == -1) return;
    _items[idx].status = status;
  }

  void update(Milestone milestone) {
    final idx = _items.indexWhere((m) => m.id == milestone.id);
    if (idx == -1) return;
    milestone.refreshOverdue();
    _items[idx] = milestone;
  }

  // DELETE
  void delete(String id) {
    _items.removeWhere((m) => m.id == id);
  }
}
