import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bejo/main.dart';

void main() {
  test('Rupiah dan status HPP', () {
    expect(money(null), 'Belum lengkap');
    expect(money(1223000), 'Rp1.223.000');
  });
  testWidgets('Masuk', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [provider.overrideWith((ref) => Store())],
        child: const Bejo(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('Kata sandi'), findsOneWidget);
  });
}
