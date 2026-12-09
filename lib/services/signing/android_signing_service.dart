import 'package:path/path.dart' as p;

import 'dart:io' show File, Platform, Process;

/// How a Flutter project signs its Android release builds.
final class const AndroidSigning({
  required final String propertiesPath,
  required final String gradlePath,
  final bool hasPasswords = false,
  final bool keystoreExists = false,
  final bool gradleUsesIt = false,
  final bool ignoredByGit = false,
  final bool hasProperties = false,
  final String? keystorePath,
  final String? keyAlias,
}) {
  bool get isReady =>
      keystoreExists && hasPasswords && keyAlias != null && gradleUsesIt;
}

/// Reads and sets up Android release signing in a Flutter project, the way
/// the Flutter docs describe it: `android/key.properties` names the keystore
/// and `android/app/build.gradle(.kts)` reads it.
final class AndroidSigningService {
  static const keystoreName = 'upload-keystore.jks';
  static const _ignored = ['key.properties', '**/*.keystore', '**/*.jks'];

  static String _android(String project) => p.join(project, 'android');

  static File _properties(String project) =>
      File(p.join(_android(project), 'key.properties'));

  static File _gradle(String project) {
    final kts = File(p.join(_android(project), 'app', 'build.gradle.kts'));
    return kts.existsSync()
        ? kts
        : File(p.join(_android(project), 'app', 'build.gradle'));
  }

  static Map<String, String> _read(String text) => {
    for (final line in text.split('\n'))
      if (line.indexOf('=') case final i when i > 0 && !line.startsWith('#'))
        line.substring(0, i).trim(): line.substring(i + 1).trim(),
  };

  /// Gradle resolves `storeFile` against `android/app`.
  static String _resolve(String project, String storeFile) =>
      p.isAbsolute(storeFile)
      ? storeFile
      : p.normalize(p.join(_android(project), 'app', storeFile));

  Future<AndroidSigning> inspect(String project) async {
    final properties = _properties(project);
    final gradle = _gradle(project);
    final gitignore = File(p.join(_android(project), '.gitignore'));

    final gradleText = await gradle.exists() ? await gradle.readAsString() : '';
    final ignoreText = await gitignore.exists()
        ? await gitignore.readAsString()
        : '';
    final base = AndroidSigning(
      ignoredByGit: ignoreText.contains('key.properties'),
      gradleUsesIt:
          gradleText.contains('key.properties') &&
          gradleText.contains('signingConfigs'),
      propertiesPath: properties.path,
      gradlePath: gradle.path,
    );
    if (!await properties.exists()) return base;

    final values = _read(await properties.readAsString());
    final store = values['storeFile'];
    final keystore = store == null || store.isEmpty
        ? null
        : _resolve(project, store);

    return AndroidSigning(
      keystoreExists: keystore != null && await File(keystore).exists(),
      hasPasswords:
          (values['storePassword'] ?? '').isNotEmpty &&
          (values['keyPassword'] ?? '').isNotEmpty,
      keyAlias: switch (values['keyAlias']) {
        final alias? when alias.isNotEmpty => alias,
        _ => null,
      },
      propertiesPath: properties.path,
      ignoredByGit: base.ignoredByGit,
      gradleUsesIt: base.gradleUsesIt,
      gradlePath: gradle.path,
      keystorePath: keystore,
      hasProperties: true,
    );
  }

  /// Points `key.properties` at [keystorePath].
  Future<void> link(
    String project, {
    required String keystorePath,
    required String storePassword,
    required String keyPassword,
    required String alias,
  }) async {
    final appDir = p.join(_android(project), 'app');
    final storeFile = p.isWithin(appDir, keystorePath)
        ? p.relative(keystorePath, from: appDir)
        : keystorePath;

    await _properties(project).writeAsString(
      'storePassword=$storePassword\n'
      'keyPassword=$keyPassword\n'
      'keyAlias=$alias\n'
      'storeFile=${storeFile.replaceAll(r'\', '/')}\n',
    );
  }

  /// Makes a new upload keystore in `android/app` and links it.
  Future<void> create(
    String project, {
    required String commonName,
    required String password,
    required String alias,
    String organization = '',
  }) async {
    final keystore = p.join(_android(project), 'app', keystoreName);
    if (await File(keystore).exists()) {
      throw StateError('$keystoreName already exists in android/app.');
    }

    final dname = [
      'CN=${_escape(commonName)}',
      if (organization.trim().isNotEmpty) 'O=${_escape(organization)}',
    ].join(', ');
    final result = await Process.run(await _keytool(), [
      '-genkeypair',
      '-keystore',
      keystore,
      '-storetype',
      'PKCS12',
      '-keyalg',
      'RSA',
      '-keysize',
      '2048',
      '-validity',
      '10000',
      '-alias',
      alias,
      '-storepass',
      password,
      '-keypass',
      password,
      '-dname',
      dname,
    ]);
    if (result.exitCode != 0) {
      throw StateError('keytool failed: ${'${result.stderr}'.trim()}');
    }

    await link(
      keyPassword: password,
      storePassword: password,
      keystorePath: keystore,
      alias: alias,
      project,
    );
  }

  /// SHA-1 and SHA-256 of the upload key, for Firebase and Google sign-in.
  Future<({String sha1, String sha256})> fingerprints(String project) async {
    final values = _read(await _properties(project).readAsString());
    final store = values['storeFile'] ?? '';
    final result = await Process.run(await _keytool(), [
      '-list',
      '-v',
      '-keystore',
      _resolve(project, store),
      '-alias',
      values['keyAlias'] ?? '',
      '-storepass',
      values['storePassword'] ?? '',
    ]);
    if (result.exitCode != 0) {
      throw StateError('keytool failed: ${'${result.stdout}'.trim()}');
    }

    String find(String label) =>
        RegExp('$label:\\s*([0-9A-F:]+)').firstMatch('${result.stdout}')?[1] ??
        '';
    return (sha1: find('SHA1'), sha256: find('SHA256'));
  }

  /// Adds the signing files to `android/.gitignore`.
  Future<void> ignoreInGit(String project) async {
    final file = File(p.join(_android(project), '.gitignore'));
    final text = await file.exists() ? await file.readAsString() : '';
    final missing = _ignored.where((line) => !text.contains(line));
    if (missing.isEmpty) return;

    final lead = text.isEmpty || text.endsWith('\n') ? '' : '\n';
    await file.writeAsString(
      '$text$lead\n# Release signing\n${missing.join('\n')}\n',
    );
  }

  /// The release signing block to add to `android/app/build.gradle(.kts)`.
  static String gradleSnippet({required bool kotlin}) => kotlin
      ? '''
// At the top of android/app/build.gradle.kts
import java.util.Properties
import java.io.FileInputStream

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// Inside android { }
signingConfigs {
    create("release") {
        keyAlias = keystoreProperties["keyAlias"] as String
        keyPassword = keystoreProperties["keyPassword"] as String
        storeFile = keystoreProperties["storeFile"]?.let { file(it) }
        storePassword = keystoreProperties["storePassword"] as String
    }
}
buildTypes {
    release {
        signingConfig = signingConfigs.getByName("release")
    }
}
'''
      : '''
// Above android { } in android/app/build.gradle
def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file('key.properties')
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
}

// Inside android { }
signingConfigs {
    release {
        keyAlias keystoreProperties['keyAlias']
        keyPassword keystoreProperties['keyPassword']
        storeFile keystoreProperties['storeFile'] ? file(keystoreProperties['storeFile']) : null
        storePassword keystoreProperties['storePassword']
    }
}
buildTypes {
    release {
        signingConfig signingConfigs.release
    }
}
''';

  static String _escape(String value) => value.trim().replaceAll(',', r'\,');

  /// keytool from JAVA_HOME or Android Studio's bundled JDK, else the PATH.
  static Future<String> _keytool() async {
    final exe = Platform.isWindows ? 'keytool.exe' : 'keytool';
    final javaHome = Platform.environment['JAVA_HOME'];
    final candidates = [
      if (javaHome != null && javaHome.isNotEmpty) p.join(javaHome, 'bin', exe),
      if (Platform.isMacOS) '/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool',
      if (Platform.isWindows)
        r'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe',
      if (Platform.isLinux) '/opt/android-studio/jbr/bin/keytool',
    ];
    for (final path in candidates) {
      if (await File(path).exists()) return path;
    }
    return exe;
  }
}
