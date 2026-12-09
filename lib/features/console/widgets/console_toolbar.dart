import 'package:fluship/core/app_theme/terminal_colors.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_toast.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../bloc/console_bloc.dart';
import 'terminal_chrome.dart';

typedef _ToolbarData = ({String? path, String? sessionId, bool hasLines});

/// Folder of the open tab, with Copy and Clear for its output.
class const ConsoleToolbar({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocSelector<ConsoleBloc, ConsoleState, _ToolbarData>(
      selector: (state) => (
        hasLines: state.activeSession?.lines.isNotEmpty ?? false,
        path: state.activeSession?.workingDirectory.trim(),
        sessionId: state.activeSessionId,
      ),
      builder: (context, data) {
        final bloc = context.read<ConsoleBloc>();
        final path = data.path;

        Future<void> copy() async {
          final lines = bloc.state.activeSession?.lines ?? const [];
          await Clipboard.setData(
            ClipboardData(text: lines.map((line) => line.text).join('\n')),
          );
          AppToast.success('Output copied.');
        }

        return TerminalBar(
          children: [
            AppText(
              (path == null || path.isEmpty)
                  ? 'No project folder. Add one in Settings.'
                  : path,
              color: TerminalColors.dim,
              overflow: .ellipsis,
              variant: .code,
              size: .caption,
              maxLines: 1,
            ).expanded(),
            TerminalButton(
              onPressed: data.hasLines ? copy : null,
              label: 'Copy',
            ),
            TerminalButton(
              onPressed: data.hasLines
                  ? () => bloc.add(ClearConsole(sessionId: data.sessionId))
                  : null,
              label: 'Clear',
            ),
          ],
        );
      },
    );
  }
}
