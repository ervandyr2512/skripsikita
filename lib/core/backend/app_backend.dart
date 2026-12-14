// BACKEND SELECTOR
// Menentukan sumber data aplikasi saat start:
//   - Firebase, jika firebase_options.dart sudah dibuat oleh flutterfire.
//   - Data contoh lokal, jika Firebase belum dikonfigurasi atau aplikasi
//     dijalankan dengan --dart-define=SKRIPSIKITA_DEMO=true (untuk demo dan
//     usability testing tanpa akun).

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

class AppBackend {
  static const forceDemo = bool.fromEnvironment('SKRIPSIKITA_DEMO');

  /// true jika Firebase berhasil diinisialisasi.
  static Future<bool> init() async {
    if (forceDemo) return false;
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      // Salinan data disimpan di perangkat agar milestone tetap bisa
      // dibaca dan diubah saat koneksi putus.
      FirebaseFirestore.instance.settings =
          const Settings(persistenceEnabled: true);
      return true;
    } catch (e) {
      debugPrint('Firebase tidak aktif, memakai data contoh lokal: $e');
      return false;
    }
  }
}
