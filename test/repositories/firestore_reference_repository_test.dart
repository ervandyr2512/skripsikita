// ============================================================================
// UNIT TEST: FirestoreReferenceRepository — Sprint 1, PB-06
// ============================================================================
//
// Memakai FakeFirebaseFirestore dan MockFirebaseStorage. Yang diuji:
//  - referensi tersimpan di users/{uid}/references
//  - dengan Cloud Storage (Blaze): PDF diunggah ke
//    users/{uid}/references/{id}.pdf, lalu URL-nya dicatat
//  - tanpa Cloud Storage: PDF disalin ke folder aplikasi di perangkat
//  - menghapus referensi ikut menghapus PDF-nya
//  - tanda bintang tersimpan
//
// Pola: Arrange-Act-Assert (AAA)
// ============================================================================

import 'dart:async';
import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_storage_mocks/firebase_storage_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skripsikita/models/reference_item.dart';
import 'package:skripsikita/repositories/firebase/firestore_reference_repository.dart';

Future<void> _settle() => Future.delayed(const Duration(milliseconds: 20));

ReferenceItem _ref(String id, {String fileName = ''}) => ReferenceItem(
      id: id,
      title: 'Judul $id',
      authors: 'Steel, P.',
      year: 2007,
      tag: 'BAB 2',
      fileName: fileName,
      summary: '',
      doi: '10.1037/0033-2909.133.1.65',
    );

void main() {
  late FakeFirebaseFirestore db;
  late MockFirebaseStorage storage;
  late StreamController<String?> uid;
  late FirestoreReferenceRepository repo;
  late Directory tmp;

  setUp(() async {
    db = FakeFirebaseFirestore();
    storage = MockFirebaseStorage();
    uid = StreamController<String?>.broadcast();
    tmp = await Directory.systemTemp.createTemp('skripsikita_test');
    repo = FirestoreReferenceRepository(db, uid.stream,
        storage: storage, documentsDir: () async => tmp);
    uid.add('mhs-1');
    await _settle();
  });

  tearDown(() async {
    repo.dispose();
    await uid.close();
    await tmp.delete(recursive: true);
  });

  test('add() menyimpan referensi ke users/{uid}/references', () async {
    repo.add(_ref('r1'));
    await _settle();

    final doc = await db
        .collection('users')
        .doc('mhs-1')
        .collection('references')
        .doc('r1')
        .get();
    expect(doc.data()!['title'], 'Judul r1');
    expect(doc.data()!['doi'], '10.1037/0033-2909.133.1.65');
    expect(repo.getAll().single.id, 'r1');
  });

  test('attachPdf() mengunggah PDF dan mencatat URL-nya', () async {
    final pdf = File('${tmp.path}/artikel.pdf')
      ..writeAsBytesSync([37, 80, 68, 70]); // "%PDF"
    repo.add(_ref('r1', fileName: 'artikel.pdf'));
    await _settle();

    final ok =
        await repo.attachPdf('r1', fileName: 'artikel.pdf', path: pdf.path);
    await _settle();

    expect(ok, isTrue);
    final data = (await db
            .collection('users')
            .doc('mhs-1')
            .collection('references')
            .doc('r1')
            .get())
        .data()!;
    expect(data['storagePath'], 'users/mhs-1/references/r1.pdf');
    expect(data['fileUrl'], contains('users/mhs-1/references/r1.pdf'));
    expect(storage.storedDataMap.containsKey('users/mhs-1/references/r1.pdf'),
        isTrue);
  });

  test('delete() ikut menghapus PDF di Storage', () async {
    final pdf = File('${tmp.path}/artikel.pdf')..writeAsBytesSync([1, 2, 3]);
    repo.add(_ref('r1'));
    await _settle();
    await repo.attachPdf('r1', fileName: 'artikel.pdf', path: pdf.path);
    await _settle();

    repo.delete('r1');
    await _settle();

    expect(repo.getAll(), isEmpty);
    expect(storage.storedDataMap.containsKey('users/mhs-1/references/r1.pdf'),
        isFalse);
  });

  test('toggleStar() tersimpan di Firestore', () async {
    repo.add(_ref('r1'));
    await _settle();
    repo.toggleStar('r1');
    await _settle();

    final doc = await db
        .collection('users')
        .doc('mhs-1')
        .collection('references')
        .doc('r1')
        .get();
    expect(doc.data()!['starred'], isTrue);
  });

  test('attachPdf() gagal dengan aman saat belum masuk akun', () async {
    uid.add(null);
    await _settle();
    final ok = await repo.attachPdf('r1', fileName: 'a.pdf', path: 'x');
    expect(ok, isFalse);
  });

  group('tanpa Cloud Storage (paket Spark)', () {
    late FirestoreReferenceRepository local;
    late Directory docs;

    setUp(() async {
      docs = await Directory.systemTemp.createTemp('skripsikita_docs');
      local = FirestoreReferenceRepository(db, uid.stream,
          documentsDir: () async => docs);
      uid.add('mhs-1');
      await _settle();
    });

    tearDown(() async {
      local.dispose();
      await docs.delete(recursive: true);
    });

    test('penulisan add yang tiba belakangan tidak menghapus localPath',
        () async {
      // ARRANGE: simulasikan urutan di Android, merge PDF tiba lebih dulu
      await db.doc('users/mhs-1/references/r9').set({
        'fileName': 'artikel.pdf',
        'localPath': 'references/mhs-1/r9.pdf',
      });

      // ACT: penulisan dokumen lengkap dari add() baru tiba
      repo.add(ReferenceItem(
        id: 'r9',
        title: 'Judul Uji',
        authors: 'Penguji, A.',
        year: 2026,
        tag: 'BAB 2',
        fileName: 'artikel.pdf',
        summary: '',
      ));
      await pumpEventQueue();

      // ASSERT
      final doc = await db.doc('users/mhs-1/references/r9').get();
      expect(doc.data()!['localPath'], 'references/mhs-1/r9.pdf');
      expect(doc.data()!['title'], 'Judul Uji');
    });

    test('attachPdf() menyalin PDF ke folder aplikasi di perangkat', () async {
      final pdf = File('${tmp.path}/artikel.pdf')
        ..writeAsBytesSync([37, 80, 68, 70]);
      local.add(_ref('r1', fileName: 'artikel.pdf'));
      await _settle();

      final ok =
          await local.attachPdf('r1', fileName: 'artikel.pdf', path: pdf.path);
      await _settle();

      expect(ok, isTrue);
      final copy = File('${docs.path}/references/mhs-1/r1.pdf');
      expect(copy.existsSync(), isTrue);
      expect(copy.readAsBytesSync(), [37, 80, 68, 70]);

      final data = (await db
              .collection('users')
              .doc('mhs-1')
              .collection('references')
              .doc('r1')
              .get())
          .data()!;
      expect(data['localPath'], 'references/mhs-1/r1.pdf');
      expect(data['storagePath'], isNull);
      expect(local.findById('r1')!.fileLocationLabel, 'Tersimpan di perangkat');
    });

    test('delete() ikut menghapus PDF di perangkat', () async {
      final pdf = File('${tmp.path}/artikel.pdf')..writeAsBytesSync([1, 2]);
      local.add(_ref('r1'));
      await _settle();
      await local.attachPdf('r1', fileName: 'artikel.pdf', path: pdf.path);
      await _settle();

      local.delete('r1');
      await _settle();

      expect(
          File('${docs.path}/references/mhs-1/r1.pdf').existsSync(), isFalse);
    });

    test('berkas sumber yang hilang -> attachPdf() mengembalikan false',
        () async {
      local.add(_ref('r1'));
      await _settle();
      final ok = await local.attachPdf('r1',
          fileName: 'hilang.pdf', path: '${tmp.path}/tidak_ada.pdf');
      expect(ok, isFalse);
      expect(local.findById('r1')!.localPath, isNull);
    });
  });
}
