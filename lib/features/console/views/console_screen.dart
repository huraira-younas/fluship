import 'package:fluship/features/pipeline/widgets/cancel_release.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/features/pipeline/bloc/pipeline_bloc.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/core/app_theme/terminal_colors.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_page.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/console_session_tabs.dart';
import '../widgets/terminal_chrome.dart';
import '../widgets/console_toolbar.dart';
import '../widgets/console_output.dart';
import '../widgets/console_input.dart';
import '../bloc/console_bloc.dart';

/// The release log and up to three shells in the project folder.
class const ConsoleScreen({super.key}) extends StatefulWidget {
  @override
  State<ConsoleScreen> createState() => _ConsoleScreenState();
}

class _ConsoleScreenState extends State<ConsoleScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final path = context.read<ConfigBloc>().state.appInfo.flutterProjectPath;
      context.read<ConsoleBloc>().add(SyncProjectRoot(path: path));
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ConfigBloc, ConfigState>(
      listenWhen: (previous, current) =>
          previous.appInfo.flutterProjectPath !=
          current.appInfo.flutterProjectPath,
      listener: (context, state) {
        context.read<ConsoleBloc>().add(
          SyncProjectRoot(path: state.appInfo.flutterProjectPath),
        );
      },
      child: AppPage(
        subtitle:
            'The full release log, plus shells that open in your project '
            'folder.',
        title: 'Terminal',
        child: TerminalPanel(
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              const ConsoleSessionTabs(),
              const ConsoleToolbar(),
              const ConsoleOutput().expanded(),
              const ConsoleInput(pipelineFooter: _ReleaseLogFooter()),
            ],
          ),
        ),
      ),
    );
  }
}

/// The release log tab is read-only; say so, and offer to cancel.
class const _ReleaseLogFooter() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final running = context.select((PipelineBloc bloc) => bloc.state.isRunning);

    return Container(
      padding: const .symmetric(horizontal: 14, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: TerminalColors.border)),
      ),
      child: Row(
        spacing: 10,
        children: [
          const AppText(
            'This tab is the release log and is read-only. '
            'Press + to open a shell.',
            color: TerminalColors.dim,
            size: .caption,
          ).expanded(),
          if (running)
            AppButton.danger(
              onPressed: () => cancelRelease(context),
              label: 'Cancel release',
              size: .sm,
            ),
        ],
      ),
    );
  }
}
