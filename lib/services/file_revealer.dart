import 'dart:io' show FileSystemEntity, Platform, Process;

import 'package:path/path.dart' as p;

/// Shows files and folders in the system file manager.
abstract final class FileRevealer {
  /// Opens [path] when it is a folder, or the folder holding it with the file
  /// selected where the platform supports that.
  static Future<void> reveal(String path) async {
    final isDir = await FileSystemEntity.isDirectory(path);

    if (Platform.isMacOS) {
      await Process.run('open', [if (!isDir) '-R', path]);
    } else if (Platform.isWindows) {
      await Process.run('explorer', [isDir ? path : '/select,$path']);
    } else {
      await Process.run('xdg-open', [isDir ? path : p.dirname(path)]);
    }
  }
}
