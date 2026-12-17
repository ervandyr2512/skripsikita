// REPOSITORY: FirebaseAuthRepository
// Akun mahasiswa memakai Firebase Authentication: email & password (dengan
// email verifikasi) atau akun Google. Profil akademik disimpan di Firestore:
// users/{uid}.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../models/user_profile.dart';
import '../../services/google_account_service.dart';
import '../auth_repository.dart';
import 'firestore_mappers.dart';

class FirebaseAuthRepository extends AuthRepository {
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final GoogleAccountService _google;
  UserProfile? _profile;

  FirebaseAuthRepository(
      {FirebaseAuth? auth, FirebaseFirestore? db, GoogleAccountService? google})
      : _auth = auth ?? FirebaseAuth.instance,
        _db = db ?? FirebaseFirestore.instance,
        _google = google ?? GoogleAccountService();

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('users').doc(uid);

  /// uid pengguna yang sedang masuk; null jika keluar. Dipakai repository
  /// lain untuk berpindah ke data milik pengguna yang aktif.
  Stream<String?> get uidChanges =>
      _auth.authStateChanges().map((u) => u?.uid).distinct();

  @override
  bool get usesCloud => true;

  @override
  UserProfile? get currentUser => _profile;

  @override
  bool get isEmailVerified => _auth.currentUser?.emailVerified ?? false;

  @override
  Future<void> resendVerificationEmail() async {
    await _auth.currentUser?.sendEmailVerification();
  }

  @override
  Future<bool> reloadEmailVerified() async {
    await _auth.currentUser?.reload();
    return isEmailVerified;
  }

  @override
  Future<bool> isAuthenticated() async {
    // Tunggu Firebase memulihkan sesi yang tersimpan di perangkat.
    final user = await _auth.authStateChanges().first.timeout(
        const Duration(seconds: 5),
        onTimeout: () => _auth.currentUser);
    return user != null;
  }

  @override
  Future<UserProfile?> login(String email, String password) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
          email: email, password: password);
      _profile = await _loadProfile(cred.user!);
      return _profile;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(messageFor(e.code));
    }
  }

  @override
  Future<UserProfile?> signInWithGoogle() async {
    final idToken = await _google.pickAccountIdToken();
    if (idToken == null) return null;
    try {
      final cred = await _auth.signInWithCredential(
          GoogleAuthProvider.credential(idToken: idToken));
      // Akun Google baru mendapat profil minimal dari nama dan emailnya.
      _profile = await _loadProfile(cred.user!);
      return _profile;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(messageFor(e.code));
    }
  }

  @override
  Future<UserProfile?> register({
    required String name,
    required String email,
    required String password,
    required String nim,
    required String prodi,
    required int semester,
    required DateTime targetDefenseDate,
  }) async {
    final UserCredential cred;
    try {
      cred = await _auth.createUserWithEmailAndPassword(
          email: email, password: password);
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(messageFor(e.code));
    }
    final user = cred.user!;
    final profile = UserProfile(
      name: name,
      email: email,
      nim: nim,
      prodi: prodi,
      semester: semester,
      supervisor: '',
      targetDefenseDate: targetDefenseDate,
      avatarSeed: name.isNotEmpty ? name[0].toUpperCase() : 'U',
    );
    _profile = profile;
    await _doc(user.uid).set(userProfileToMap(profile));
    try {
      await user.updateDisplayName(name);
      await user.sendEmailVerification();
    } catch (e) {
      // Akun tetap dibuat; email verifikasi bisa dikirim ulang dari Profil.
      debugPrint('Gagal mengirim email verifikasi: $e');
    }
    return profile;
  }

  @override
  Future<void> logout() async {
    _profile = null;
    await _auth.signOut();
    await _google.signOut();
    await resetLocalFlags();
  }

  @override
  Future<void> restoreSession() async {
    final user = _auth.currentUser;
    if (user != null && _profile == null) {
      _profile = await _loadProfile(user);
    }
  }

  @override
  void updateProfile(
      {String? name, String? supervisor, DateTime? targetDefenseDate}) {
    final uid = _auth.currentUser?.uid;
    if (_profile == null || uid == null) return;
    _profile = applyProfileChanges(_profile!,
        name: name,
        supervisor: supervisor,
        targetDefenseDate: targetDefenseDate);
    // Tampilan diperbarui langsung; penulisan ke server berjalan di belakang
    // dan tetap tersimpan di antrean Firestore saat offline.
    _doc(uid)
        .set(userProfileToMap(_profile!), SetOptions(merge: true))
        .catchError((Object e) => debugPrint('Gagal menyimpan profil: $e'));
  }

  Future<UserProfile> _loadProfile(User user) async {
    final snap = await _doc(user.uid).get();
    final data = snap.data();
    if (data != null) {
      final profile = userProfileFromMap(data);
      // Profil minimal lama tersimpan dengan avatar bawaan "R"; samakan
      // dengan huruf depan nama.
      final initial = _initialOf(profile.name);
      if (profile.avatarSeed != initial) {
        profile.avatarSeed = initial;
        _doc(user.uid)
            .set({'avatarSeed': initial}, SetOptions(merge: true)).catchError(
                (Object e) => debugPrint('Gagal menyimpan avatar: $e'));
      }
      return profile;
    }
    // Akun ada tetapi profil belum tersimpan (misalnya pertama kali masuk
    // dengan Google): buat profil minimal.
    final name = user.displayName ?? (user.email ?? '').split('@').first;
    final profile = UserProfile(
      name: name,
      email: user.email ?? '',
      nim: '',
      prodi: '',
      semester: 1,
      supervisor: '',
      targetDefenseDate: DateTime.now().add(const Duration(days: 120)),
      avatarSeed: _initialOf(name),
    );
    await _doc(user.uid).set(userProfileToMap(profile));
    return profile;
  }

  static String _initialOf(String name) =>
      name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'U';

  /// Pesan galat Firebase Authentication dalam bahasa Indonesia.
  static String messageFor(String code) {
    switch (code) {
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'user-disabled':
        return 'Akun ini dinonaktifkan.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau password salah.';
      case 'email-already-in-use':
        return 'Email ini sudah terdaftar. Silakan masuk.';
      case 'weak-password':
        return 'Password terlalu lemah, minimal 6 karakter.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi beberapa menit lagi.';
      case 'network-request-failed':
        return 'Tidak ada koneksi internet.';
      case 'account-exists-with-different-credential':
        return 'Email ini sudah terdaftar dengan cara masuk lain. '
            'Masuk dengan email dan password.';
      default:
        return 'Terjadi kesalahan ($code). Coba lagi.';
    }
  }
}
