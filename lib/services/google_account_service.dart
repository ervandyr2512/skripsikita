// SERVICE: GoogleAccountService
// Membuka pemilih akun Google dan mengambil ID token untuk Firebase
// Authentication. Dipisah dari repository supaya alur masuk bisa diuji
// tanpa membuka layar Google.
//
// Android membaca client ID dari google-services.json (default_web_client_id)
// dan iOS dari GoogleService-Info.plist (CLIENT_ID), jadi initialize() tidak
// perlu diberi client ID.

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../repositories/auth_repository.dart';

class GoogleAccountService {
  Future<void>? _init;

  Future<void> _ensureInitialized() {
    return _init ??=
        GoogleSignIn.instance.initialize().catchError((Object e, StackTrace s) {
      // Biarkan percobaan berikutnya menginisialisasi ulang.
      _init = null;
      Error.throwWithStackTrace(e, s);
    });
  }

  /// ID token akun Google yang dipilih, atau null jika pengguna menutup
  /// pemilih akun. Galat lain dilempar sebagai [AuthFailure].
  Future<String?> pickAccountIdToken() async {
    try {
      await _ensureInitialized();
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null) {
        throw const AuthFailure(
            'Google tidak mengirim token masuk. Coba lagi.');
      }
      return token;
    } on GoogleSignInException catch (e) {
      final message = messageFor(e.code);
      if (message == null) return null;
      debugPrint('Google Sign-In gagal: ${e.code.name} ${e.description}');
      throw AuthFailure(message);
    }
  }

  /// Keluar dari akun Google di perangkat agar pemilih akun muncul lagi
  /// saat masuk berikutnya.
  Future<void> signOut() async {
    if (_init == null) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (e) {
      debugPrint('Gagal keluar dari akun Google: $e');
    }
  }

  /// Pesan galat dalam bahasa Indonesia; null berarti pengguna membatalkan.
  static String? messageFor(GoogleSignInExceptionCode code) {
    switch (code) {
      case GoogleSignInExceptionCode.canceled:
      case GoogleSignInExceptionCode.interrupted:
        return null;
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'Pemilih akun Google tidak bisa dibuka di perangkat ini.';
      case GoogleSignInExceptionCode.clientConfigurationError:
      case GoogleSignInExceptionCode.providerConfigurationError:
        return 'Masuk dengan Google belum dikonfigurasi untuk aplikasi ini.';
      default:
        return 'Masuk dengan Google gagal. Coba lagi.';
    }
  }
}
