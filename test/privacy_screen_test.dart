import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/ui/privacy_screen.dart';

void main() {
  testWidgets('privacy policy is bundled and shows a contact', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 4000);
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(const MaterialApp(home: PrivacyScreen()));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.textContaining('Contact ROBOTRAC:'), findsOneWidget);
    expect(find.textContaining('{contact}'), findsNothing);
  });
}
