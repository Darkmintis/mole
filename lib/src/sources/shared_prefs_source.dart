import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/mole_value_coercion.dart';
import 'mole_source.dart';

/// Adapts an existing [SharedPreferences] instance for inspection.
///
/// Values are shown exactly as stored - no masking. Edits keep the stored
/// type: a string list stays a string list, an int stays an int.
///
/// `SharedPreferences` offers no external change notifications, so the stream
/// refreshes when Mole itself mutates the store, and the store re-snapshots on
/// source registration. Rapid writes are debounced by the store, not here.
class MoleSharedPrefsSource implements MoleSource {
  /// Wraps an existing [SharedPreferences] instance for Mole inspection.
  MoleSharedPrefsSource(this.prefs, {this.name = 'SharedPreferences'});

  final SharedPreferences prefs;
  late final StreamController<List<MoleDataEntry>> _stream =
      StreamController<List<MoleDataEntry>>.broadcast(onListen: _emit);

  @override
  final String name;

  @override
  String get type => 'prefs';

  @override
  Stream<List<MoleDataEntry>> watch() => _stream.stream;

  void _emit() {
    if (_stream.isClosed) return;
    _stream.add([
      for (final key in prefs.getKeys())
        MoleDataEntry(key: key, value: _read(key), sourceType: type),
    ]);
  }

  /// Lists read back from the platform can be typed `List<Object?>`.
  Object? _read(String key) {
    final value = prefs.get(key);
    return value is List ? List<String>.from(value) : value;
  }

  /// Writes [value]. Text for an existing key is parsed as that key's type;
  /// a [FormatException] means it did not fit and nothing was written.
  @override
  Future<void> setValue(String key, dynamic value) async {
    final Object? next = value is String && prefs.containsKey(key)
        ? coerceEditedValue(value, _read(key))
        : value as Object?;
    switch (next) {
      case final String v:
        await prefs.setString(key, v);
      case final bool v:
        await prefs.setBool(key, v);
      case final int v:
        await prefs.setInt(key, v);
      case final double v:
        await prefs.setDouble(key, v);
      case final List<Object?> v when v.every((e) => e is String):
        await prefs.setStringList(key, List<String>.from(v));
      default:
        throw ArgumentError.value(
          next,
          'value',
          'SharedPreferences cannot store a ${next.runtimeType}',
        );
    }
    _emit();
  }

  @override
  Future<void> deleteValue(String key) async {
    await prefs.remove(key);
    _emit();
  }

  @override
  Future<void> clearAll() async {
    await prefs.clear();
    _emit();
  }

  void dispose() {
    _stream.close();
  }
}
