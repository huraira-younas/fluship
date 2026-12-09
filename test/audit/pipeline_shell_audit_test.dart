// Audit tests: each asserts the correct behaviour, so a failure proves a bug.
import 'dart:io' show Directory, Platform;

import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/features/console/bloc/console_bloc.dart';
import 'package:fluship/features/console/models/console_line.dart';
import 'package:fluship/features/console/utils/console_line_buffer.dart';
import 'package:fluship/features/pipeline/bloc/pipeline_bloc.dart';
import 'package:fluship/features/pipeline/contracts/pipeline_config_source.dart';
import 'package:fluship/features/pipeline/contracts/pipeline_console_port.dart';
import 'package:fluship/features/pipeline/contracts/pipeline_executor.dart';
import 'package:fluship/services/console/console_session_pool.dart';
import 'package:fluship/services/console/models/shell_run_result.dart';
import 'package:fluship/services/console/runners/sh_shell_runner.dart';
import 'package:fluship/services/console/runners/shell_runner_factory.dart';
import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:fluship/services/system/power_service.dart';
import 'package:fluship/shared/models/app_info.dart';
import 'package:fluship/shared/models/common_cmd.dart';
import 'package:fluship/shared/models/post_build_config.dart';
import 'package:flutter_test/flutter_test.dart';

class _Config(final ConfigState _state, {final Duration persistDelay = .zero})
    implements PipelineConfigSource {
  @override
  ConfigState get state => _state;

  @override
  Future<void> persistActiveProfile() => Future.pause(persistDelay);
}

class _Port implements PipelineConsolePort {
  var createCalls = 0;
  final commands = <String>[];
  final lines = <ConsoleLine>[];

  @override
  Future<String> createSession({required String projectRoot}) async {
    createCalls++;
    return 's$createCalls';
  }

  @override
  Future<ShellRunResult> runCommand({
    required String sessionId,
    required String command,
  }) async {
    commands.add(command);
    await Future.pause(const Duration(milliseconds: 20));
    return const ShellRunResult(exitCode: 0);
  }

  @override
  Future<void> logLine({
    required ConsoleStream stream,
    required String sessionId,
    ConsoleLineKind? kind,
    required String text,
  }) async => lines.add(ConsoleLine(stream: stream, text: text));

  @override
  List<ConsoleLine> sessionLines(String sessionId) => List.of(lines);

  @override
  Future<void> disposeSession(String sessionId) async {}

  @override
  Future<void> cancelCommand(String sessionId) async {}
}

class _NullLogWriter implements PipelineLogWriter {
  @override
  Future<String> save({
    required String projectName,
    required String buildNumber,
    required List<ConsoleLine> lines,
    required String version,
    String? run,
  }) async => '';
}

class const _OkExecutor() extends PipelineExecutor {
  @override
  Future<PipelineStepResult> executeInternal(CommandStep step) async =>
      const PipelineStepResult(success: true);
}

ConfigState _config({required String projectRoot}) =>
    ConfigState.empty().copyWith(
      appInfo: AppInfoModel(
        flushipWorkspacePath: Directory.systemTemp.path,
        flutterProjectPath: projectRoot,
      ),
      commonCmd: const CommonCmdModel(enabled: true, clean: true),
    );

Future<ShellRunResult> _run(ShShellRunner runner, String command) => runner.run(
  command,
  onStdout: (_) {},
  onStderr: (_) {},
  onCwdChanged: (_) {},
);

void main() {
  group('shell runner (sh)', () {
    late ShShellRunner runner;
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('fluship_audit');
      runner = ShShellRunner();
      await runner.start(workingDirectory: dir.path);
    });

    tearDown(() async {
      await runner.dispose();
      await dir.delete(recursive: true);
    });

    test('A1 commit message with one double quote does not hang', () async {
      final step = GitStepBuilder.commit(message: 'Fix "login screen');
      final result = await _run(
        runner,
        step.command,
      ).timeout(const Duration(seconds: 5));
      expect(result.wasCancelled, isFalse);
    });

    test('A2 a command that reads stdin does not hang the shell', () async {
      final result = await _run(
        runner,
        'cat > /dev/null',
      ).timeout(const Duration(seconds: 5));
      expect(result.exitCode, 0);
    });

    test('A3 a command that reads one line keeps the real exit code', () async {
      final result = await _run(
        runner,
        'read answer; true',
      ).timeout(const Duration(seconds: 5));
      expect(result.exitCode, 0);
    });

    test('A4 shell exiting mid-command ends the run', () async {
      final result = await _run(
        runner,
        'exit 3',
      ).timeout(const Duration(seconds: 5));
      expect(result.exitCode, isNot(0));
    });

    test('A5 failing git step is reported as a failure', () async {
      // dir is not a git repository, so git push fails.
      final step = GitStepBuilder.push(branch: 'main');
      final result = await _run(
        runner,
        step.command,
      ).timeout(const Duration(seconds: 10));
      expect(result.exitCode, isNot(0));
    });

    test('A6 Power step does not run "power ..." in the shell', () async {
      final steps = resolvePostBuild(
        ConfigState.empty().copyWith(
          postBuild: const PostBuildConfigModel(powerConfig: PowerConfig()),
        ),
      );
      final power = steps.single;
      // Never call onExecute here: it would really shut the machine down.
      expect(power.isInternal, isTrue, reason: 'command: ${power.command}');
      expect(power.waitBefore, const PowerConfig().delay);
      final sleep = PowerService.commandFor(.sleep, .macos);
      expect(sleep.executable, 'pmset');
      expect(sleep.arguments, ['sleepnow']);
      expect(PowerService.commandFor(.lock, .windows).arguments, [
        'user32.dll,LockWorkStation',
      ]);
    });

    test('A7 stderr written just before exit reaches the log', () async {
      var lost = 0;
      for (var i = 0; i < 40; i++) {
        final err = StringBuffer();
        final result = await runner
            .run(
              'sh -c "echo boom-$i >&2; exit 2"',
              onStdout: (_) {},
              onStderr: err.write,
              onCwdChanged: (_) {},
            )
            .timeout(const Duration(seconds: 5));
        expect(result.exitCode, 2);
        if (!err.toString().contains('boom-$i')) lost++;
      }
      expect(lost, 0, reason: 'stderr lost in $lost of 40 runs');
    });

    test('A8 (control) output without a trailing newline parses', () async {
      final out = StringBuffer();
      final result = await runner
          .run(
            'printf abc; false',
            onStdout: out.write,
            onStderr: (_) {},
            onCwdChanged: (_) {},
          )
          .timeout(const Duration(seconds: 5));
      expect(result.exitCode, 1);
      expect(out.toString().trim(), 'abc');
    });

    test('A9 (control) cancel recovers a hung command and the shell '
        'works after', () async {
      final pending = _run(runner, 'sleep 30');
      await Future.pause(const Duration(milliseconds: 300));
      await runner.cancel();
      final cancelled = await pending.timeout(const Duration(seconds: 5));
      expect(cancelled.wasCancelled, isTrue);
      final next = await _run(
        runner,
        'true',
      ).timeout(const Duration(seconds: 10));
      expect(next.exitCode, 0);
    });
  }, skip: Platform.isWindows ? 'needs sh' : null);

  group('pipeline bloc', () {
    test('B1 a session that cannot start does not leave the run '
        'stuck in running', () async {
      final console = ConsoleBloc(
        pool: ConsoleSessionPool(factory: ShellRunnerFactory()),
      );
      final bloc = PipelineBloc(
        _NullLogWriter(),
        configSource: _Config(
          _config(projectRoot: '/definitely/missing/project/dir'),
        ),
        consolePort: ConsoleBlocPipelinePort(console),
        executor: const _OkExecutor(),
      );

      bloc.add(const RunPipeline());
      await Future.pause(const Duration(seconds: 2));

      expect(bloc.state.error, isNotNull, reason: 'createSession threw');
      expect(
        bloc.state.isRunning,
        isFalse,
        reason: 'steps: ${bloc.state.steps.map((s) => s.status).toList()}',
      );

      // Cancel cannot get it out either.
      bloc.add(const CancelPipeline());
      await Future.pause(const Duration(milliseconds: 300));
      expect(bloc.state.isRunning, isFalse);
    });

    test('B2 two quick RunPipeline events start only one run', () async {
      final port = _Port();
      final bloc = PipelineBloc(
        _NullLogWriter(),
        configSource: _Config(
          _config(projectRoot: '/project'),
          persistDelay: const Duration(milliseconds: 30),
        ),
        consolePort: port,
        executor: const _OkExecutor(),
      );

      bloc
        ..add(const RunPipeline())
        ..add(const RunPipeline());
      await Future.pause(const Duration(milliseconds: 50));
      while (bloc.state.isRunning) {
        await Future.pause(const Duration(milliseconds: 10));
      }

      expect(port.createCalls, 1);
      expect(port.commands, ['flutter clean']);
    });
  });

  group('console buffer', () {
    test('C1 the end of a long step output is kept', () {
      final lines = <ConsoleLine>[];
      final chunk = '${'x' * 1023}\n';
      for (var i = 0; i < 300; i++) {
        ConsoleLineBuffer.mergeChunkInPlace(
          lines: lines,
          stream: .stdout,
          chunk: chunk,
        );
      }
      ConsoleLineBuffer.mergeChunkInPlace(
        lines: lines,
        stream: .stdout,
        chunk: 'FAILURE: Build failed with an exception.\n',
      );
      expect(
        lines.last.text.contains('FAILURE: Build failed'),
        isTrue,
        reason: 'lines=${lines.length} lastLen=${lines.last.text.length}',
      );
    });
  });
}
