import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sghi_mobile/main.dart';

void main() {
  testWidgets('MyApp affiche MaterialApp puis login ou chargement', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.byType(MaterialApp), findsOneWidget);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final loading = find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
    final loginUi = find.text('SGHI Medical').evaluate().isNotEmpty ||
        find.text('Se connecter').evaluate().isNotEmpty;

    expect(loading || loginUi, isTrue);
  });
}
