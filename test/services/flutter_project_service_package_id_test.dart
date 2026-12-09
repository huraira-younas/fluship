import 'dart:io' show Directory, File;

import 'package:fluship/services/project_service.dart/flutter_project_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  const service = FlutterProjectService();
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fluship_package_id_');
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Future<void> write(List<String> parts, String content) async {
    final file = File(p.joinAll([tempDir.path, ...parts]));
    await file.create(recursive: true);
    await file.writeAsString(content);
  }

  test('reads applicationId from build.gradle.kts', () async {
    await write(
      ['android', 'app', 'build.gradle.kts'],
      '''
android {
    defaultConfig {
        applicationId = "com.example.baby_care"
    }
}
''',
    );

    expect(
      await service.extractPackageId(tempDir.path),
      'com.example.baby_care',
    );
  });

  test('reads applicationId from Groovy build.gradle', () async {
    await write(
      ['android', 'app', 'build.gradle'],
      '''
defaultConfig {
    applicationId "com.example.shop"
}
''',
    );

    expect(await service.extractPackageId(tempDir.path), 'com.example.shop');
  });

  test('falls back to the iOS bundle ID, skipping test targets', () async {
    await write(
      ['ios', 'Runner.xcodeproj', 'project.pbxproj'],
      '''
PRODUCT_BUNDLE_IDENTIFIER = com.example.shop.RunnerTests;
PRODUCT_BUNDLE_IDENTIFIER = com.example.shop;
''',
    );

    expect(await service.extractPackageId(tempDir.path), 'com.example.shop');
  });

  test('is null when the project has neither', () async {
    expect(await service.extractPackageId(tempDir.path), isNull);
  });
}
