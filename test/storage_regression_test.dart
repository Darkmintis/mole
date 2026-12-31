import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart' as classic;
import 'package:hive_ce/hive.dart' as ce;
import 'package:mole/mole.dart';
import 'package:mole/src/core/mole_value_coercion.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'fakes.dart';
import 'support/fake_path_provider.dart';

class _User {
  @override
  String toString() => "Instance of 'User'";
}

/// What the two Hive packages have in common.
typedef _OpenBox = Future<dynamic> Function(String name);

void main() {
  group('cache deletion stays inside the app', () {
    late FakePathProvider paths;

    setUp(() async => paths = await FakePathProvider.install());
    tearDown(() => paths.delete());

    Future<File> file(String path) async =>
        (await File(path).create(recursive: true))..writeAsStringSync('x');

    test('the default source never touches the shared temp folder', () async {
      // Tests run on desktop, where the temporary directory is shared.
      final foreign = await file('${paths.shared.path}/other_app/data');
      final own = await file('${paths.appCache.path}/deep/mine');
      final source = MoleCacheSource();
      expect((await source.watch().first).map((e) => e.key), ['deep/mine']);

      await source.clearAll();

      expect(own.existsSync(), isFalse);
      expect(foreign.existsSync(), isTrue);
      expect(paths.appCache.existsSync(), isTrue);
    });

    test('a directory the app does not own is read only', () async {
      final foreign = await file('${paths.shared.path}/other_app/data');
      for (final dir in [paths.shared.path, foreign.parent.path]) {
        final source = MoleCacheSource(directoryPath: dir);
        await expectLater(source.clearAll(), throwsStateError);
        await expectLater(source.deleteValue('data'), throwsStateError);
      }
      expect(foreign.existsSync(), isTrue);
    });

    test('a key cannot climb out of the directory', () async {
      final foreign = await file('${paths.shared.path}/secret');
      await expectLater(
        MoleCacheSource().deleteValue('../secret'),
        throwsStateError,
      );
      expect(foreign.existsSync(), isTrue);
    });

    test('links are removed, their targets are not', () async {
      final foreign = await file('${paths.shared.path}/target/keep');
      final link = Link('${paths.appCache.path}/link');
      await link.create(foreign.parent.path);

      await MoleCacheSource().clearAll();

      expect(link.existsSync(), isFalse);
      expect(foreign.existsSync(), isTrue);
    });

    test('one failing source does not stop Clear everything', () async {
      final foreign = await file('${paths.shared.path}/other_app/data');
      final after = FakeMoleSource(store: {'a': 1});
      final store = MoleStore()
        ..addSource(MoleCacheSource(directoryPath: foreign.parent.path))
        ..addSource(after);
      await expectLater(store.clearAll(), throwsStateError);
      expect(after.values, isEmpty);
      store.dispose();
    });
  });

  group('SharedPreferences edits keep the type', () {
    test('a string list stays a string list', () async {
      SharedPreferences.setMockInitialValues({
        'list': <String>['a'],
      });
      final prefs = await SharedPreferences.getInstance();
      final source = MoleSharedPrefsSource(prefs);

      await source.setValue('list', '["a","b"]');
      expect(prefs.getStringList('list'), ['a', 'b']);

      for (final bad in ['[1]', '{}', 'a, b']) {
        await expectLater(source.setValue('list', bad), throwsFormatException);
      }
      expect(prefs.getStringList('list'), ['a', 'b']);
    });

    test('invalid numbers and booleans are reported', () async {
      SharedPreferences.setMockInitialValues({'n': 1, 'b': true});
      final prefs = await SharedPreferences.getInstance();
      final source = MoleSharedPrefsSource(prefs);
      await expectLater(source.setValue('n', 'x'), throwsFormatException);
      await expectLater(source.setValue('b', 'yes'), throwsFormatException);
      expect(prefs.getInt('n'), 1);
      expect(prefs.getBool('b'), isTrue);
    });

    test('SharedPreferencesAsync is supported the same way', () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            'n': 1,
            'list': <String>['a'],
          });
      final prefs = SharedPreferencesAsync();
      final source = MoleSharedPrefsAsyncSource(prefs);
      expect(await source.watch().first, hasLength(2));

      await source.setValue('n', '5');
      await source.setValue('list', '["z"]');
      await source.deleteValue('missing');
      expect(await prefs.getInt('n'), 5);
      expect(await prefs.getStringList('list'), ['z']);

      await source.clearAll();
      expect(await prefs.getKeys(), isEmpty);
    });
  });

  final backends = <String, _OpenBox>{
    'hive': (name) => classic.Hive.openBox<dynamic>(name, bytes: Uint8List(0)),
    'hive_ce': (name) => ce.Hive.openBox<dynamic>(name, bytes: Uint8List(0)),
  };

  for (final backend in backends.entries) {
    group(backend.key, () {
      late dynamic box;
      late MoleHiveSource source;
      var count = 0;

      setUp(() async {
        box = await backend.value('box${count++}');
        source = MoleHiveSource(box);
      });
      // ignore: avoid_dynamic_calls
      tearDown(() async => box.close());

      Map<Object?, Object?> contents() =>
          // ignore: avoid_dynamic_calls
          box.toMap() as Map<Object?, Object?>;

      test('int keys can be edited and deleted', () async {
        // ignore: avoid_dynamic_calls
        await box.add('first');
        await source.setValue('0', 'edited');
        expect(contents(), {0: 'edited'});
        await source.deleteValue('0');
        expect(contents(), isEmpty);
      });

      test('int 0 and string "0" stay apart', () async {
        // ignore: avoid_dynamic_calls
        await box.add('int');
        // ignore: avoid_dynamic_calls
        await box.put('0', 'text');
        final entries = await source.watch().first;
        expect(entries.map((e) => e.key), ['0', '0 (String)']);
        await source.deleteValue('0 (String)');
        expect(contents(), {0: 'int'});
      });

      test('objects and DateTimes cannot be overwritten by text', () async {
        final user = _User();
        final date = DateTime(2026);
        // ignore: avoid_dynamic_calls
        await box.put('user', user);
        // ignore: avoid_dynamic_calls
        await box.put('date', date);
        for (final key in ['user', 'date']) {
          await expectLater(
            source.setValue(key, 'anything'),
            throwsUnsupportedError,
          );
        }
        expect(contents(), {'date': date, 'user': user});
      });

      test('maps and typed lists keep their shape', () async {
        // ignore: avoid_dynamic_calls
        await box.put('map', <dynamic, dynamic>{
          'n': 1.0,
          'tags': <String>['a'],
        });
        await source.setValue('map', '{"n": 2, "tags": ["b"]}');
        final map = contents()['map']! as Map<dynamic, dynamic>;
        expect(map['n'], isA<double>());
        expect(map['tags'], isA<List<String>>());
      });
    });
  }

  test('only an open, non-lazy box is accepted', () async {
    expect(() => MoleHiveSource('nope'), throwsArgumentError);
    final dir = await Directory.systemTemp.createTemp('mole_hive_test');
    ce.Hive.init(dir.path);
    final lazy = await ce.Hive.openLazyBox<dynamic>('lazy');
    expect(() => MoleHiveSource(lazy), throwsArgumentError);
    await lazy.close();
    await dir.delete(recursive: true);
  });

  test('editability matches what survives a text round trip', () {
    for (final ok in <Object?>[
      null,
      true,
      1,
      1.5,
      'a',
      [1, 'a'],
      {'a': null},
    ]) {
      expect(isEditableValue(ok), isTrue, reason: '$ok');
    }
    for (final no in <Object?>[
      DateTime(2026),
      _User(),
      Uint8List(0),
      {1, 2},
      {1: 'a'},
      [DateTime(2026)],
    ]) {
      expect(isEditableValue(no), isFalse, reason: '$no');
    }
  });
}
