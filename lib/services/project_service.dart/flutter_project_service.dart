import 'dart:io' show Directory, File;

import 'package:fluship/shared/models/app_info.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

import 'pubspec_parser.dart';
import 'pubspec_info.dart';

class const FlutterProjectException(final String message) implements Exception {
  @override
  String toString() => message;
}

final _launcherImagePath = RegExp(
  r'^\s*image_path(?:_android|_ios)?\s*:\s*(.+)$',
  multiLine: true,
);

class const FlutterProjectService({PubspecParser? parser}) {
  final PubspecParser _parser = parser ?? const PubspecParser();

  Future<void> ensureProjectDirectoryExists(String flutterProjectPath) async {
    final path = flutterProjectPath.trim();
    if (path.isEmpty) {
      throw const FlutterProjectException(
        'Choose a Flutter project path before saving',
      );
    }
    if (!await Directory(path).exists()) {
      throw FlutterProjectException(
        'Flutter project path does not exist: $path',
      );
    }
  }

  Future<bool> projectDirectoryExists(String flutterProjectPath) {
    final path = flutterProjectPath.trim();
    if (path.isEmpty) return Future.value(false);
    return Directory(path).exists();
  }

  Future<PubspecInfo> readPubspec(String flutterProjectPath) async {
    await ensureProjectDirectoryExists(flutterProjectPath);
    final path = flutterProjectPath.trim();

    final pubspecFile = File(p.join(path, 'pubspec.yaml'));
    if (!await pubspecFile.exists()) {
      throw FlutterProjectException('pubspec.yaml not found in: $path');
    }

    final content = await pubspecFile.readAsString();

    try {
      return _parser.parse(content);
    } on FormatException catch (e) {
      throw FlutterProjectException(e.message);
    }
  }

  Future<AppInfoModel> extractAppInfo({
    required String flutterProjectPath,
    AppInfoModel? base,
  }) async {
    final pubspec = await readPubspec(flutterProjectPath);

    final appName = await _extractAppName(flutterProjectPath, pubspec);
    final appIconPath = await resolveAppIconPath(flutterProjectPath);
    final packageId = await extractPackageId(flutterProjectPath);

    final current = base ?? const AppInfoModel();
    return AppInfoModel(
      flushipWorkspacePath: current.flushipWorkspacePath,
      flutterProjectPath: flutterProjectPath,
      buildNumber: pubspec.buildNumber,
      projectName: pubspec.projectName,
      appIconPath: appIconPath,
      enabled: current.enabled,
      version: pubspec.version,
      packageId: packageId,
      appName: appName,
    );
  }

  static final _gradleId = RegExp(r'''applicationId\s*=?\s*["']([^"']+)["']''');
  static final _bundleId = RegExp(
    r'PRODUCT_BUNDLE_IDENTIFIER = "?([\w.\-]+)"?;',
  );

  /// The Android applicationId, or else the iOS bundle ID of the Runner.
  Future<String?> extractPackageId(String projectPath) async {
    Future<String?> firstMatch(List<String> parts, RegExp pattern) async {
      final file = File(p.joinAll([projectPath, ...parts]));
      if (!await file.exists()) return null;
      try {
        final ids = pattern
            .allMatches(await file.readAsString())
            .map((match) => match.group(1)!)
            .where((id) => !id.endsWith('Tests') && !id.contains(r'$'));
        return ids.firstOrNull;
      } catch (_) {
        return null;
      }
    }

    return await firstMatch([
          'android',
          'app',
          'build.gradle.kts',
        ], _gradleId) ??
        await firstMatch(['android', 'app', 'build.gradle'], _gradleId) ??
        await firstMatch([
          'ios',
          'Runner.xcodeproj',
          'project.pbxproj',
        ], _bundleId);
  }

  Future<void> bumpVersion({
    required String projectPath,
    required String buildNumber,
    required String version,
  }) async {
    final directory = Directory(projectPath);
    if (!await directory.exists()) {
      throw FlutterProjectException(
        'Flutter project path does not exist: $projectPath',
      );
    }

    final pubspecFile = File(p.join(projectPath, 'pubspec.yaml'));
    if (!await pubspecFile.exists()) {
      throw FlutterProjectException('pubspec.yaml not found in: $projectPath');
    }

    final content = await pubspecFile.readAsString();

    late final String updated;
    try {
      updated = _parser.bumpVersionLine(
        buildNumber: buildNumber,
        version: version,
        content,
      );
    } on FormatException catch (error) {
      throw FlutterProjectException(error.message);
    }

    await pubspecFile.writeAsString(updated);
  }

  // 1. iOS → 2. Android → 3. pubspec name (formatted)
  Future<String> _extractAppName(
    String projectPath,
    PubspecInfo pubspec,
  ) async {
    return await _extractIosAppName(projectPath) ??
        await _extractAndroidAppName(projectPath) ??
        _formatPubspecName(pubspec.projectName);
  }

  Future<String?> _extractIosAppName(String projectPath) async {
    final plistFile = File(p.join(projectPath, 'ios', 'Runner', 'Info.plist'));
    if (!await plistFile.exists()) return null;

    try {
      final content = await plistFile.readAsString();

      String? findValue(String key) {
        final keyIndex = content.indexOf('<key>$key</key>');
        if (keyIndex == -1) return null;
        final after = content.indexOf('<string>', keyIndex);
        final end = content.indexOf('</string>', after);
        if (after == -1 || end == -1) return null;
        final value = content.substring(after + 8, end).trim();
        return value.isEmpty ? null : value;
      }

      return findValue('CFBundleDisplayName') ?? findValue('CFBundleName');
    } catch (_) {
      return null;
    }
  }

  Future<String?> _extractAndroidAppName(String projectPath) async {
    final manifestFile = File(
      p.join(
        projectPath,
        'android',
        'app',
        'src',
        'main',
        'AndroidManifest.xml',
      ),
    );
    if (!await manifestFile.exists()) return null;

    try {
      final content = await manifestFile.readAsString();
      final document = XmlDocument.parse(content);
      final application = document.findAllElements('application').firstOrNull;
      if (application == null) return null;

      final label = application.getAttribute('android:label');
      if (label == null || label.isEmpty) return null;

      if (label.startsWith('@string/')) {
        final key = label.substring('@string/'.length);
        return await _extractAndroidStringResource(projectPath, key);
      }

      return label;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _extractAndroidStringResource(
    String projectPath,
    String name,
  ) async {
    final stringsFile = File(
      p.join(
        projectPath,
        'android',
        'app',
        'src',
        'main',
        'res',
        'values',
        'strings.xml',
      ),
    );
    if (!await stringsFile.exists()) return null;

    try {
      final content = await stringsFile.readAsString();
      final document = XmlDocument.parse(content);
      for (final element in document.findAllElements('string')) {
        if (element.getAttribute('name') == name) {
          final text = element.innerText.trim();
          return text.isEmpty ? null : text;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<String?> resolveAppIconPath(String projectPath) async {
    final configured = await _launcherIconPath(projectPath);
    if (configured != null) return configured;

    final candidates = [
      p.join(projectPath, 'assets', 'icons', 'app_icon.png'),
      p.join(projectPath, 'assets', 'icon', 'app_icon.png'),
      p.join(projectPath, 'assets', 'app_logo.png'),
      p.join(
        projectPath,
        'android',
        'app',
        'src',
        'main',
        'res',
        'mipmap-xxxhdpi',
        'ic_launcher.png',
      ),
      p.join(
        projectPath,
        'ios',
        'Runner',
        'Assets.xcassets',
        'AppIcon.appiconset',
        'Icon-App-1024x1024@1x.png',
      ),
    ];

    for (final candidate in candidates) {
      final normalized = p.normalize(candidate);
      if (await File(normalized).exists()) return normalized;
    }

    return null;
  }

  /// The `image_path` under `flutter_launcher_icons` in pubspec.yaml. The app
  /// author picked that icon, so it beats any guessed path.
  Future<String?> _launcherIconPath(String projectPath) async {
    final pubspec = File(p.join(projectPath, 'pubspec.yaml'));
    if (!await pubspec.exists()) return null;

    final match = _launcherImagePath.firstMatch(await pubspec.readAsString());
    final raw = match?.group(1)?.trim();
    if (raw == null || raw.isEmpty) return null;

    final cleaned = raw.replaceAll(RegExp(r'''^["']|["']$'''), '');
    if (cleaned.isEmpty) return null;

    final resolved = p.normalize(
      p.isAbsolute(cleaned) ? cleaned : p.join(projectPath, cleaned),
    );
    return await File(resolved).exists() ? resolved : null;
  }

  static String _formatPubspecName(String name) => name
      .replaceAll('_', ' ')
      .split(' ')
      .map((word) {
        if (word.isEmpty) return word;
        return word[0].toUpperCase() + word.substring(1);
      })
      .join(' ');
}
