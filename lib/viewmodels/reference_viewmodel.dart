// VIEWMODEL: ReferenceViewModel
// Mengelola state & logic terkait Reference Vault (manajemen referensi).

import 'package:flutter/foundation.dart';

import '../models/reference_item.dart';
import '../repositories/reference_repository.dart';
import '../services/reference_metadata_service.dart';

class ReferenceViewModel extends ChangeNotifier {
  final ReferenceRepository _repository;
  final ReferenceMetadataService _metadataService;

  ReferenceViewModel(this._repository,
      {ReferenceMetadataService? metadataService})
      : _metadataService = metadataService ?? const ReferenceMetadataService() {
    _repository.addListener(notifyListeners);
  }

  @override
  void dispose() {
    _repository.removeListener(notifyListeners);
    super.dispose();
  }

  // ====== STATE: impor dari link/DOI ======
  bool _isFetchingMetadata = false;
  String? _metadataError;
  ReferenceMetadata? _fetchedMetadata;

  bool get isFetchingMetadata => _isFetchingMetadata;
  String? get metadataError => _metadataError;
  ReferenceMetadata? get fetchedMetadata => _fetchedMetadata;

  /// Mengambil judul, penulis, tahun, jurnal, dan DOI dari link atau DOI.
  Future<ReferenceMetadata?> fetchMetadata(String input) async {
    _isFetchingMetadata = true;
    _metadataError = null;
    _fetchedMetadata = null;
    notifyListeners();
    try {
      _fetchedMetadata = await _metadataService.fetch(input);
    } on MetadataException catch (e) {
      _metadataError = e.message;
    } catch (_) {
      _metadataError =
          'Terjadi kesalahan saat mengambil data. Coba lagi atau isi manual.';
    }
    _isFetchingMetadata = false;
    notifyListeners();
    return _fetchedMetadata;
  }

  void clearMetadata() {
    _fetchedMetadata = null;
    _metadataError = null;
    _isFetchingMetadata = false;
    notifyListeners();
  }

  // ====== STATE ======
  String _query = '';
  String _filterTag = 'Semua';

  String get query => _query;
  String get filterTag => _filterTag;

  // ====== READS ======
  List<ReferenceItem> get allReferences => _repository.getAll();
  List<String> get availableTags => _repository.getAllTags();

  List<ReferenceItem> get filteredReferences =>
      _repository.search(query: _query, tag: _filterTag);

  int get totalCount => allReferences.length;

  // ====== FILTER / SEARCH ======
  void setQuery(String value) {
    _query = value;
    notifyListeners();
  }

  void setFilterTag(String tag) {
    _filterTag = tag;
    notifyListeners();
  }

  // ====== CRUD ======
  void addReference(ReferenceItem reference) {
    _repository.add(reference);
    notifyListeners();
  }

  /// Menyimpan PDF artikel untuk referensi yang sudah ditambahkan.
  Future<bool> attachPdf(String id,
      {required String fileName, required String path}) async {
    final ok = await _repository.attachPdf(id, fileName: fileName, path: path);
    notifyListeners();
    return ok;
  }

  void toggleStar(String id) {
    _repository.toggleStar(id);
    notifyListeners();
  }

  void deleteReference(String id) {
    _repository.delete(id);
    notifyListeners();
  }
}
