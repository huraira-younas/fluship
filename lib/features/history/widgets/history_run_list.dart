import 'package:fluship/features/pipeline/widgets/pipeline_status_style.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/models/history/run_record.dart';
import 'package:fluship/features/file_manager/routes.dart';
import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../models/run_record_view.dart';
import '../bloc/history_bloc.dart';

/// Every saved run of the project, newest first.
class const HistoryRunList({
  required final HistoryState state,
  final VoidCallback? onOpen,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final selected = state.selected?.id;

    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Row(
          spacing: ft.spacing.sm,
          children: [
            Column(
              crossAxisAlignment: .start,
              spacing: 2,
              children: [
                const AppText.headline('History', weight: .w700),
                AppText(
                  '${state.runs.length} '
                  '${state.runs.length == 1 ? 'release' : 'releases'}',
                  color: ft.colors.textDim,
                  variant: .custom,
                  size: .caption,
                ),
              ],
            ).expanded(),
            const AppButton.ghost(
              leading: Icon(Icons.folder_open_rounded, size: 16),
              onPressed: FileManagerRoutes.openFileManager,
              label: 'All files',
              size: .sm,
            ),
          ],
        ).padAll(ft.spacing.lg),
        ListView.separated(
          padding: .fromLTRB(ft.spacing.md, 0, ft.spacing.md, ft.spacing.lg),
          separatorBuilder: (_, _) => const SizedBox(height: 4),
          itemCount: state.runs.length,
          itemBuilder: (context, index) {
            final run = state.runs[index];
            return _RunTile(
              onTap: () {
                context.read<HistoryBloc>().add(SelectRun(run.id));
                onOpen?.call();
              },
              selected: onOpen == null && run.id == selected,
              run: run,
            );
          },
        ).expanded(),
      ],
    );
  }
}

class const _RunTile({
  required final VoidCallback onTap,
  required final bool selected,
  required final RunRecord run,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;
    final statusColor = run.status.color(colors);

    final details = [
      PipelineUtils.formatPipelineDuration(run.elapsed),
      if (run.builds.isNotEmpty)
        run.builds.map((build) => build.label).join(', '),
      if (run.shippedTo.isNotEmpty)
        run.shippedTo.map((channel) => channel.abbr).join(' '),
    ];

    return Material(
      color: selected
          ? colors.accent.withValues(alpha: 0.12)
          : Colors.transparent,
      borderRadius: .circular(ft.radius.input),
      child: InkWell(
        borderRadius: .circular(ft.radius.input),
        onTap: onTap,
        child: Row(
          crossAxisAlignment: .start,
          spacing: 10,
          children: [
            Icon(run.status.icon, color: statusColor, size: 18).padOnly(t: 2),
            Column(
              crossAxisAlignment: .start,
              spacing: 2,
              children: [
                Row(
                  children: [
                    AppText(run.label, weight: .w600).expanded(),
                    AppText(
                      run.startedLabel,
                      color: colors.textDim,
                      variant: .custom,
                      size: .caption,
                    ),
                  ],
                ),
                AppText(
                  details.join(' · '),
                  color: colors.textDim,
                  overflow: .ellipsis,
                  variant: .custom,
                  size: .caption,
                  maxLines: 1,
                ),
              ],
            ).expanded(),
          ],
        ).padAll(10),
      ),
    );
  }
}
