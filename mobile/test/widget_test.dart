// Minimal smoke test scoped to a widget with no plugin/provider dependencies
// (WelcomeScreen only needs a Navigator/Router ancestor for its onPressed
// callbacks, not for rendering). Full auth-flow + secure-storage-backed
// testing is exercised manually against the real backend for now (see
// mobile/README.md) rather than mocking platform channels here.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aegis/features/auth/presentation/screens/welcome_screen.dart';

void main() {
  testWidgets('WelcomeScreen shows the app name and entry actions', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));

    expect(find.text('Aegis'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
  });
}
