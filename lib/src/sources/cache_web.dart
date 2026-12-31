import 'dart:typed_data';

import 'mole_file_entry.dart';

/// Web / unsupported-platform stub for cache browsing.
///
/// Cache inspection relies on a real filesystem, so it is intentionally a
/// no-op here - registering [MoleCacheSource] on the web surfaces an empty
/// source rather than crashing at import time.

Future<String> moleCachePath() => Future.value('');

Future<List<MoleFileEntry>> listFiles(String absoluteDir) =>
    Future.value(const <MoleFileEntry>[]);

Future<Uint8List> readFileBytes(String absolutePath) =>
    Future.sync(() => throw UnsupportedError('Cache files need a filesystem.'));

Future<void> deleteFile(String root, String relative) => Future.value();

Future<void> clearDirectory(String absoluteDir) => Future.value();

String relativePath(String root, String full) => full;
