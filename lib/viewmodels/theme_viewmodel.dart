// VIEWMODEL: ThemeViewModel
// Mengelola mode tampilan (terang / gelap / ikuti sistem) dan menyimpannya
// ke SharedPreferences agar pilihan pengguna tetap ada saat aplikasi dibuka lagi.

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';

class ThemeViewModel extends ChangeNotifier with WidgetsBindingObserver {
  static const _key = 'theme_mode';

  ThemeMode _mode;

  ThemeViewModel._(this._mode) {
    WidgetsBinding.instance.addObserver(this);
    AppColors.isDark = isDark;
  }

  /// Dibaca sebelum runApp supaya tidak ada kedipan tema terang saat start.
  static Future<ThemeViewModel> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    final mode = ThemeMode.values.firstWhere(
      (m) => m.name == saved,
      orElse: () => ThemeMode.system,
    );
    return ThemeViewModel._(mode);
  }

  ThemeMode get mode => _mode;

  bool get isDark {
    switch (_mode) {
      case ThemeMode.dark:
        return true;
      case ThemeMode.light:
        return false;
      case ThemeMode.system:
        return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
            Brightness.dark;
    }
  }

  String get label {
    switch (_mode) {
      case ThemeMode.dark:
        return 'Gelap';
      case ThemeMode.light:
        return 'Terang';
      case ThemeMode.system:
        return 'Ikuti sistem';
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    _apply();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, mode.name);
  }

  @override
  void didChangePlatformBrightness() {
    if (_mode == ThemeMode.system) _apply();
  }

  void _apply() {
    final dark = isDark;
    if (AppColors.isDark != dark) {
      AppColors.isDark = dark;
      _rebuildAll();
    }
    notifyListeners();
  }

  // Warna netral dibaca dari AppColors saat build, jadi seluruh widget perlu
  // dibangun ulang agar ikut berganti (state seperti posisi scroll tetap ada).
  void _rebuildAll() {
    final root = WidgetsBinding.instance.rootElement;
    if (root == null) return;
    void visit(Element e) {
      e.markNeedsBuild();
      e.visitChildren(visit);
    }

    root.visitChildren(visit);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
