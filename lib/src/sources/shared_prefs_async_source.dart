import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/mole_value_coercion.dart';
import 'mole_source.dart';

/// Adapts an existing [SharedPreferencesAsync] instance for inspection.
///
/// Behaves like `MoleSharedPrefsSource`: values are shown as stored and edits
/// keep their type.
class MoleSharedPrefsAsyncSource implements MoleSource {
  /// Wraps [prefs]. With an [allowList] only those keys are shown and cleared.
  MoleSharedPrefsAsyncSource(
    this.prefs, {
    this.name = 'SharedPreferencesAsync',
    this.allowList,
  });

  final SharedPreferencesAsync prefs;

  /// Keys Mole is limited to, or `null` for all of them.
  final Set<String>? allowList;

  late final StreamController<List<MoleDataEntry>> _stream =
      StreamController<List<MoleDataEntry>>.broadcast(onListen: _emit);

  @override
  final String name;

  @override
  String get type => 'prefs';

  @override
  Stream<List<MoleDataEntry>> watch() => _stream.stream;

  static Object? _typed(Object? value) =>
      value is List ? List<String>.from(value) : value;

  Future<void> _emit() async {
    if (_stream.isClosed) return;
    try {
      final all = await prefs.getAll(allowList: allowList);
      if (_stream.isClosed) return;
      _stream.add([
        for (final e in all.entries)
          MoleDataEntry(key: e.key, value: _typed(e.value), sourceType: type),
      ]);
    } on Object catch (error, stackTrace) {
      if (!_stream.isClosed) _stream.addError(error, stackTrace);
    }
  }

  @override
  Future<void> setValue(String key, dynamic value) async {
    var next = value as Object?;
    if (next is String) {
      final all = await prefs.getAll(allowList: {key});
      if (all.containsKey(key)) {
        next = coerceEditedValue(next, _typed(all[key]));
      }
    }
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
    await _emit();
  }

  @override
  Future<void> deleteValue(String key) async {
    await prefs.remove(key);
    await _emit();
  }

  @override
  Future<void> clearAll() async {
    await prefs.clear(allowList: allowList);
    await _emit();
  }

  void dispose() {
    _stream.close();
  }
}
