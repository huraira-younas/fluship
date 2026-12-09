import '../shell_quote.dart';

import '../parsing/marker_shell_output_parser.dart';
import '../contracts/shell_output_parser.dart';

import 'base_shell_runner.dart';

final class ShShellRunner({IShellOutputParser? parser, super.treeKiller})
    extends BaseShellRunner {
  this : super(parser: parser ?? MarkerShellOutputParser());

  @override
  String get executable => 'sh';

  @override
  List<String> get startupArguments => const [];

  /// The command goes to `eval` as one quoted argument, so an unbalanced
  /// quote is a syntax error (exit 2) instead of swallowing the marker lines
  /// below. `command` keeps that error from ending the shell, and stdin comes
  /// from /dev/null so a command that reads input can't eat the markers
  /// either. `eval` runs in this shell, so `cd` still carries over.
  @override
  String wrapCommand(String command) =>
      'echo __FLUSHIP_BEGIN__\n'
      'command eval ${ShellQuote.posix(command)} </dev/null\n'
      '_fluship_ec=\$?\n'
      'echo __FLUSHIP_END__:\$_fluship_ec\n'
      'echo __FLUSHIP_CWD__\n'
      'pwd\n'
      'echo __FLUSHIP_CWD_END__';
}
