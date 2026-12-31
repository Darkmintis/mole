# Changelog

All notable changes to this project will be documented in this file.

## [0.2.0]

### Breaking

- Requires Flutter 3.47 / Dart 3.13. The UI is built on `material_ui`; it works
  in hosts using either `material_ui` or `flutter/material.dart`.
- Mole no longer depends on `hive`, which makes it WASM compatible.
  `MoleHiveSource` accepts a `hive` or `hive_ce` box; its `box` field is now
  `dynamic`, and its default name is `Hive: <box name>`.
- `MoleCacheSource` deletes only inside the app's own cache, support or (mobile)
  documents folders and throws a `StateError` elsewhere. On desktop the default
  directory is now the app cache directory.
- `setValue` on the built-in sources throws instead of silently keeping or
  stringifying a value: `FormatException` for input that does not fit the type,
  `UnsupportedError` or `ArgumentError` for values that cannot be stored.

### Fixed

- Clearing the cache on Windows or Linux deleted the machine-wide temporary
  directory.
- Editing a `SharedPreferences` string list turned it into a string.
- Hive boxes with int keys: delete did nothing and edit added a second key.
- Saving in the editor could replace a `DateTime` or object with a string, and
  changes to maps were silently ignored.
- Editing a masked secret showed it in plain text, and search matched hidden
  values.
- `MoleCacheSource` threw an unhandled error on web.
- Afternoon file times showed as 12:xx PM.
- A failing source stopped "Clear everything" and errors went unreported.
- The release warning border could be hidden with a long-press.
- Opening the dashboard hung widget tests that had sources registered.

### Added

- `MoleSharedPrefsAsyncSource` for `SharedPreferencesAsync`.
- A `name` for every built-in source, to tell several boxes apart.
- "Copy as JSON" for a source.

## [0.1.5]

### Changed

- Release builds (`enableInRelease: true`) mark the bubble with a red border
  instead of the `MOLE ACTIVE` text tag, plus a
  "Mole active in release build" screen-reader label.
- Bubble keeps a 12px gap from every edge inside the safe area (status bar,
  navigation bar, notches).
- Example app enables Mole in release builds to show the red border.

### Fixed

- Bubble no longer throws when the first frame reports a 0×0 screen.

## [0.1.4]

### Added

- `MoleConfig.navigatorKey` / `Mole.navigatorKey` so apps using
  `MaterialApp.router` (or another app-owned navigator) can open the
  dashboard without an Overlay-only host.
- Floating bubble: pan-only drag with edge snap, solid 48px overlay,
  process-local position memory, and long-press hide until hot reload /
  hot restart.

### Changed

- Teal Mole theme with a bolder dashboard title.
- README documents GoRouter / shared-navigator setup and bubble behavior.

### Fixed

- Example app loads SharedPreferences before Hive so the demo form
  prefills reliably.

## [0.1.3]

### Fixed

- pub.dev analysis: remove broken `.pubignore` that overrode `.gitignore`
  and published local `build/` artifacts.

## [0.1.2]

### Changed

- Loosen `flutter_secure_storage` to `>=9.2.4 <12.0.0` — no longer forces
  FSS 11 or Android SDK 37 on existing apps.
- Add optional `package:mole/secure_storage.dart` import for secure storage
  adapters (`MoleSecureStorageSource` is no longer exported from
  `package:mole/mole.dart`).
- Document secure storage import in README.

## [0.1.1]

### Changed

- Upgrade `flutter_secure_storage` to ^11.0.0

## [0.1.0]

### Added

- Initial release: local storage inspector for Flutter.
- Built-in source adapters for SharedPreferences, Hive, and Secure Storage.
- Floating bubble + Material 3 dashboard grouped by source with live counts.
- Per-entry edit/delete, clear per source with confirmation, search by key.
- Secure Storage values masked by default (tap to reveal).
- Production-safe install gating: off by default in release with an
  unmissable warning when explicitly enabled.
