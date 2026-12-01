// Unit test: ReferenceMetadataService (tanpa jaringan)
// Menguji ekstraksi DOI, format penulis APA, dan parsing meta tag halaman.

import 'package:flutter_test/flutter_test.dart';
import 'package:skripsikita/models/reference_item.dart';
import 'package:skripsikita/services/reference_metadata_service.dart';

void main() {
  group('extractDoi', () {
    test('DOI polos dan link doi.org', () {
      expect(ReferenceMetadataService.extractDoi('10.1080/10447310802205776'),
          '10.1080/10447310802205776');
      expect(
          ReferenceMetadataService.extractDoi(
              'https://doi.org/10.1080/10447310802205776'),
          '10.1080/10447310802205776');
    });

    test('URL penerbit dengan akhiran tampilan dibersihkan', () {
      expect(
          ReferenceMetadataService.extractDoi(
              'https://www.tandfonline.com/doi/full/10.1080/10447310802205776'),
          '10.1080/10447310802205776');
      expect(
          ReferenceMetadataService.extractDoi(
              'https://onlinelibrary.wiley.com/doi/10.1002/abc.123/full'),
          '10.1002/abc.123');
      expect(
          ReferenceMetadataService.extractDoi(
              'https://link.springer.com/content/pdf/10.1007/s10639-020-10201-8.pdf'),
          '10.1007/s10639-020-10201-8');
    });

    test('tanpa DOI mengembalikan null', () {
      expect(
          ReferenceMetadataService.extractDoi(
              'https://arxiv.org/abs/1706.03762'),
          isNull);
    });
  });

  group('formatApaAuthors', () {
    test('satu, dua, dan tiga penulis', () {
      expect(ReferenceMetadataService.formatApaAuthors([('Brooke', 'John')]),
          'Brooke, J.');
      expect(
          ReferenceMetadataService.formatApaAuthors(
              [('Lewis', 'James R.'), ('Sauro', 'Jeff')]),
          'Lewis, J. R., & Sauro, J.');
      expect(
          ReferenceMetadataService.formatApaAuthors([
            ('Bangor', 'Aaron'),
            ('Kortum', 'Philip T.'),
            ('Miller', 'James T.')
          ]),
          'Bangor, A., Kortum, P. T., & Miller, J. T.');
    });

    test('nama tunggal (umum di Indonesia) tanpa inisial', () {
      expect(ReferenceMetadataService.formatApaAuthors([('Sukarno', '')]),
          'Sukarno');
    });
  });

  group('parseHtml', () {
    test('membaca meta citation_* jurnal OJS', () {
      const html = '''
<html><head>
<meta name="citation_title" content="Self-Esteem dan Makna Hidup pada Pensiunan">
<meta name="citation_author" content="Setyarini, Retno">
<meta name="citation_author" content="Nida Atamimi">
<meta name="citation_publication_date" content="2015/12/01">
<meta name="citation_journal_title" content="Jurnal Psikologi">
<meta name="citation_volume" content="38"><meta name="citation_issue" content="2">
<meta name="citation_firstpage" content="176"><meta name="citation_lastpage" content="184">
<meta name="citation_doi" content="10.22146/jpsi.7651">
</head></html>''';
      final m = ReferenceMetadataService.parseHtml(
          html, Uri.parse('https://jurnal.example.ac.id/a/1'))!;
      expect(m.title, 'Self-Esteem dan Makna Hidup pada Pensiunan');
      expect(m.authors, 'Setyarini, R., & Atamimi, N.');
      expect(m.year, 2015);
      expect(m.journal, 'Jurnal Psikologi');
      expect(m.pages, '176–184');
      expect(m.doi, '10.22146/jpsi.7651');
    });

    test('halaman non-artikel (hanya og:title, tanpa penulis) ditolak', () {
      const html =
          '<meta property="og:title" content="Beranda Jurnal"><title>Beranda</title>';
      expect(
          ReferenceMetadataService.parseHtml(html, Uri.parse('https://x.id')),
          isNull);
    });
  });

  group('ReferenceItem.apaCitation dengan data impor', () {
    test('menyertakan jurnal, volume(isu), halaman, dan DOI', () {
      final ref = ReferenceItem(
        id: 'r',
        title: 'An empirical evaluation of the System Usability Scale',
        authors: 'Bangor, A., Kortum, P. T., & Miller, J. T.',
        year: 2008,
        tag: 'BAB 2',
        fileName: '',
        summary: '',
        journal: 'International Journal of Human–Computer Interaction',
        volume: '24',
        issue: '6',
        pages: '574–594',
        doi: '10.1080/10447310802205776',
      );
      expect(
        ref.apaCitation,
        'Bangor, A., Kortum, P. T., & Miller, J. T. (2008). An empirical evaluation of the System Usability Scale. '
        'International Journal of Human–Computer Interaction, 24(6), 574–594. https://doi.org/10.1080/10447310802205776',
      );
      expect(ref.hasFile, isFalse);
    });
  });
}
