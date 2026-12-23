import 'pipeline_step_view.dart';

import 'package:fluship/services/pipeline/pipeline.dart';

/// Timeline group a pipeline step belongs to.
enum PipelinePhase(final String label) {
  prepare('Prepare'),
  android('Build Android'),
  ios('Build iOS'),
  git('Commit and push'),
  ship('Ship'),
  finish('Finish'),
  notify('Tell the team');

  static PipelinePhase of(PipelineStepId? id) => switch (id) {
    .collectAab || .collectApk || .buildAab || .buildApk => android,
    .swiftPackages || .collectIpa || .buildIpa => ios,
    .postCommit || .postPush || .postTag => git,
    .distAppStore || .distDrive || .distPlay => ship,
    .openOutputs || .power => finish,
    .whatsapp || .report => notify,
    .bumpVersion ||
    .pubUpgrade ||
    .preCommit ||
    .prePull ||
    .pubGet ||
    .clean ||
    null => prepare,
  };

  /// [steps] grouped by phase in run order, each with its run index.
  static List<({PipelinePhase phase, List<(int, PipelineStepView)> steps})>
  group(List<PipelineStepView> steps) {
    final byPhase = <PipelinePhase, List<(int, PipelineStepView)>>{};
    for (final (index, step) in steps.indexed) {
      (byPhase[of(step.id)] ??= []).add((index, step));
    }
    return [
      for (final phase in values)
        if (byPhase[phase] case final grouped?) (phase: phase, steps: grouped),
    ];
  }
}
