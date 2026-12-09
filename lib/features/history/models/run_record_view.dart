import 'package:fluship/features/pipeline/models/pipeline_step_view.dart';
import 'package:fluship/shared/models/release/release_target.dart';
import 'package:fluship/features/console/models/console_line.dart';
import 'package:fluship/shared/models/history/run_record.dart';
import 'package:intl/intl.dart';

/// What the History screen shows about a run.
extension RunRecordView on RunRecord {
  static final _sameYear = DateFormat('EEE, MMM d · HH:mm');
  static final _otherYear = DateFormat('MMM d, y · HH:mm');

  /// Files this run built, by type.
  List<ReleaseBuild> get builds => [
    for (final build in ReleaseBuild.values)
      if (artifacts.any((path) => path.endsWith(build.extension))) build,
  ];

  /// Channels this run sent to without an error.
  List<ReleaseChannel> get shippedTo => [
    for (final channel in ReleaseChannel.values)
      if (steps.any(
        (step) => step.id == channel.step && step.status == .completed,
      ))
        channel,
  ];

  String get startedLabel {
    final format = startedAt.year == DateTime.now().year
        ? _sameYear
        : _otherYear;
    return format.format(startedAt);
  }

  List<PipelineStepView> get stepViews => [
    for (final step in steps) step.toView(),
  ];

  /// The lines of [log] written by step [index].
  List<ConsoleLine> stepLog(List<ConsoleLine> log, int index) {
    final RunStepRecord(:logStart, :logEnd) = steps[index];
    if (logStart == null || logEnd == null || logEnd > log.length) {
      return const [];
    }
    return log.sublist(logStart, logEnd);
  }
}
