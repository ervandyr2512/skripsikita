// SERVICE: ReferenceMetadataService
// Mengambil metadata artikel (judul, penulis, tahun, jurnal, DOI) dari URL
// atau DOI yang ditempel pengguna, supaya pengguna cukup memilih BAB.
//
// Urutan sumber:
//   1. DOI ditemukan di input (doi.org, Springer, Wiley, T&F, dll.)
//      -> Crossref REST API (api.crossref.org).
//   2. Tidak ada DOI -> unduh halaman artikel dan baca meta tag standar
//      Google Scholar (citation_*), Dublin Core (dc.*), dan Open Graph.
//      Jurnal OJS (Garuda/SINTA), arXiv, ScienceDirect, MDPI memakai format ini.
//      Jika halaman menyebut DOI, data dilengkapi lagi dari Crossref.
//
// Ditulis tanpa dependensi Flutter (hanya dart:io) agar mudah diuji.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

class ReferenceMetadata {
  final String title;
  final String authors; // format APA: "Family, G., & Family, G."
  final int? year;
  final String? journal;
  final String? volume;
  final String? issue;
  final String? pages;
  final String? doi;
  final String? url;
  final String? abstract;
  final String source; // "Crossref" atau "Halaman artikel"

  const ReferenceMetadata({
    required this.title,
    required this.authors,
    this.year,
    this.journal,
    this.volume,
    this.issue,
    this.pages,
    this.doi,
    this.url,
    this.abstract,
    required this.source,
  });

  /// Lengkapi field kosong dari sumber lain (mis. Crossref + halaman web).
  ReferenceMetadata fillFrom(ReferenceMetadata? o) {
    if (o == null) return this;
    String? pick(String? a, String? b) => (a != null && a.isNotEmpty) ? a : b;
    return ReferenceMetadata(
      title: title.isNotEmpty ? title : o.title,
      authors: authors.isNotEmpty ? authors : o.authors,
      year: year ?? o.year,
      journal: pick(journal, o.journal),
      volume: pick(volume, o.volume),
      issue: pick(issue, o.issue),
      pages: pick(pages, o.pages),
      doi: pick(doi, o.doi),
      url: pick(url, o.url),
      abstract: pick(abstract, o.abstract),
      source: source,
    );
  }
}

class MetadataException implements Exception {
  final String message;
  const MetadataException(this.message);
  @override
  String toString() => message;
}

class ReferenceMetadataService {
  final Duration timeout;
  const ReferenceMetadataService({this.timeout = const Duration(seconds: 12)});

  static final _doiPattern =
      RegExp(r'10\.\d{4,9}/[^\s"<>]+', caseSensitive: false);

  Future<ReferenceMetadata> fetch(String input) async {
    final raw = input.trim();
    if (raw.isEmpty) {
      throw const MetadataException(
          'Tempel link artikel atau DOI terlebih dahulu.');
    }

    var doi = extractDoi(raw);
    ReferenceMetadata? fromPage;

    if (doi == null) {
      final pageUri = _toUri(raw);
      final html =
          await _get(pageUri, accept: 'text/html,application/xhtml+xml');
      fromPage = parseHtml(html, pageUri);
      doi = fromPage?.doi;
    }

    if (doi != null) {
      try {
        return (await _crossref(doi)).fillFrom(fromPage);
      } on Object catch (e) {
        if (fromPage == null) {
          // DOI yang tidak terdaftar di Crossref (mis. sebagian jurnal kampus):
          // buka halaman tujuan DOI dan baca meta tag-nya.
          final doiUri = Uri.https('doi.org', '/$doi');
          try {
            final html =
                await _get(doiUri, accept: 'text/html,application/xhtml+xml');
            fromPage = parseHtml(html, doiUri)?.fillFrom(
              ReferenceMetadata(
                  title: '',
                  authors: '',
                  doi: doi,
                  url: doiUri.toString(),
                  source: ''),
            );
          } on Object {
            fromPage = null;
          }
          if (fromPage == null) {
            throw e is MetadataException
                ? e
                : const MetadataException(
                    'DOI tidak ditemukan. Periksa lagi atau isi manual.');
          }
        }
      }
    }

    if (fromPage != null && fromPage.title.isNotEmpty) return fromPage;
    throw const MetadataException(
        'Data artikel tidak ditemukan di link ini. Coba link halaman abstrak/DOI, atau isi manual.');
  }

  // ===================== DOI =====================

  /// Mengambil DOI dari teks bebas, link doi.org, atau URL penerbit.
  static String? extractDoi(String text) {
    var t = Uri.decodeFull(text.trim());
    final m = _doiPattern.firstMatch(t);
    if (m == null) return null;
    var doi = m.group(0)!;
    doi = doi.split(RegExp(r'[?#]')).first;
    // Akhiran tampilan penerbit yang bukan bagian DOI.
    doi = doi.replaceAll(
        RegExp(r'/(full|abstract|pdf|epdf|html|fulltext|meta)/?$',
            caseSensitive: false),
        '');
    doi = doi.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '');
    doi = doi.replaceAll(RegExp(r'[.,;:)\]]+$'), '');
    return doi;
  }

  Future<ReferenceMetadata> _crossref(String doi) async {
    final uri = Uri.https('api.crossref.org', '/works/$doi');
    final body = await _get(uri, accept: 'application/json');
    final Map<String, dynamic> msg;
    try {
      msg = (jsonDecode(body) as Map<String, dynamic>)['message']
          as Map<String, dynamic>;
    } catch (_) {
      throw const MetadataException(
          'DOI tidak terdaftar di Crossref. Periksa lagi atau isi manual.');
    }

    String? first(dynamic v) =>
        (v is List && v.isNotEmpty) ? _clean(v.first.toString()) : null;

    var title = first(msg['title']) ?? '';
    final subtitle = first(msg['subtitle']);
    if (subtitle != null && subtitle.isNotEmpty && !title.contains(subtitle)) {
      title = '$title: $subtitle';
    }

    final people = <(String, String)>[];
    for (final a in (msg['author'] as List? ?? const [])) {
      final m = a as Map<String, dynamic>;
      final family = (m['family'] ?? m['name'] ?? '').toString().trim();
      if (family.isEmpty) continue;
      people.add((family, (m['given'] ?? '').toString().trim()));
    }

    int? year;
    for (final k in [
      'published-print',
      'published-online',
      'issued',
      'published',
      'created'
    ]) {
      final parts = (msg[k] as Map?)?['date-parts'] as List?;
      final y = (parts != null &&
              parts.isNotEmpty &&
              (parts.first as List).isNotEmpty)
          ? parts.first.first
          : null;
      if (y is int) {
        year = y;
        break;
      }
    }

    final abs = msg['abstract']?.toString();
    return ReferenceMetadata(
      title: title,
      authors: formatApaAuthors(people),
      year: year,
      journal: first(msg['container-title']) ?? msg['publisher']?.toString(),
      volume: msg['volume']?.toString(),
      issue: msg['issue']?.toString(),
      pages: msg['page']?.toString().replaceAll('-', '–'),
      doi: msg['DOI']?.toString() ?? doi,
      url: 'https://doi.org/${msg['DOI'] ?? doi}',
      abstract: abs == null ? null : _trimAbstract(_clean(abs)),
      source: 'Crossref',
    );
  }

  // ===================== HTML META =====================

  /// Membaca meta tag citation_* / dc.* / og:* dari HTML halaman artikel.
  static ReferenceMetadata? parseHtml(String html, Uri pageUri) {
    final meta = <String, List<String>>{};
    final attr = RegExp(r'''([\w:.\-]+)\s*=\s*("([^"]*)"|'([^']*)')''');
    for (final tag
        in RegExp(r'<meta\b[^>]*>', caseSensitive: false).allMatches(html)) {
      String? key;
      String? content;
      for (final a in attr.allMatches(tag.group(0)!)) {
        final n = a.group(1)!.toLowerCase();
        final v = a.group(3) ?? a.group(4) ?? '';
        if (n == 'name' || n == 'property') key = v.toLowerCase().trim();
        if (n == 'content') content = _unescape(v).trim();
      }
      if (key != null && content != null && content.isNotEmpty) {
        meta.putIfAbsent(key, () => []).add(content);
      }
    }

    String? one(List<String> keys) {
      for (final k in keys) {
        final v = meta[k];
        if (v != null && v.isNotEmpty) return v.first;
      }
      return null;
    }

    // Halaman artikel ditandai meta sitasi; halaman beranda jurnal/blog
    // biasanya hanya punya og:title tanpa penulis, jadi tidak dianggap artikel.
    final scholarly = one(['citation_title', 'dc.title']);
    final authorList0 =
        meta['citation_author'] ?? meta['dc.creator'] ?? const <String>[];
    final title = scholarly ??
        (authorList0.isNotEmpty ? one(['og:title', 'twitter:title']) : null);
    if (title == null || title.isEmpty) return null;

    final authorList = meta['citation_author'] ??
        meta['dc.creator'] ??
        meta['author'] ??
        const <String>[];
    final people = <(String, String)>[];
    for (final a in authorList) {
      for (final name in a.split(RegExp(r'\s*;\s*'))) {
        final n = name.trim();
        if (n.isEmpty) continue;
        if (n.contains(',')) {
          final i = n.indexOf(',');
          people.add((n.substring(0, i).trim(), n.substring(i + 1).trim()));
        } else {
          final parts = n.split(RegExp(r'\s+'));
          people
              .add((parts.last, parts.sublist(0, parts.length - 1).join(' ')));
        }
      }
    }

    final dateStr = one([
      'citation_publication_date',
      'citation_date',
      'citation_online_date',
      'citation_year',
      'dc.date',
      'dc.date.issued',
      'prism.publicationdate',
      'article:published_time',
    ]);
    final ym =
        dateStr == null ? null : RegExp(r'(19|20)\d{2}').firstMatch(dateStr);

    String? doi = one(
        ['citation_doi', 'prism.doi', 'dc.identifier', 'bepress_citation_doi']);
    doi = doi == null ? null : extractDoi(doi);

    final fp = one(['citation_firstpage']);
    final lp = one(['citation_lastpage']);

    return ReferenceMetadata(
      title: _clean(title),
      authors: formatApaAuthors(people),
      year: ym == null ? null : int.parse(ym.group(0)!),
      journal: one([
        'citation_journal_title',
        'citation_conference_title',
        'citation_publisher',
        'prism.publicationname',
        'dc.source',
        'og:site_name',
      ]),
      volume: one(['citation_volume', 'prism.volume']),
      issue: one(['citation_issue', 'prism.number']),
      pages: fp == null ? null : (lp == null ? fp : '$fp–$lp'),
      doi: doi,
      url: pageUri.toString(),
      abstract: () {
        final a = one([
          'citation_abstract',
          'dc.description',
          'og:description',
          'description'
        ]);
        return a == null ? null : _trimAbstract(_clean(a));
      }(),
      source: 'Halaman artikel',
    );
  }

  // ===================== APA =====================

  /// APA 7: "Family, G. I., Family, G., & Family, G." (maks. 20 penulis).
  static String formatApaAuthors(List<(String, String)> people) {
    final names = people.map((p) {
      final (family, given) = p;
      final ini = initials(given);
      return ini.isEmpty ? family : '$family, $ini';
    }).toList();
    if (names.isEmpty) return '';
    if (names.length == 1) return names.first;
    if (names.length > 20) {
      return '${names.sublist(0, 19).join(', ')}, . . . ${names.last}';
    }
    return '${names.sublist(0, names.length - 1).join(', ')}, & ${names.last}';
  }

  static String initials(String given) {
    return given
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .map((p) => p
            .split('-')
            .where((q) => q.isNotEmpty)
            .map((q) => '${q.replaceAll('.', '').characters0.toUpperCase()}.')
            .join('-'))
        .where((p) => p != '.')
        .join(' ');
  }

  // ===================== HTTP =====================

  Uri _toUri(String raw) {
    var s = raw;
    if (!s.contains('://')) s = 'https://$s';
    final uri = Uri.tryParse(s);
    if (uri == null ||
        uri.host.isEmpty ||
        !uri.host.contains('.') ||
        !(uri.scheme == 'http' || uri.scheme == 'https')) {
      throw const MetadataException(
          'Link tidak valid. Contoh: https://doi.org/10.xxxx/xxxxx');
    }
    return uri;
  }

  Future<String> _get(Uri uri, {required String accept}) async {
    final client = HttpClient()
      ..connectionTimeout = timeout
      ..userAgent = 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) '
          'AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 SkripsiKita/1.0';
    try {
      final req = await client.getUrl(uri).timeout(timeout);
      req.headers.set(HttpHeaders.acceptHeader, accept);
      req.headers.set(HttpHeaders.acceptLanguageHeader, 'id,en;q=0.8');
      final res = await req.close().timeout(timeout);
      if (res.statusCode == 404) {
        throw const MetadataException(
            'Halaman/DOI tidak ditemukan (404). Periksa lagi link-nya.');
      }
      if (res.statusCode == 401 ||
          res.statusCode == 403 ||
          res.statusCode == 429) {
        throw const MetadataException(
            'Situs ini membatasi pengambilan data otomatis. Tempel link DOI-nya (doi.org/…), atau isi manual.');
      }
      if (res.statusCode >= 400) {
        throw const MetadataException(
            'Situs sedang tidak bisa dibuka. Coba link DOI-nya, atau isi manual.');
      }
      // Batasi 2 MB: meta tag ada di <head>, tidak perlu seluruh halaman.
      final bytes = <int>[];
      await for (final chunk in res.timeout(timeout)) {
        bytes.addAll(chunk);
        if (bytes.length > 2 * 1024 * 1024) break;
      }
      return utf8.decode(bytes, allowMalformed: true);
    } on MetadataException {
      rethrow;
    } on TimeoutException {
      throw const MetadataException(
          'Koneksi terlalu lama. Cek internet lalu coba lagi.');
    } on SocketException {
      throw const MetadataException(
          'Situs tidak bisa dihubungi. Cek koneksi internet, atau coba link DOI-nya.');
    } on HandshakeException {
      throw const MetadataException(
          'Koneksi aman ke situs gagal. Coba link DOI-nya.');
    } on HttpException {
      throw const MetadataException(
          'Gagal membuka link. Coba link DOI-nya, atau isi manual.');
    } finally {
      client.close(force: true);
    }
  }

  // ===================== UTIL =====================

  static String _clean(String s) =>
      _unescape(s.replaceAll(RegExp(r'<[^>]+>'), ' '))
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

  static String _trimAbstract(String s) {
    var t = s.replaceFirst(
        RegExp(r'^(abstract|abstrak)[:.\s]*', caseSensitive: false), '');
    if (t.length > 600) t = '${t.substring(0, 600).trimRight()}…';
    return t;
  }

  static String _unescape(String s) {
    const named = {
      'amp': '&',
      'lt': '<',
      'gt': '>',
      'quot': '"',
      'apos': "'",
      'nbsp': ' ',
      'ndash': '–',
      'mdash': '—',
      'hellip': '…',
      'rsquo': '’',
      'lsquo': '‘',
      'rdquo': '”',
      'ldquo': '“',
    };
    return s.replaceAllMapped(RegExp(r'&(#x[0-9a-fA-F]+|#\d+|[a-zA-Z]+);'),
        (m) {
      final g = m.group(1)!;
      if (g.startsWith('#x') || g.startsWith('#X')) {
        return String.fromCharCode(int.parse(g.substring(2), radix: 16));
      }
      if (g.startsWith('#'))
        return String.fromCharCode(int.parse(g.substring(1)));
      return named[g.toLowerCase()] ?? m.group(0)!;
    });
  }
}

extension on String {
  String get characters0 => isEmpty ? '' : substring(0, 1);
}
