// ============================================================================
// UNIT TEST: FirebaseAuthRepository — Sprint 1, PB-03
// ============================================================================
//
// Memakai MockFirebaseAuth dan FakeFirebaseFirestore. Yang diuji:
//  - daftar akun menyimpan profil ke users/{uid} dan mengirim email verifikasi
//  - masuk akun memuat profil dari Firestore
//  - galat Firebase diterjemahkan ke pesan bahasa Indonesia (AuthFailure)
//  - perubahan profil tersimpan
//  - AuthViewModel menampilkan pesan galat tersebut
//
// Pola: Arrange-Act-Assert (AAA)
// ============================================================================

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skripsikita/repositories/auth_repository.dart';
import 'package:skripsikita/repositories/firebase/firebase_auth_repository.dart';
import 'package:skripsikita/viewmodels/auth_viewmodel.dart';

void main() {
  late MockFirebaseAuth auth;
  late FakeFirebaseFirestore db;
  late FirebaseAuthRepository repo;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    auth = MockFirebaseAuth();
    db = FakeFirebaseFirestore();
    repo = FirebaseAuthRepository(auth: auth, db: db);
  });

  Future<void> register() => repo.register(
        name: 'Rina Pratiwi',
        email: 'rina@student.uc.ac.id',
        password: 'rahasia123',
        nim: '0240301234',
        prodi: 'S1 Manajemen',
        semester: 8,
        targetDefenseDate: DateTime(2027, 6, 1),
      );

  test('register() membuat akun dan menyimpan profil di users/{uid}', () async {
    await register();

    final uid = auth.currentUser!.uid;
    final doc = await db.collection('users').doc(uid).get();
    expect(doc.data()!['name'], 'Rina Pratiwi');
    expect(doc.data()!['nim'], '0240301234');
    expect(repo.currentUser!.prodi, 'S1 Manajemen');
    expect(repo.usesCloud, isTrue);
  });

  test('login() memuat profil yang tersimpan di Firestore', () async {
    await register();
    await repo.logout();
    expect(repo.currentUser, isNull);

    final user = await repo.login('rina@student.uc.ac.id', 'rahasia123');
    expect(user, isNotNull);
    expect(repo.currentUser!.name, 'Rina Pratiwi');
    expect(repo.currentUser!.targetDefenseDate, DateTime(2027, 6, 1));
  });

  test('password salah -> AuthFailure dengan pesan bahasa Indonesia', () async {
    whenCalling(Invocation.method(#signInWithEmailAndPassword, null))
        .on(auth)
        .thenThrow(FirebaseAuthException(code: 'wrong-password'));

    expect(
      () => repo.login('rina@student.uc.ac.id', 'salah'),
      throwsA(isA<AuthFailure>()
          .having((e) => e.message, 'message', 'Email atau password salah.')),
    );
  });

  test('email sudah terdaftar -> AuthFailure', () async {
    whenCalling(Invocation.method(#createUserWithEmailAndPassword, null))
        .on(auth)
        .thenThrow(FirebaseAuthException(code: 'email-already-in-use'));

    expect(register, throwsA(isA<AuthFailure>()));
  });

  test('updateProfile() menyimpan pembimbing dan target sidang', () async {
    await register();
    repo.updateProfile(
        supervisor: 'Dr. Andi Wijaya, M.Cs.',
        targetDefenseDate: DateTime(2027, 7, 1));
    await Future.delayed(const Duration(milliseconds: 20));

    final doc = await db.collection('users').doc(auth.currentUser!.uid).get();
    expect(doc.data()!['supervisor'], 'Dr. Andi Wijaya, M.Cs.');
    expect(repo.currentUser!.supervisorLabel, 'Dr. Andi Wijaya, M.Cs.');
  });

  test('akun baru tanpa pembimbing menampilkan label pengganti', () async {
    await register();
    expect(repo.currentUser!.supervisorLabel, 'Pembimbing belum diisi');
  });

  test('AuthViewModel menampilkan pesan galat dari Firebase', () async {
    whenCalling(Invocation.method(#signInWithEmailAndPassword, null))
        .on(auth)
        .thenThrow(FirebaseAuthException(code: 'too-many-requests'));
    final vm = AuthViewModel(repo);

    final ok = await vm.login('rina@student.uc.ac.id', 'x');

    expect(ok, isFalse);
    expect(vm.errorMessage, contains('Terlalu banyak percobaan'));
    expect(vm.usesCloud, isTrue);
  });

  test('sesi yang dipulihkan baru aktif setelah profil termuat', () async {
    // ARRANGE: pengguna sudah login di perangkat dan profilnya ada di Firestore
    final user = MockUser(uid: 'mhs-9', email: 'rina@student.uc.ac.id');
    final signedIn = MockFirebaseAuth(signedIn: true, mockUser: user);
    await db.collection('users').doc('mhs-9').set({
      'name': 'Rina Pratiwi',
      'email': 'rina@student.uc.ac.id',
      'nim': '0240301234',
      'prodi': 'S1 Manajemen',
      'semester': 8,
      'supervisor': '',
      'targetDefenseDate': '2027-06-01T00:00:00.000',
    });
    SharedPreferences.setMockInitialValues({'has_onboarded': true});

    // ACT
    final vm = AuthViewModel(FirebaseAuthRepository(auth: signedIn, db: db));
    final sebelum = vm.isAuthenticated;
    await vm.ready;

    // ASSERT: tidak pernah "login" tanpa profil (penyebab Beranda galat)
    expect(sebelum, isFalse);
    expect(vm.isAuthenticated, isTrue);
    expect(vm.user!.name, 'Rina Pratiwi');
  });
}
