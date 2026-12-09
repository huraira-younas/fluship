import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:fluship/shared/models/base_config.dart';
import 'package:fluship/shared/app_layout/navigator_cubit.dart';
import 'package:equatable/equatable.dart';

import 'package:fluship/shared/models/release/release_target.dart';

/// Something to fix or know before a release starts.
final class const ReleaseIssue({
  required final String message,
  final bool blocking = false,
  final List<BaseConfig> fix = const [],
  final SettingsTab? settingsTab,
  final String? fixLabel,
}) extends Equatable {
  @override
  List<Object?> get props => [message, blocking, fixLabel, fix, settingsTab];
}

/// What a release will do with the current config, worked out before it runs.
final class const ReleasePlan({
  required final List<CommandStep> steps,
  required final List<ReleaseBuild> builds,
  required final List<ReleaseChannel> channels,
  required final List<ReleaseIssue> issues,
}) extends Equatable {
  static final _version = RegExp(r'^\d+\.\d+\.\d+$');
  static final _buildNumber = RegExp(r'^[1-9]\d*$');

  factory of(ConfigState state) {
    final steps = ConfigPipelineResolver.preview(state);
    final ids = {for (final step in steps) ?step.id};

    final builds = [
      for (final build in ReleaseBuild.values)
        if (ids.contains(build.step)) build,
    ];
    final channels = [
      for (final channel in ReleaseChannel.values)
        if (channel.isActive(state)) channel,
    ];

    return ReleasePlan(
      issues: _issuesFor(state, hasBuilds: builds.isNotEmpty),
      channels: channels,
      builds: builds,
      steps: steps,
    );
  }

  bool get canStart => !issues.any((issue) => issue.blocking);

  /// Whether the release includes the step [id].
  bool runs(PipelineStepId id) => steps.any((step) => step.id == id);

  @override
  List<Object?> get props => [steps, builds, channels, issues];

  /// Digits only: `int.tryParse` also takes `+5` and `0x10`, which would
  /// be written into pubspec.yaml as they are. Play caps it at 2100000000.
  static bool _isBuildNumber(String value) {
    if (!_buildNumber.hasMatch(value)) return false;
    final number = int.tryParse(value);
    return number != null && number <= 2100000000;
  }

  static List<ReleaseIssue> _issuesFor(
    ConfigState state, {
    required bool hasBuilds,
  }) {
    final dist = state.distribution;
    final workspace = state.appInfo.flushipWorkspacePath ?? '';

    return [
      if (state.projectRoot.trim().isEmpty || workspace.trim().isEmpty)
        const ReleaseIssue(
          message: 'Choose the Flutter project and workspace folders.',
          fixLabel: 'Open Settings',
          settingsTab: .project,
          blocking: true,
        ),
      if (!_version.hasMatch(state.version))
        const ReleaseIssue(
          message: 'Use a version like 1.2.3.',
          blocking: true,
        ),
      if (!_isBuildNumber(state.buildNumber))
        const ReleaseIssue(
          message:
              'The build number must be a whole number from 1 to '
              '2100000000.',
          blocking: true,
        ),
      if (!hasBuilds)
        const ReleaseIssue(
          message: 'Pick at least one file to build.',
          blocking: true,
        ),
      if (ReleaseChannel.slack.isConnected(dist) &&
          ReleaseChannel.slack.isOn(dist) &&
          !ReleaseChannel.drive.isActive(state))
        const ReleaseIssue(
          message: 'Slack only posts after a Google Drive upload.',
        ),
      if (ReleaseChannel.play.isActive(state) &&
          dist.playstore?.distribution == .production)
        const ReleaseIssue(
          message: 'Google Play is set to Production. Users get this build.',
        ),
    ];
  }
}
