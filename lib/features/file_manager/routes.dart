import 'package:fluship/core/navigator.dart';
import 'package:material_ui/material_ui.dart';

import 'views/file_manager_screen.dart';
import 'views/text_file_viewer.dart';

abstract final class FileManagerRoutes {
  /// Every file Fluship has written to the workspace's outputs folder.
  static void openFileManager() => _push(screen: const FileManagerScreen());

  static void openTextViewer(String filePath) {
    _push(screen: TextFileViewer(filePath: filePath));
  }

  static Future<T?> _push<T>({required Widget screen}) async {
    final nav = appNavigatorKey.currentState;
    if (nav == null) throw Exception('Navigator is not initialized');
    final ctx = nav.context;
    return Navigator.push<T?>(ctx, MaterialPageRoute(builder: (_) => screen));
  }
}
