import 'package:fluship/features/pipeline/widgets/pipeline_status_style.dart';
import 'package:fluship/features/console/widgets/console_output.dart';
import 'package:fluship/features/pipeline/widgets/pipeline_elapsed.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/features/pipeline/bloc/pipeline_bloc.dart';
import 'package:fluship/features/console/bloc/console_bloc.dart';
import 'package:fluship/shared/widgets/app_confirm_dialog.dart';
import 'package:fluship/shared/app_layout/navigator_cubit.dart';
import 'package:fluship/shared/widgets/app_status_pill.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_panel.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fluship/features/pipeline/widgets/pipeline_timeline.dart';

/// A release in progress, or the result of the last one.
class const ReleaseLiveView({super.key}) extends StatelessWidget {
  static const _wideWidth = 1000.0;

  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;

    return BlocBuilder<PipelineBloc, PipelineState>(
      builder: (context, state) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final banner = _Banner(state: state);
            PipelineTimeline timeline({bool scrollable = true}) =>
                PipelineTimeline(
                  onRemovePending: state.isRunning
                      ? (index) => context.read<PipelineBloc>().add(
                          RemovePipelineStep(index),
                        )
                      : null,
                  activeIndex: state.activeStepIndex,
                  scrollable: scrollable,
                  steps: state.steps,
                );
            const log = _LiveLog();

            if (constraints.maxWidth < _wideWidth) {
              return ListView(
                padding: .all(ft.spacing.lg),
                children: [
                  banner,
                  SizedBox(height: ft.spacing.md),
                  timeline(scrollable: false),
                  SizedBox(height: ft.spacing.md),
                  const SizedBox(height: 420, child: log),
                ],
              );
            }

            return Column(
              crossAxisAlignment: .stretch,
              spacing: ft.spacing.md,
              children: [
                banner,
                Row(
                  crossAxisAlignment: .stretch,
                  spacing: ft.spacing.md,
                  children: [
                    timeline().expanded(flex: 5),
                    log.expanded(flex: 6),
                  ],
                ).expanded(),
              ],
            ).padAll(ft.spacing.lg);
          },
        );
      },
    );
  }
}

class const _Banner({required final PipelineState state})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;
    final status = state.runStatus;
    final color = status.color(colors);
    final upload = state.isRunning ? state.activeStep?.upload : null;
    final bloc = context.read<PipelineBloc>();

    Future<void> cancel() async {
      final confirmed = await AppConfirmDialog.show(
        message:
            'The step that is running stops now and the rest are skipped. '
            'Files already uploaded stay where they are.',
        title: 'Cancel this release?',
        confirmLabel: 'Cancel release',
        cancelLabel: 'Keep going',
        context,
      );
      if (confirmed) bloc.add(const CancelPipeline());
    }

    return AppPanel(
      borderColor: color.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: ft.spacing.md,
        children: [
          Wrap(
            crossAxisAlignment: .center,
            alignment: .spaceBetween,
            runSpacing: ft.spacing.md,
            spacing: ft.spacing.md,
            children: [
              Row(
                mainAxisSize: .min,
                spacing: ft.spacing.md,
                children: [
                  AppStatusPill(
                    leading: Icon(status.icon, size: 14, color: color),
                    label: status.name.toUpperCase(),
                    color: color,
                  ),
                  Column(
                    crossAxisAlignment: .start,
                    spacing: 2,
                    children: [
                      AppText.title(
                        state.summaryMessage.isEmpty
                            ? status.defaultSummary
                            : state.summaryMessage,
                        weight: .w700,
                      ),
                      AppText(
                        upload?.panelLabel ?? state.stepProgressLabel,
                        color: colors.textDim,
                        variant: .custom,
                        size: .caption,
                      ),
                    ],
                  ).flexible(),
                ],
              ),
              Row(
                mainAxisSize: .min,
                spacing: ft.spacing.sm,
                children: [
                  if (state.startedAt case final startedAt?)
                    PipelineTotalElapsed(
                      finishedAt: state.finishedAt,
                      isRunning: state.isRunning,
                      startedAt: startedAt,
                    ),
                  if (state.isRunning)
                    AppButton.danger(
                      onPressed: cancel,
                      label: 'Cancel',
                      size: .sm,
                    )
                  else ...[
                    if (state.canResume)
                      Tooltip(
                        message: 'Keeps the finished steps and runs the rest.',
                        child: AppButton.primary(
                          onPressed: () =>
                              bloc.add(const RunPipeline(resume: true)),
                          label: 'Resume',
                          size: .sm,
                        ),
                      ),
                    AppButton.secondary(
                      onPressed: () => bloc.add(const RunPipeline()),
                      label: 'Run again',
                      size: .sm,
                    ),
                    AppButton.primary(
                      onPressed: () => bloc.add(const DismissPipelinePanel()),
                      label: 'New release',
                      size: .sm,
                    ),
                  ],
                ],
              ),
            ],
          ),
          LinearProgressIndicator(
            backgroundColor: colors.cardBorder,
            borderRadius: .circular(4),
            value: state.progress,
            minHeight: 6,
            color: color,
          ),
        ],
      ),
    );
  }
}

class const _LiveLog() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;

    return ConsoleOutput(
      radius: .circular(ft.radius.card),
      sessionId: pipelineConsoleSessionId,
      title: 'Live log',
      actions: [
        AppButton.ghost(
          onPressed: () {
            context.read<ConsoleBloc>().add(
              const SelectSession(sessionId: pipelineConsoleSessionId),
            );
            context.read<NavigatorCubit>().navigate(.terminal);
          },
          label: 'Open in Terminal',
          size: .sm,
        ),
      ],
    );
  }
}
