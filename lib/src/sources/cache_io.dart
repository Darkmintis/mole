import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'mole_file_entry.dart';

/// Native (dart:io) implementation of cache browsing.

/// The app's own cache directory.
///
/// On Android and iOS the temporary directory is private to the app. Desktop
/// temporary directories (`%TEMP%`, `/tmp`, `~/Library/Caches`) are shared by
/// every program, so the per-app cache directory is used there.
Future<String> moleCachePath() async => Platform.isAndroid || Platform.isIOS
    ? (await getTemporaryDirectory()).path
    : (await getApplicationCacheDirectory()).path;

/// Directories only this app writes to. Mole deletes nothing outside them.
Future<List<String>> _ownedRoots() async {
  final roots = <String>[];
  for (final lookup in [
    getApplicationCacheDirectory,
    getApplicationSupportDirectory,
    if (Platform.isAndroid || Platform.isIOS) ...[
      getTemporaryDirectory,
      getApplicationDocumentsDirectory,
    ],
  ]) {
    try {
      roots.add(_canonical((await lookup()).path));
    } on Object {
      // Not available on this platform.
    }
  }
  return roots;
}

/// Absolute path with links and `..` resolved, for comparing.
String _canonical(String path) {
  var resolved = Directory(path).absolute.path;
  try {
    resolved = Directory(path).resolveSymbolicLinksSync();
  } on FileSystemException {
    // Does not exist yet: compare the absolute form.
  }
  resolved = resolved.replaceAll(r'\', '/');
  while (resolved.length > 1 && resolved.endsWith('/')) {
    resolved = resolved.substring(0, resolved.length - 1);
  }
  return Platform.isWindows ? resolved.toLowerCase() : resolved;
}

bool _isWithin(String root, String path) =>
    path == root || path.startsWith('$root/');

Future<void> _checkOwned(String dir) async {
  final target = _canonical(dir);
  final roots = await _ownedRoots();
  if (!roots.any((root) => _isWithin(root, target))) {
    throw StateError(
      'Mole only deletes inside the app\'s own cache, support or document '
      'folders. Refusing to delete in "$dir".',
    );
  }
}

/// Everything under [dir]; unreadable entries are skipped, links not followed.
Stream<FileSystemEntity> _walk(Directory dir) => dir
    .list(recursive: true, followLinks: false)
    .handleError((Object _) {}, test: (e) => e is FileSystemException);

/// Recursively lists every file under [absoluteDir] as inspection entries.
Future<List<MoleFileEntry>> listFiles(String absoluteDir) async {
  final dir = Directory(absoluteDir);
  if (!await dir.exists()) return const <MoleFileEntry>[];

  final result = <MoleFileEntry>[];
  await for (final entity in _walk(dir)) {
    if (entity is! File) continue;
    try {
      final size = await entity.length();
      DateTime? modified;
      try {
        modified = await entity.lastModified();
      } on FileSystemException {
        modified = null;
      }
      result.add(_toEntry(entity.path, size, modified));
    } on FileSystemException {
      // Removed or locked while listing.
    }
  }
  result.sort((a, b) {
    final ta = a.modified ?? DateTime.fromMicrosecondsSinceEpoch(0);
    final tb = b.modified ?? DateTime.fromMicrosecondsSinceEpoch(0);
    return tb.compareTo(ta);
  });
  return result;
}

/// Reads the full byte content of a cached file. Used by the renderer to build
/// image thumbnails on demand (not eagerly).
Future<Uint8List> readFileBytes(String absolutePath) =>
    File(absolutePath).readAsBytes();

/// Deletes the file at [relative] inside [root].
Future<void> deleteFile(String root, String relative) async {
  await _checkOwned(root);
  final path = '$root/$relative';
  // A key such as `../x` must not reach outside the directory.
  if (!_isWithin(_canonical(root), _canonical(File(path).parent.path))) {
    throw StateError('"$relative" is outside the inspected directory.');
  }
  switch (await FileSystemEntity.type(path, followLinks: false)) {
    case FileSystemEntityType.file:
      await File(path).delete();
    case FileSystemEntityType.link:
      await Link(path).delete();
    default:
      break;
  }
}

/// Removes every file and subdirectory inside [absoluteDir], leaving the
/// directory itself in place. Links are removed, never followed.
Future<void> clearDirectory(String absoluteDir) async {
  await _checkOwned(absoluteDir);
  final dir = Directory(absoluteDir);
  if (!await dir.exists()) return;

  final entities = await _walk(dir).toList();
  // Deepest first, so every directory is empty by the time it is reached.
  entities.sort((a, b) => b.path.length.compareTo(a.path.length));
  var failed = 0;
  for (final entity in entities) {
    try {
      // Never recursive: only what was listed gets deleted.
      await entity.delete();
    } on FileSystemException {
      failed++;
    }
  }
  if (failed > 0) {
    throw FileSystemException('$failed item(s) could not be deleted', dir.path);
  }
}

/// Path of [full], expressed relative to [root] using POSIX separators.
String relativePath(String root, String full) {
  if (full.startsWith(root)) {
    var rel = full.substring(root.length);
    while (rel.isNotEmpty && (rel[0] == '/' || rel[0] == '\\')) {
      rel = rel.substring(1);
    }
    return rel.replaceAll('\\', '/');
  }
  return full;
}

MoleFileEntry _toEntry(String path, int size, DateTime? modified) {
  final lower = path.toLowerCase();
  String mimeType = 'application/octet-stream';
  bool isImage = false;
  for (final ext in _imageExts) {
    if (lower.endsWith('.$ext')) {
      mimeType = 'image/$ext';
      isImage = true;
      break;
    }
  }
  if (!isImage && lower.endsWith('.json')) mimeType = 'application/json';

  return MoleFileEntry(
    name: _basename(path),
    path: path,
    size: size,
    modified: modified,
    mimeType: mimeType,
    isImage: isImage,
  );
}

String _basename(String path) {
  final i1 = path.lastIndexOf('/');
  final i2 = path.lastIndexOf('\\');
  final i = i1 > i2 ? i1 : i2;
  return i == -1 ? path : path.substring(i + 1);
}

const List<String> _imageExts = <String>[
  'png',
  'jpg',
  'jpeg',
  'gif',
  'webp',
  'bmp',
  'wbmp',
  'svg',
  'heic',
  'avif',
];
