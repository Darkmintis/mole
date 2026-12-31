// A host that still uses Flutter's built-in Material library.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:mole/mole.dart';

import 'fakes.dart';

void main() {
  testWidgets('works in a legacy MaterialApp, no bridge needed', (
    tester,
  ) async {
    final source = FakeMoleSource(store: {'greeting': 'hello'});
    Mole.install(sources: [source]);
    addTearDown(Mole.resetForTest);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: Mole.navigatorKey,
        builder: Mole.builder,
        home: const Text('home'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.drag(
      find.byIcon(mui.Icons.storage_rounded),
      const Offset(1, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mole'), findsOneWidget);

    // Source, entry, edit dialog, delete dialog: all inside the inspector.
    await tester.tap(find.text('Fake Source'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('greeting'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(mui.TextField).last, 'bye');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(source.values['greeting'], 'bye');

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(source.values, isEmpty);
    expect(find.text('Empty source'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byType(mui.BackButton));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
