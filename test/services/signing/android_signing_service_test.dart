import 'package:fluship/services/signing/android_signing_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dart:io' show Directory, File;

void main() {
  late Directory project;
  const service = AndroidSigningService.new;

  setUp(() async {
    project = await Directory.systemTemp.createTemp('fluship_signing_');
    await Directory('${project.path}/android/app').create(recursive: true);
  });

  tearDown(() => project.delete(recursive: true));

  test('reports a project with no signing set up', () async {
    final signing = await service().inspect(project.path);

    expect(signing.hasProperties, isFalse);
    expect(signing.gradleUsesIt, isFalse);
    expect(signing.ignoredByGit, isFalse);
    expect(signing.isReady, isFalse);
  });

  test('links a keystore inside android/app with a relative path', () async {
    final keystore = File('${project.path}/android/app/upload.jks');
    await keystore.writeAsBytes(const [1]);
    await File('${project.path}/android/app/build.gradle.kts').writeAsString(
      'val f = rootProject.file("key.properties")\nsigningConfigs {}',
    );

    await service().link(
      keystorePath: keystore.path,
      storePassword: 'secret1',
      keyPassword: 'secret2',
      alias: 'upload',
      project.path,
    );

    final text = await File('${project.path}/android/key.properties')
        .readAsString();
    expect(text, contains('storeFile=upload.jks'));
    expect(text, contains('keyAlias=upload'));

    final signing = await service().inspect(project.path);
    expect(signing.keystorePath, keystore.path);
    expect(signing.keystoreExists, isTrue);
    expect(signing.hasPasswords, isTrue);
    expect(signing.gradleUsesIt, isTrue);
    expect(signing.isReady, isTrue);
  });

  test('adds the signing files to android/.gitignore once', () async {
    final ignore = File('${project.path}/android/.gitignore');
    await ignore.writeAsString('.gradle\n**/*.jks');

    await service().ignoreInGit(project.path);
    await service().ignoreInGit(project.path);

    final text = await ignore.readAsString();
    expect('key.properties'.allMatches(text), hasLength(1));
    expect('**/*.jks'.allMatches(text), hasLength(1));
    expect(text, contains('**/*.keystore'));
    expect((await service().inspect(project.path)).ignoredByGit, isTrue);
  });
}
