import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mole/mole.dart';

import 'fakes.dart';

Future<MoleStore> _store(MoleSource source, WidgetTester tester) async {
  final store = MoleStore()..addSource(source);
  await tester.pump(const Duration(milliseconds: 300));
  return store;
}

/// A source whose entries are marked sensitive, like secure storage.
class _Secrets extends FakeMoleSource {
  _Secrets() : super(store: {'token': 'TOPSECRET'}, type: 'secure');

  @override
  Stream<List<MoleDataEntry>> watch() => super.watch().map(
    (entries) => [
      for (final e in entries)
        MoleDataEntry(
          key: e.key,
          value: e.value,
          sourceType: 'secure',
          isSensitive: true,
        ),
    ],
  );
}

List<String> _clipboard(WidgetTester tester) {
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    },
  );
  return copied;
}

void main() {
  testWidgets('a hidden secret is not shown, copied, searched or exported', (
    tester,
  ) async {
    final copied = _clipboard(tester);
    final source = _Secrets();
    final store = await _store(source, tester);
    await tester.pumpWidget(
      MaterialApp(
        home: MoleSourceView(store: store, source: source),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'TOPSEC');
    await tester.pumpAndSettle();
    expect(find.text('No matches'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Copy as JSON'));
    await tester.pumpAndSettle();
    expect(copied.single, contains('***'));
    expect(copied.single, isNot(contains('TOPSECRET')));

    await tester.tap(find.text('token'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Copy'));
    await tester.pumpAndSettle();
    expect(copied, hasLength(1));

    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('TOPSECRET'), findsNothing);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(source.values['token'], 'TOPSECRET');
    store.dispose();
  });

  testWidgets('the editor stays open until the value fits', (tester) async {
    final source = FakeMoleSource(store: {'count': 3});
    final store = await _store(source, tester);
    await tester.pumpWidget(
      MaterialApp(
        home: MoleSourceView(store: store, source: source),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('count'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, 'many');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a whole number'), findsOneWidget);
    expect(source.values['count'], 3);

    await tester.enterText(find.byType(TextField).last, '4');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(source.values['count'], '4');
    store.dispose();
  });

  testWidgets('afternoon file times are shown correctly', (tester) async {
    final file = MoleFileEntry(
      name: 'a',
      path: 'a',
      size: 1,
      modified: DateTime(2026, 1, 2, 15, 5),
      mimeType: 'text/plain',
      isImage: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: MoleValueRenderer(
            compact: true,
            entry: MoleDataEntry(key: 'a', value: file, sourceType: 'cache'),
          ),
        ),
      ),
    );
    expect(find.textContaining('3:05 PM'), findsOneWidget);
  });

  testWidgets('the release warning cannot be long-pressed away', (
    tester,
  ) async {
    final store = MoleStore();
    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          children: [
            MoleBubble(
              store: store,
              config: const MoleConfig(),
              showReleaseTag: true,
              onOpen: () {},
            ),
          ],
        ),
      ),
    );
    final icon = find.byIcon(Icons.storage_rounded);
    final gesture = await tester.startGesture(tester.getCenter(icon));
    await gesture.moveBy(const Offset(20, 0));
    await gesture.moveBy(const Offset(-20, 0));
    await tester.pump(const Duration(seconds: 1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(icon, findsOneWidget);
    store.dispose();
  });

  testWidgets('works in a material_ui app, following its dark theme', (
    tester,
  ) async {
    Mole.install(
      sources: [
        FakeMoleSource(store: {'a': 'b'}),
      ],
    );
    addTearDown(Mole.resetForTest);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: Mole.navigatorKey,
        builder: Mole.builder,
        theme: ThemeData.dark(),
        home: const Text('home'),
      ),
    );
    unawaited(Mole.openDashboard());
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.dark,
    );
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });
}
