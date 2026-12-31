import 'dart:io';

import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

/// Points every app directory inside a throwaway folder, so no test can reach
/// a real temporary or user directory.
///
/// `shared` stands in for the machine-wide temporary directory.
class FakePathProvider extends PathProviderPlatform {
  FakePathProvider._(this.shared);

  final Directory shared;

  Directory get appCache => Directory('${shared.path}/app_cache');

  Directory get appSupport => Directory('${shared.path}/app_support');

  static Future<FakePathProvider> install() async {
    final shared = await Directory.systemTemp.createTemp('mole_test');
    final fake = FakePathProvider._(shared);
    await fake.appCache.create();
    await fake.appSupport.create();
    PathProviderPlatform.instance = fake;
    return fake;
  }

  Future<void> delete() async {
    if (await shared.exists()) await shared.delete(recursive: true);
  }

  @override
  Future<String?> getTemporaryPath() async => shared.path;

  @override
  Future<String?> getApplicationCachePath() async => appCache.path;

  @override
  Future<String?> getApplicationSupportPath() async => appSupport.path;

  @override
  Future<String?> getApplicationDocumentsPath() async => null;
}
