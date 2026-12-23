import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:fluship/services/distribution/distribution.dart';
import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/features/console/models/console_line.dart';
import 'package:fluship/features/pipeline/bloc/pipeline_bloc.dart';
import 'package:fluship/features/pipeline/contracts/pipeline_config_source.dart';
import 'package:fluship/features/pipeline/contracts/pipeline_console_port.dart';
import 'package:fluship/features/pipeline/models/pipeline_step_view.dart';
import 'package:fluship/features/pipeline/contracts/pipeline_executor.dart';
import 'package:fluship/services/console/models/shell_run_result.dart';
import 'package:fluship/shared/models/android_config.dart';
import 'package:fluship/shared/models/ios_config.dart';
import 'package:fluship/shared/models/app_info.dart';
import 'package:fluship/shared/models/common_cmd.dart';
import 'package:fluship/services/history/run_history_store.dart';
import 'package:fluship/shared/models/history/run_record.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dart:async' show Completer;

import 'dart:io' show Platform;

class FakePipelineConfigSource(var ConfigState _state)
    implements PipelineConfigSource {
  var persistCalls = 0;

  @override
  ConfigState get state => _state;

  set state(ConfigState value) => _state = value;

  @override
  Future<void> persistActiveProfile() async {
    persistCalls++;
  }
}

class FakePipelineConsolePort({
  /// Exit code reported for [failCommand]. Every other command exits 0.
  final int exitCode = 1,
  final String? failCommand,
  final bool delayStep = false,
  final bool failAll = false,
}) implements PipelineConsolePort {
  final commands = <String>[];
  final logLines = <String>[];
  final capturedLines = <ConsoleLine>[];
  var cancelCalls = 0;
  var disposeCalls = 0;
  var createCalls = 0;
  var _cancelNextRun = false;
  var _sessionCounter = 0;
  String? activeSessionId;

  @override
  Future<String> createSession({required String projectRoot}) async {
    createCalls++;
    activeSessionId = 'fake_pipeline_${++_sessionCounter}';
    return activeSessionId!;
  }

  @override
  Future<ShellRunResult> runCommand({
    required String sessionId,
    required String command,
  }) async {
    commands.add(command);
    capturedLines.add(ConsoleLine(stream: .input, text: '> $command'));

    if (delayStep) {
      await Future.pause(const Duration(milliseconds: 50));
    }

    if (_cancelNextRun) {
      _cancelNextRun = false;
      return const ShellRunResult(exitCode: 1, wasCancelled: true);
    }

    final failed = failAll || (failCommand != null && command == failCommand);
    final resultCode = failed ? exitCode : 0;

    capturedLines.add(ConsoleLine(stream: .system, text: '[exit $resultCode]'));
    return ShellRunResult(exitCode: resultCode);
  }

  @override
  Future<void> logLine({
    required String sessionId,
    required ConsoleStream stream,
    required String text,
    ConsoleLineKind? kind,
  }) async {
    logLines.add(text);
    capturedLines.add(ConsoleLine(stream: stream, text: text, kind: kind));
  }

  @override
  List<ConsoleLine> sessionLines(String sessionId) {
    return List<ConsoleLine>.from(capturedLines);
  }

  @override
  Future<void> cancelCommand(String sessionId) async {
    cancelCalls++;
    _cancelNextRun = true;
  }

  @override
  Future<void> disposeSession(String sessionId) async {
    disposeCalls++;
    if (activeSessionId == sessionId) {
      activeSessionId = null;
    }
  }
}

class FakePipelineLogWriter implements PipelineLogWriter {
  List<ConsoleLine>? lastLines;
  String? lastProjectName;
  String? lastVersion;
  String? lastBuildNumber;

  @override
  Future<String> save({
    required String projectName,
    required String buildNumber,
    required List<ConsoleLine> lines,
    required String version,
    String? run,
  }) async {
    lastProjectName = projectName;
    lastBuildNumber = buildNumber;
    lastLines = List<ConsoleLine>.from(lines);
    lastVersion = version;
    return 'outputs/reelstay/v1.5.4/5700/logs.txt';
  }
}

ConfigState _configWithSteps() {
  return ConfigState.empty().copyWith(
    appInfo: const AppInfoModel(
      flushipWorkspacePath: '/fluship',
      flutterProjectPath: '/project',
    ),
    commonCmd: const CommonCmdModel(enabled: true, clean: true),
    android: const AndroidConfigModel(enabled: true, buildAab: true),
  );
}

/// Clean, Build App Bundle, Collect App Bundle, Build APK, Collect APK.
ConfigState _configWithBothAndroidBuilds() {
  return _configWithSteps().copyWith(
    android: const AndroidConfigModel(
      buildType: .apk,
      buildAab: true,
      enabled: true,
    ),
  );
}

ConfigState _configWithSwiftPackages() {
  return _configWithSteps().copyWith(
    commonCmd: const CommonCmdModel(enabled: false),
    android: const AndroidConfigModel(enabled: false),
    ios: IosConfigModel(enabled: true, swiftPackages: true),
  );
}

ConfigState _configWithReport() {
  return _configWithSteps().copyWith(
    distribution: const DistributionConfigModel(
      enabled: true,
      reportRecipient: ReportRecipientConfig(
        reportRecipient: 'dev@example.com',
        gmailAddress: 'sender@gmail.com',
        buildReport: true,
        appPassword: 'secret',
      ),
    ),
  );
}

ConfigState _configWithStepsAndAppInfo() {
  return _configWithSteps().copyWith(
    appInfo: const AppInfoModel(
      flushipWorkspacePath: '/fluship',
      flutterProjectPath: '/project',
      appName: 'ReelStay',
      buildNumber: '5700',
      version: '1.5.4',
    ),
  );
}

Future<void> _pumpBloc(PipelineBloc bloc) async {
  await Future.pause();
}

Future<void> _runToCompletion(PipelineBloc bloc) async {
  await _pumpBloc(bloc);
  while (bloc.state.isRunning) {
    await Future.pause(const Duration(milliseconds: 10));
  }
}

Map<String, PipelineStepStatus> _statusByName(PipelineBloc bloc) => {
  for (final step in bloc.state.steps) step.name: step.status,
};

void main() {
  group('PipelineBloc', () {
    test('persists config and runs shell steps in order', () async {
      final config = FakePipelineConfigSource(_configWithSteps());
      final console = FakePipelineConsolePort();
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
        executor: const _StubPipelineExecutor(),
      );

      bloc.add(const RunPipeline());
      await _pumpBloc(bloc);

      while (bloc.state.isRunning) {
        await Future.pause(const Duration(milliseconds: 10));
      }

      expect(config.persistCalls, 1);
      expect(console.createCalls, 1);
      expect(console.disposeCalls, 0);
      expect(console.commands, [
        'flutter clean',
        'flutter build aab --release',
      ]);
      expect(bloc.state.runStatus, PipelineRunStatus.completed);
      expect(
        bloc.state.steps.map((step) => step.status),
        everyElement(PipelineStepStatus.completed),
      );
      expect(bloc.state.steps.every((step) => step.elapsed != null), isTrue);
      expect(
        console.logLines.any((line) => line.contains('finished in')),
        isTrue,
      );
      expect(
        console.logLines.any((line) => line.contains('Pipeline completed')),
        isTrue,
      );

      await bloc.close();
    });

    test('fails when no project path is set', () async {
      final config = FakePipelineConfigSource(ConfigState.empty());
      final console = FakePipelineConsolePort();
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
      );

      bloc.add(const RunPipeline());
      await _pumpBloc(bloc);

      expect(bloc.state.runStatus, PipelineRunStatus.failed);
      expect(console.commands, isEmpty);
      expect(console.createCalls, 0);

      await bloc.close();
    });

    test('fails when pipeline has no steps', () async {
      final config = FakePipelineConfigSource(
        ConfigState.empty().copyWith(
          appInfo: const AppInfoModel(
            flushipWorkspacePath: '/fluship',
            flutterProjectPath: '/project',
          ),
        ),
      );
      final console = FakePipelineConsolePort();
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
      );

      bloc.add(const RunPipeline());
      await _pumpBloc(bloc);

      expect(bloc.state.runStatus, PipelineRunStatus.failed);
      expect(bloc.state.summaryMessage, contains('No pipeline steps'));
      expect(console.createCalls, 0);

      await bloc.close();
    });

    test('skips the collect step when its build fails', () async {
      final config = FakePipelineConfigSource(_configWithBothAndroidBuilds());
      final console = FakePipelineConsolePort(
        failCommand: 'flutter build aab --release',
      );
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
        executor: const _StubPipelineExecutor(),
      );

      bloc.add(const RunPipeline());
      await _runToCompletion(bloc);

      expect(_statusByName(bloc), {
        'Clean': PipelineStepStatus.completed,
        'Build App Bundle': PipelineStepStatus.failed,
        'Collect App Bundle': PipelineStepStatus.skipped,
        'Build APK': PipelineStepStatus.completed,
        'Collect APK': PipelineStepStatus.completed,
      });
      expect(bloc.state.runStatus, PipelineRunStatus.failed);
      expect(bloc.state.summaryMessage, contains('finished with failed steps'));
      expect(console.disposeCalls, 0);

      await bloc.close();
      expect(console.disposeCalls, 1);
    });

    test('resume keeps finished steps and runs the rest', () async {
      final config = FakePipelineConfigSource(
        _configWithBothAndroidBuilds().copyWith(activeProject: 'shop'),
      );
      final console = FakePipelineConsolePort(
        failCommand: 'flutter build aab --release',
      );
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
        executor: const _StubPipelineExecutor(),
      );

      bloc.add(const RunPipeline());
      await _runToCompletion(bloc);
      expect(bloc.state.canResume, isTrue);
      final firstRun = console.commands.length;

      bloc.add(const RunPipeline(resume: true));
      await _runToCompletion(bloc);

      expect(console.commands.sublist(firstRun), [
        'flutter build aab --release',
      ]);
      expect(_statusByName(bloc), {
        'Clean': PipelineStepStatus.completed,
        'Build App Bundle': PipelineStepStatus.failed,
        'Collect App Bundle': PipelineStepStatus.skipped,
        'Build APK': PipelineStepStatus.completed,
        'Collect APK': PipelineStepStatus.completed,
      });

      bloc.add(const RunPipeline());
      await _runToCompletion(bloc);
      expect(console.commands.sublist(firstRun + 1).first, 'flutter clean');

      await bloc.close();
    });

    test('skips every remaining step when a critical step fails', () async {
      final config = FakePipelineConfigSource(_configWithBothAndroidBuilds());
      final console = FakePipelineConsolePort(failCommand: 'flutter clean');
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
        executor: const _StubPipelineExecutor(),
      );

      bloc.add(const RunPipeline());
      await _runToCompletion(bloc);

      expect(bloc.state.steps.first.status, PipelineStepStatus.failed);
      expect(
        bloc.state.steps.skip(1).every((step) => step.status == .skipped),
        isTrue,
      );
      expect(console.commands, ['flutter clean']);
      expect(bloc.state.runStatus, PipelineRunStatus.failed);

      await bloc.close();
    });

    test('still sends the build report after an aborting failure', () async {
      final config = FakePipelineConfigSource(_configWithReport());
      final console = FakePipelineConsolePort(failCommand: 'flutter clean');
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
        executor: const _StubPipelineExecutor(),
        distributions: {
          DistributionStepKind.report: const _FakeDistributionHandler(),
        },
      );

      bloc.add(const RunPipeline());
      await _runToCompletion(bloc);

      expect(_statusByName(bloc), {
        'Clean': PipelineStepStatus.failed,
        'Build App Bundle': PipelineStepStatus.skipped,
        'Collect App Bundle': PipelineStepStatus.skipped,
        'Send Build Report': PipelineStepStatus.completed,
      });
      expect(bloc.state.runStatus, PipelineRunStatus.failed);

      await bloc.close();
    });

    test('still sends to WhatsApp after an aborting failure', () async {
      final config = FakePipelineConfigSource(
        _configWithReport().copyWith(
          distribution: _configWithReport().distribution.copyWith(
            whatsappConfig: const WhatsAppConfig(
              recipientId: 'user:1',
              apiKey: 'key',
              enabled: true,
            ),
          ),
        ),
      );
      final console = FakePipelineConsolePort(failCommand: 'flutter clean');
      final whatsapp = _RecordingDistributionHandler();
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
        distributions: {
          DistributionStepKind.report: const _FakeDistributionHandler(),
          DistributionStepKind.whatsapp: whatsapp,
        },
      );

      bloc.add(const RunPipeline());
      await _runToCompletion(bloc);

      expect(_statusByName(bloc), {
        'Clean': PipelineStepStatus.failed,
        'Build App Bundle': PipelineStepStatus.skipped,
        'Collect App Bundle': PipelineStepStatus.skipped,
        'Send Build Report': PipelineStepStatus.completed,
        'Send to WhatsApp': PipelineStepStatus.completed,
      });

      // It runs last, so it sees how every other step ended.
      final seen = {
        for (final step in whatsapp.snapshot!.steps) step.name: step.status,
      };
      expect(seen['Clean'], PipelineStepStatus.failed);
      expect(seen['Send Build Report'], PipelineStepStatus.completed);
      expect(whatsapp.snapshot!.runStatus, PipelineRunStatus.failed);

      await bloc.close();
    });

    test('hands a link an upload published to the WhatsApp step', () async {
      final config = FakePipelineConfigSource(
        _configWithSteps().copyWith(
          distribution: const DistributionConfigModel(
            enabled: true,
            playstore: GooglePlayConsoleConfig(
              saJsonPath: '/secrets/play.json',
              distribution: .internal,
              packageName: 'com.demo',
            ),
            whatsappConfig: WhatsAppConfig(
              recipientId: 'user:1',
              apiKey: 'key',
              enabled: true,
            ),
          ),
        ),
      );
      final whatsapp = _RecordingDistributionHandler();
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: FakePipelineConsolePort(),
        executor: const _NothingToCollectExecutor(),
        distributions: {
          DistributionStepKind.playStore: const _LinkDistributionHandler(),
          DistributionStepKind.whatsapp: whatsapp,
        },
      );

      bloc.add(const RunPipeline());
      await _runToCompletion(bloc);

      expect(bloc.state.steps.map((s) => s.name), [
        'Clean',
        'Build App Bundle',
        'Collect App Bundle',
        'Upload to Play Store',
        'Send to WhatsApp',
      ]);
      expect(whatsapp.snapshot!.links, {'Store': 'https://example.com/build'});

      await bloc.close();
    });

    test('removing a pending step also drops what depends on it', () async {
      final config = FakePipelineConfigSource(_configWithBothAndroidBuilds());
      final console = FakePipelineConsolePort(delayStep: true);
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
        executor: const _StubPipelineExecutor(),
      );

      bloc.add(const RunPipeline());
      await _pumpBloc(bloc);

      final apkIndex = bloc.state.steps.indexWhere(
        (step) => step.name == 'Build APK',
      );
      bloc.add(RemovePipelineStep(apkIndex));
      await _runToCompletion(bloc);

      expect(_statusByName(bloc), {
        'Clean': PipelineStepStatus.completed,
        'Build App Bundle': PipelineStepStatus.completed,
        'Collect App Bundle': PipelineStepStatus.completed,
        'Build APK': PipelineStepStatus.skipped,
        'Collect APK': PipelineStepStatus.skipped,
      });
      expect(console.commands, isNot(contains('flutter build apk --release')));
      expect(bloc.state.runStatus, PipelineRunStatus.completed);

      await bloc.close();
    });

    test('ignores removal of a step that already ran', () async {
      final config = FakePipelineConfigSource(_configWithSteps());
      final console = FakePipelineConsolePort(delayStep: true);
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
        executor: const _StubPipelineExecutor(),
      );

      bloc.add(const RunPipeline());
      await _pumpBloc(bloc);

      bloc.add(const RemovePipelineStep(0));
      await _runToCompletion(bloc);

      expect(bloc.state.steps.first.status, PipelineStepStatus.completed);
      expect(bloc.state.runStatus, PipelineRunStatus.completed);

      await bloc.close();
    });

    test('retries a failed step with its recovery command', () async {
      final config = FakePipelineConfigSource(_configWithSwiftPackages());
      final console = FakePipelineConsolePort(
        failCommand: 'flutter build ios --config-only --no-codesign',
      );
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
        executor: const _StubPipelineExecutor(),
      );

      bloc.add(const RunPipeline());
      await _runToCompletion(bloc);

      expect(console.commands, [
        'flutter build ios --config-only --no-codesign',
        'rm -rf build/ios/SourcePackages && '
            'flutter build ios --config-only --no-codesign',
      ]);
      expect(
        console.logLines.any((line) => line.contains('retrying with')),
        isTrue,
      );
      expect(bloc.state.steps.single.status, PipelineStepStatus.completed);
      expect(bloc.state.runStatus, PipelineRunStatus.completed);

      await bloc.close();
    }, skip: Platform.isMacOS ? null : 'iOS steps only resolve on macOS');

    test('fails the step when the recovery command also fails', () async {
      final config = FakePipelineConfigSource(_configWithSwiftPackages());
      final console = FakePipelineConsolePort(failAll: true);
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
        executor: const _StubPipelineExecutor(),
      );

      bloc.add(const RunPipeline());
      await _runToCompletion(bloc);

      expect(console.commands, hasLength(2));
      expect(bloc.state.steps.single.status, PipelineStepStatus.failed);
      expect(bloc.state.runStatus, PipelineRunStatus.failed);

      await bloc.close();
    }, skip: Platform.isMacOS ? null : 'iOS steps only resolve on macOS');

    test('cancel marks pipeline as cancelled', () async {
      final config = FakePipelineConfigSource(_configWithSteps());
      final console = FakePipelineConsolePort(delayStep: true);
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
      );

      bloc.add(const RunPipeline());
      await _pumpBloc(bloc);

      await Future.pause(const Duration(milliseconds: 10));
      bloc.add(const CancelPipeline());

      while (bloc.state.isRunning) {
        await Future.pause(const Duration(milliseconds: 10));
      }

      expect(bloc.state.runStatus, PipelineRunStatus.cancelled);
      expect(bloc.state.steps.any((step) => step.status == .cancelled), isTrue);
      expect(bloc.state.steps.every((step) => step.status != .failed), isTrue);
      expect(console.cancelCalls, greaterThan(0));
      expect(console.disposeCalls, 0);

      await bloc.close();
      expect(console.disposeCalls, 1);
    });

    test('a run after cancel starts again from the first step', () async {
      final config = FakePipelineConfigSource(_configWithSteps());
      final console = FakePipelineConsolePort(delayStep: true);
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
        executor: const _StubPipelineExecutor(),
      );

      final summaries = <String>[];
      final sub = bloc.stream.listen((s) => summaries.add(s.summaryMessage));

      bloc.add(const RunPipeline());
      await _pumpBloc(bloc);
      await Future.pause(const Duration(milliseconds: 10));
      bloc.add(const CancelPipeline());
      await _runToCompletion(bloc);

      expect(bloc.state.runStatus, PipelineRunStatus.cancelled);
      expect(summaries, contains('Cancelling…'));

      final firstRunCommands = List<String>.of(console.commands);
      final stepCount = bloc.state.steps.length;
      final shellStepCount = stepCount - 1; // the collect step is internal
      expect(firstRunCommands.length, lessThan(shellStepCount));

      bloc.add(const RunPipeline());
      await _runToCompletion(bloc);

      final secondRunCommands = console.commands.sublist(
        firstRunCommands.length,
      );

      expect(console.createCalls, 2);
      expect(bloc.state.runStatus, PipelineRunStatus.completed);
      expect(bloc.state.steps, hasLength(stepCount));
      expect(bloc.state.steps.every((s) => s.status == .completed), isTrue);
      expect(secondRunCommands, hasLength(shellStepCount));
      expect(secondRunCommands.first, firstRunCommands.first);

      await sub.cancel();
      await bloc.close();
    });

    test('dismiss resets panel to idle', () async {
      final config = FakePipelineConfigSource(
        ConfigState.empty().copyWith(
          appInfo: const AppInfoModel(
            flushipWorkspacePath: '/fluship',
            flutterProjectPath: '/project',
          ),
        ),
      );
      final console = FakePipelineConsolePort();
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
      );

      bloc.add(const RunPipeline());
      await _pumpBloc(bloc);

      expect(bloc.state.isPanelVisible, isTrue);

      bloc.add(const DismissPipelinePanel());
      await _pumpBloc(bloc);

      expect(bloc.state.runStatus, PipelineRunStatus.idle);
      expect(bloc.state.isPanelVisible, isFalse);

      await bloc.close();
    });

    test('logs internal steps to console without shell commands', () async {
      final config = FakePipelineConfigSource(
        ConfigState.empty().copyWith(
          appInfo: const AppInfoModel(
            flushipWorkspacePath: '/fluship',
            flutterProjectPath: '/project',
            buildNumber: '2',
            version: '1.1.0',
          ),
        ),
      );
      final console = FakePipelineConsolePort();
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
        executor: const _StubPipelineExecutor(),
      );

      bloc.add(const RunPipeline());
      await _pumpBloc(bloc);

      while (bloc.state.isRunning) {
        await Future.pause(const Duration(milliseconds: 10));
      }

      expect(console.createCalls, 1);
      expect(console.commands, isEmpty);
      expect(
        console.logLines.any((line) => line.contains('Bump Version')),
        isTrue,
      );
      expect(
        console.logLines.any(
          (line) => line.contains('Bump Version finished in'),
        ),
        isTrue,
      );
      expect(bloc.state.runStatus, PipelineRunStatus.completed);
      expect(bloc.state.steps.single.name, 'Bump Version');

      await bloc.close();
    });

    test('saves full pipeline console output to logs file', () async {
      final config = FakePipelineConfigSource(_configWithStepsAndAppInfo());
      final console = FakePipelineConsolePort();
      final logWriter = FakePipelineLogWriter();
      final bloc = PipelineBloc(
        logWriter,
        configSource: config,
        consolePort: console,
        executor: const _StubPipelineExecutor(),
      );

      bloc.add(const RunPipeline());
      await _pumpBloc(bloc);

      while (bloc.state.isRunning) {
        await Future.pause(const Duration(milliseconds: 10));
      }

      expect(logWriter.lastProjectName, 'ReelStay');
      expect(logWriter.lastLines, isNotNull);
      expect(logWriter.lastLines, isNotEmpty);
      expect(
        logWriter.lastLines!.any((line) => line.text.contains('flutter clean')),
        isTrue,
      );
      expect(
        console.logLines.any(
          (line) => line.contains('Log saved to outputs/reelstay/'),
        ),
        isTrue,
      );

      await bloc.close();
    });

    test('surfaces upload progress on the running step', () async {
      final config = FakePipelineConfigSource(
        _configWithSteps().copyWith(
          distribution: const DistributionConfigModel(
            enabled: true,
            playstore: GooglePlayConsoleConfig(
              distribution: .internal,
              packageName: 'com.example.demo',
              saJsonPath: '/secrets/play-sa.json',
            ),
          ),
        ),
      );
      final console = FakePipelineConsolePort();
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: config,
        consolePort: console,
        executor: const _NothingToCollectExecutor(),
        distributions: {
          DistributionStepKind.playStore: const _ProgressDistributionHandler(),
        },
      );

      bloc.add(const RunPipeline());
      await _pumpBloc(bloc);

      PipelineUploadProgress? seen;
      while (bloc.state.isRunning) {
        for (final step in bloc.state.steps) {
          seen ??= step.upload;
        }
        await Future.pause(const Duration(milliseconds: 10));
      }

      expect(seen?.channel, UploadChannel.play);
      expect(seen?.percent, 50);
      expect(console.logLines.any((line) => line.contains('50%')), isTrue);
      expect(bloc.state.steps.last.status, PipelineStepStatus.completed);

      await bloc.close();
    });

    test('records the run with each step\'s part of the log', () async {
      final history = _FakeRunHistoryStore();
      final bloc = PipelineBloc(
        FakePipelineLogWriter(),
        configSource: FakePipelineConfigSource(_configWithSteps()),
        consolePort: FakePipelineConsolePort(),
        executor: const _StubPipelineExecutor(),
        history: history,
      );

      bloc.add(const RunPipeline());
      final (:record, :log) = await history.saved.future.timeout(
        const Duration(seconds: 5),
      );

      expect(record.status, PipelineRunStatus.completed);
      expect(record.steps.first.name, 'Clean');
      expect(record.steps.every((step) => step.hasLog), isTrue);

      final clean = record.steps.first;
      final cleanLog = [
        for (final line in log.sublist(clean.logStart!, clean.logEnd!))
          line.text,
      ];
      expect(cleanLog, contains('> flutter clean'));
      expect(cleanLog, isNot(contains('> flutter build aab --release')));

      await bloc.close();
    });
  });
}

/// Runs every internal step but the collect one, which has no file to find.
class const _NothingToCollectExecutor() extends PipelineExecutor {
  @override
  Future<PipelineStepResult> executeInternal(CommandStep step) async =>
      step.id == .collectAab
      ? const PipelineStepResult(success: true)
      : await super.executeInternal(step);
}

class const _StubPipelineExecutor() extends PipelineExecutor {
  @override
  Future<PipelineStepResult> executeInternal(CommandStep step) async {
    return const PipelineStepResult(success: true);
  }
}

class _RecordingDistributionHandler implements DistributionHandler {
  PipelineRunSnapshot? snapshot;

  @override
  String get name => 'Recording';

  @override
  Future<DistributionResult> run(DistributionContext context) async {
    snapshot = context.snapshot;
    return DistributionResult.success('ok');
  }
}

class const _LinkDistributionHandler() implements DistributionHandler {
  @override
  String get name => 'Link';

  @override
  Future<DistributionResult> run(DistributionContext context) async {
    context.publishLink('Store', 'https://example.com/build');
    return DistributionResult.success('ok');
  }
}

class const _FakeDistributionHandler() implements DistributionHandler {
  @override
  String get name => 'Fake';

  @override
  Future<DistributionResult> run(DistributionContext context) async =>
      DistributionResult.success('ok');
}

class const _ProgressDistributionHandler() implements DistributionHandler {
  @override
  String get name => 'Play Store Upload';

  @override
  Future<DistributionResult> run(DistributionContext context) async {
    context.notifyUploadProgress(
      channel: .play,
      fileName: 'app.aab',
      bytes: 50,
      total: 100,
      percent: 50,
    );
    await Future.pause(const Duration(milliseconds: 80));
    return DistributionResult.success('ok');
  }
}

class _FakeRunHistoryStore implements RunHistoryStore {
  final saved = Completer<({RunRecord record, List<ConsoleLine> log})>();

  @override
  Stream<String> get changes => const Stream.empty();

  @override
  Future<void> save(RunRecord record, List<ConsoleLine> log) async =>
      saved.complete((record: record, log: log));

  @override
  Future<List<RunRecord>> list(String project) async => const [];

  @override
  Future<List<ConsoleLine>> readLog(RunRecord record) async => const [];

  @override
  Future<String?> logPath(RunRecord record) async => null;

  @override
  Future<void> delete(RunRecord record) async {}
}
