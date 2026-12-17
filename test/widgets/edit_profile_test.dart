// ============================================================================
// WIDGET TEST: Edit Profil untuk akun Google baru — Sprint 2
// ============================================================================
//
// Akun Google baru masuk tanpa dosen pembimbing. Yang diuji: pembimbing bisa
// diisi lewat Edit Profil, layar tertutup tanpa macet, dan nilainya tersimpan
// di ViewModel serta di dokumen users/{uid} di Firestore.
//
// Pola: Arrange-Act-Assert (AAA)
// ============================================================================

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skripsikita/features/profile/edit_profile_screen.dart';
import 'package:skripsikita/repositories/firebase/firebase_auth_repository.dart';
import 'package:skripsikita/services/google_account_service.dart';
import 'package:skripsikita/viewmodels/auth_viewmodel.dart';

class _FakeGoogle extends GoogleAccountService {
  @override
  Future<String?> pickAccountIdToken() async => 'id-token-google';

  @override
  Future<void> signOut() async {}
}

void main() {
  testWidgets('akun Google baru bisa mengisi dosen pembimbing', (tester) async {
    // ARRANGE: masuk dengan Google, profil awal tanpa pembimbing.
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('id_ID', null);
    final db = FakeFirebaseFirestore();
    final repo = FirebaseAuthRepository(
      auth: MockFirebaseAuth(
        mockUser: MockUser(
            uid: 'g-1',
            email: 'dimas.saputra@example.com',
            displayName: 'Dimas Saputra'),
      ),
      db: db,
      google: _FakeGoogle(),
    );
    late AuthViewModel vm;
    await tester.runAsync(() async {
      vm = AuthViewModel(repo);
      await vm.ready;
      expect(await vm.signInWithGoogle(), isTrue);
    });
    expect(vm.user!.supervisor, isEmpty);

    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: vm,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                ),
                child: const Text('Buka Edit Profil'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Buka Edit Profil'));
    await tester.pumpAndSettle();

    // ACT: isi pembimbing lalu simpan.
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(1), 'Dr. Andi Wijaya, M.Cs.');
    await tester.pump();
    final save = find.text('Simpan Perubahan');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    // ASSERT
    expect(find.byType(EditProfileScreen), findsNothing);
    expect(find.text('Profil berhasil diperbarui ✨'), findsOneWidget);
    expect(vm.user!.supervisor, 'Dr. Andi Wijaya, M.Cs.');
    expect(vm.user!.supervisorLabel, 'Dr. Andi Wijaya, M.Cs.');
    await tester.runAsync(() async {
      final doc = await db.collection('users').doc('g-1').get();
      expect(doc.data()!['supervisor'], 'Dr. Andi Wijaya, M.Cs.');
    });
  });
}
