import 'dart:async';

import 'cache_lister.dart';
import 'mole_source.dart';

/// Inspects real files in a cache/temp directory.
///
/// Cache is a **different shape** from the other built-in sources: it is files
/// on disk (written by `flutter_cache_manager`, `cached_network_image`, etc.),
/// not key/value pairs. This source only **reads and lists** them.
///
/// - **Zero config**: with no arguments it inspects the app's own cache
///   directory (the temporary directory on Android and iOS, the per-app cache
///   directory on desktop, where the temporary directory is shared). Pass
///   [directoryPath] to inspect somewhere else.
/// - **Deletes only what the app owns**: delete and clear throw a [StateError]
///   for a directory outside the app's cache, support or (mobile) documents
///   folders.
/// - **Read / delete only**: [setValue] throws, because files are never edited
///   through Mole.
/// - **No live watch of external writes**: like SharedPreferences, the snapshot
///   refreshes on registration and on every Mole-performed mutation. External
///   writes (the cache package writing new files) appear on the next rescan.
class MoleCacheSource implements MoleSource {
  /// [directoryPath] overrides the inspected directory.
  MoleCacheSource({String? directoryPath, this.name = 'Cache'})
    : _directoryPath = directoryPath;

  final String? _directoryPath;

  late final StreamController<List<MoleDataEntry>> _stream =
      StreamController<List<MoleDataEntry>>.broadcast(onListen: _emit);

  @override
  final String name;

  @override
  String get type => 'cache';

  @override
  Stream<List<MoleDataEntry>> watch() => _stream.stream;

  Future<String> _resolveDir() async => _directoryPath ?? await moleCachePath();

  Future<void> _emit() async {
    if (_stream.isClosed) return;
    var entries = <MoleDataEntry>[];
    try {
      final dir = await _resolveDir();
      if (dir.isNotEmpty) {
        entries = [
          for (final f in await listFiles(dir))
            MoleDataEntry(
              key: relativePath(dir, f.path),
              value: f,
              sourceType: type,
            ),
        ];
      }
    } on Object {
      // No cache directory on this platform, or it cannot be read.
    }
    if (!_stream.isClosed) _stream.add(entries);
  }

  @override
  Future<void> setValue(String key, dynamic value) async {
    throw UnsupportedError(
      'Cache files are read/delete only. '
      'MoleCacheSource does not implement setValue.',
    );
  }

  @override
  Future<void> deleteValue(String key) async {
    final dir = await _resolveDir();
    if (dir.isEmpty) return;
    try {
      await deleteFile(dir, key);
    } finally {
      await _emit();
    }
  }

  @override
  Future<void> clearAll() async {
    final dir = await _resolveDir();
    if (dir.isEmpty) return;
    try {
      await clearDirectory(dir);
    } finally {
      await _emit();
    }
  }

  void dispose() {
    _stream.close();
  }
}
