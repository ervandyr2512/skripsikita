// ============================================================================
// UNIT TEST: FirestoreReferenceRepository — Sprint 1, PB-06
// ============================================================================
//
// Memakai FakeFirebaseFirestore dan MockFirebaseStorage. Yang diuji:
//  - referensi tersimpan di users/{uid}/references
//  - PDF diunggah ke users/{uid}/references/{id}.pdf, lalu URL-nya dicatat
//  - menghapus referensi ikut menghapus PDF di Storage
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
    repo = FirestoreReferenceRepository(db, storage, uid.stream);
    tmp = await Directory.systemTemp.createTemp('skripsikita_test');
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
}
