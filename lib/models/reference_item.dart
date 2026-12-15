// MODEL: ReferenceItem
// Mewakili satu referensi jurnal/buku di Reference Vault.

class ReferenceItem {
  final String id;
  String title;
  String authors;
  int year;
  String tag; // BAB 1, Teori X, Metode Y
  String fileName;
  String summary;
  bool starred;

  // Terisi otomatis saat referensi ditambahkan lewat link/DOI.
  String? journal;
  String? volume;
  String? issue;
  String? pages;
  String? doi;
  String? url;

  // Lokasi PDF. Terisi salah satu:
  //  - fileUrl + storagePath: PDF diunggah ke Cloud Storage (butuh paket Blaze)
  //  - localPath: PDF disimpan di folder aplikasi pada perangkat ini, relatif
  //    terhadap folder dokumen aplikasi
  String? fileUrl;
  String? storagePath;
  String? localPath;

  ReferenceItem({
    required this.id,
    required this.title,
    required this.authors,
    required this.year,
    required this.tag,
    required this.fileName,
    required this.summary,
    this.starred = false,
    this.journal,
    this.volume,
    this.issue,
    this.pages,
    this.doi,
    this.url,
    this.fileUrl,
    this.storagePath,
    this.localPath,
  });

  bool get hasFile => fileName.isNotEmpty;

  /// Keterangan lokasi PDF untuk ditampilkan di detail referensi.
  String get fileLocationLabel {
    if (storagePath != null) return 'Tersimpan di cloud';
    if (localPath != null) return 'Tersimpan di perangkat';
    return '';
  }

  /// Sitasi APA 7: Penulis (Tahun). Judul. Jurnal, Volume(Isu), halaman. DOI
  /// Bagian yang tidak diisi pengguna dilewati, bukan diisi nama karangan,
  /// supaya sitasi di daftar pustaka tidak memuat sumber yang tidak ada.
  String get apaCitation {
    final b = StringBuffer('$authors ($year). $title.');
    if (journal != null && journal!.isNotEmpty) {
      b.write(' $journal');
      if (volume != null && volume!.isNotEmpty) {
        b.write(', $volume');
        if (issue != null && issue!.isNotEmpty) b.write('($issue)');
      }
      if (pages != null && pages!.isNotEmpty) b.write(', $pages');
      b.write('.');
    }
    if (doi != null && doi!.isNotEmpty) {
      b.write(' https://doi.org/$doi');
    } else if (url != null && url!.isNotEmpty) {
      b.write(' $url');
    }
    return b.toString();
  }
}
