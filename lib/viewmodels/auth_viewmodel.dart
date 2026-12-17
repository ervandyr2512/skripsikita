// VIEWMODEL: AuthViewModel
// Mengelola state & logic terkait autentikasi pengguna.
// View memanggil method di sini, ViewModel berkomunikasi dengan Repository.

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/user_profile.dart';
import '../repositories/auth_repository.dart';

class AuthViewModel extends ChangeNotifier {
  final AuthRepository _repository;

  AuthViewModel(this._repository) {
    _bootstrap();
  }

  final _ready = Completer<void>();

  /// Selesai setelah status login dan profil pengguna selesai dimuat.
  /// Splash screen menunggu ini sebelum memilih halaman pertama.
  Future<void> get ready => _ready.future;

  // ====== STATE ======
  bool _isAuthenticated = false;
  bool _hasCompletedOnboarding = false;
  bool _isLoading = false;
  String? _errorMessage;
  // UPDATE Sesi 15: track apakah user sudah lihat feature tour
  bool _hasSeenFeatureTour = false;

  bool get isAuthenticated => _isAuthenticated;
  bool get hasCompletedOnboarding => _hasCompletedOnboarding;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  UserProfile? get user => _repository.currentUser;

  /// true jika akun dan data disimpan di Firebase (bukan mode demo).
  bool get usesCloud => _repository.usesCloud;
  bool get isEmailVerified => _repository.isEmailVerified;
  bool get hasSeenFeatureTour => _hasSeenFeatureTour;
  bool get shouldShowFeatureTour => _isAuthenticated && !_hasSeenFeatureTour;

  // ====== INITIALIZATION ======
  Future<void> _bootstrap() async {
    try {
      final authenticated = await _repository.isAuthenticated();
      _hasCompletedOnboarding = await _repository.hasCompletedOnboarding();
      _hasSeenFeatureTour = await _repository.hasSeenFeatureTour();
      if (authenticated) await _repository.restoreSession();
      // Sesi baru dianggap aktif setelah profil termuat. Dengan Firebase,
      // profil dibaca dari Firestore dan bisa lebih lama dari splash screen;
      // tanpa ini Beranda dibangun sebelum data pengguna tersedia.
      _isAuthenticated = authenticated && _repository.currentUser != null;
    } catch (e) {
      debugPrint('Gagal memulihkan sesi: $e');
      _isAuthenticated = false;
    } finally {
      if (!_ready.isCompleted) _ready.complete();
      notifyListeners();
    }
  }

  // ====== ACTIONS ======
  Future<void> completeOnboarding() async {
    await _repository.setOnboardingCompleted();
    _hasCompletedOnboarding = true;
    notifyListeners();
  }

  Future<void> markFeatureTourSeen() async {
    await _repository.setFeatureTourSeen();
    _hasSeenFeatureTour = true;
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    UserProfile? user;
    try {
      user = await _repository.login(email, password);
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
    }
    _isLoading = false;

    if (user == null) {
      _errorMessage ??= 'Login gagal. Cek email & password kamu.';
      notifyListeners();
      return false;
    }

    _isAuthenticated = true;
    notifyListeners();
    return true;
  }

  /// true jika berhasil masuk. Jika pengguna menutup pemilih akun Google,
  /// hasilnya false tanpa [errorMessage].
  Future<bool> signInWithGoogle() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    UserProfile? user;
    try {
      user = await _repository.signInWithGoogle();
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
    }
    _isLoading = false;

    if (user == null) {
      notifyListeners();
      return false;
    }

    _isAuthenticated = true;
    notifyListeners();
    return true;
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required String nim,
    required String prodi,
    required int semester,
    required DateTime targetDefenseDate,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    UserProfile? user;
    try {
      user = await _repository.register(
        name: name,
        email: email,
        password: password,
        nim: nim,
        prodi: prodi,
        semester: semester,
        targetDefenseDate: targetDefenseDate,
      );
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
    }

    _isLoading = false;
    if (user == null) {
      _errorMessage ??= 'Registrasi gagal.';
      notifyListeners();
      return false;
    }

    _isAuthenticated = true;
    notifyListeners();
    return true;
  }

  Future<void> logout() async {
    await _repository.logout();
    _isAuthenticated = false;
    _hasCompletedOnboarding = false;
    _hasSeenFeatureTour = false;
    notifyListeners();
  }

  Future<void> resendVerificationEmail() =>
      _repository.resendVerificationEmail();

  /// Memeriksa ulang apakah email sudah diverifikasi (setelah link diklik).
  Future<bool> refreshEmailVerified() async {
    final ok = await _repository.reloadEmailVerified();
    notifyListeners();
    return ok;
  }

  void updateProfile(
      {String? name, String? supervisor, DateTime? targetDefenseDate}) {
    _repository.updateProfile(
      name: name,
      supervisor: supervisor,
      targetDefenseDate: targetDefenseDate,
    );
    notifyListeners();
  }

  // ====== COMPUTED PROPERTIES ======
  int get daysUntilDefense {
    if (user == null) return 0;
    return user!.targetDefenseDate.difference(DateTime.now()).inDays;
  }
}
