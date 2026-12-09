// UI crash audit. Each test states the correct behavior, so a failing test
// marks a confirmed defect. Nothing here talks to the network.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

import 'dart:async' show Completer;
import 'dart:io' show Directory, File;

import 'package:fluship/app.dart';
import 'package:fluship/core/navigator.dart';
import 'package:fluship/core/shared_prefs/shared_prefs.dart';
import 'package:fluship/di/locator.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/features/console/bloc/console_bloc.dart';
import 'package:fluship/features/console/models/console_line.dart';
import 'package:fluship/features/console/models/console_session.dart';
import 'package:fluship/features/console/widgets/console_output.dart';
import 'package:fluship/features/file_manager/bloc/file_manager_bloc.dart';
import 'package:fluship/features/file_manager/routes.dart';
import 'package:fluship/features/file_manager/widgets/file_manager_breadcrumb.dart';
import 'package:fluship/features/pipeline/bloc/pipeline_bloc.dart';
import 'package:fluship/features/pipeline/contracts/pipeline_config_source.dart';
import 'package:fluship/features/pipeline/contracts/pipeline_console_port.dart';
import 'package:fluship/features/pipeline/contracts/pipeline_executor.dart';
import 'package:fluship/features/pipeline/models/pipeline_step_view.dart';
import 'package:fluship/features/process_manager/bloc/process_manager_bloc.dart';
import 'package:fluship/services/console/contracts/console_session_pool.dart';
import 'package:fluship/services/console/models/shell_run_result.dart';
import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:fluship/services/process/process.dart';
import 'package:fluship/services/project_service.dart/project_profiles_store.dart';
import 'package:fluship/shared/models/app_info.dart';
import 'package:fluship/shared/models/common_cmd.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ---------------------------------------------------------------------------
// Fakes
// ---------------------------------------------------------------------------

class _FakePool({final Map<String, int> tracked = const {}})
    implements IConsoleSessionPool {
  @override
  Map<String, int> get trackedShellPids => tracked;

  @override
  Set<int> get trackedShellPidSet => tracked.values.toSet();

  @override
  Future<void> create({
    required String projectRoot,
    required String sessionId,
  }) async {}

  @override
  Future<void> dispose(String sessionId) async {}

  @override
  Future<ShellRunResult> run(
    String sessionId,
    String command, {
    required void Function(String cwd) onCwdChanged,
    required void Function(String chunk) onStdout,
    required void Function(String chunk) onStderr,
  }) async => const ShellRunResult(exitCode: 0);

  @override
  Future<void> cancel(String sessionId) async {}

  @override
  Future<void> disposeAll() async {}

  @override
  bool hasSession(String sessionId) => false;

  @override
  int get sessionCount => 0;
}

/// Returns [rows]. The first call waits on [gate] when one is given, like a
/// slow `ps` or PowerShell start.
class _FakeEnumerator({
  final List<RawProcessRow> rows = const [],
  final Completer<void>? gate,
}) extends ProcessEnumerator {
  var calls = 0;

  @override
  bool get isSupported => true;

  @override
  Future<List<RawProcessRow>> listProcesses() async {
    calls++;
    if (calls == 1 && gate != null) await gate!.future;
    return rows;
  }
}

class _FakeConfigSource(final ConfigState _state)
    implements PipelineConfigSource {
  @override
  ConfigState get state => _state;

  /// The real one writes the profile JSON to disk.
  @override
  Future<void> persistActiveProfile() =>
      Future.pause(const Duration(milliseconds: 30));
}

class _FakeConsolePort() implements PipelineConsolePort {
  var createCalls = 0;
  final commands = <String>[];

  @override
  Future<String> createSession({required String projectRoot}) async {
    createCalls++;
    return 'audit_$createCalls';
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
  }) async {}

  @override
  List<ConsoleLine> sessionLines(String sessionId) => const [];

  @override
  Future<void> disposeSession(String sessionId) async {}

  @override
  Future<void> cancelCommand(String sessionId) async {}
}

class _FakeLogWriter() implements PipelineLogWriter {
  @override
  Future<String> save({
    required String projectName,
    required String buildNumber,
    required List<ConsoleLine> lines,
    required String version,
    String? run,
  }) async => '/tmp/logs.txt';
}

class const _StubExecutor() extends PipelineExecutor {
  @override
  Future<PipelineStepResult> executeInternal(CommandStep step) async =>
      const PipelineStepResult(success: true);
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Collects every FlutterError (overflow, build exceptions) while [body]
/// runs, described at once while the failing widget is still mounted.
Future<List<String>> _collectErrors(Future<void> Function() body) async {
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (e) {
    final info = [
      for (final node in e.informationCollector?.call() ?? <DiagnosticsNode>[])
        node.toStringDeep(),
    ].join('\n').split('\n');
    final where = info
        .where((l) => l.contains('/lib/') || l.contains('←'))
        .take(2)
        .map((l) => l.trim())
        .join(' | ');
    errors.add('${e.exceptionAsString().split('\n').first} @ $where');
  };
  try {
    await body();
  } finally {
    FlutterError.onError = previous;
  }
  return errors;
}

String _describe(List<String> errors) => errors.toSet().join('\n');

Future<void> _settle(WidgetTester tester, {int rounds = 25}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future.pause(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _openTab(WidgetTester tester, String label) async {
  final nav = find.byTooltip(label);
  await tester.tap(
    nav.evaluate().isEmpty ? find.text(label).first : nav.first,
    warnIfMissed: false,
  );
  await _settle(tester);
}

/// A java command line as long as a Kotlin or Gradle daemon's classpath.
String _longJava(String root, int i) =>
    '/usr/bin/java -Xmx2g -cp ${List.generate(300, (j) => '$root/.gradle/caches/jar-$i-$j.jar').join(':')} '
    'org.gradle.launcher.daemon.bootstrap.GradleDaemon 8.9';

void main() {
  // -------------------------------------------------------------------------
  group('ProcessEnumerator parsing of odd ps / PowerShell output', () {
    test('unix: blank, non-numeric, huge, and short lines never throw', () {
      final longCommand = 'java ${'x' * 200000}';
      final output = [
        '',
        '   ',
        'PID PPID RSS COMMAND',
        'abc def 12 flutter',
        '99999999999999999999999 1 10 flutter',
        '12 1 100',
        '13 1',
        '14 1 2048 $longCommand',
        '15\t1\t2048\tdart run',
        '16 1 2048 ${'\u0000'}weird',
        '17 1 2048 /path/with spaces/flutter build apk\r',
      ].join('\n');

      final rows = ProcessEnumerator.parseUnixOutput(output);
      final byPid = {for (final r in rows) r.pid: r};

      expect(byPid.containsKey(14), isTrue);
      expect(byPid[14]!.command.length, longCommand.length);
      expect(byPid[15]!.command, 'dart run');
      expect(byPid[17]!.command, '/path/with spaces/flutter build apk');
      expect(byPid.containsKey(13), isFalse);
    });

    test('unix: "pid ppid rss" with an empty command is skipped, not read '
        'as a process whose command is the rss number', () {
      final rows = ProcessEnumerator.parseUnixOutput('12 1 100\n');
      expect(
        rows,
        isEmpty,
        reason: 'got command "${rows.firstOrNull?.command}"',
      );
    });

    test('windows: empty, header-only, short, and quoted rows never throw', () {
      expect(ProcessEnumerator.parseWindowsOutput(''), isEmpty);
      expect(
        ProcessEnumerator.parseWindowsOutput(
          '"ProcessId","ParentProcessId","WorkingSetSize","CommandLine"\r\n',
        ),
        isEmpty,
      );

      final rows = ProcessEnumerator.parseWindowsOutput(
        '"ProcessId","ParentProcessId","WorkingSetSize","CommandLine"\r\n'
        '"4","0","4096",""\r\n'
        '"x","0","4096","bad"\r\n'
        '"10","4"\r\n'
        '"11","4","","java ""quoted"", with, commas"\r\n'
        '"12","4","999999999999999999999999","unterminated\r\n'
        '"13","4","2048","${'y' * 100000}"\r\n',
      );
      final byPid = {for (final r in rows) r.pid: r};

      expect(byPid.keys, containsAll([11, 12, 13]));
      expect(byPid[11]!.command, 'java "quoted", with, commas');
      expect(byPid[11]!.memoryKb, isNull);
      expect(byPid[12]!.memoryKb, isNull);
    });
  });

  // -------------------------------------------------------------------------
  group('ProcessManagerBloc refresh timer', () {
    test('leaving Processes while the first refresh is still running stops '
        'the 2 s poll', () async {
      final gate = Completer<void>();
      final enumerator = _FakeEnumerator(gate: gate);
      final bloc = ProcessManagerBloc(
        sessionPool: _FakePool(),
        enumerator: enumerator,
      );

      // initState post-frame, then dispose of the screen.
      bloc.add(const ProcessManagerVisibilityChanged(isVisible: true));
      await Future.pause(const Duration(milliseconds: 20));
      bloc.add(const ProcessManagerVisibilityChanged(isVisible: false));
      await Future.pause(const Duration(milliseconds: 20));
      gate.complete();
      await Future.pause(const Duration(milliseconds: 20));

      final callsWhenHidden = enumerator.calls;
      await Future.pause(const Duration(milliseconds: 4500));
      final extra = enumerator.calls - callsWhenHidden;
      await bloc.close();

      expect(
        extra,
        0,
        reason: 'polled $extra more times after the screen left',
      );
    });

    test('two quick visits leave at most one poll timer', () async {
      final gate = Completer<void>();
      final enumerator = _FakeEnumerator(gate: gate);
      final bloc = ProcessManagerBloc(
        sessionPool: _FakePool(),
        enumerator: enumerator,
      );

      // Enter, leave, enter again before the first ps returns.
      bloc.add(const ProcessManagerVisibilityChanged(isVisible: true));
      await Future.pause(const Duration(milliseconds: 10));
      bloc.add(const ProcessManagerVisibilityChanged(isVisible: false));
      bloc.add(const ProcessManagerVisibilityChanged(isVisible: true));
      await Future.pause(const Duration(milliseconds: 10));
      gate.complete();
      await Future.pause(const Duration(milliseconds: 50));

      final start = enumerator.calls;
      await Future.pause(const Duration(milliseconds: 4100));
      final polls = enumerator.calls - start;
      // Leave for good. Any surviving poll is a leak.
      bloc.add(const ProcessManagerVisibilityChanged(isVisible: false));
      await Future.pause(const Duration(milliseconds: 50));
      final afterLeave = enumerator.calls;
      await Future.pause(const Duration(milliseconds: 2100));
      final leaked = enumerator.calls - afterLeave;
      // No close(): the orphaned timer outlives close() and then throws
      // "Cannot add new events after calling close" every 2 s. The app never
      // closes this lazy singleton, so the orphan just keeps polling.

      expect(polls, lessThanOrEqualTo(2), reason: '$polls polls in 4.1 s');
      expect(leaked, 0, reason: 'still polling after the screen left');
    });
  });

  // -------------------------------------------------------------------------
  group('PipelineBloc guard against a second RunPipeline', () {
    test('a second Run again / Resume while the first run is starting is '
        'ignored', () async {
      final console = _FakeConsolePort();
      final bloc = PipelineBloc(
        _FakeLogWriter(),
        configSource: _FakeConfigSource(
          ConfigState.empty().copyWith(
            appInfo: const AppInfoModel(
              flushipWorkspacePath: '/fluship',
              flutterProjectPath: '/project',
            ),
            commonCmd: const CommonCmdModel(enabled: true, clean: true),
          ),
        ),
        consolePort: console,
        distributions: const {},
        executor: const _StubExecutor(),
      );

      // Two taps of "Run again" (release_live_view.dart:163) or one tap on
      // "Resume" and one on "Run again" before the state turns running.
      bloc.add(const RunPipeline());
      bloc.add(const RunPipeline());
      await Future.pause(const Duration(milliseconds: 150));
      while (bloc.state.isRunning) {
        await Future.pause(const Duration(milliseconds: 10));
      }
      await bloc.close();

      expect(
        console.createCalls,
        1,
        reason:
            'started ${console.createCalls} runs; commands: ${console.commands}',
      );
    });
  });

  // -------------------------------------------------------------------------
  group('ConsoleOutput with huge output', () {
    testWidgets('2000 lines and a 256 KB line render without errors', (
      tester,
    ) async {
      _size(tester, const Size(400, 700));
      final bloc = ConsoleBloc(pool: _FakePool());
      addTearDown(bloc.close);

      List<ConsoleLine> lines(int n) => [
        for (var i = 0; i < n; i++)
          ConsoleLine(
            stream: i.isEven ? .stdout : .stderr,
            text: i == n - 1 ? 'x' * (256 * 1024) : 'line $i: ${'=' * 120}',
          ),
      ];

      ConsoleState stateWith(List<ConsoleLine> l) =>
          ConsoleState.empty().copyWith(
            activeSessionId: 's1',
            sessions: [
              ConsoleSession(
                workingDirectory: '/',
                commandHistory: const [],
                isRunning: true,
                title: 'Shell 1',
                lines: l,
                id: 's1',
              ),
            ],
          );

      final errors = await _collectErrors(() async {
        bloc.emit(stateWith(lines(2000)));
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BlocProvider.value(
                value: bloc,
                child: const ConsoleOutput(),
              ),
            ),
          ),
        );
        await tester.pump();
        for (var i = 0; i < 20; i++) {
          bloc.emit(stateWith(lines(2000 - (i.isEven ? 0 : 1))));
          await tester.pump(const Duration(milliseconds: 48));
        }
        await tester.fling(find.byType(ListView), const Offset(0, 3000), 5000);
        await tester.pumpAndSettle();
      });

      expect(_describe(errors), isEmpty);
    });
  });

  // -------------------------------------------------------------------------
  group('Full app screens', () {
    late Directory tempDir;
    late String projectPath;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await SharedPrefs.i.init();
      AppLocator.initialize();
    });

    tearDown(() async {
      await getIt.reset();
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    Future<void> saveProject() async {
      tempDir = await Directory.systemTemp.createTemp('fluship_ui_audit_');
      final projectDir = Directory('${tempDir.path}/shop');
      await Directory('${projectDir.path}/android/app').create(recursive: true);
      await File('${projectDir.path}/pubspec.yaml')
          .writeAsString('name: shop\nversion: 1.4.2+17\n');
      projectPath = projectDir.path;

      final config = ConfigState.empty().copyWith(
        activeProject: 'shop',
        appInfo: AppInfoModel(
          flushipWorkspacePath: tempDir.path,
          flutterProjectPath: projectDir.path,
          projectName: 'shop',
          buildNumber: '17',
          version: '1.4.2',
        ),
      );
      await getIt<ProjectProfilesStore>().saveProfile('shop', config.toJson());
    }

    /// Hundreds of processes under a tracked shell, a deep chain, and
    /// leftovers with very long command lines.
    List<RawProcessRow> manyProcesses() => [
      for (var i = 0; i < 300; i++)
        RawProcessRow(
          command: i.isEven ? _longJava(projectPath, i) : 'dart tool $i',
          memoryKb: 100000 + i,
          pid: 10000 + i,
          ppid: 5000,
        ),
      for (var d = 0; d < 14; d++)
        RawProcessRow(
          command: 'flutter level $d',
          ppid: d == 0 ? 5000 : 20000 + d - 1,
          pid: 20000 + d,
        ),
      for (var i = 0; i < 40; i++)
        RawProcessRow(
          command: 'gradle ${_longJava(projectPath, i)}',
          pid: 30000 + i,
          ppid: 1,
        ),
    ];

    void useFakeProcesses(List<RawProcessRow> rows) {
      getIt.unregister<ProcessManagerBloc>();
      getIt.registerLazySingleton(
        () => ProcessManagerBloc(
          sessionPool: _FakePool(tracked: const {'_pipeline_console': 5000}),
          enumerator: _FakeEnumerator(rows: rows),
        ),
      );
    }

    for (final size in [const Size(400, 700), const Size(1400, 900)]) {
      testWidgets('Processes with 350+ rows, deep nesting and huge commands '
          'at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        _size(tester, size);
        await tester.runAsync(saveProject);
        useFakeProcesses(manyProcesses());

        final errors = await _collectErrors(() async {
          await tester.pumpWidget(const App());
          await _settle(tester);
          await _openTab(tester, 'Processes');
          await _settle(tester, rounds: 10);
          expect(find.textContaining('leftover'), findsWidgets);
        });
        await _openTab(tester, 'Release');
        await _settle(tester, rounds: 3);

        expect(_describe(errors), isEmpty);
      });
    }

    testWidgets('Process details sheet with a Gradle-daemon-length command '
        'fits the window', (tester) async {
      _size(tester, const Size(1000, 700));
      await tester.runAsync(saveProject);
      useFakeProcesses([
        RawProcessRow(
          command: _longJava(projectPath, 1),
          memoryKb: 500000,
          pid: 4242,
          ppid: 5000,
        ),
      ]);

      final errors = await _collectErrors(() async {
        await tester.pumpWidget(const App());
        await _settle(tester);
        await _openTab(tester, 'Processes');
        await _settle(tester, rounds: 5);
        await tester.tap(find.text('PID 4242'));
        await _settle(tester, rounds: 5);
      });
      appNavigatorKey.currentState!.pop();
      await _settle(tester, rounds: 5);
      await _openTab(tester, 'Release');
      await _settle(tester, rounds: 3);

      expect(_describe(errors), isEmpty);
    });

    for (final size in [const Size(400, 700), const Size(1400, 900)]) {
      testWidgets('Release, History, Settings tabs and dialogs at '
          '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        _size(tester, size);
        await tester.runAsync(saveProject);

        final errors = await _collectErrors(() async {
          await tester.pumpWidget(const App());
          await _settle(tester);
          expect(find.text('New release'), findsOneWidget);

          await _openTab(tester, 'History');
          await _openTab(tester, 'Settings');
          for (final tab in [
            'Integrations',
            'Testers',
            'Signing',
            'Appearance',
          ]) {
            if (find.text(tab).evaluate().isEmpty) continue;
            await tester.tap(find.text(tab).last, warnIfMissed: false);
            await _settle(tester, rounds: 8);
          }
        });

        expect(_describe(errors), isEmpty);
      });
    }

    for (final status in [
      PipelineRunStatus.running,
      PipelineRunStatus.failed,
    ]) {
      testWidgets('Release live view ($status) with long step names and a '
          'long error at 400x700', (tester) async {
        _size(tester, const Size(400, 700));
        await tester.runAsync(saveProject);

        final errors = await _collectErrors(() async {
          await tester.pumpWidget(const App());
          await _settle(tester);
          getIt<PipelineBloc>().emit(
            PipelineState(
              summaryMessage: status == .failed
                  ? 'Build App Bundle failed with exit code 1 after a very long '
                        'Gradle run that printed a lot.'
                  : '',
              activeStepIndex: status == .running ? 1 : null,
              startedAt: DateTime.now().subtract(const Duration(minutes: 3)),
              finishedAt: status == .failed ? DateTime.now() : null,
              canResume: status == .failed,
              runStatus: status,
              steps: [
                for (var i = 0; i < 25; i++)
                  PipelineStepView(
                    description:
                        'flutter build appbundle --release --obfuscate '
                        '--split-debug-info=build/symbols --dart-define=X=$i',
                    status: switch (i) {
                      0 => .completed,
                      1 => status == .running ? .running : .failed,
                      _ => .pending,
                    },
                    name: 'Upload to Google Play internal testing track $i',
                    errorMessage: i == 1 && status == .failed
                        ? 'FAILURE: ${'Execution failed for task. ' * 40}'
                        : null,
                    startedAt: i <= 1 ? DateTime.now() : null,
                  ),
              ],
            ),
          );
          await _settle(tester, rounds: 8);
          expect(
            find.text(status == .failed ? 'Run again' : 'Cancel release'),
            findsWidgets,
          );
        });
        getIt<PipelineBloc>().emit(PipelineState.idle());
        await _settle(tester, rounds: 3);

        expect(_describe(errors), isEmpty);
      });
    }

    testWidgets('File manager: missing outputs folder, long names, a folder '
        'deleted while open', (tester) async {
      // 700 wide: at 400 the FlutterTest font (1 em per glyph) wraps the
      // tile subtitle, which real fonts do not.
      _size(tester, const Size(700, 700));
      await tester.runAsync(saveProject);

      final errors = await _collectErrors(() async {
        await tester.pumpWidget(const App());
        await _settle(tester);

        // No outputs folder yet.
        FileManagerRoutes.openFileManager();
        await _settle(tester);
        expect(find.text('This folder is empty'), findsOneWidget);
        appNavigatorKey.currentState!.pop();
        await _settle(tester, rounds: 5);

        final nested = Directory(
          '${tempDir.path}/outputs/${'very_long_project_name_' * 4}/v1.4.2/17',
        );
        await tester.runAsync(() async {
          await nested.create(recursive: true);
          for (var i = 0; i < 40; i++) {
            await File('${tempDir.path}/outputs/file_${'n' * 80}_$i.log')
                .writeAsString('x');
          }
        });

        FileManagerRoutes.openFileManager();
        // Each awaited stat needs a pump in the test zone.
        await _settle(tester, rounds: 90);
        expect(find.textContaining('very_long_project_name_'), findsOneWidget);
        await tester.tap(find.textContaining('very_long_project_name_'));
        await _settle(tester);
        await tester.tap(find.text('v1.4.2'));
        await _settle(tester);

        // The folder disappears (another run cleans it) while it is open.
        await tester.runAsync(() => nested.delete(recursive: true));
        await tester.tap(find.text('v1.4.2').last);
        await _settle(tester);
        expect(find.text('This folder is empty'), findsOneWidget);
        await tester.tap(find.text('Go back'));
        await _settle(tester);
      });

      expect(_describe(errors), isEmpty);
    });

    testWidgets('File manager bloc is closed when the page is popped', (
      tester,
    ) async {
      _size(tester, const Size(1200, 800));
      await tester.runAsync(saveProject);
      await tester.pumpWidget(const App());
      await _settle(tester);

      final blocs = <FileManagerBloc>[];
      for (var i = 0; i < 3; i++) {
        FileManagerRoutes.openFileManager();
        await _settle(tester, rounds: 8);
        blocs.add(
          BlocProvider.of<FileManagerBloc>(
            tester.element(find.byType(FileManagerBreadcrumb)),
          ),
        );
        appNavigatorKey.currentState!.pop();
        await _settle(tester, rounds: 5);
      }

      // The last page is disposed once its pop transition ends.
      await _settle(tester, rounds: 10);
      final open = blocs.where((b) => !b.isClosed).length;
      expect(open, 0, reason: '$open FileManagerBlocs left open after pop');
    });
  });
}
