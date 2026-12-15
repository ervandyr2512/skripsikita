// Konfigurasi global untuk semua test (dibaca otomatis oleh flutter test).
//
// Font Plus Jakarta Sans tidak diunduh saat test. google_fonts mengunduh font
// lewat internet, padahal di lingkungan test setiap permintaan HTTP dibalas
// 400, sehingga galatnya kadang muncul setelah test selesai dan membuat test
// gagal secara acak.

import 'dart:async';

import 'package:skripsikita/core/theme/app_theme.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  AppTheme.useGoogleFonts = false;
  await testMain();
}
