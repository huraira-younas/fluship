import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

/// The OS Fluship itself runs on. Safe to read on Web, where `dart:io`
/// [Platform] throws.
abstract final class HostPlatform {
  static bool get isWindows => !kIsWeb && Platform.isWindows;
  static bool get isMacOS => !kIsWeb && Platform.isMacOS;
  static bool get isLinux => !kIsWeb && Platform.isLinux;
}
