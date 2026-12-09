import 'package:fluship/services/signing/android_signing_service.dart';
import 'package:fluship/shared/models/release/release_target.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/services/history/run_history_store.dart';
import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:path/path.dart' as p;

import 'dart:io' show File, Process, ProcessResult;
import 'dart:async' show TimeoutException;

enum PreflightLevel { ok, warn, fail }

/// One thing checked on this machine before a release starts.
final class const PreflightCheck({
  required final PreflightLevel level,
  required final String label,
  final String detail = '',
});

typedef GitRunner = Future<ProcessResult> Function(
  List<String> args,
  String workingDirectory,
);

/// Checks what the release plan cannot see from the config alone: files on
/// disk, the git checkout, Android signing and earlier releases.
final class PreflightService({
  required final RunHistoryStore _history,
  required final AndroidSigningService _signing,
  final GitRunner? git,
}) {
  static const _gitSteps = {
    PipelineStepId.preCommit,
    PipelineStepId.prePull,
    PipelineStepId.postCommit,
    PipelineStepId.postPush,
    PipelineStepId.postTag,
  };

  final GitRunner _git = git ?? _runGit;

  static Future<ProcessResult> _runGit(List<String> args, String dir) =>
      Process.run(
        'git',
        args,
        workingDirectory: dir,
      ).timeout(const Duration(seconds: 20));

  Future<List<PreflightCheck>> run(
    ConfigState state, {
    required List<ReleaseChannel> channels,
    required List<ReleaseBuild> builds,
    required List<CommandStep> steps,
  }) async {
    final root = state.projectRoot;
    if (!await File(p.join(root, 'pubspec.yaml')).exists()) {
      return [
        PreflightCheck(
          detail: 'No pubspec.yaml in $root.',
          label: 'Flutter project',
          level: .fail,
        ),
      ];
    }

    final usesGit = steps.any((step) => _gitSteps.contains(step.id));
    final android = builds.any((b) => b != .ipa);

    return [
      ...await _gitChecks(state, required: usesGit),
      if (android)
        await _signingCheck(root, play: channels.contains(ReleaseChannel.play)),
      ..._credentialChecks(state, channels),
      ?await _buildNumberCheck(state, channels),
    ];
  }

  Future<List<PreflightCheck>> _gitChecks(
    ConfigState state, {
    required bool required,
  }) async {
    final root = state.projectRoot;
    final ProcessResult branch;
    final ProcessResult status;
    try {
      branch = await _git(['rev-parse', '--abbrev-ref', 'HEAD'], root);
      status = await _git(['status', '--porcelain'], root);
    } on Exception catch (e) {
      // git missing from PATH, or a git call that never returns.
      return [
        PreflightCheck(
          detail: e is TimeoutException
              ? 'git did not answer in time.'
              : 'git could not run. Is it installed and on PATH?',
          level: required ? .fail : .warn,
          label: 'Git',
        ),
      ];
    }
    if (branch.exitCode != 0) {
      return [
        if (required)
          const PreflightCheck(
            detail:
                'The release has git steps, but the project has no git '
                'repository.',
            label: 'Git',
            level: .fail,
          ),
      ];
    }

    final current = '${branch.stdout}'.trim();
    final changed = '${status.stdout}'
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .length;

    return [
      if (current == state.gitBranch)
        PreflightCheck(label: 'Git branch', detail: current, level: .ok)
      else
        PreflightCheck(
          detail:
              'You are on $current, but the release pulls and pushes '
              '${state.gitBranch}.',
          label: 'Git branch',
          level: required ? .fail : .warn,
        ),
      if (changed > 0)
        PreflightCheck(
          detail:
              '$changed uncommitted ${changed == 1 ? 'file is' : 'files '
                        'are'} built into this release.',
          label: 'Uncommitted changes',
          level: .warn,
        ),
    ];
  }

  Future<PreflightCheck> _signingCheck(
    String root, {
    required bool play,
  }) async {
    final signing = await _signing.inspect(root);
    if (signing.isReady) {
      return PreflightCheck(
        detail: 'Signed with "${signing.keyAlias}".',
        label: 'Android signing',
        level: .ok,
      );
    }
    return PreflightCheck(
      detail: play
          ? 'Google Play rejects builds signed with the debug key. Set up '
                'signing in Settings › Signing.'
          : 'Release builds use the debug key. Set up signing in Settings.',
      level: play ? .fail : .warn,
      label: 'Android signing',
    );
  }

  List<PreflightCheck> _credentialChecks(
    ConfigState state,
    List<ReleaseChannel> channels,
  ) {
    final dist = state.distribution;
    final files = <(ReleaseChannel, String, String?)>[
      (.play, 'service account JSON', dist.playstore?.saJsonPath),
      (.testFlight, 'API key (.p8)', dist.appstore?.apiKeyPath),
      (.drive, 'OAuth client JSON', dist.driveConfig?.oauthJson),
      (.drive, 'token JSON', dist.driveConfig?.tokenJson),
    ];

    return [
      for (final (channel, what, path) in files)
        if (channels.contains(channel) &&
            path != null &&
            !File(path).existsSync())
          PreflightCheck(
            detail: '$what not found at $path.',
            label: channel.label,
            level: .fail,
          ),
    ];
  }

  Future<PreflightCheck?> _buildNumberCheck(
    ConfigState state,
    List<ReleaseChannel> channels,
  ) async {
    final project = state.activeProject;
    if (project == null) return null;

    final runs = await _history.list(project);
    final shipped = runs.where(
      (run) => run.succeeded && run.buildNumber == state.buildNumber,
    );
    if (shipped.isEmpty) return null;

    final stores =
        channels.contains(ReleaseChannel.play) ||
        channels.contains(ReleaseChannel.testFlight);
    return PreflightCheck(
      detail:
          'Build ${state.buildNumber} already shipped as '
          '${shipped.first.label}. ${stores ? 'Stores reject a build number '
                    'they have seen. Bump it first.' : 'Testers may mix them up.'}',
      level: stores ? .fail : .warn,
      label: 'Build number',
    );
  }
}
