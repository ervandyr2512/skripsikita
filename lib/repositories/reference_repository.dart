// REPOSITORY: ReferenceRepository
// Operasi CRUD untuk referensi jurnal/buku akademik.
// Implementasi dasar menyimpan data di memori (data contoh). Versi cloud ada di
// firebase/firestore_reference_repository.dart (Firestore + Cloud Storage).

import 'package:flutter/foundation.dart';

import '../data/mock_data.dart';
import '../models/reference_item.dart';

class ReferenceRepository extends ChangeNotifier {
  final List<ReferenceItem> _items;

  ReferenceRepository({List<ReferenceItem>? seed})
      : _items = seed ?? MockData.references();

  /// Mengganti seluruh isi cache, dipakai saat data baru datang dari server.
  @protected
  void replaceAll(Iterable<ReferenceItem> items) {
    _items
      ..clear()
      ..addAll(items);
    notifyListeners();
  }

  // READ - All
  List<ReferenceItem> getAll() => List.unmodifiable(_items);

  ReferenceItem? findById(String id) {
    for (final r in _items) {
      if (r.id == id) return r;
    }
    return null;
  }

  // READ - Search & filter
  List<ReferenceItem> search({String? query, String? tag}) {
    return _items.where((r) {
      final matchQuery = query == null ||
          query.isEmpty ||
          r.title.toLowerCase().contains(query.toLowerCase()) ||
          r.authors.toLowerCase().contains(query.toLowerCase());
      final matchTag = tag == null || tag == 'Semua' || r.tag == tag;
      return matchQuery && matchTag;
    }).toList();
  }

  List<String> getAllTags() => [
        'Semua',
        ...{..._items.map((r) => r.tag)}
      ];

  // CREATE
  void add(ReferenceItem reference) {
    _items.insert(0, reference);
  }

  /// Menyimpan berkas PDF milik referensi. Versi lokal hanya mencatat nama
  /// berkasnya; versi Firestore menyalinnya ke perangkat atau mengunggahnya
  /// ke Cloud Storage.
  /// Mengembalikan true jika berhasil.
  Future<bool> attachPdf(String id,
      {required String fileName, required String path}) async {
    final ref = findById(id);
    if (ref == null) return false;
    ref.fileName = fileName;
    return true;
  }

  // UPDATE
  void toggleStar(String id) {
    final idx = _items.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    _items[idx].starred = !_items[idx].starred;
  }

  void update(ReferenceItem reference) {
    final idx = _items.indexWhere((r) => r.id == reference.id);
    if (idx == -1) return;
    _items[idx] = reference;
  }

  // DELETE
  void delete(String id) {
    _items.removeWhere((r) => r.id == id);
  }
}
