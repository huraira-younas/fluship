import 'package:fluship/services/distribution/contracts/distribution_handler.dart';
import 'package:fluship/services/distribution/contracts/distribution_context.dart';
import 'package:fluship/services/distribution/models/distribution_result.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';

import '../artifacts/pipeline_run_artifacts.dart';
import 'distribution_step_kind.dart';
import 'step_resolvers.dart';
import 'command_step.dart';

abstract final class ConfigPipelineResolver {
  /// The steps [state] would run, for showing the plan before a release.
  /// Nothing in the returned steps may be executed.
  static List<CommandStep> preview(ConfigState state) => resolve(
    handlers: {
      for (final kind in DistributionStepKind.values)
        kind: const _PreviewHandler(),
    },
    artifacts: PipelineRunArtifacts(startedAt: DateTime.now()),
    reportContextProvider: _noContext,
    contextProvider: _noContext,
    state,
  );

  static Future<DistributionContext> _noContext() =>
      throw StateError('Preview steps do not run.');

  static List<CommandStep> resolve(
    ConfigState state, {
    required Future<DistributionContext> Function() reportContextProvider,
    required Map<DistributionStepKind, DistributionHandler> handlers,
    required Future<DistributionContext> Function() contextProvider,
    required PipelineRunArtifacts artifacts,
  }) {
    final builds = [
      ...resolveAndroid(state, artifacts: artifacts),
      ...resolveIos(state, artifacts: artifacts),
    ];

    return [
      //! Pipeline Steps In Order Of Execution
      ...resolveAppInfo(state),
      ...resolvePreGit(state),
      ...resolveCommonCmd(state),
      ...builds,
      ...resolvePostGit(state),
      ...resolveDistribution(
        built: {for (final step in builds) ?step.id},
        contextProvider: contextProvider,
        handlers: handlers,
        state,
      ),
      ...resolvePostBuild(state, artifacts: artifacts),
      ...resolveReport(
        contextProvider: reportContextProvider,
        handlers: handlers,
        state,
      ),
      // Last, so the summary carries every other step's outcome and the links
      // the uploads published.
      ...resolveWhatsApp(
        contextProvider: reportContextProvider,
        handlers: handlers,
        state,
      ),
    ];
  }
}

final class const _PreviewHandler() implements DistributionHandler {
  @override
  String get name => 'preview';

  @override
  Future<DistributionResult> run(DistributionContext context) =>
      throw StateError('Preview steps do not run.');
}
