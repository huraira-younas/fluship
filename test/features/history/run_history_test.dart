import 'dart:async' show Completer;
import 'dart:io' show Directory, File;

import 'package:fluship/services/project_service.dart/project_profiles_store.dart';
import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/shared/models/release/release_target.dart';
import 'package:fluship/features/console/models/console_line.dart';
import 'package:fluship/services/history/run_history_store.dart';
import 'package:fluship/features/history/bloc/history_bloc.dart';
import 'package:fluship/services/history/reshare_service.dart';
import 'package:fluship/shared/models/history/run_record.dart';
import 'package:fluship/services/history/run_log_index.dart';
import 'package:fluship/services/distribution/distribution.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluship/core/shared_prefs/shared_prefs.dart';
import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:flutter_test/flutter_test.dart';

ConsoleLine _line(String text) => ConsoleLine(stream: .stdout, text: text);

RunRecord _record({
  required String id,
  List<String> artifacts = const [],
  String project = 'shop',
}) => RunRecord(
  steps: const [
    RunStepRecord(
      elapsed: Duration(seconds: 3),
      description: 'flutter clean',
      status: .completed,
      name: 'Clean',
      logStart: 0,
      id: .clean,
      logEnd: 2,
    ),
    RunStepRecord(
      errorMessage: 'Gradle failed',
      status: .failed,
      name: 'Build APK',
      id: .buildApk,
    ),
  ],
  links: const [(label: 'Drive', url: 'https://example.com/apk')],
  startedAt: DateTime.fromMillisecondsSinceEpoch(int.parse(id)),
  finishedAt: DateTime.fromMillisecondsSinceEpoch(int.parse(id) + 300000),
  summary: 'Pipeline finished with failed steps.',
  releaseNotes: 'Faster checkout',
  artifactsDir: '/outputs/shop',
  artifacts: artifacts,
  buildNumber: '17',
  status: .failed,
  version: '1.4.2',
  appName: 'Shop',
  project: project,
  branch: 'main',
  id: id,
);

void main() {
  group('RunRecord', () {
    test('survives a JSON round trip', () {
      final record = _record(id: '1', artifacts: ['/a/app.apk']);
      expect(RunRecord.fromJson(record.toJson()), record);
    });
  });

  group('RunLogIndex', () {
    test('splits the log at each step end line', () {
      final lines = [
        _line('started'),
        _line('cleaning'),
        _line('Clean finished'),
        _line('building'),
        _line('Build failed'),
      ];

      expect(
        RunLogIndex.ranges(lines, ['Clean finished', null, 'Build failed']),
        [(start: 0, end: 3), null, (start: 3, end: 5)],
      );
    });

    test('gives no range for a step whose end line is gone', () {
      expect(RunLogIndex.ranges([_line('tail')], ['Clean finished']), [null]);
    });
  });

  group('FileRunHistoryStore', () {
    late Directory root;
    late FileRunHistoryStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await SharedPrefs.i.init();
      root = await Directory.systemTemp.createTemp('fluship_history_test_');
      store = FileRunHistoryStore(
        FlushipWorkspacePaths(ProjectProfilesStore(), overrideRoot: root.path),
        keep: 2,
      );
    });

    tearDown(() => root.delete(recursive: true));

    test('saves, lists newest first, reads logs and prunes', () async {
      final changed = <String>[];
      final sub = store.changes.listen(changed.add);

      for (final id in ['1000', '2000', '3000']) {
        await store.save(_record(id: id), [_line('log $id')]);
      }

      final runs = await store.list('shop');
      expect(runs.map((run) => run.id), ['3000', '2000']);
      expect((await store.readLog(runs.first)).single.text, 'log 3000');
      expect(await store.logPath(runs.first), endsWith('3000.log'));
      expect(await store.list('other'), isEmpty);

      await store.delete(runs.first);
      expect((await store.list('shop')).map((run) => run.id), ['2000']);

      await Future.pause(Duration.zero);
      expect(changed, everyElement('shop'));
      await sub.cancel();
    });
  });

  group('HistoryBloc reshare', () {
    late Directory root;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await SharedPrefs.i.init();
      root = await Directory.systemTemp.createTemp('fluship_reshare_test_');
    });

    tearDown(() => root.delete(recursive: true));

    test('sends saved files through the handler without building', () async {
      final apk = File('${root.path}/app-release.apk');
      await apk.writeAsBytes(const [1, 2, 3]);
      final handler = _RecordingHandler();

      final bloc = HistoryBloc(
        reshare: ReshareService({.drive: handler}),
        store: FileRunHistoryStore(
          FlushipWorkspacePaths(
            ProjectProfilesStore(),
            overrideRoot: root.path,
          ),
        ),
      );

      final config = ReleaseChannel.drive.toggled(
        const DistributionConfigModel(),
        true,
      );
      final record = _record(
        artifacts: [apk.path, '${root.path}/gone.aab'],
        id: '1',
      );

      final done = Completer<void>();
      final sub = bloc.stream.listen((state) {
        if (state.reshare[ReleaseChannel.drive]?.stage == .sent) {
          done.complete();
        }
      });

      bloc.add(
        ReshareRun(channels: const [.drive], record: record, config: config),
      );
      await done.future.timeout(const Duration(seconds: 5));

      final context = handler.contexts.single;
      expect(context.snapshot.collectedArtifacts, [apk.path]);
      expect(context.snapshot.version, '1.4.2');
      expect(context.config.driveConfig?.enabled, isTrue);
      expect(bloc.state.isResharing, isFalse);

      await sub.cancel();
      await bloc.close();
    });
  });
}

class _RecordingHandler implements DistributionHandler {
  final contexts = <DistributionContext>[];

  @override
  String get name => 'Recording';

  @override
  Future<DistributionResult> run(DistributionContext context) async {
    contexts.add(context);
    await context.logger.logLine(DistributionResult.success('Uploading…'));
    return DistributionResult.success('Uploaded app-release.apk');
  }
}
