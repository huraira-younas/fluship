import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/core/app_theme/terminal_colors.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/console_bloc.dart';
import 'terminal_chrome.dart';

typedef ConsoleInputState = ({bool isPipeline, bool isRunning});

/// Commands most releases need, one click away.
const consoleQuickCommands = [
  'git status',
  'flutter doctor',
  'flutter pub get',
  'git log --oneline -20',
  'clear',
];

/// Quick commands and the prompt of a shell tab. The release log tab gets
/// [pipelineFooter] instead, since it is read-only.
class const ConsoleInput({required final Widget pipelineFooter, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocSelector<ConsoleBloc, ConsoleState, ConsoleInputState>(
      selector: (state) => (
        isPipeline: isPipelineConsoleSession(state.activeSessionId ?? ''),
        isRunning: state.activeSession?.isRunning ?? false,
      ),
      builder: (context, state) {
        if (state.isPipeline) return pipelineFooter;
        final bloc = context.read<ConsoleBloc>();

        void run(String command) => command == 'clear'
            ? bloc.add(const ClearConsole())
            : bloc.add(SubmitCommand(command: command));

        return DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: TerminalColors.border)),
          ),
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final command in consoleQuickCommands)
                    TerminalButton(
                      onPressed: state.isRunning ? null : () => run(command),
                      label: command,
                      mono: true,
                      pill: true,
                    ),
                ],
              ).padOnly(l: 14, t: 10, r: 14),
              _Prompt(
                onCancel: () => bloc.add(const CancelCommand()),
                disabled: state.isRunning,
                onSubmit: run,
              ).padOnly(l: 14, t: 10, r: 14, b: 14),
            ],
          ),
        );
      },
    );
  }
}

class const _Prompt({
  required final ValueChanged<String> onSubmit,
  required final VoidCallback onCancel,
  required final bool disabled,
}) extends StatefulWidget {
  @override
  State<_Prompt> createState() => _PromptState();
}

class _PromptState extends State<_Prompt> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty || widget.disabled) return;
    widget.onSubmit(text);
    _controller.clear();
  }

  @override
  void didUpdateWidget(covariant _Prompt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.disabled == widget.disabled) return;
    if (widget.disabled) {
      _focusNode.unfocus();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.disabled) _focusNode.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = context.flushipTheme.colors.accent;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderSide: BorderSide(color: color),
      borderRadius: .circular(8),
    );

    return Row(
      spacing: 10,
      children: [
        const AppText('❯', color: TerminalColors.cmd, variant: .code),
        TextField(
          style: TerminalColors.mono.copyWith(
            color: TerminalColors.bright,
            height: 1.3,
          ),
          enabled: !widget.disabled,
          onSubmitted: (_) => _submit(),
          controller: _controller,
          focusNode: _focusNode,
          decoration: InputDecoration(
            hintText: widget.disabled
                ? 'Running…'
                : 'flutter pub get, git status, …',
            hintStyle: TerminalColors.mono.copyWith(
              color: TerminalColors.dim,
              height: 1.3,
            ),
            contentPadding: const .symmetric(horizontal: 11, vertical: 11),
            disabledBorder: border(TerminalColors.control),
            enabledBorder: border(TerminalColors.control),
            focusedBorder: border(accent),
            fillColor: TerminalColors.strip,
            isDense: true,
            filled: true,
          ),
        ).expanded(),
        if (widget.disabled)
          AppButton.danger(onPressed: widget.onCancel, label: 'Stop', size: .sm)
        else
          AppButton.primary(onPressed: _submit, label: 'Run', size: .sm),
      ],
    );
  }
}
