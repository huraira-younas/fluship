import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_panel.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

import '../models/pipeline_step_view.dart';
import '../models/pipeline_phase.dart';
import 'pipeline_step_row.dart';

/// Steps grouped by release phase.
///
/// With [detailFor], a tap on a step opens what it returns under the row,
/// such as that step's log.
class const PipelineTimeline({
  required final List<PipelineStepView> steps,
  final Widget Function(int index)? detailFor,
  final ValueChanged<int>? onRemovePending,
  final bool scrollable = true,
  final int? activeIndex,
  super.key,
}) extends StatefulWidget {
  @override
  State<PipelineTimeline> createState() => _PipelineTimelineState();
}

class _PipelineTimelineState extends State<PipelineTimeline> {
  final _open = <int>{};

  @override
  void didUpdateWidget(covariant PipelineTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.steps, widget.steps) &&
        oldWidget.steps.length != widget.steps.length) {
      _open.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final PipelineTimeline(:detailFor, :onRemovePending, :activeIndex) = widget;

    final children = [
      for (final (:phase, :steps) in PipelinePhase.group(widget.steps)) ...[
        AppText(
          phase.label,
          color: ft.colors.textDim,
          variant: .custom,
          size: .caption,
          weight: .w600,
        ).padOnly(t: ft.spacing.sm),
        for (final (index, step) in steps)
          Column(
            crossAxisAlignment: .stretch,
            spacing: ft.spacing.sm,
            children: [
              GestureDetector(
                behavior: .opaque,
                onTap: detailFor == null
                    ? null
                    : () => setState(
                        () => _open.contains(index)
                            ? _open.remove(index)
                            : _open.add(index),
                      ),
                child: PipelineStepRow(
                  onRemove: onRemovePending != null && step.status == .pending
                      ? () => onRemovePending(index)
                      : null,
                  isActive: activeIndex == index,
                  index: index,
                  step: step,
                ),
              ),
              if (detailFor != null && _open.contains(index)) detailFor(index),
            ],
          ),
      ],
    ];

    return AppPanel(
      padding: .all(ft.spacing.md),
      child: widget.scrollable
          ? ListView.separated(
              separatorBuilder: (_, _) => SizedBox(height: ft.spacing.sm),
              itemBuilder: (_, index) => children[index],
              itemCount: children.length,
            )
          : Column(
              crossAxisAlignment: .stretch,
              spacing: ft.spacing.sm,
              children: children,
            ),
    );
  }
}
