import 'package:fluship/features/pipeline/widgets/pipeline_status_style.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/extensions/date_extensions.dart';
import 'package:fluship/shared/models/history/run_record.dart';
import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:fluship/shared/widgets/app_panel.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/history_bloc.dart';

/// Runs as a table: release, when it started, how long it took, result.
class const HistoryRunTable({
  required final List<RunRecord> runs,
  required final String? selectedId,
  required final bool compact,
  final VoidCallback? onOpen,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;
    AppText head(String label) =>
        AppText(label, color: colors.textDim, size: .caption, weight: .w600);

    return AppPanel(
      padding: .zero,
      child: Column(
        crossAxisAlignment: .stretch,
        mainAxisSize: .min,
        children: [
          _Columns(
            compact: compact,
            release: head('Release'),
            started: head('Started'),
            duration: head('Duration'),
            result: head('Result'),
          ).padSym(h: 16, v: 9),
          Divider(height: 1, color: colors.cardBorder),
          if (runs.isEmpty)
            Column(
              spacing: 4,
              children: [
                const AppText('No releases match.', weight: .w600),
                AppText(
                  'Try another filter or search.',
                  color: colors.textDim,
                  size: .caption,
                ),
              ],
            ).padSym(v: 48)
          else
            ListView.builder(
              itemCount: runs.length,
              itemBuilder: (context, index) {
                final run = runs[index];
                return _RunRow(
                  onTap: () {
                    context.read<HistoryBloc>().add(SelectRun(run.id));
                    onOpen?.call();
                  },
                  selected: run.id == selectedId,
                  compact: compact,
                  run: run,
                );
              },
            ).flexible(),
        ],
      ),
    );
  }
}

class const _Columns({
  required final Widget release,
  required final Widget started,
  required final Widget duration,
  required final Widget result,
  required final bool compact,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 12,
      children: [
        release.expanded(flex: 13),
        if (!compact) ...[
          started.expanded(flex: 10),
          SizedBox(width: 80, child: duration),
        ],
        result.expanded(flex: 14),
      ],
    );
  }
}

class const _RunRow({
  required final VoidCallback onTap,
  required final bool selected,
  required final bool compact,
  required final RunRecord run,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;
    final color = run.status.color(colors);

    return Material(
      color: selected
          ? colors.accent.withValues(alpha: 0.13)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.cardBorder)),
          ),
          child: _Columns(
            compact: compact,
            release: Row(
              spacing: 10,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(color: color, shape: .circle),
                ),
                Column(
                  crossAxisAlignment: .start,
                  children: [
                    AppText(run.label, weight: .w600, maxLines: 1),
                    AppText(
                      run.branch,
                      color: colors.textDim,
                      overflow: .ellipsis,
                      variant: .code,
                      size: .caption,
                      maxLines: 1,
                    ),
                  ],
                ).expanded(),
              ],
            ),
            started: AppText(run.startedAt.ago(), color: colors.textDim),
            duration: AppText(
              PipelineUtils.formatPipelineDuration(run.elapsed),
              color: colors.textDim,
              variant: .code,
            ),
            result: AppText(
              run.summary.isEmpty ? run.status.label : run.summary,
              color: run.status == .failed ? colors.danger : colors.textDim,
              overflow: .ellipsis,
              maxLines: 1,
            ),
          ).padSym(h: 16, v: 11),
        ),
      ),
    );
  }
}
