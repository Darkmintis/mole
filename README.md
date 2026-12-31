# Mole

See, edit and clear what your Flutter app has stored, on the device: SharedPreferences, Hive, secure storage and cache files.

[![pub package](https://img.shields.io/pub/v/mole.svg)](https://pub.dev/packages/mole)
[![license](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A floating bubble opens an inspector for the storage instances you pass in.

## Why Mole

- One panel for preferences, Hive boxes, secure storage and cache files.
- Only what you register appears. Mole uses your instances and never opens its own.
- Edits keep the stored type: a string list stays a string list, and values that cannot be edited safely are view and delete only.
- Works with `hive` and `hive_ce`, and in apps using `material_ui` or `flutter/material.dart`.
- Off in release builds unless you opt in.

Other good choices: [`hive_ui`](https://pub.dev/packages/hive_ui) is a viewer dedicated to Hive, and [`logarte`](https://pub.dev/packages/logarte) includes storage monitoring in a wider debug console.

## Install

```bash
flutter pub add mole
```

Requires Flutter 3.47 or newer.

## Quick start

```dart
import 'package:material_ui/material_ui.dart'; // or flutter/material.dart
import 'package:mole/mole.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  Mole.install(sources: [MoleSharedPrefsSource(prefs)]);

  runApp(
    MaterialApp(
      navigatorKey: Mole.navigatorKey,
      builder: Mole.builder, // floating bubble
      home: const Scaffold(body: Center(child: Text('Hello'))),
    ),
  );
}
```

## Sources

| Source | Shows |
|---|---|
| `MoleSharedPrefsSource(prefs)` | `SharedPreferences` |
| `MoleSharedPrefsAsyncSource(SharedPreferencesAsync())` | `SharedPreferencesAsync`, optionally limited with `allowList` |
| `MoleHiveSource(box, name: 'settings')` | An open `hive` or `hive_ce` box (not a `LazyBox`) |
| `MoleSecureStorageSource(storage)` | `flutter_secure_storage`; also `import 'package:mole/secure_storage.dart'` |
| `MoleCacheSource()` | The app's cache files |

Every source takes a `name`. For your own storage, implement `MoleSource` and pass it in the same list, or add it later with `Mole.addSources`.

Pass `onStorageChanged` to `Mole.install` to reload your UI after an edit.

## Editing

| Stored value | Editor |
|---|---|
| String | Text |
| bool, int, double | Checked: invalid input is rejected |
| List, Map with string keys | JSON, keeping list and map types |
| Bytes, files, custom objects, `DateTime`, `Set`, other maps | View and delete only |

## Cache files

`MoleCacheSource()` reads the temporary directory on Android and iOS, and the app's own cache directory on desktop, where the temporary directory is shared by every program. Pass `directoryPath` to look elsewhere. Delete and clear only work inside the app's cache, support or (Android and iOS) documents folders; anywhere else they refuse.

## Configuration

`Mole.install(config: const MoleConfig(...), sources: [...])`

| Option | Default | What it does |
|---|---|---|
| `enabled` | `true` | Master switch, in every build mode |
| `enableInRelease` | `false` | Also required for release builds |
| `refreshDebounce` | 200 ms | Batches rapid changes |
| `cacheSizeWarningThresholdMB` | `50` | Red dot on the bubble above this cache size |
| `navigatorKey` | `null` | Your own key, for example the one given to `GoRouter` |

With `go_router`, pass `Mole.navigatorKey` to `GoRouter` (or your key to `MoleConfig`) and keep `builder: Mole.builder` on `MaterialApp.router`.

## Platforms

Android, iOS, macOS, Windows, Linux and web. Cache files are not available on web.

## Release builds and privacy

- Release: Mole does nothing unless both `enabled` and `enableInRelease` are `true`. Then a warning is printed and the bubble has a red border that cannot be hidden by long-press.
- Secure storage values are masked until you reveal them, and are not searched, copied or exported while hidden. Other sources are shown as stored.
- "Copy as JSON" puts a whole source on the clipboard.

## Limitations

- SharedPreferences, secure storage and cache have no change events: tap refresh to see writes made while the inspector is open.
- You cannot add new keys from the inspector.
- `flutter_secure_storage` is a dependency of Mole even if you do not register it.
- The inspector is in English. It follows the dark mode of a `material_ui` theme, otherwise the system setting.

## Example

[`example/`](example) writes to all four kinds of storage.

## Roadmap

See [TODO.md](TODO.md).

## License

MIT © Darkmintis
