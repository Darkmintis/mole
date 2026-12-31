// The box is duck typed so Mole depends on neither `hive` nor `hive_ce`.
// ignore_for_file: avoid_dynamic_calls
import 'dart:async';

import '../core/mole_value_coercion.dart';
import 'mole_source.dart';

/// Adapts an existing Hive box for inspection. Works with a `Box` from either
/// `package:hive` or `package:hive_ce`; lazy boxes are not supported.
///
/// Values are shown exactly as stored - no masking. The stream is derived
/// from the box's change events, so external writes push live updates too.
class MoleHiveSource implements MoleSource {
  /// Wraps an open [box]. Give each box a [name] to tell several apart.
  MoleHiveSource(this.box, {String? name}) : _name = name {
    final bool lazy;
    try {
      lazy = box.lazy as bool;
    } on NoSuchMethodError {
      throw ArgumentError.value(box, 'box', 'Expected a Hive or hive_ce Box');
    }
    if (lazy) {
      throw ArgumentError.value(box, 'box', 'LazyBox is not supported');
    }
  }

  /// The wrapped `Box`.
  final dynamic box;
  final String? _name;

  late final StreamController<List<MoleDataEntry>> _stream =
      StreamController<List<MoleDataEntry>>.broadcast(onListen: _emit);
  StreamSubscription<Object?>? _boxSub;

  @override
  String get name => _name ?? 'Hive: ${box.name}';

  @override
  String get type => 'hive';

  @override
  Stream<List<MoleDataEntry>> watch() {
    _boxSub ??= (box.watch() as Stream<Object?>).listen((_) => _emit());
    return _stream.stream;
  }

  /// Display label to real key. Hive keys are strings or ints (`box.add`), and
  /// `0` and `'0'` can both exist.
  Map<String, Object?> _keys() {
    final keys = <String, Object?>{};
    for (final key in box.keys as Iterable<Object?>) {
      var label = '$key';
      while (keys.containsKey(label)) {
        label = '$label (${key.runtimeType})';
      }
      keys[label] = key;
    }
    return keys;
  }

  void _emit() {
    if (_stream.isClosed || !(box.isOpen as bool)) return;
    _stream.add([
      for (final e in _keys().entries)
        MoleDataEntry(
          key: e.key,
          value: box.get(e.value) as Object?,
          sourceType: type,
        ),
    ]);
  }

  /// Writes [value]. Text for an existing key is parsed as that value's type;
  /// a [FormatException] (or [UnsupportedError] for objects that cannot be
  /// edited) means nothing was written.
  @override
  Future<void> setValue(String key, dynamic value) async {
    final keys = _keys();
    final exists = keys.containsKey(key);
    final Object? target = exists ? keys[key] : key;
    final Object? next = value is String && exists
        ? coerceEditedValue(value, box.get(target) as Object?)
        : value as Object?;
    await box.put(target, next);
    _emit();
  }

  @override
  Future<void> deleteValue(String key) async {
    final keys = _keys();
    if (!keys.containsKey(key)) return;
    await box.delete(keys[key]);
    _emit();
  }

  @override
  Future<void> clearAll() async {
    await box.clear();
    _emit();
  }

  void dispose() {
    unawaited(_boxSub?.cancel());
    _stream.close();
  }
}
