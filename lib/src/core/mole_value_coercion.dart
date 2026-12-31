/// Turns text from the Mole editor back into the stored type, so an edit can
/// never change a value's type behind the app's back.
library;

import 'dart:convert';
import 'dart:typed_data';

/// Whether [value] survives a round trip through the text editor.
///
/// Custom objects, `DateTime`, `Set`, raw bytes and maps with non-string keys
/// do not, so they are view/delete only.
bool isEditableValue(Object? value) {
  if (value == null || value is bool || value is num || value is String) {
    return true;
  }
  return (value is List || value is Map) && _isJson(value);
}

bool _isJson(Object? value) {
  if (value == null || value is bool || value is String) return true;
  if (value is num) return value.isFinite;
  if (value is TypedData) return false;
  if (value is List) return value.every(_isJson);
  if (value is Map) {
    return value.keys.every((k) => k is String) && value.values.every(_isJson);
  }
  return false;
}

/// The text the editor starts with: JSON for lists and maps.
String editableText(Object? value) {
  if (value == null) return '';
  if (value is List || value is Map) {
    return const JsonEncoder.withIndent('  ').convert(value);
  }
  return '$value';
}

/// Parses [text] as the type of [existing].
///
/// Throws a [FormatException] when [text] does not fit that type, and an
/// [UnsupportedError] when [existing] cannot be edited as text.
Object? coerceEditedValue(String text, Object? existing) {
  if (!isEditableValue(existing)) {
    throw UnsupportedError(
      '${existing.runtimeType} values cannot be edited as text',
    );
  }
  if (existing is bool) {
    return switch (text.trim().toLowerCase()) {
      'true' => true,
      'false' => false,
      _ => throw const FormatException('Enter true or false'),
    };
  }
  if (existing is int) {
    return int.tryParse(text.trim()) ??
        (throw const FormatException('Enter a whole number'));
  }
  if (existing is double) {
    return double.tryParse(text.trim()) ??
        (throw const FormatException('Enter a number'));
  }
  if (existing is List || existing is Map) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const FormatException('Enter valid JSON');
    }
    return _retype(decoded, existing);
  }
  return text;
}

/// Gives [decoded] JSON the generic types [existing] had.
Object? _retype(Object? decoded, Object? existing) {
  if (existing is List) {
    if (decoded is! List) throw const FormatException('Enter a JSON list');
    if (existing is List<String>) return _listOf<String>(decoded, 'text');
    if (existing is List<bool>) return _listOf<bool>(decoded, 'true/false');
    if (existing is List<int>) return _listOf<int>(decoded, 'a whole number');
    if (existing is List<double>) {
      return [for (final n in _listOf<num>(decoded, 'a number')) n.toDouble()];
    }
    return <dynamic>[
      for (var i = 0; i < decoded.length; i++)
        _retype(decoded[i], i < existing.length ? existing[i] : null),
    ];
  }
  if (existing is Map) {
    if (decoded is! Map) throw const FormatException('Enter a JSON object');
    final map = <String, dynamic>{
      for (final e in decoded.entries)
        e.key as String: _retype(e.value, existing[e.key]),
    };
    try {
      if (existing is Map<String, String>) return Map<String, String>.from(map);
      if (existing is Map<String, int>) return Map<String, int>.from(map);
    } on TypeError {
      throw const FormatException('Every value must keep its type');
    }
    if (existing is Map<String, Object?>) return map;
    return Map<dynamic, dynamic>.from(map);
  }
  if (existing is double && decoded is int) return decoded.toDouble();
  return decoded;
}

List<T> _listOf<T>(List<Object?> items, String kind) {
  if (!items.every((e) => e is T)) {
    throw FormatException('Every item must be $kind');
  }
  return List<T>.from(items);
}
