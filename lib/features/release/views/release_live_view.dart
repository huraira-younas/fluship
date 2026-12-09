import 'package:fluship/features/pipeline/widgets/pipeline_status_style.dart';
import 'package:fluship/features/console/widgets/console_output.dart';
import 'package:fluship/features/pipeline/widgets/pipeline_elapsed.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/features/pipeline/bloc/pipeline_bloc.dart';
import 'package:fluship/features/console/bloc/console_bloc.dart';
import 'package:fluship/features/console/widgets/terminal_chrome.dart';
import 'package:fluship/features/pipeline/widgets/cancel_release.dart';
import 'package:fluship/core/app_theme/terminal_colors.dart';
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
  static const _stepsWidth = 360.0;
  static const _maxWidth = 1280.0;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PipelineBloc, PipelineState>(
      builder: (context, state) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= _wideWidth;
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
            final log = _StepLog(state: state);

            if (!wide) {
              return ListView(
                padding: const .fromLTRB(16, 18, 16, 24),
                children: [
                  banner,
                  const SizedBox(height: 20),
                  timeline(scrollable: false),
                  const SizedBox(height: 20),
                  SizedBox(height: 420, child: log),
                ],
              );
            }

            return ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxWidth),
              child: Column(
                crossAxisAlignment: .stretch,
                spacing: 20,
                children: [
                  banner,
                  Row(
                    crossAxisAlignment: .stretch,
                    spacing: 20,
                    children: [
                      SizedBox(width: _stepsWidth, child: timeline()),
                      log.expanded(),
                    ],
                  ).expanded(),
                ],
              ),
            ).align(align: .topCenter).padSym(h: 32, v: 26);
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
    final resumeFrom = state.canResume ? state.resumeStep : null;

    return AppPanel(
      padding: const .symmetric(horizontal: 22, vertical: 20),
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: 14,
        children: [
          Wrap(
            crossAxisAlignment: .center,
            alignment: .spaceBetween,
            runSpacing: 14,
            spacing: 14,
            children: [
              Column(
                crossAxisAlignment: .start,
                mainAxisSize: .min,
                spacing: 8,
                children: [
                  // A Wrap, so a long upload label moves under the pill
                  // instead of overflowing a narrow window.
                  Wrap(
                    crossAxisAlignment: .center,
                    runSpacing: 6,
                    spacing: 10,
                    children: [
                      AppStatusPill(
                        leading: Icon(status.icon, size: 13, color: color),
                        label: status.label,
                        color: color,
                      ),
                      AppText(
                        upload?.panelLabel ?? state.stepProgressLabel,
                        color: colors.textDim,
                        size: .caption,
                      ),
                    ],
                  ),
                  AppText.headline(
                    state.summaryMessage.isEmpty
                        ? status.defaultSummary
                        : state.summaryMessage,
                    weight: .w700,
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (state.isRunning)
                    AppButton.outline(
                      leading: const Icon(Icons.stop_rounded, size: 16),
                      onPressed: () => cancelRelease(context),
                      label: 'Cancel release',
                    )
                  else ...[
                    if (resumeFrom != null)
                      AppButton.primary(
                        leading: const Icon(Icons.replay_rounded, size: 16),
                        onPressed: () =>
                            bloc.add(const RunPipeline(resume: true)),
                        label: 'Resume from ${resumeFrom.name}',
                      ),
                    AppButton.secondary(
                      onPressed: () =>
                          context.read<NavigatorCubit>().navigate(.history),
                      label: 'View in History',
                    ),
                    AppButton.secondary(
                      onPressed: () => bloc.add(const RunPipeline()),
                      label: 'Run again',
                    ),
                    AppButton(
                      onPressed: () => bloc.add(const DismissPipelinePanel()),
                      variant: resumeFrom == null ? .primary : .secondary,
                      label: 'New release',
                    ),
                  ],
                ],
              ),
            ],
          ),
          Row(
            spacing: 12,
            children: [
              LinearProgressIndicator(
                backgroundColor: colors.hover,
                borderRadius: .circular(3),
                value: state.progress,
                minHeight: 6,
                color: color,
              ).expanded(),
              if (state.startedAt case final startedAt?)
                PipelineTotalElapsed(
                  finishedAt: state.finishedAt,
                  isRunning: state.isRunning,
                  startedAt: startedAt,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The live log, titled with the step that is running.
class const _StepLog({required final PipelineState state})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final failed = state.steps
        .where((step) => step.status == .failed && step.errorMessage != null)
        .firstOrNull;

    return TerminalPanel(
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          TerminalBar(
            children: [
              AppText(
                state.activeStep?.name ?? failed?.name ?? 'Release log',
                color: TerminalColors.bright,
                overflow: .ellipsis,
                weight: .w600,
                maxLines: 1,
              ).expanded(),
              TerminalButton(
                onPressed: () {
                  context.read<ConsoleBloc>().add(
                    const SelectSession(sessionId: pipelineConsoleSessionId),
                  );
                  context.read<NavigatorCubit>().navigate(.terminal);
                },
                label: 'Full log',
              ),
            ],
          ),
          if (failed?.errorMessage case final message?)
            Container(
              margin: const .fromLTRB(14, 12, 14, 0),
              padding: const .all(12),
              decoration: BoxDecoration(
                color: TerminalColors.errBg,
                borderRadius: .circular(8),
              ),
              child: AppText(
                message,
                color: TerminalColors.errText,
                size: .caption,
              ),
            ),
          const ConsoleOutput(sessionId: pipelineConsoleSessionId).expanded(),
        ],
      ),
    );
  }
}
