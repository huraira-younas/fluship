import 'package:fluship/core/host_platform.dart';

/// Quotes one argument for the shell the pipeline runs in, so quotes,
/// spaces, `$` and backticks in it stay literal.
abstract final class ShellQuote {
  static String arg(String value, {bool? windows}) =>
      (windows ?? HostPlatform.isWindows) ? _cmd(value) : posix(value);

  /// Single quotes: nothing inside is expanded. A `'` closes the quote,
  /// adds an escaped `'`, and opens it again.
  static String posix(String value) => "'${value.replaceAll("'", r"'\''")}'";

  /// Double quotes, with `"` escaped the way Windows programs read their
  /// arguments.
  static String _cmd(String value) => '"${value.replaceAll('"', r'\"')}"';
}
