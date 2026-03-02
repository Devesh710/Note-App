import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/main.dart';

void main() {
  testWidgets('Notes app renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(const NotesApp());

    // Verify the app bar title is shown.
    expect(find.text('Notes'), findsOneWidget);

    // Verify the empty state message is shown.
    expect(find.text('Notes you add appear here'), findsOneWidget);

    // Verify the FAB is present.
    expect(find.byIcon(Icons.add), findsOneWidget);
  });
}
