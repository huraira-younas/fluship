import 'dart:io' show Process;

import 'package:fluship/core/host_platform.dart';
import 'package:fluship/shared/models/post_build_config.dart';

enum HostOs { macos, windows, linux }

/// Shuts down, sleeps or locks this computer after a release.
abstract final class PowerService {
  static HostOs? get _host => HostPlatform.isMacOS
      ? .macos
      : HostPlatform.isWindows
      ? .windows
      : HostPlatform.isLinux
      ? .linux
      : null;

  /// The program and arguments for [action] on [os], none needing admin
  /// rights. On macOS, lock turns the display off, which locks the screen
  /// when a password is required right after sleep (the default).
  static ({String executable, List<String> arguments}) commandFor(
    PowerAction action,
    HostOs os,
  ) => switch ((os, action)) {
    (.macos, .shutdown) => (
      executable: 'osascript',
      arguments: ['-e', 'tell application "System Events" to shut down'],
    ),
    (.macos, .sleep) => (executable: 'pmset', arguments: ['sleepnow']),
    (.macos, .lock) => (executable: 'pmset', arguments: ['displaysleepnow']),
    (.windows, .shutdown) => (
      executable: 'shutdown',
      arguments: ['/s', '/t', '0'],
    ),
    (.windows, .sleep) => (
      executable: 'rundll32.exe',
      arguments: ['powrprof.dll,SetSuspendState', '0,1,0'],
    ),
    (.windows, .lock) => (
      executable: 'rundll32.exe',
      arguments: ['user32.dll,LockWorkStation'],
    ),
    (.linux, .shutdown) => (executable: 'systemctl', arguments: ['poweroff']),
    (.linux, .sleep) => (executable: 'systemctl', arguments: ['suspend']),
    (.linux, .lock) => (executable: 'loginctl', arguments: ['lock-session']),
  };

  static Future<void> run(PowerAction action) async {
    final os = _host;
    if (os == null) {
      throw UnsupportedError('Power actions need macOS, Windows or Linux.');
    }

    final (:executable, :arguments) = commandFor(action, os);
    final result = await Process.run(executable, arguments);
    if (result.exitCode != 0) {
      final detail = '${result.stderr}'.trim();
      throw StateError(
        '$executable exited with ${result.exitCode}'
        '${detail.isEmpty ? '' : ': $detail'}',
      );
    }
  }
}
