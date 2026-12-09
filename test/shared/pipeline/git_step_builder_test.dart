import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/models/app_info.dart';
import 'package:fluship/shared/models/post_git.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GitStepBuilder', () {
    test('commit stages, skips a clean tree and quotes the message', () {
      final step = GitStepBuilder.commit(
        name: 'Pre-Commit',
        message: '1.0.0 cleanup',
      );

      expect(step.name, 'Pre-Commit');
      expect(
        step.command,
        "git add . && (git diff --cached --quiet || "
        "git commit -m '1.0.0 cleanup')",
      );
      expect(step.isInternal, isFalse);
    });

    test('commit keeps quotes and shell characters in the message', () {
      final step = GitStepBuilder.commit(message: 'Fix "login" it\'s \$HOME');

      expect(step.command, endsWith("-m 'Fix \"login\" it'\\''s \$HOME')"));
    });

    test('pull and push are not forced to succeed', () {
      final pull = GitStepBuilder.pull(branch: 'develop', name: 'Pre-Pull');
      final push = GitStepBuilder.push(branch: 'main', name: 'Post-Push');

      expect(pull.name, 'Pre-Pull');
      expect(pull.command, "git pull origin 'develop'");
      expect(push.name, 'Post-Push');
      expect(push.command, "git push origin 'main'");
    });

    test('tag keeps an existing tag and pushes only when asked', () {
      const create =
          "(git rev-parse -q --verify 'refs/tags/v1.4.2+17' || "
          "git tag -a 'v1.4.2+17' -m 'Release v1.4.2+17')";
      expect(GitStepBuilder.tag(tag: 'v1.4.2+17', push: false).command, create);
      expect(
        GitStepBuilder.tag(tag: 'v1.4.2+17', push: true).command,
        "$create && git push origin 'v1.4.2+17'",
      );
    });
  });

  test('the resolver tags after the push', () {
    final state = ConfigState.empty().copyWith(
      appInfo: const AppInfoModel(
        flushipWorkspacePath: '/fluship',
        flutterProjectPath: '/project',
        buildNumber: '17',
        version: '1.4.2',
      ),
      postGit: const PostGitModel(postPush: true, tag: true),
    );

    final ids = [
      for (final step in ConfigPipelineResolver.preview(state)) step.id,
    ];
    expect(
      ids,
      containsAllInOrder([PipelineStepId.postPush, PipelineStepId.postTag]),
    );
    expect(PostGitModel.fromJson(state.postGit.toJson()).tag, isTrue);
  });
}
