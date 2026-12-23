// Audit: distribution, artifacts, history, signing.
//
// Each test states the behaviour the app should have. A failing test is a
// finding. No test touches the network: HTTP goes to MockClient, processes are
// fakes, the OAuth flow only binds a loopback port, and files live under the
// session scratchpad.
// ignore_for_file: depend_on_referenced_packages

import 'dart:async';
import 'dart:convert' show latin1, utf8;
import 'dart:io';

import 'package:fluship/features/console/models/console_line.dart';
import 'package:fluship/features/history/models/run_record_view.dart';
import 'package:fluship/features/pipeline/models/pipeline_step_view.dart';
import 'package:fluship/services/distribution/distribution.dart';
import 'package:fluship/services/distribution/drive/drive_auth_browser.dart';
import 'package:fluship/services/history/run_history_store.dart';
import 'package:fluship/services/history/run_log_index.dart';
import 'package:fluship/services/pipeline/artifacts/artifact_collector.dart';
import 'package:fluship/services/pipeline/paths/fluship_workspace_paths.dart';
import 'package:fluship/services/pipeline/utils/pipeline_utils.dart';
import 'package:fluship/services/project_service.dart/project_profiles_store.dart';
import 'package:fluship/services/signing/android_signing_service.dart';
import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/shared/models/history/run_record.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

const _scratch = '/private/tmp/claude-501/s/789431567818/scratchpad';

/// How long a step may take before we call it hung. The app has no bound at
/// all, so any finite number shows the hang.
const _hang = Duration(seconds: 3);

const _theme = ReportHtmlTheme(
  borderLr: '',
  bodyOpen: '<html><body>',
  cardBorder: '#000',
  success: '#0f0',
  section: '#999',
  textDim: '#666',
  accent: '#00f',
  cardBg: '#111',
  error: '#f00',
  text: '#fff',
  bg: '#000',
);

final class _Logger implements DistributionLogger {
  final lines = <String>[];

  @override
  Future<void> logLine(DistributionResult result) async =>
      lines.add(result.message);
}

final class _Email implements EmailClient {
  Object? error;

  @override
  Future<void> send(EmailMessage message) async {
    if (error case final e?) throw e;
  }
}

final class _Drive implements DriveUploader {
  var calls = 0;

  @override
  Future<DriveUploadOutcome> upload({
    Future<void> Function(String fileName)? onFileUploaded,
    required GoogleDriveConfig driveConfig,
    UploadByteProgress? onProgress,
    required List<String> files,
    required String buildNumber,
    required String appName,
    required String version,
  }) async {
    calls++;
    return const DriveUploadOutcome(
      link: 'https://drive.google.com/drive/folders/new',
      fileNames: ['app-release.apk'],
      label: 'Shop',
    );
  }
}

final class _Auth(final http.Client _client)
    implements DriveAuthClientFactory, PlayStoreAuthClientFactory {
  @override
  Future<http.Client> createClient({
    String oauthJsonPath = '',
    String? tokenJsonPath,
    String saJsonPath = '',
  }) async => _client;
}

/// A connection that was accepted and then went silent (Wi-Fi drop, captive
/// portal, half-open socket).
http.Client _stalledClient() =>
    MockClient((_) => Completer<http.Response>().future);

final class _FakeProcess({
  @override required final Stream<List<int>> stdout,
  @override required final Future<int> exitCode,
}) implements Process {
  @override
  int get pid => 1;

  @override
  Stream<List<int>> get stderr => const Stream.empty();

  @override
  IOSink get stdin => IOSink(StreamController<List<int>>().sink);

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) => true;
}

final class _Launcher(final bool _opens) extends UrlLauncherPlatform {
  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => _opens;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async => _opens;
}

Future<Directory> _temp(String name) async {
  await Directory(_scratch).create(recursive: true);
  return Directory(_scratch).createTemp('audit_${name}_');
}

PipelineRunSnapshot _snapshot({
  List<String> collected = const [],
  List<PipelineStepView> steps = const [],
}) => PipelineRunSnapshot(
  collectedArtifacts: collected,
  finishedAt: DateTime(2026, 12, 9, 10, 5),
  startedAt: DateTime(2026, 12, 9, 10),
  runStatus: .completed,
  totalElapsed: .zero,
  platforms: 'Android',
  artifactsDir: '',
  logFilePath: '',
  buildNumber: '17',
  appName: 'Shop',
  version: '1.4.2',
  steps: steps,
);

DistributionContext _context(
  DistributionConfigModel config,
  PipelineRunSnapshot snapshot,
) => DistributionContext(
  snapshot: snapshot,
  logger: _Logger(),
  emailTheme: _theme,
  config: config,
);

const _iosConfig = IosConfig(
  enabled: true,
  apiKeyPath: '',
  issuerId: 'issuer',
  apiKeyId: 'KEY123',
);

void main() {
  group('timeouts', () {
    test(
      'Drive OAuth: a consent the user never finishes ends the step',
      () async {
        final dir = await _temp('drive_consent');
        final oauth = File(p.join(dir.path, 'oauth.json'))
          ..writeAsStringSync(
            '{"installed":{"client_id":"id","client_secret":"secret"}}',
          );
        // A token file without a refresh token, e.g. one written by another
        // tool or saved before consent finished. Preflight only checks that
        // the file exists.
        final token = File(p.join(dir.path, 'token.json'))
          ..writeAsStringSync('{"access_token":"x"}');
        UrlLauncherPlatform.instance = _Launcher(true);

        final client = const GoogleDriveAuthClientFactory(
          consentTimeout: Duration(seconds: 1),
        ).createClient(oauthJsonPath: oauth.path, tokenJsonPath: token.path);

        await expectLater(
          client.timeout(_hang),
          throwsA(isNot(isA<TimeoutException>())),
          reason:
              'The browser was opened and nobody signed in. The upload step '
              'cannot be cancelled, so the run must end on its own.',
        );
      },
    );

    test('Drive OAuth: a browser that fails to open fails the step', () async {
      final dir = await _temp('drive_browser');
      final oauth = File(p.join(dir.path, 'oauth.json'))
        ..writeAsStringSync(
          '{"installed":{"client_id":"id","client_secret":"secret"}}',
        );
      final token = File(p.join(dir.path, 'token.json'))
        ..writeAsStringSync('{}');
      UrlLauncherPlatform.instance = _Launcher(false);

      final escaped = <Object>[];
      Object? outcome;
      runZonedGuarded(() async {
        try {
          await const GoogleDriveAuthClientFactory()
              .createClient(
                oauthJsonPath: oauth.path,
                tokenJsonPath: token.path,
              )
              .timeout(_hang);
          outcome = 'client';
        } catch (error) {
          outcome = error;
        }
      }, (error, _) => escaped.add(error));
      await Future.pause(_hang + const Duration(milliseconds: 500));

      expect(
        escaped,
        isEmpty,
        reason: 'The "Could not open browser" error escaped the step.',
      );
      expect(outcome, isNot(isA<TimeoutException>()));
    });

    test('Drive upload: a stalled connection ends the step', () async {
      final dir = await _temp('drive_stall');
      final apk = File(p.join(dir.path, 'app-release.apk'))
        ..writeAsBytesSync([1, 2, 3]);

      final upload =
          GoogleDriveUploader(
            authFactory: _Auth(_stalledClient()),
            stallTimeout: const Duration(seconds: 1),
          ).upload(
            driveConfig: const GoogleDriveConfig(
              enabled: true,
              oauthJson: '/oauth.json',
              tokenJson: '/token.json',
            ),
            files: [apk.path],
            buildNumber: '17',
            appName: 'Shop',
            version: '1.4.2',
          );

      await expectLater(
        upload.timeout(_hang),
        throwsA(
          isA<TimeoutException>().having(
            (e) => e.message,
            'message',
            contains('No network progress'),
          ),
        ),
      );
    });

    test('Play upload: a stalled connection ends the step', () async {
      final dir = await _temp('play_stall');
      final aab = File(p.join(dir.path, 'app-release.aab'))
        ..writeAsBytesSync([1, 2, 3]);

      final upload =
          GooglePlayPublisherUploader(
            authFactory: _Auth(_stalledClient()),
            stallTimeout: const Duration(seconds: 1),
          ).upload(
            distribution: .internal,
            packageName: 'com.shop',
            saJsonPath: '/sa.json',
            aabPath: aab.path,
          );

      await expectLater(
        upload.timeout(_hang),
        throwsA(
          isA<TimeoutException>().having(
            (e) => e.message,
            'message',
            contains('No network progress'),
          ),
        ),
      );
    });

    test(
      'App Store: an iTMSTransporter that never exits ends the step',
      () async {
        final dir = await _temp('transporter_hang');
        final ipa = File(p.join(dir.path, 'Runner.ipa'))..writeAsBytesSync([1]);
        final key = File(p.join(dir.path, 'AuthKey.p8'))
          ..writeAsStringSync('k');

        final upload =
            ITmsTransporterUploader(
              timeout: const Duration(seconds: 1),
              startProcess: (_, _, {workingDirectory}) async => _FakeProcess(
                stdout: Stream.value(
                  utf8.encode('Connecting to App Store...\n'),
                ),
                exitCode: Completer<int>().future,
              ),
            ).upload(
              appstore: _iosConfig.copyWith(apiKeyPath: key.path),
              ipaPath: ipa.path,
            );

        await expectLater(
          upload.timeout(_hang),
          throwsA(isNot(isA<TimeoutException>())),
        );
      },
    );

    test(
      'Drive step: a silent Slack webhook does not hold the finished upload',
      () async {
        final handler = GoogleDriveHandler(
          slackNotifier: SlackNotifier(
            post: (_, _) => Completer<void>().future,
            timeout: const Duration(milliseconds: 200),
          ),
          htmlBuilder: const ReportHtmlBuilder(),
          emailClient: _Email(),
          uploader: _Drive(),
        );
        final dir = await _temp('slack_hang');
        final apk = File(p.join(dir.path, 'app-release.apk'))
          ..writeAsBytesSync([1]);

        final run = handler.run(
          _context(
            const DistributionConfigModel(
              driveConfig: GoogleDriveConfig(
                enabled: true,
                oauthJson: '/oauth.json',
                tokenJson: '/token.json',
              ),
              slackConfig: SlackConfig(
                webhookUrl: 'https://hooks.example.invalid/x',
                enabled: true,
              ),
            ),
            _snapshot(collected: [apk.path]),
          ),
        );

        await expectLater(run.timeout(_hang), completes);
      },
    );
  });

  group('upload results', () {
    test('App Store: exit code 0 with an ITMS error is not reported as uploaded', () async {
      final dir = await _temp('transporter_err');
      final ipa = File(p.join(dir.path, 'Runner.ipa'))..writeAsBytesSync([1]);
      final key = File(p.join(dir.path, 'AuthKey.p8'))..writeAsStringSync('k');

      final upload =
          ITmsTransporterUploader(
            startProcess: (_, _, {workingDirectory}) async => _FakeProcess(
              stdout: Stream.value(
                utf8.encode(
                  'ERROR ITMS-90189: "Redundant Binary Upload. You\'ve already '
                  'uploaded a build with build number \'17\'."\n'
                  'Package Summary:\n'
                  '1 package(s) were not uploaded because they had problems:\n',
                ),
              ),
              exitCode: Future.value(0),
            ),
          ).upload(
            appstore: _iosConfig.copyWith(apiKeyPath: key.path),
            ipaPath: ipa.path,
          );

      await expectLater(upload, throwsA(anything));
    });

    test('Drive: a finished upload with a failed tester email is not a failed '
        'step (a failed step is uploaded again on resume)', () async {
      final dir = await _temp('drive_email');
      final apk = File(p.join(dir.path, 'app-release.apk'))
        ..writeAsBytesSync([1]);
      final uploader = _Drive();
      final handler = GoogleDriveHandler(
        emailClient: _Email()..error = const SocketException('offline'),
        htmlBuilder: const ReportHtmlBuilder(),
        uploader: uploader,
      );

      final result = await handler.run(
        _context(
          const DistributionConfigModel(
            driveConfig: GoogleDriveConfig(
              enabled: true,
              oauthJson: '/oauth.json',
              tokenJson: '/token.json',
            ),
            reportRecipient: ReportRecipientConfig(
              gmailAddress: 'me@gmail.com',
              appPassword: 'app-pass',
              emails: [DistributionEmail(email: 'qa@example.com', name: 'QA')],
            ),
          ),
          _snapshot(collected: [apk.path]),
        ),
      );

      expect(uploader.calls, 1);
      expect(result.isFailed, isFalse, reason: result.message);
    });

    test(
      'Drive Slack post does not announce a Play upload that has not run',
      () async {
        final dir = await _temp('slack_status');
        final apk = File(p.join(dir.path, 'app-release.apk'))
          ..writeAsBytesSync([1]);
        Map<String, Object?>? posted;
        final handler = GoogleDriveHandler(
          slackNotifier: SlackNotifier(
            post: (_, body) async => posted = {'body': body},
          ),
          htmlBuilder: const ReportHtmlBuilder(),
          emailClient: _Email(),
          uploader: _Drive(),
        );

        await handler.run(
          _context(
            const DistributionConfigModel(
              driveConfig: GoogleDriveConfig(
                enabled: true,
                oauthJson: '/oauth.json',
                tokenJson: '/token.json',
              ),
              slackConfig: SlackConfig(
                webhookUrl: 'https://hooks.example.invalid/x',
                enabled: true,
              ),
              playstore: GooglePlayConsoleConfig(
                distribution: .internal,
                packageName: 'com.shop',
                saJsonPath: '/sa.json',
              ),
            ),
            // Drive runs before Play (resolveDistribution order).
            _snapshot(
              collected: [apk.path],
              steps: const [
                PipelineStepView(
                  name: 'Upload to Play Store',
                  description: '',
                  status: .pending,
                  id: .distPlay,
                ),
              ],
            ),
          ),
        );

        expect(posted, isNotNull);
        expect(posted!['body'] as String, isNot(contains('PlayStore')));
      },
    );

    test(
      'Drive reshare does not trash the folder an earlier run shared',
      () async {
        final dir = await _temp('drive_trash');
        final apk = File(p.join(dir.path, 'app-release.apk'))
          ..writeAsBytesSync([1, 2, 3]);
        final trashed = <String>[];

        final client = MockClient((request) async {
          final path = request.url.path;
          final json = {'content-type': 'application/json'};
          if (request.method == 'GET' && path.endsWith('/drive/v3/files')) {
            return http.Response(
              '{"files":[{"id":"first-run-folder"}]}',
              200,
              headers: json,
            );
          }
          if (request.method == 'PATCH') {
            trashed.add(p.basename(path));
            return http.Response('{}', 200, headers: json);
          }
          if (path.contains('/permissions')) {
            return http.Response('{"id":"perm"}', 200, headers: json);
          }
          return http.Response('{"id":"new-folder"}', 200, headers: json);
        });

        final outcome = await GoogleDriveUploader(authFactory: _Auth(client))
            .upload(
              driveConfig: const GoogleDriveConfig(
                enabled: true,
                oauthJson: '/oauth.json',
                tokenJson: '/token.json',
                folderId: 'parent',
              ),
              files: [apk.path],
              buildNumber: '17',
              appName: 'Shop',
              version: '1.4.2',
            );

        expect(outcome.link, endsWith('new-folder'));
        expect(
          trashed,
          isEmpty,
          reason:
              'The first run\'s History record and tester email still link '
              'to the folder that was just trashed.',
        );
      },
    );
  });

  group('artifacts', () {
    test('collects an app bundle built with a default flavor', () async {
      final project = await _temp('flavor');
      final out = await _temp('flavor_out');
      final aab = File(
        p.join(
          project.path,
          'build/app/outputs/bundle/prodRelease/app-prod-release.aab',
        ),
      );
      await aab.create(recursive: true);

      final collected = await const FileArtifactCollector().collectAab(
        notBefore: DateTime.now().subtract(const Duration(minutes: 1)),
        sourceRoot: project.path,
        outputDir: out.path,
      );

      expect(collected.map(p.basename), ['app-prod-release.aab']);
    });

    test(
      'a rerun with the same version keeps the earlier run\'s files',
      () async {
        final project = await _temp('rerun');
        final root = await _temp('rerun_out');
        final apk = File(
          p.join(project.path, 'build/app/outputs/flutter-apk/app-release.apk'),
        );
        await apk.create(recursive: true);
        const collector = FileArtifactCollector();
        String outFor(DateTime startedAt) => pipelineOutputDirectory(
          run: PipelineUtils.runFolderName(startedAt),
          flushipRoot: root.path,
          projectName: 'Shop',
          buildNumber: '17',
          version: '1.4.2',
        );

        await apk.writeAsString('first build');
        final first = await collector.collectApks(
          notBefore: DateTime.now().subtract(const Duration(minutes: 1)),
          sourceRoot: project.path,
          outputDir: outFor(DateTime(2026, 12, 9, 10)),
        );

        await apk.writeAsString('second build');
        await collector.collectApks(
          notBefore: DateTime.now().subtract(const Duration(minutes: 1)),
          sourceRoot: project.path,
          outputDir: outFor(DateTime(2026, 12, 9, 11)),
        );

        expect(
          await File(first.single).readAsString(),
          'first build',
          reason: 'Resharing the first run from History sends this file.',
        );
      },
    );

    test('(ok) skips stale outputs and keeps every split APK', () async {
      final project = await _temp('splits');
      final out = await _temp('splits_out');
      final dir = p.join(project.path, 'build/app/outputs/flutter-apk');
      final old = File(p.join(dir, 'app-release.apk'));
      await old.create(recursive: true);
      await old.setLastModified(
        DateTime.now().subtract(const Duration(days: 1)),
      );
      for (final abi in ['armeabi-v7a', 'arm64-v8a', 'x86_64']) {
        await File(p.join(dir, 'app-$abi-release.apk')).create();
      }
      await File(p.join(dir, 'app-arm64-v8a-release.apk.sha1')).create();

      final collected = await const FileArtifactCollector().collectApks(
        notBefore: DateTime.now(),
        sourceRoot: project.path,
        outputDir: out.path,
      );

      expect(collected.map(p.basename).toSet(), {
        'app-armeabi-v7a-release.apk',
        'app-arm64-v8a-release.apk',
        'app-x86_64-release.apk',
      });
    });

    test('(ok) a missing build folder fails the collect step', () async {
      final project = await _temp('nobuild');
      await expectLater(
        const FileArtifactCollector().collectIpa(
          notBefore: DateTime.now(),
          sourceRoot: project.path,
          outputDir: p.join(project.path, 'out'),
        ),
        throwsStateError,
      );
    });
  });

  group('history', () {
    late FileRunHistoryStore store;

    setUp(() async {
      final root = await _temp('history');
      store = FileRunHistoryStore(
        FlushipWorkspacePaths(ProjectProfilesStore(), overrideRoot: root.path),
      );
    });

    RunRecord record(List<RunStepRecord> steps, {String id = '1'}) => RunRecord(
      finishedAt: DateTime(2026, 12, 9, 10, 5),
      startedAt: DateTime(2026, 12, 9, 10),
      status: .completed,
      buildNumber: '17',
      version: '1.4.2',
      appName: 'Shop',
      project: 'shop',
      summary: '',
      branch: 'main',
      steps: steps,
      id: id,
    );

    test('a step log reads back the same lines after a CRLF build', () async {
      // cmd.exe (Windows) ends every line with \r\n. Shell output arrives as
      // one chunk-merged ConsoleLine.
      final log = [
        const ConsoleLine(
          text: 'Running Gradle task assembleRelease\r\nBUILD SUCCESSFUL\r\n',
          stream: .stdout,
        ),
        const ConsoleLine(text: 'Build APK done', stream: .system),
        const ConsoleLine(text: 'Copied app-release.apk', stream: .system),
        const ConsoleLine(text: 'Collect APK done', stream: .system),
      ];
      final ranges = RunLogIndex.ranges(log, [
        'Build APK done',
        'Collect APK done',
      ]);
      final views = [
        const PipelineStepView(
          name: 'Build APK',
          description: '',
          status: .completed,
        ),
        const PipelineStepView(
          name: 'Collect APK',
          description: '',
          status: .completed,
        ),
      ];
      final saved = record([
        for (final (i, view) in views.indexed)
          RunStepRecord.fromView(view, log: ranges[i]),
      ]);

      await store.save(saved, log);
      final reloaded = await store.readLog(saved);

      expect(saved.stepLog(reloaded, 1).map((line) => line.text), [
        'Copied app-release.apk',
        'Collect APK done',
      ]);
    });

    test('(ok) a damaged record does not hide the others', () async {
      await store.save(record(const [], id: '1000'), const []);
      await store.save(record(const [], id: '2000'), const []);
      final dir = Directory(
        p.dirname((await store.logPath(record(const [], id: '1000')))!),
      );
      await File(p.join(dir.path, '1000.json')).writeAsString('{"id": 1');

      final runs = await store.list('shop');
      expect(runs.map((run) => run.id), ['2000']);
    });

    test('(ok) prune keeps the newest runs', () async {
      final root = await _temp('history_prune');
      final small = FileRunHistoryStore(
        FlushipWorkspacePaths(ProjectProfilesStore(), overrideRoot: root.path),
        keep: 2,
      );
      for (final id in ['1700000000001', '1700000000002', '1700000000003']) {
        await small.save(record(const [], id: id), const []);
      }
      expect((await small.list('shop')).map((r) => r.id).toSet(), {
        '1700000000002',
        '1700000000003',
      });
    });

    test('(ok) ranges cover each step and the end line', () {
      final lines = [
        for (final text in ['a', 'A done', 'b', 'c', 'B done'])
          ConsoleLine(text: text, stream: .stdout),
      ];
      expect(RunLogIndex.ranges(lines, ['A done', null, 'B done']), [
        (start: 0, end: 2),
        null,
        (start: 2, end: 5),
      ]);
    });
  });

  group('signing', () {
    late Directory project;
    const service = AndroidSigningService.new;

    setUp(() async {
      project = await _temp('signing');
      await Directory(p.join(project.path, 'android/app'))
          .create(recursive: true);
    });

    test(
      'a password with a backslash is written so Gradle reads it back',
      () async {
        final keystore = File(p.join(project.path, 'android/app/up.jks'))
          ..writeAsBytesSync([1]);

        await service().link(
          keystorePath: keystore.path,
          storePassword: r'pa\ss',
          keyPassword: r'end\',
          alias: 'upload',
          project.path,
        );

        // java.util.Properties drops a lone backslash and treats a trailing
        // one as a line continuation, so these must be escaped as \\.
        final text = await File(p.join(project.path, 'android/key.properties'))
            .readAsString();
        expect(text, contains(r'storePassword=pa\\ss'));
        expect(text, contains(r'keyPassword=end\\'));
      },
    );

    test('a key.properties saved in Latin-1 does not crash inspect', () async {
      // Windows Notepad "ANSI", or a password with an accent.
      await File(p.join(project.path, 'android/key.properties')).writeAsBytes(
        latin1.encode(
          'storePassword=contraseña\r\nkeyPassword=contraseña\r\n'
          'keyAlias=upload\r\nstoreFile=up.jks\r\n',
        ),
      );

      final signing = await service().inspect(project.path);
      expect(signing.hasPasswords, isTrue);
    });

    test('(ok) CRLF, spaces and = in passwords parse', () async {
      File(p.join(project.path, 'android/app/up.jks')).writeAsBytesSync([1]);
      await File(p.join(project.path, 'android/key.properties')).writeAsString(
        '# comment\r\nstorePassword = a=b=c \r\nkeyPassword=x\r\n'
        'keyAlias=upload\r\nstoreFile=up.jks\r\n',
      );

      final signing = await service().inspect(project.path);
      expect(signing.hasPasswords, isTrue);
      expect(signing.keyAlias, 'upload');
      expect(signing.keystoreExists, isTrue);
    });
  });
}
