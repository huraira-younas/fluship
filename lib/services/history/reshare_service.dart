import 'dart:io' show File;

import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/shared/models/history/run_record.dart';

import '../pipeline/resolver/distribution_step_kind.dart';
import '../distribution/distribution.dart';

/// Sends the files of a finished run again, without building anything.
final class const ReshareService(
  final Map<DistributionStepKind, DistributionHandler> _handlers,
) {
  /// Built files of [record] that are still on disk.
  static Future<List<String>> availableArtifacts(RunRecord record) async => [
    for (final path in record.artifacts)
      if (await File(path).exists()) path,
  ];

  Future<DistributionResult> send({
    required DistributionConfigModel config,
    required DistributionStepKind kind,
    required DistributionLogger logger,
    required ReportHtmlTheme emailTheme,
    required RunRecord record,
    void Function(PipelineUploadProgress progress)? onUploadProgress,
    String logFilePath = '',
  }) async {
    final handler = _handlers[kind];
    if (handler == null) {
      return DistributionResult.skipped('${kind.command} is not available.');
    }

    final artifacts = await availableArtifacts(record);
    return handler.run(
      DistributionContext(
        onUploadProgress: onUploadProgress,
        emailTheme: emailTheme,
        logger: logger,
        config: config,
        snapshot: PipelineRunSnapshot(
          platforms: DistributionPlatforms.fromArtifacts(artifacts),
          steps: [for (final step in record.steps) step.toView()],
          links: {for (final (:label, :url) in record.links) label: url},
          artifactsDir: record.artifactsDir ?? '',
          buildNumber: record.buildNumber,
          finishedAt: record.finishedAt,
          totalElapsed: record.elapsed,
          collectedArtifacts: artifacts,
          startedAt: record.startedAt,
          logFilePath: logFilePath,
          version: record.version,
          appName: record.appName,
          runStatus: record.status,
        ),
      ),
    );
  }
}
