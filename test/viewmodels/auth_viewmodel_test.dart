// ============================================================================
// UNIT TEST: AuthViewModel — Feature Tour Logic
// ============================================================================
//
// UPDATE Sesi 15: menguji flag feature tour yang baru ditambahkan untuk
// mendukung in-app feature tour setelah login pertama.
//
// Pola: Arrange-Act-Assert (AAA)
// ============================================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skripsikita/repositories/auth_repository.dart';
import 'package:skripsikita/viewmodels/auth_viewmodel.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AuthViewModel — Feature Tour flag', () {
    test('shouldShowFeatureTour false kalau belum authenticated', () async {
      // ARRANGE
      final vm = AuthViewModel(AuthRepository());
      // tunggu bootstrap selesai
      await Future.delayed(const Duration(milliseconds: 50));

      // ACT
      final should = vm.shouldShowFeatureTour;

      // ASSERT
      expect(should, isFalse);
    });

    test('shouldShowFeatureTour true setelah login pertama', () async {
      // ARRANGE
      final vm = AuthViewModel(AuthRepository());
      await Future.delayed(const Duration(milliseconds: 50));

      // ACT — login
      await vm.login('test@uc.ac.id', 'password123');

      // ASSERT — user auth tapi belum lihat tour
      expect(vm.isAuthenticated, isTrue);
      expect(vm.hasSeenFeatureTour, isFalse);
      expect(vm.shouldShowFeatureTour, isTrue);
    });

    test('markFeatureTourSeen() persist flag & shouldShow jadi false',
        () async {
      // ARRANGE
      final vm = AuthViewModel(AuthRepository());
      await Future.delayed(const Duration(milliseconds: 50));
      await vm.login('test@uc.ac.id', 'password123');

      // ACT
      await vm.markFeatureTourSeen();

      // ASSERT
      expect(vm.hasSeenFeatureTour, isTrue);
      expect(vm.shouldShowFeatureTour, isFalse);
    });

    test('flag feature tour persist di SharedPreferences', () async {
      // ARRANGE — simulasi flag sudah true dari session sebelumnya
      SharedPreferences.setMockInitialValues({
        'is_authenticated': true,
        'has_seen_feature_tour': true,
      });

      // ACT
      final vm = AuthViewModel(AuthRepository());
      await Future.delayed(const Duration(milliseconds: 50));

      // ASSERT — tidak seharusnya menampilkan tour lagi
      expect(vm.hasSeenFeatureTour, isTrue);
      expect(vm.shouldShowFeatureTour, isFalse);
    });
  });
}
