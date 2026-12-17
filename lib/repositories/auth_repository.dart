// REPOSITORY: AuthRepository
// Bertanggung jawab atas operasi terkait autentikasi & profil user.
// Implementasi dasar ini adalah mode demo: in-memory + SharedPreferences.
// Versi Firebase ada di firebase/firebase_auth_repository.dart dan memakai
// API yang sama, sehingga AuthViewModel tidak perlu diubah saat backend diganti.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_profile.dart';

/// Kegagalan login/daftar dengan pesan yang siap ditampilkan ke pengguna.
class AuthFailure implements Exception {
  final String message;
  const AuthFailure(this.message);

  @override
  String toString() => message;
}

class AuthRepository {
  static const _keyIsAuthenticated = 'is_authenticated';
  static const _keyHasOnboarded = 'has_onboarded';
  // UPDATE Sesi 15: flag baru untuk feature tour setelah login pertama.
  static const _keyHasSeenTour = 'has_seen_feature_tour';

  UserProfile? _currentUser;

  UserProfile? get currentUser => _currentUser;

  /// true jika data akun disimpan di cloud (Firebase).
  bool get usesCloud => false;

  /// Mode demo tidak memerlukan verifikasi email.
  bool get isEmailVerified => true;

  Future<void> resendVerificationEmail() async {}

  /// Memuat ulang status verifikasi email dari server.
  Future<bool> reloadEmailVerified() async => isEmailVerified;

  Future<bool> isAuthenticated() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsAuthenticated) ?? false;
  }

  Future<bool> hasCompletedOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyHasOnboarded) ?? false;
  }

  Future<void> setOnboardingCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyHasOnboarded, true);
  }

  Future<bool> hasSeenFeatureTour() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyHasSeenTour) ?? false;
  }

  Future<void> setFeatureTourSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyHasSeenTour, true);
  }

  Future<UserProfile?> login(String email, String password) async {
    await Future.delayed(const Duration(milliseconds: 800));
    if (email.isEmpty || password.isEmpty) return null;
    final user = UserProfile.demo().copyWith(email: email);
    _currentUser = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsAuthenticated, true);
    return user;
  }

  /// Masuk dengan akun Google. Mengembalikan null jika pengguna membatalkan.
  /// Mode demo tidak punya akun sungguhan, jadi langsung masuk sebagai akun
  /// contoh.
  Future<UserProfile?> signInWithGoogle() =>
      login(UserProfile.demo().email, 'google');

  Future<UserProfile?> register({
    required String name,
    required String email,
    required String password,
    required String nim,
    required String prodi,
    required int semester,
    required DateTime targetDefenseDate,
  }) async {
    await Future.delayed(const Duration(milliseconds: 1000));
    final user = UserProfile(
      name: name,
      email: email,
      nim: nim,
      prodi: prodi,
      semester: semester,
      supervisor: 'Dr. Andi Wijaya, M.Cs.',
      targetDefenseDate: targetDefenseDate,
      avatarSeed: name.isNotEmpty ? name[0].toUpperCase() : 'U',
    );
    _currentUser = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsAuthenticated, true);
    return user;
  }

  Future<void> logout() async {
    _currentUser = null;
    await resetLocalFlags();
  }

  /// Menghapus status sesi lokal. Onboarding dan feature tour ikut di-reset
  /// agar tampil lagi untuk partisipan usability testing berikutnya.
  @protected
  Future<void> resetLocalFlags() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsAuthenticated, false);
    await prefs.setBool(_keyHasOnboarded, false);
    await prefs.setBool(_keyHasSeenTour, false);
  }

  Future<void> restoreSession() async {
    final auth = await isAuthenticated();
    if (auth && _currentUser == null) {
      _currentUser = UserProfile.demo();
    }
  }

  void updateProfile(
      {String? name, String? supervisor, DateTime? targetDefenseDate}) {
    if (_currentUser == null) return;
    _currentUser = applyProfileChanges(_currentUser!,
        name: name,
        supervisor: supervisor,
        targetDefenseDate: targetDefenseDate);
  }

  @protected
  UserProfile applyProfileChanges(UserProfile user,
      {String? name, String? supervisor, DateTime? targetDefenseDate}) {
    var u = user;
    if (targetDefenseDate != null) {
      u = u.copyWith(targetDefenseDate: targetDefenseDate);
    }
    if (name != null && name.isNotEmpty) {
      u = u.copyWith(name: name, avatarSeed: name[0].toUpperCase());
    }
    if (supervisor != null && supervisor.isNotEmpty) {
      u = u.copyWith(supervisor: supervisor);
    }
    return u;
  }
}
