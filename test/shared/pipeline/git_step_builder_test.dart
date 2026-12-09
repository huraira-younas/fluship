import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/models/app_info.dart';
import 'package:fluship/shared/models/post_git.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GitStepBuilder', () {
    test('commit builds git add and commit command that ignores errors', () {
      final step = GitStepBuilder.commit(
        name: 'Pre-Commit',
        message: '1.0.0 cleanup',
      );

      expect(step.name, 'Pre-Commit');
      expect(
        step.command,
        '(git add . && git commit -m "1.0.0 cleanup") || true',
      );
      expect(step.isInternal, isFalse);
    });

    test('pull builds git pull command that ignores errors', () {
      final step = GitStepBuilder.pull(branch: 'develop', name: 'Pre-Pull');

      expect(step.name, 'Pre-Pull');
      expect(step.command, '(git pull origin develop) || true');
    });

    test('push builds git push command that ignores errors', () {
      final step = GitStepBuilder.push(branch: 'main', name: 'Post-Push');

      expect(step.name, 'Post-Push');
      expect(step.command, '(git push origin main) || true');
    });

    test('tag pushes the tag only when asked', () {
      expect(
        GitStepBuilder.tag(tag: 'v1.4.2+17', push: false).command,
        '(git tag -a "v1.4.2+17" -m "Release v1.4.2+17") || true',
      );
      expect(
        GitStepBuilder.tag(tag: 'v1.4.2+17', push: true).command,
        '(git tag -a "v1.4.2+17" -m "Release v1.4.2+17" '
        '&& git push origin "v1.4.2+17") || true',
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
