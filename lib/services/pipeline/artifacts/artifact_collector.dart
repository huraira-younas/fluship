import 'dart:io' show Directory, File;

import 'package:path/path.dart' as p;

class const FileArtifactCollector() {
  /// Filesystem timestamps can lag slightly behind the clock, and a build can
  /// start writing just before the run is registered.
  static const _staleTolerance = Duration(seconds: 5);

  static final _apkSourceRelative = p.join(
    'build',
    'app',
    'outputs',
    'flutter-apk',
  );

  /// `bundle/release`, or `bundle/<flavor>Release` for a flavored build.
  static final _aabBundleRelative = p.join('build', 'app', 'outputs', 'bundle');
  static final _ipaSourceRelative = p.join('build', 'ios', 'ipa');

  Future<List<String>> collectApks({
    required String sourceRoot,
    required String outputDir,
    required DateTime notBefore,
  }) => _collectByExtension(
    sourceRelatives: [_apkSourceRelative],
    sourceRoot: sourceRoot,
    outputDir: outputDir,
    notBefore: notBefore,
    extension: '.apk',
  );

  Future<List<String>> collectAab({
    required String sourceRoot,
    required String outputDir,
    required DateTime notBefore,
  }) async {
    final bundleDir = Directory(p.join(sourceRoot, _aabBundleRelative));
    final releaseDirs = [
      if (await bundleDir.exists())
        await for (final entity in bundleDir.list())
          if (entity is Directory &&
              p.basename(entity.path).toLowerCase().endsWith('release'))
            p.relative(entity.path, from: sourceRoot),
    ]..sort();

    return _collectByExtension(
      sourceRelatives: releaseDirs.isEmpty
          ? [p.join(_aabBundleRelative, 'release')]
          : releaseDirs,
      sourceRoot: sourceRoot,
      outputDir: outputDir,
      notBefore: notBefore,
      extension: '.aab',
    );
  }

  Future<List<String>> collectIpa({
    required String sourceRoot,
    required String outputDir,
    required DateTime notBefore,
  }) => _collectByExtension(
    sourceRelatives: [_ipaSourceRelative],
    sourceRoot: sourceRoot,
    outputDir: outputDir,
    notBefore: notBefore,
    extension: '.ipa',
  );

  Future<List<String>> _collectByExtension({
    required List<String> sourceRelatives,
    required String sourceRoot,
    required DateTime notBefore,
    required String extension,
    required String outputDir,
  }) async {
    final sourceDirs = [
      for (final relative in sourceRelatives)
        Directory(p.join(sourceRoot, relative)),
    ];
    final where = sourceDirs.map((dir) => dir.path).join(', ');
    final existing = [
      for (final dir in sourceDirs)
        if (await dir.exists()) dir,
    ];
    if (existing.isEmpty) {
      throw StateError('No artifacts found at $where');
    }

    final cutoff = notBefore.subtract(_staleTolerance);
    final stale = <String>[];
    final files = <File>[];

    for (final sourceDir in existing) {
      await for (final entity in sourceDir.list()) {
        if (entity is! File || !entity.path.endsWith(extension)) continue;

        if ((await entity.lastModified()).isBefore(cutoff)) {
          stale.add(p.basename(entity.path));
        } else {
          files.add(entity);
        }
      }
    }

    if (files.isEmpty) {
      throw StateError(
        stale.isEmpty
            ? 'No *$extension artifacts found in $where'
            : 'Only artifacts from an earlier build were found in '
                  '$where: ${stale.join(', ')}. '
                  'Nothing was produced by this run.',
      );
    }

    final destDir = Directory(outputDir);
    await destDir.create(recursive: true);

    final copied = <String>[];
    for (final file in files) {
      final destPath = p.join(outputDir, p.basename(file.path));
      await file.copy(destPath);
      copied.add(destPath);
    }

    return copied;
  }
}
