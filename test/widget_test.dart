import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportflix/shared/components/components.dart' as components;

void main() {
  for (final action in ['Cancel', 'OK']) {
    testWidgets('Update confirmation closes with $action', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => components.show(context),
            child: const Text('Open update'),
          ),
        )),
      ));
      await tester.tap(find.text('Open update'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });
  }
}
