import 'package:fluship/features/pipeline/models/pipeline_step_view.dart';
import 'package:fluship/services/pipeline/resolver/pipeline_step_id.dart';
import 'package:fluship/core/json_parser/exports.dart';
import 'package:equatable/equatable.dart';

/// One step of a finished run, with the lines of the run log it wrote.
final class const RunStepRecord({
  required final PipelineStepStatus status,
  required final String name,
  final String description = '',
  final String? errorMessage,
  final PipelineStepId? id,
  final Duration? elapsed,

  /// Lines `[logStart, logEnd)` of the run log belong to this step.
  final int? logStart,
  final int? logEnd,
}) extends Equatable {
  factory fromView(PipelineStepView view, {({int start, int end})? log}) =>
      RunStepRecord(
        errorMessage: view.errorMessage,
        description: view.description,
        elapsed: view.elapsed,
        status: view.status,
        logStart: log?.start,
        logEnd: log?.end,
        name: view.name,
        id: view.id,
      );

  factory fromJson(Map<String, dynamic> json) {
    final data = json.at<RunStepRecord>();
    final elapsedMs = data.parse<int?>('elapsedMs');

    return RunStepRecord(
      status:
          PipelineStepStatus.values.asNameMap()[data.parse<String>('status')] ??
          .skipped,
      id: PipelineStepId.values.asNameMap()[data.parse<String?>('id')],
      elapsed: elapsedMs == null ? null : Duration(milliseconds: elapsedMs),
      description: data.parse<String>('description', defaultValue: ''),
      errorMessage: data.parse<String?>('errorMessage'),
      logStart: data.parse<int?>('logStart'),
      logEnd: data.parse<int?>('logEnd'),
      name: data.parse<String>('name'),
    );
  }

  bool get hasLog => logStart != null && logEnd != null;

  PipelineStepView toView() => PipelineStepView(
    description: description,
    errorMessage: errorMessage,
    elapsed: elapsed,
    status: status,
    name: name,
    id: id,
  );

  Map<String, dynamic> toJson() => {
    'elapsedMs': elapsed?.inMilliseconds,
    'errorMessage': errorMessage,
    'description': description,
    'status': status.name,
    'logStart': logStart,
    'logEnd': logEnd,
    'id': id?.name,
    'name': name,
  };

  @override
  List<Object?> get props => [
    errorMessage,
    description,
    logStart,
    elapsed,
    logEnd,
    status,
    name,
    id,
  ];
}

/// A finished release, kept so its files can be found and shared again.
final class const RunRecord({
  required final List<RunStepRecord> steps,
  required final PipelineRunStatus status,
  required final String buildNumber,
  required final DateTime finishedAt,
  required final DateTime startedAt,
  required final String summary,
  required final String version,
  required final String appName,
  required final String project,
  required final String branch,
  required final String id,
  final List<({String label, String url})> links = const [],
  final List<String> artifacts = const [],
  final String? releaseNotes,
  final String? artifactsDir,
}) extends Equatable {
  factory fromJson(Map<String, dynamic> json) {
    final data = json.at<RunRecord>();

    return RunRecord(
      status:
          PipelineRunStatus.values.asNameMap()[data.parse<String>('status')] ??
          .failed,
      artifacts: data.parse<List<String>>(
        defaultValue: jsonEmptyStringList,
        'artifacts',
      ),
      links: data.list(
        'links',
        (link) => (
          label: link.at<RunRecord>().parse<String>('label'),
          url: link.at<RunRecord>().parse<String>('url'),
        ),
      ),
      steps: data.list('steps', RunStepRecord.fromJson),
      finishedAt: data.parse<DateTime>('finishedAt'),
      startedAt: data.parse<DateTime>('startedAt'),
      releaseNotes: data.parse<String?>('releaseNotes'),
      artifactsDir: data.parse<String?>('artifactsDir'),
      buildNumber: data.parse<String>('buildNumber'),
      summary: data.parse<String>('summary', defaultValue: ''),
      branch: data.parse<String>('branch', defaultValue: ''),
      version: data.parse<String>('version'),
      appName: data.parse<String>('appName'),
      project: data.parse<String>('project'),
      id: data.parse<String>('id'),
    );
  }

  Duration get elapsed => finishedAt.difference(startedAt);

  bool get succeeded => status == .completed;

  String get label => 'v$version ($buildNumber)';

  Map<String, dynamic> toJson() => {
    'links': [
      for (final (:label, :url) in links) {'label': label, 'url': url},
    ],
    'steps': [for (final step in steps) step.toJson()],
    'finishedAt': finishedAt.toIso8601String(),
    'startedAt': startedAt.toIso8601String(),
    'artifactsDir': artifactsDir,
    'releaseNotes': releaseNotes,
    'buildNumber': buildNumber,
    'status': status.name,
    'artifacts': artifacts,
    'version': version,
    'appName': appName,
    'project': project,
    'summary': summary,
    'branch': branch,
    'id': id,
  };

  @override
  List<Object?> get props => [
    releaseNotes,
    artifactsDir,
    buildNumber,
    finishedAt,
    artifacts,
    startedAt,
    version,
    appName,
    project,
    summary,
    status,
    branch,
    steps,
    links,
    id,
  ];
}
