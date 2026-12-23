import 'package:fluship/services/distribution/contracts/distribution_context.dart';
import 'package:fluship/services/distribution/contracts/distribution_handler.dart';
import 'package:fluship/services/distribution/models/distribution_result.dart';
import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/shared/models/release/release_target.dart';
import 'package:fluship/features/release/models/release_plan.dart';
import 'package:fluship/shared/models/post_build_config.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/models/android_config.dart';
import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:fluship/shared/models/common_cmd.dart';
import 'package:fluship/shared/models/ios_config.dart';
import 'package:fluship/shared/models/post_git.dart';
import 'package:fluship/shared/models/app_info.dart';
import 'package:fluship/shared/models/pre_git.dart';
import 'package:fluship/core/host_platform.dart';
import 'package:flutter_test/flutter_test.dart';

ConfigState _state({
  AppInfoModel? appInfo,
  PreGitModel? preGit,
  CommonCmdModel? commonCmd,
  AndroidConfigModel? android,
  IosConfigModel? ios,
  PostGitModel? postGit,
  PostBuildConfigModel? postBuild,
  DistributionConfigModel? distribution,
}) {
  final base = ConfigState.empty();
  return base.copyWith(
    distribution: distribution ?? base.distribution,
    postBuild: postBuild ?? base.postBuild,
    commonCmd: commonCmd ?? base.commonCmd,
    appInfo: appInfo ?? base.appInfo,
    android: android ?? base.android,
    postGit: postGit ?? base.postGit,
    preGit: preGit ?? base.preGit,
    ios: ios ?? base.ios,
  );
}

const _needsMac = 'iOS steps only resolve on macOS';

class const _FakeDistributionHandler(final DistributionStepKind stepKind)
    implements DistributionHandler {
  @override
  String get name => stepKind.name;

  @override
  Future<DistributionResult> run(DistributionContext context) async {
    return DistributionResult.success('ok');
  }
}

PipelineRunArtifacts _artifacts() =>
    PipelineRunArtifacts(startedAt: DateTime.now());

List<CommandStep> _resolve(ConfigState state) => ConfigPipelineResolver.resolve(
  reportContextProvider: () => throw UnimplementedError(),
  contextProvider: () => throw UnimplementedError(),
  artifacts: _artifacts(),
  handlers: const {},
  state,
);

void main() {
  group('ConfigPipelineResolver', () {
    test('returns empty list for default empty state', () {
      expect(_resolve(ConfigState.empty()), isEmpty);
    });

    test('resolves app info bump step when version and build number set', () {
      final state = _state(
        appInfo: const AppInfoModel(
          flutterProjectPath: '/project',
          buildNumber: '42',
          version: '2.0.0',
        ),
      );

      final steps = _resolve(state);

      expect(steps, hasLength(1));
      expect(steps.first.name, 'Bump Version');
      expect(steps.first.command, 'pubspec: 2.0.0+42');
      expect(steps.first.isInternal, isTrue);
    });

    test('resolves pre-git steps in order after app info', () {
      final state = _state(
        appInfo: const AppInfoModel(
          flutterProjectPath: '/project',
          buildNumber: '1',
          version: '1.0.0',
        ),
        preGit: const PreGitModel(
          preCommit: true,
          prePull: true,
          targetBranch: 'develop',
        ),
      );

      final steps = _resolve(state);
      final names = steps.map((step) => step.name).toList();

      expect(names, ['Bump Version', 'Pre-Commit', 'Pre-Pull']);
      expect(steps[1].command, contains('git commit'));
      expect(steps[2].command, "git pull origin 'develop'");
    });

    test('skips disabled sections', () {
      final state = _state(
        commonCmd: const CommonCmdModel(enabled: false, clean: true),
        android: const AndroidConfigModel(enabled: false, buildAab: true),
      );

      expect(_resolve(state), isEmpty);
    });

    test('resolves common and android steps', () {
      final state = _state(
        commonCmd: const CommonCmdModel(clean: true, type: .get),
        android: const AndroidConfigModel(buildAab: true, buildType: .apk),
      );

      final names = _resolve(state).map((step) => step.name).toList();

      expect(names, [
        'Clean',
        'Get',
        'Build App Bundle',
        'Collect App Bundle',
        'Build APK',
        'Collect APK',
      ]);
    });

    test('gets the Swift packages before it builds the IPA', () {
      final steps = _resolve(
        _state(ios: IosConfigModel(swiftPackages: true, buildIpa: true)),
      );

      expect(steps.map((step) => step.name), [
        'Swift Packages',
        'Build IPA',
        'Collect IPA',
      ]);
      expect(steps[1].dependsOn, {PipelineStepId.swiftPackages});
    }, skip: HostPlatform.isMacOS ? null : _needsMac);

    group('with every store connected and on, uploads for', () {
      const stores = DistributionConfigModel(
        playstore: GooglePlayConsoleConfig(
          packageName: 'com.example.app',
          distribution: .internal,
          saJsonPath: '/sa.json',
        ),
        driveConfig: GoogleDriveConfig(
          oauthJson: '/oauth.json',
          tokenJson: '/token.json',
          enabled: true,
        ),
        appstore: IosConfig(
          apiKeyPath: '/key.p8',
          issuerId: 'issuer',
          apiKeyId: 'KEY123',
          enabled: true,
        ),
      );
      final noIos = IosConfigModel(enabled: false);
      const noAndroid = AndroidConfigModel(
        buildType: .apk,
        buildAab: true,
        enabled: false,
      );

      void check(
        String name, {
        required Set<ReleaseChannel> uploads,
        required AndroidConfigModel android,
        required IosConfigModel ios,
        String? skip,
      }) => test(name, () {
        final plan = ReleasePlan.of(
          _state(distribution: stores, android: android, ios: ios),
        );

        // What the Release tab shows and what the run does have to agree.
        expect(plan.channels.toSet(), uploads);
        expect({
          for (final channel in ReleaseChannel.stores)
            if (plan.runs(channel.step!)) channel,
        }, uploads);
      }, skip: skip);

      check(
        'an App Bundle go to Google Play only',
        android: const AndroidConfigModel(buildAab: true),
        uploads: {.play},
        ios: noIos,
      );
      check(
        'an APK go to Google Drive only',
        android: const AndroidConfigModel(buildType: .apk),
        uploads: {.drive},
        ios: noIos,
      );
      check(
        'an IPA go to TestFlight only',
        skip: HostPlatform.isMacOS ? null : _needsMac,
        ios: IosConfigModel(buildIpa: true),
        uploads: {.testFlight},
        android: noAndroid,
      );
      check(
        'no build are left out',
        ios: IosConfigModel(swiftPackages: true),
        android: noAndroid,
        uploads: const {},
      );
    });

    test('resolves post-git with version placeholder in commit message', () {
      final state = _state(
        appInfo: const AppInfoModel(version: '3.1.4'),
        postGit: const PostGitModel(postCommit: true, targetBranch: 'main'),
      );

      final steps = _resolve(state);
      final commitStep = steps.firstWhere((step) => step.name == 'Post-Commit');

      expect(commitStep.command, contains('3.1.4 release'));
    });

    test('resolves post-build steps', () {
      final state = _state(
        postBuild: const PostBuildConfigModel(
          openOutputs: true,
          powerConfig: PowerConfig(),
        ),
      );

      final names = _resolve(state).map((step) => step.name).toList();

      expect(names, ['Open Outputs', 'Power']);
    });

    test('includes distribution steps when handlers are provided', () {
      final state = _state(
        distribution: const DistributionConfigModel(
          reportRecipient: ReportRecipientConfig(
            reportRecipient: 'dev@example.com',
            gmailAddress: 'sender@gmail.com',
            buildReport: true,
            appPassword: 'secret',
          ),
        ),
      );

      final steps = ConfigPipelineResolver.resolve(
        state,
        handlers: {
          DistributionStepKind.report: const _FakeDistributionHandler(
            DistributionStepKind.report,
          ),
        },
        contextProvider: () => throw UnimplementedError(),
        reportContextProvider: () => throw UnimplementedError(),
        artifacts: _artifacts(),
      );

      final names = steps.map((step) => step.name).toList();

      expect(names, contains('Send Build Report'));
      expect(
        steps.firstWhere((step) => step.name == 'Send Build Report').isInternal,
        isTrue,
      );
    });

    test('places report step after post-build steps', () {
      final state = _state(
        postBuild: const PostBuildConfigModel(
          openOutputs: true,
          powerConfig: PowerConfig(),
        ),
        distribution: const DistributionConfigModel(
          reportRecipient: ReportRecipientConfig(
            reportRecipient: 'dev@example.com',
            gmailAddress: 'sender@gmail.com',
            buildReport: true,
            appPassword: 'secret',
          ),
        ),
      );

      final steps = ConfigPipelineResolver.resolve(
        state,
        handlers: {
          DistributionStepKind.report: const _FakeDistributionHandler(
            DistributionStepKind.report,
          ),
        },
        contextProvider: () => throw UnimplementedError(),
        reportContextProvider: () => throw UnimplementedError(),
        artifacts: _artifacts(),
      );

      final names = steps.map((step) => step.name).toList();

      expect(
        names.indexOf('Send Build Report'),
        greaterThan(names.indexOf('Power')),
      );
      expect(names.last, 'Send Build Report');
    });

    test('places the WhatsApp step last and always runs it', () {
      final state = _state(
        postBuild: const PostBuildConfigModel(openOutputs: true),
        distribution: const DistributionConfigModel(
          whatsappConfig: WhatsAppConfig(
            recipientId: 'user:1',
            apiKey: 'key',
            enabled: true,
          ),
          reportRecipient: ReportRecipientConfig(
            reportRecipient: 'dev@example.com',
            gmailAddress: 'sender@gmail.com',
            buildReport: true,
            appPassword: 'secret',
          ),
        ),
      );

      final steps = ConfigPipelineResolver.resolve(
        state,
        handlers: {
          DistributionStepKind.whatsapp: const _FakeDistributionHandler(
            DistributionStepKind.whatsapp,
          ),
          DistributionStepKind.report: const _FakeDistributionHandler(
            DistributionStepKind.report,
          ),
        },
        contextProvider: () => throw UnimplementedError(),
        reportContextProvider: () => throw UnimplementedError(),
        artifacts: _artifacts(),
      );

      final names = steps.map((step) => step.name).toList();
      expect(names.sublist(names.length - 2), [
        'Send Build Report',
        'Send to WhatsApp',
      ]);

      final whatsapp = steps.last;
      expect(whatsapp.id, PipelineStepId.whatsapp);
      expect(whatsapp.isInternal, isTrue);
      expect(whatsapp.alwaysRun, isTrue);
      expect(whatsapp.dependsOn, isEmpty);
    });

    test('reads the final run state for the WhatsApp step', () async {
      var reportContexts = 0;
      var uploadContexts = 0;

      final steps = ConfigPipelineResolver.resolve(
        _state(
          distribution: const DistributionConfigModel(
            whatsappConfig: WhatsAppConfig(
              recipientId: 'user:1',
              apiKey: 'key',
              enabled: true,
            ),
          ),
        ),
        handlers: {
          DistributionStepKind.whatsapp: const _FakeDistributionHandler(
            DistributionStepKind.whatsapp,
          ),
        },
        contextProvider: () {
          uploadContexts++;
          throw UnimplementedError();
        },
        reportContextProvider: () {
          reportContexts++;
          throw UnimplementedError();
        },
        artifacts: _artifacts(),
      );

      await expectLater(steps.single.onExecute!(), throwsUnimplementedError);
      expect(reportContexts, 1);
      expect(uploadContexts, 0);
    });

    test('leaves the WhatsApp step out until it can send', () {
      List<String> namesFor(WhatsAppConfig whatsapp, {bool enabled = true}) {
        return ConfigPipelineResolver.resolve(
          _state(
            distribution: DistributionConfigModel(
              whatsappConfig: whatsapp,
              enabled: enabled,
            ),
          ),
          handlers: {
            DistributionStepKind.whatsapp: const _FakeDistributionHandler(
              DistributionStepKind.whatsapp,
            ),
          },
          contextProvider: () => throw UnimplementedError(),
          reportContextProvider: () => throw UnimplementedError(),
          artifacts: _artifacts(),
        ).map((step) => step.name).toList();
      }

      const ready = WhatsAppConfig(
        recipientId: 'user:1',
        apiKey: 'key',
        enabled: true,
      );

      expect(namesFor(ready), ['Send to WhatsApp']);
      expect(namesFor(ready, enabled: false), isEmpty);
      expect(namesFor(ready.copyWith(enabled: false)), isEmpty);
      expect(namesFor(ready.copyWith(clearRecipient: true)), isEmpty);
      expect(namesFor(ready.copyWith(clearApiKey: true)), isEmpty);
    });

    test('only notifications run after an aborted build', () {
      expect(
        {
          for (final kind in DistributionStepKind.values)
            if (kind.alwaysRun) kind,
        },
        {DistributionStepKind.report, DistributionStepKind.whatsapp},
      );
    });

    test('skips distribution steps when no handlers match', () {
      final state = _state(
        distribution: const DistributionConfigModel(
          reportRecipient: ReportRecipientConfig(
            reportRecipient: 'dev@example.com',
            gmailAddress: 'sender@gmail.com',
            buildReport: true,
            appPassword: 'secret',
          ),
        ),
      );

      final names = _resolve(state).map((step) => step.name).toList();

      expect(names, isNot(contains('Send Build Report')));
    });
  });

  group('ConfigStateContext', () {
    test('resolveCommitMessage replaces version placeholder', () {
      final state = _state(appInfo: const AppInfoModel(version: '9.9.9'));

      expect(
        state.resolveCommitMessage(null, fallback: '{version} cleanup'),
        '9.9.9 cleanup',
      );
    });

    test('gitBranch falls back through preGit, postGit, then master', () {
      expect(_state().gitBranch, 'master');
      expect(
        _state(preGit: const PreGitModel(targetBranch: 'dev')).gitBranch,
        'dev',
      );
    });
  });
}
