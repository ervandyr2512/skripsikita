// ============================================================================
// SMOKE TEST: SkripsiKitaApp
// ============================================================================
//
// Test paling dasar — memastikan app dapat di-instantiate tanpa crash.
// Tes lebih spesifik ada di subfolder models/, repositories/, viewmodels/,
// dan widgets/.
//
// Pola: Arrange-Act-Assert (AAA)
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skripsikita/main.dart';
import 'package:skripsikita/repositories/milestone_repository.dart';
import 'package:skripsikita/repositories/reference_repository.dart';
import 'package:skripsikita/services/reminder_service.dart';
import 'package:skripsikita/viewmodels/theme_viewmodel.dart';

void main() {
  setUp(() {
    // ARRANGE (global): mock SharedPreferences agar bisa di-inject ke
    // AuthRepository tanpa error MissingPluginException.
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('SkripsiKitaApp build tanpa crash (smoke test)', (tester) async {
    // ARRANGE & ACT — bungkus dalam runAsync untuk mengizinkan Future.delayed
    // dari splash screen di-schedule. Lalu pumpAndSettle untuk menunggu
    // semua animation & timer selesai.
    await tester.runAsync(() async {
      final themeVm = await ThemeViewModel.load();
      await tester.pumpWidget(SkripsiKitaApp(
          themeViewModel: themeVm,
          reminderScheduler: MemoryReminderScheduler()));
      await tester.pump(const Duration(milliseconds: 100));
    });

    // ASSERT — tidak ada exception (kalau crash, test gagal otomatis)
    expect(tester.takeException(), isNull);
  });

  testWidgets('repository milestone dan referensi bisa dibaca dari Provider',
      (tester) async {
    // Sprint 1: kedua repository kini ChangeNotifier. Provider biasa menolak
    // tipe ini saat debug, jadi tes ini memastikan pendaftarannya benar.
    await tester.runAsync(() async {
      final themeVm = await ThemeViewModel.load();
      await tester.pumpWidget(SkripsiKitaApp(
          themeViewModel: themeVm,
          reminderScheduler: MemoryReminderScheduler()));
      await tester.pump(const Duration(milliseconds: 100));
    });

    final ctx = tester.element(find.byType(MaterialApp));
    expect(ctx.read<MilestoneRepository>().getAll(), isNotEmpty);
    expect(ctx.read<ReferenceRepository>().getAll(), isNotEmpty);
    expect(tester.takeException(), isNull);
  });
}
