// ============================================================================
// UNIT TEST: Masuk dengan Google — Sprint 2
// ============================================================================
//
// Pemilih akun Google diganti FakeGoogleAccountService, Firebase memakai
// MockFirebaseAuth dan FakeFirebaseFirestore. Yang diuji:
//  - akun Google baru mendapat profil minimal di users/{uid}
//  - avatar memakai huruf depan nama, termasuk profil lama yang salah
//  - akun Google lama memakai profil yang sudah tersimpan
//  - pemilih akun ditutup -> tidak masuk dan tanpa pesan galat
//  - galat Google/Firebase ditampilkan dalam bahasa Indonesia
//  - keluar akun ikut keluar dari akun Google di perangkat
//  - mode demo masuk sebagai akun contoh
//
// Pola: Arrange-Act-Assert (AAA)
// ============================================================================

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skripsikita/repositories/auth_repository.dart';
import 'package:skripsikita/repositories/firebase/firebase_auth_repository.dart';
import 'package:skripsikita/services/google_account_service.dart';
import 'package:skripsikita/viewmodels/auth_viewmodel.dart';

class FakeGoogleAccountService extends GoogleAccountService {
  FakeGoogleAccountService(this.pick);

  /// Hasil pemilih akun: token, null (dibatalkan), atau melempar galat.
  Future<String?> Function() pick;
  int signOuts = 0;

  @override
  Future<String?> pickAccountIdToken() => pick();

  @override
  Future<void> signOut() async => signOuts++;
}

void main() {
  late MockFirebaseAuth auth;
  late FakeFirebaseFirestore db;
  late FakeGoogleAccountService google;
  late FirebaseAuthRepository repo;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    auth = MockFirebaseAuth(
      mockUser: MockUser(
          uid: 'g-1',
          email: 'dimas.saputra@example.com',
          displayName: 'Dimas Saputra'),
    );
    db = FakeFirebaseFirestore();
    google = FakeGoogleAccountService(() async => 'id-token-google');
    repo = FirebaseAuthRepository(auth: auth, db: db, google: google);
  });

  test('akun Google baru masuk dan mendapat profil minimal', () async {
    // ACT
    final user = await repo.signInWithGoogle();

    // ASSERT
    expect(auth.currentUser!.uid, 'g-1');
    expect(user!.name, 'Dimas Saputra');
    expect(user.email, 'dimas.saputra@example.com');
    final doc = await db.collection('users').doc('g-1').get();
    expect(doc.data()!['name'], 'Dimas Saputra');
    // NIM dan prodi belum ada; tampilan memakai label pengganti.
    expect(user.nimLabel, '-');
    expect(user.prodiLabel, 'Prodi belum diisi');
    // Avatar memakai huruf depan nama, bukan avatar bawaan akun contoh.
    expect(user.avatarSeed, 'D');
    expect(doc.data()!['avatarSeed'], 'D');
  });

  test('avatar bawaan "R" pada profil lama diganti huruf depan nama', () async {
    // ARRANGE: profil minimal dari versi sebelumnya
    await db.collection('users').doc('g-1').set({
      'name': 'Dimas Saputra',
      'email': 'dimas.saputra@example.com',
      'nim': '',
      'prodi': '',
      'semester': 1,
      'supervisor': '',
      'targetDefenseDate': '2027-06-01T00:00:00.000',
      'avatarSeed': 'R',
    });

    // ACT
    final user = await repo.signInWithGoogle();
    await Future.delayed(const Duration(milliseconds: 20));

    // ASSERT
    expect(user!.avatarSeed, 'D');
    final doc = await db.collection('users').doc('g-1').get();
    expect(doc.data()!['avatarSeed'], 'D');
  });

  test('akun Google lama memakai profil yang sudah tersimpan', () async {
    // ARRANGE
    await db.collection('users').doc('g-1').set({
      'name': 'Dimas Saputra',
      'email': 'dimas.saputra@example.com',
      'nim': '0240305678',
      'prodi': 'S1 Informatika',
      'semester': 7,
      'supervisor': 'Dr. Andi Wijaya, M.Cs.',
      'targetDefenseDate': '2027-06-01T00:00:00.000',
    });

    // ACT
    final user = await repo.signInWithGoogle();

    // ASSERT
    expect(user!.nim, '0240305678');
    expect(user.prodiLabel, 'S1 Informatika');
  });

  test('pemilih akun ditutup -> tidak masuk dan tanpa pesan galat', () async {
    // ARRANGE
    google.pick = () async => null;
    final vm = AuthViewModel(repo);
    await vm.ready;

    // ACT
    final ok = await vm.signInWithGoogle();

    // ASSERT
    expect(ok, isFalse);
    expect(vm.errorMessage, isNull);
    expect(vm.isAuthenticated, isFalse);
    expect(auth.currentUser, isNull);
  });

  test('galat dari pemilih akun Google tampil di AuthViewModel', () async {
    // ARRANGE
    google.pick = () async => throw const AuthFailure(
        'Masuk dengan Google belum dikonfigurasi untuk aplikasi ini.');
    final vm = AuthViewModel(repo);
    await vm.ready;

    // ACT
    final ok = await vm.signInWithGoogle();

    // ASSERT
    expect(ok, isFalse);
    expect(vm.errorMessage, contains('belum dikonfigurasi'));
  });

  test('galat Firebase saat masuk dengan Google -> AuthFailure', () async {
    // ARRANGE
    whenCalling(Invocation.method(#signInWithCredential, null))
        .on(auth)
        .thenThrow(FirebaseAuthException(
            code: 'account-exists-with-different-credential'));

    // ACT & ASSERT
    expect(
      repo.signInWithGoogle,
      throwsA(isA<AuthFailure>()
          .having((e) => e.message, 'message', contains('cara masuk lain'))),
    );
  });

  test('berhasil masuk lewat AuthViewModel lalu keluar dari akun Google',
      () async {
    // ARRANGE
    final vm = AuthViewModel(repo);
    await vm.ready;

    // ACT
    final ok = await vm.signInWithGoogle();
    await vm.logout();

    // ASSERT
    expect(ok, isTrue);
    expect(google.signOuts, 1);
    expect(auth.currentUser, isNull);
    expect(vm.isAuthenticated, isFalse);
  });

  test('kode galat Google diterjemahkan; batal tidak menampilkan pesan', () {
    expect(GoogleAccountService.messageFor(GoogleSignInExceptionCode.canceled),
        isNull);
    expect(
        GoogleAccountService.messageFor(GoogleSignInExceptionCode.interrupted),
        isNull);
    expect(
        GoogleAccountService.messageFor(
            GoogleSignInExceptionCode.uiUnavailable),
        contains('tidak bisa dibuka'));
    expect(
        GoogleAccountService.messageFor(GoogleSignInExceptionCode.unknownError),
        'Masuk dengan Google gagal. Coba lagi.');
  });

  test('mode demo: Masuk dengan Google memakai akun contoh', () async {
    // ARRANGE
    final vm = AuthViewModel(AuthRepository());
    await vm.ready;

    // ACT
    final ok = await vm.signInWithGoogle();

    // ASSERT
    expect(ok, isTrue);
    expect(vm.user!.name, 'Rina Pratiwi');
  });
}
