// BACKEND SELECTOR
// Menentukan sumber data aplikasi saat start:
//   - Firebase, jika firebase_options.dart sudah dibuat oleh flutterfire.
//   - Firebase Emulator di laptop, jika dijalankan dengan
//     --dart-define=SKRIPSIKITA_EMULATOR=true (untuk uji alur cloud tanpa
//     menyentuh data sungguhan; jalankan `firebase emulators:start` dulu).
//   - Data contoh lokal, jika Firebase belum dikonfigurasi atau aplikasi
//     dijalankan dengan --dart-define=SKRIPSIKITA_DEMO=true (untuk demo dan
//     usability testing tanpa akun).
//
// Cloud Storage butuh paket Blaze. Selama belum aktif, PDF referensi disimpan
// di perangkat. Aktifkan dengan --dart-define=SKRIPSIKITA_CLOUD_STORAGE=true.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

class AppBackend {
  static const forceDemo = bool.fromEnvironment('SKRIPSIKITA_DEMO');
  static const useEmulator = bool.fromEnvironment('SKRIPSIKITA_EMULATOR');
  static const cloudStorage = bool.fromEnvironment('SKRIPSIKITA_CLOUD_STORAGE');

  /// Proyek "demo-" tidak pernah terhubung ke server Firebase sungguhan.
  static const emulatorProjectId = 'demo-skripsikita';

  /// true jika Firebase (atau emulatornya) berhasil diinisialisasi.
  static Future<bool> init() async {
    if (forceDemo) return false;
    try {
      if (useEmulator) {
        await _initEmulator();
        return true;
      }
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

  static Future<void> _initEmulator() async {
    final android = defaultTargetPlatform == TargetPlatform.android;
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: 'demo-api-key',
        appId: android
            ? '1:000000000000:android:0000000000000000'
            : '1:000000000000:ios:0000000000000000',
        messagingSenderId: '000000000000',
        projectId: emulatorProjectId,
        storageBucket: '$emulatorProjectId.appspot.com',
      ),
    );
    // Emulator Android melihat laptop sebagai 10.0.2.2.
    final host = android ? '10.0.2.2' : '127.0.0.1';
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
    if (cloudStorage) {
      await FirebaseStorage.instance.useStorageEmulator(host, 9199);
    }
    debugPrint('Memakai Firebase Emulator di $host');
  }
}
