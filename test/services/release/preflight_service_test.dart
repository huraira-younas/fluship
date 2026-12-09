import 'package:fluship/services/signing/android_signing_service.dart';
import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/services/release/preflight_service.dart';
import 'package:fluship/features/console/models/console_line.dart';
import 'package:fluship/services/history/run_history_store.dart';
import 'package:fluship/shared/models/release/release_target.dart';
import 'package:fluship/shared/models/history/run_record.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:fluship/shared/models/app_info.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dart:io' show Directory, File, ProcessResult;

void main() {
  late Directory project;

  setUp(() async {
    project = await Directory.systemTemp.createTemp('fluship_preflight_');
    await File('${project.path}/pubspec.yaml').writeAsString('name: shop');
  });

  tearDown(() => project.delete(recursive: true));

  ConfigState state({String? saJson}) => ConfigState.empty().copyWith(
    activeProject: 'shop',
    appInfo: AppInfoModel(
      flutterProjectPath: project.path,
      buildNumber: '17',
      version: '1.4.2',
    ),
    distribution: DistributionConfigModel(
      playstore: GooglePlayConsoleConfig(
        packageName: 'com.shop',
        saJsonPath: saJson,
      ),
    ),
  );

  PreflightService service({
    String branch = 'master',
    String status = '',
    List<RunRecord> runs = const [],
  }) => PreflightService(
    signing: AndroidSigningService(),
    history: _History(runs),
    git: (args, _) async => ProcessResult(0, 0, switch (args.first) {
      'rev-parse' => '$branch\n',
      _ => status,
    }, ''),
  );

  const pushStep = CommandStep(
    description: '',
    command: 'git push',
    name: 'Push',
    id: .postPush,
  );

  test('fails without a pubspec', () async {
    await File('${project.path}/pubspec.yaml').delete();

    final checks = await service().run(
      state(),
      channels: const [],
      builds: const [],
      steps: const [],
    );

    expect(checks.single.level, PreflightLevel.fail);
  });

  test('flags a wrong branch, changes, signing and missing files', () async {
    final checks =
        await service(
          status: ' M lib/main.dart\n?? notes.txt\n',
          branch: 'feature',
        ).run(
          state(saJson: '${project.path}/missing.json'),
          channels: const [ReleaseChannel.play],
          builds: const [ReleaseBuild.aab],
          steps: const [pushStep],
        );
    final byLabel = {for (final c in checks) c.label: c};

    expect(byLabel['Git branch']?.level, PreflightLevel.fail);
    expect(byLabel['Uncommitted changes']?.detail, contains('2 uncommitted'));
    expect(byLabel['Android signing']?.level, PreflightLevel.fail);
    expect(byLabel['Google Play']?.detail, contains('missing.json'));
  });

  test('passes a clean checkout and fails a reused build number', () async {
    final clean = await service().run(
      state(),
      channels: const [],
      builds: const [ReleaseBuild.ipa],
      steps: const [pushStep],
    );
    expect(clean.every((c) => c.level == PreflightLevel.ok), isTrue);

    final reused =
        await service(
          runs: [
            RunRecord(
              finishedAt: DateTime(2026),
              startedAt: DateTime(2026),
              status: .completed,
              buildNumber: '17',
              version: '1.4.1',
              appName: 'shop',
              project: 'shop',
              branch: 'master',
              steps: const [],
              summary: '',
              id: '1',
            ),
          ],
        ).run(
          state(),
          channels: const [ReleaseChannel.play],
          builds: const [ReleaseBuild.ipa],
          steps: const [],
        );
    final build = reused.singleWhere((c) => c.label == 'Build number');
    expect(build.level, PreflightLevel.fail);
    expect(build.detail, contains('v1.4.1 (17)'));
  });
}

class _History(final List<RunRecord> _runs) implements RunHistoryStore {
  @override
  Future<List<RunRecord>> list(String project) async => _runs;

  @override
  Stream<String> get changes => const Stream.empty();

  @override
  Future<void> save(RunRecord record, List<ConsoleLine> log) async {}

  @override
  Future<List<ConsoleLine>> readLog(RunRecord record) async => const [];

  @override
  Future<String?> logPath(RunRecord record) async => null;

  @override
  Future<void> delete(RunRecord record) async {}
}
