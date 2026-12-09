import 'package:fluship/core/app_theme/models/theme.dart';
import 'package:material_ui/material_ui.dart';

import '../models/pipeline_step_view.dart';
import '../bloc/pipeline_bloc.dart';

extension PipelineRunStatusStyle on PipelineRunStatus {
  Color color(ThemePalette palette) => switch (this) {
    .completed => palette.success,
    .cancelled => palette.warn,
    .running => palette.accent,
    .failed => palette.danger,
    .idle => palette.textDim,
  };

  IconData get icon => switch (this) {
    .completed => Icons.check_circle_rounded,
    .cancelled => Icons.cancel_rounded,
    .failed => Icons.error_rounded,
    .running => Icons.autorenew,
    .idle => Icons.info_outline,
  };

  String get label => switch (this) {
    .completed => 'Released',
    .cancelled => 'Cancelled',
    .running => 'Running',
    .failed => 'Failed',
    .idle => 'Ready',
  };

  String get defaultSummary => switch (this) {
    .completed => 'Release finished.',
    .cancelled => 'Release cancelled.',
    .running => 'Releasing…',
    .failed => 'Release failed.',
    .idle => '',
  };
}

extension PipelineStepStatusStyle on PipelineStepStatus {
  /// Still waiting or running.
  bool get isOpen => this == .pending || this == .running;

  Color color(ThemePalette palette) => switch (this) {
    .completed => palette.success,
    .pending => palette.textDim,
    .cancelled => palette.warn,
    .running => palette.accent,
    .failed => palette.danger,
    .skipped => palette.muted,
  };

  IconData get icon => switch (this) {
    .skipped => Icons.skip_next_rounded,
    .cancelled => Icons.cancel_rounded,
    .completed => Icons.check_rounded,
    .pending => Icons.circle_outlined,
    .failed => Icons.close_rounded,
    .running => Icons.autorenew,
  };
}

extension PipelineStateProgress on PipelineState {
  PipelineStepView? get activeStep {
    final index = activeStepIndex;
    if (index == null || index < 0 || index >= steps.length) return null;
    return steps[index];
  }

  /// Where a resumed run starts: the first step that failed or was cut short.
  PipelineStepView? get resumeStep => steps
      .where((step) => step.status == .failed || step.status == .cancelled)
      .firstOrNull;

  /// Share of steps that have finished, from 0 to 1.
  double get progress {
    if (steps.isEmpty) return 0;
    final finished = steps.where((step) => !step.status.isOpen).length;
    return finished / steps.length;
  }

  String get stepProgressLabel {
    final total = steps.length;
    var completed = 0;
    var skipped = 0;
    var cancelled = 0;
    var failed = 0;
    for (final step in steps) {
      switch (step.status) {
        case .completed:
          completed++;
        case .skipped:
          skipped++;
        case .cancelled:
          cancelled++;
        case .failed:
          failed++;
        case .pending || .running:
          break;
      }
    }

    if (isRunning) {
      final current = (activeStepIndex ?? completed) + 1;
      return 'Step $current of $total';
    }

    final parts = <String>[
      if (cancelled > 0) '$cancelled cancelled',
      if (completed > 0) '$completed completed',
      if (skipped > 0) '$skipped skipped',
      if (failed > 0) '$failed failed',
    ];

    if (parts.isEmpty) return '$total steps';
    return '${parts.join(' · ')} of $total';
  }
}
