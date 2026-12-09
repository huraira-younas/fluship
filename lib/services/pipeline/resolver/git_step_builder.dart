import 'package:fluship/services/console/shell_quote.dart';

import 'pipeline_step_id.dart';
import 'command_step.dart';

/// Git steps. A failing git command fails its step: a pull with conflicts or
/// a rejected push must not look like it worked.
abstract final class GitStepBuilder {
  static String _q(String value) => ShellQuote.arg(value);

  /// Stages everything and commits. A clean tree has nothing to commit and
  /// is not a failure.
  static CommandStep commit({
    String name = 'Git Commit',
    required String message,
    PipelineStepId? id,
  }) => CommandStep(
    description: message.trim().isEmpty
        ? 'Stage all changes and create a git commit'
        : 'Stage all changes and commit with message "$message"',
    command:
        'git add . && '
        '(git diff --cached --quiet || git commit -m ${_q(message)})',
    name: name,
    id: id,
  );

  static CommandStep pull({
    String name = 'Git Pull',
    required String branch,
    PipelineStepId? id,
  }) => CommandStep(
    description: 'Pull the latest changes from origin/$branch',
    command: 'git pull origin ${_q(branch)}',
    name: name,
    id: id,
  );

  /// Tags the release commit, and pushes the tag when [push] is set. A tag
  /// that already exists, from an earlier run of this version, is kept.
  static CommandStep tag({
    required bool push,
    required String tag,
    PipelineStepId? id,
  }) {
    final quoted = _q(tag);
    final create =
        '(git rev-parse -q --verify ${_q('refs/tags/$tag')} || '
        'git tag -a $quoted -m ${_q('Release $tag')})';

    return CommandStep(
      description: push
          ? 'Tag the release as $tag and push the tag'
          : 'Tag the release as $tag',
      command: push ? '$create && git push origin $quoted' : create,
      name: 'Tag Release',
      id: id,
    );
  }

  static CommandStep push({
    String name = 'Git Push',
    required String branch,
    PipelineStepId? id,
  }) => CommandStep(
    description: 'Push local commits to origin/$branch',
    command: 'git push origin ${_q(branch)}',
    name: name,
    id: id,
  );
}
