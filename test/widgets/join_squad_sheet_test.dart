// Widget test: lembar "Gabung dengan Kode" (PB-10).
// Kode salah tidak menutup lembar; pesan galat tampil di bawah kolom.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skripsikita/features/squad/squad_screen.dart';

void main() {
  Future<List<String>> pump(WidgetTester tester,
      {String? Function(String code)? answer}) async {
    final calls = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: JoinSquadSheet(onJoin: (code) async {
          calls.add(code);
          return answer?.call(code);
        }),
      ),
    ));
    return calls;
  }

  testWidgets('kode kurang dari 6 karakter ditolak tanpa memanggil server',
      (tester) async {
    final calls = await pump(tester);
    await tester.enterText(find.byType(TextField), 'AB12');
    await tester.tap(find.text('Gabung'));
    await tester.pump();

    expect(find.text('Kode terdiri dari 6 huruf/angka.'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets('kode salah: lembar tetap terbuka dan menampilkan galat',
      (tester) async {
    final calls = await pump(tester,
        answer: (_) => 'Kode squad tidak ditemukan. Periksa lagi kodenya.');
    await tester.enterText(find.byType(TextField), 'ABCDEF');
    await tester.tap(find.text('Gabung'));
    await tester.pumpAndSettle();

    expect(calls, ['ABCDEF']);
    expect(find.text('Kode squad tidak ditemukan. Periksa lagi kodenya.'),
        findsOneWidget);
    expect(find.byType(JoinSquadSheet), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ABCDEG');
    await tester.pump();
    expect(find.textContaining('tidak ditemukan'), findsNothing);
  });
}
