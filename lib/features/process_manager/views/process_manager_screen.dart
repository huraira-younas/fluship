import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/services/process/process.dart';
import 'package:fluship/shared/widgets/app_toast.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fluship/di/locator.dart';
import 'package:fluship/shared/widgets/app_confirm_dialog.dart';
import 'package:fluship/shared/widgets/app_toggle_chip.dart';
import 'package:fluship/shared/widgets/app_panel.dart';
import 'package:fluship/shared/widgets/app_page.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/process_manager_bloc.dart';
import '../widgets/process_row.dart';

class const ProcessManagerScreen({super.key}) extends StatefulWidget {
  @override
  State<ProcessManagerScreen> createState() => _ProcessManagerScreenState();
}

class _ProcessManagerScreenState extends State<ProcessManagerScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncVisibility(true);
    });
  }

  @override
  void dispose() {
    getIt<ProcessManagerBloc>().add(
      const ProcessManagerVisibilityChanged(isVisible: false),
    );
    super.dispose();
  }

  void _syncVisibility(bool visible) {
    final bloc = getIt<ProcessManagerBloc>();
    final projectRoot =
        context.read<ConfigBloc>().state.appInfo.flutterProjectPath ?? '';

    bloc.add(ProcessManagerVisibilityChanged(isVisible: visible));
    bloc.add(ProcessManagerInitialized(projectRoot: projectRoot));
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: getIt<ProcessManagerBloc>(),
      child: const _ProcessManagerView(),
    );
  }
}

class const _ProcessManagerView() extends StatelessWidget {
  static const _compactWidth = 640.0;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProcessManagerBloc, ProcessManagerState>(
      listenWhen: (p, c) => p.error != c.error && c.error != null,
      listener: (_, state) {
        AppToast.error(state.error!.message, title: state.error!.title);
      },
      builder: (context, state) {
        final bloc = context.read<ProcessManagerBloc>();
        final projectRoot = context.select(
          (ConfigBloc bloc) => bloc.state.appInfo.flutterProjectPath ?? '',
        );

        return AppPage(
          subtitle: _subtitle(state),
          title: 'Processes',
          scroll: true,
          actions: [
            AppToggleChip(
              onChanged: (value) =>
                  bloc.add(ProcessManagerShowAllChildrenToggled(value: value)),
              selected: state.showAllChildren,
              label: 'Show helpers',
            ),
            AppButton.secondary(
              leading: const Icon(Icons.refresh_rounded, size: 16),
              onPressed: state.loading
                  ? null
                  : () => bloc.add(
                      ProcessManagerRefreshed(projectRoot: projectRoot),
                    ),
              label: 'Refresh',
            ),
          ],
          child: !state.isSupported
              ? const AppText(
                  'Process monitoring works on macOS, Windows and Linux.',
                )
              : Column(
                  crossAxisAlignment: .stretch,
                  spacing: 16,
                  children: [
                    if (state.orphans.isNotEmpty)
                      _LeftoversBanner(
                        onStopAll: () => _confirmKillOrphans(context, bloc),
                        orphans: state.orphans,
                      ),
                    LayoutBuilder(
                      builder: (context, constraints) => _Table(
                        compact: constraints.maxWidth < _compactWidth,
                        onKill: (row) => _confirmKill(bloc, context, row),
                        state: state,
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }

  static String _subtitle(ProcessManagerState state) {
    final at = state.lastRefreshedAt;
    if (at == null) return 'What Fluship has running right now.';
    String two(int value) => value.toString().padLeft(2, '0');
    return 'What Fluship has running right now. '
        'Checked at ${two(at.hour)}:${two(at.minute)}:${two(at.second)}.';
  }

  Future<void> _confirmKillOrphans(
    BuildContext context,
    ProcessManagerBloc bloc,
  ) async {
    final confirmed = await AppConfirmDialog.show(
      message:
          'These were left behind by earlier releases and no shell owns '
          'them.',
      title: 'Stop all leftover processes?',
      confirmLabel: 'Stop all',
      context,
    );

    if (confirmed) bloc.add(const ProcessManagerKillAllOrphans());
  }

  Future<void> _confirmKill(
    ProcessManagerBloc bloc,
    BuildContext context,
    ProcessRow row,
  ) async {
    if (row.kind == .orphan) {
      bloc.add(ProcessManagerKillProcess(pid: row.pid));
      return;
    }

    final confirmed = await AppConfirmDialog.show(
      title: 'Stop ${row.displayName}?',
      message: row.kindDescription,
      confirmLabel: 'Stop',
      context,
    );

    if (confirmed) bloc.add(ProcessManagerKillProcess(pid: row.pid));
  }
}

class const _LeftoversBanner({
  required final List<ProcessRow> orphans,
  required final VoidCallback onStopAll,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final warn = ft.colors.warn;
    final count = orphans.length;
    final kb = orphans.fold(0, (sum, row) => sum + (row.memoryKb ?? 0));
    final memory = kb == 0 ? '' : ' and use ${(kb / 1024).round()} MB';

    return Container(
      padding: const .symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: warn.withValues(alpha: 0.12),
        borderRadius: .circular(ft.radius.card),
      ),
      child: Row(
        spacing: 12,
        children: [
          Icon(Icons.warning_amber_rounded, color: warn, size: 18),
          AppText(
            '$count leftover ${count == 1 ? 'process is' : 'processes are'} '
            'still running$memory. Nothing owns them, so they are safe to '
            'stop.',
            color: warn,
          ).expanded(),
          AppButton.danger(onPressed: onStopAll, label: 'Stop all leftovers'),
        ],
      ),
    );
  }
}

class const _Table({
  required final ValueChanged<ProcessRow> onKill,
  required final ProcessManagerState state,
  required final bool compact,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;
    AppText head(String label) =>
        AppText(label, color: colors.textDim, size: .caption, weight: .w600);

    Iterable<Widget> group(String label, List<ProcessRow> rows) => [
      Container(
        padding: const .fromLTRB(18, 10, 18, 6),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.cardBorder)),
          color: colors.hover,
        ),
        child: AppText(
          label.toUpperCase(),
          color: colors.textDim,
          size: .caption,
          weight: .w600,
        ),
      ),
      for (final row in rows)
        ProcessTableRow(onKill: () => onKill(row), compact: compact, row: row),
    ];

    return AppPanel(
      padding: .zero,
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.cardBorder)),
            ),
            child: ProcessColumns(
              process: head('Process'),
              command: head('Command'),
              memory: head('Memory'),
              action: const SizedBox(),
              owner: head('Owner'),
              compact: compact,
            ).padSym(h: 18, v: 9),
          ),
          if (state.loading && state.processes.isEmpty)
            const LinearProgressIndicator(minHeight: 2),
          if (state.processes.isEmpty && !state.loading)
            Column(
              spacing: 4,
              children: [
                const AppText('Nothing is running.', weight: .w600),
                AppText(
                  'Builds and shells show up here while they run.',
                  color: colors.textDim,
                  size: .caption,
                ),
              ],
            ).padSym(v: 40),
          if (state.actives.isNotEmpty) ...group('Running now', state.actives),
          if (state.orphans.isNotEmpty) ...group('Leftovers', state.orphans),
        ],
      ),
    );
  }
}
