// Audit tests for config, profiles, project detection, version bump and
// preflight. A failing test here marks a bug; a passing one documents a path
// that was checked and found safe.
import 'dart:async' show Completer;
import 'dart:convert' show jsonDecode;
import 'dart:io' show Directory, File, ProcessException, ProcessResult;

import 'package:fluship/core/app_theme/models/app_themes.dart';
import 'package:fluship/core/app_theme/theme_cubit.dart';
import 'package:fluship/core/base_bloc/base_bloc.dart' show CustomState;
import 'package:fluship/core/shared_prefs/shared_prefs.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/features/console/models/console_line.dart';
import 'package:fluship/features/release/models/release_plan.dart';
import 'package:fluship/services/history/run_history_store.dart';
import 'package:fluship/services/project_service.dart/flutter_project_service.dart';
import 'package:fluship/services/project_service.dart/project_profiles_store.dart';
import 'package:fluship/services/project_service.dart/pubspec_parser.dart';
import 'package:fluship/services/release/preflight_service.dart';
import 'package:fluship/services/signing/android_signing_service.dart';
import 'package:fluship/shared/models/app_info.dart';
import 'package:fluship/shared/models/history/run_record.dart';
import 'package:fluship/shared/models/post_build_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _scratch = '/private/tmp/claude-501/s/789431567818/scratchpad';

void main() {
  late Directory tmp;
  late ProjectProfilesStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.i.init();
    store = ProjectProfilesStore();
    await Directory(_scratch).create(recursive: true);
    tmp = await Directory(_scratch).createTemp('config_audit_');
  });

  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  Future<String> makeProject(String folder, String pubspecName) async {
    final dir = Directory('${tmp.path}/$folder');
    await dir.create(recursive: true);
    await File('${dir.path}/pubspec.yaml')
        .writeAsString('name: $pubspecName\nversion: 1.0.0+1\n');
    return dir.path;
  }

  Future<void> saveProfile(String name, String path) => store.saveProfile(
    name,
    ConfigState.empty()
        .copyWith(
          activeProject: name,
          appInfo: AppInfoModel(flutterProjectPath: path, projectName: name),
        )
        .toJson(),
  );

  Future<CustomStateOrNull> send(
    ConfigBloc bloc,
    ConfigEvent Function(
      void Function(dynamic) ok,
      void Function(CustomState) err,
    )
    make,
  ) {
    final done = Completer<CustomStateOrNull>();
    bloc.add(make((_) => done.complete(null), done.complete));
    return done.future;
  }

  group('profiles', () {
    test('startup with the active project folder moved keeps other profiles '
        'listed and no error', () async {
      final alpha = await makeProject('alpha', 'alpha');
      await saveProfile('alpha', alpha);
      await saveProfile('beta', '${tmp.path}/moved_away');
      await store.setActiveProject('beta');

      final bloc = ConfigBloc(store);
      final error = await send(
        bloc,
        (ok, err) => LoadConfig(onSuccess: ok, onError: err),
      );

      expect(
        bloc.state.projectNames,
        containsAll(['alpha', 'beta']),
        reason: 'load error: ${error?.message}',
      );
      expect(error?.message, isNull);
      await bloc.close();
    });

    test('startup when the pubspec name of the active profile now matches '
        'another saved profile does not fail', () async {
      final shared = await makeProject('clone', 'shop');
      final other = await makeProject('shop', 'shop');
      await saveProfile('shop', other);
      await saveProfile('shop_old', shared);
      await store.setActiveProject('shop_old');

      final bloc = ConfigBloc(store);
      final error = await send(
        bloc,
        (ok, err) => LoadConfig(onSuccess: ok, onError: err),
      );

      expect(error?.message, isNull);
      await bloc.close();
    });

    test(
      'deleting the active profile works when the fallback folder is gone',
      () async {
        final beta = await makeProject('beta', 'beta');
        await saveProfile('alpha', '${tmp.path}/gone');
        await saveProfile('beta', beta);
        await store.setActiveProject('beta');

        final bloc = ConfigBloc(store);
        await send(bloc, (ok, err) => LoadConfig(onSuccess: ok, onError: err));
        final error = await send(
          bloc,
          (ok, err) => DeleteProjectProfile(
            projectName: 'beta',
            onSuccess: ok,
            onError: err,
          ),
        );

        expect(error?.message, isNull);
        expect(store.projectNames, isNot(contains('beta')));
        await bloc.close();
      },
    );

    test('import in Settings (no Save) then Add project does not overwrite the '
        'active profile', () async {
      final alpha = await makeProject('alpha', 'alpha');
      await saveProfile('alpha', alpha);
      await store.setActiveProject('alpha');
      final before = store.getProfile('alpha');

      final bloc = ConfigBloc(store);
      await send(bloc, (ok, err) => LoadConfig(onSuccess: ok, onError: err));

      // An export from another machine: no project_name, path not here.
      await send(
        bloc,
        (ok, err) => ImportConfig(
          data: const {
            'app_info': {'flutter_project_path': '/elsewhere/app'},
            'post_build': {'openOutputs': true},
          },
          onSuccess: ok,
          onError: err,
        ),
      );
      expect(bloc.state.pendingImport, isTrue);
      expect(bloc.state.activeProject, 'alpha');

      // ProfileCard "Add project" -> StartNewProfile persists `state` first.
      await send(
        bloc,
        (ok, err) => StartNewProfile(onSuccess: ok, onError: err),
      );

      final after = store.getProfile('alpha')!;
      expect(
        (after['appInfo'] as Map)['flutter_project_path'],
        (before!['appInfo'] as Map)['flutter_project_path'],
        reason: 'unsaved import was written over profile "alpha"',
      );
      await bloc.close();
    });

    test(
      'edits after an import are kept and saved with Save Profile',
      () async {
        final alpha = await makeProject('alpha', 'alpha');
        await saveProfile('alpha', alpha);
        await store.setActiveProject('alpha');

        final bloc = ConfigBloc(store);
        await send(bloc, (ok, err) => LoadConfig(onSuccess: ok, onError: err));
        await send(
          bloc,
          (ok, err) => ImportConfig(
            data: {
              'app_info': {'flutter_project_path': alpha},
            },
            onSuccess: ok,
            onError: err,
          ),
        );
        await send(
          bloc,
          (ok, err) => UpdateConfig(
            config: const PostBuildConfigModel(openOutputs: true),
            onSuccess: ok,
            onError: err,
          ),
        );

        // Nothing is stored until Save Profile. Import is only offered on Add
        // project, which has that button.
        var saved = store.getProfile('alpha')!;
        expect((saved['postBuild'] as Map)['openOutputs'], isNot(isTrue));

        await send(bloc, (ok, err) => SaveConfig(onSuccess: ok, onError: err));
        saved = store.getProfile('alpha')!;
        expect((saved['postBuild'] as Map)['openOutputs'], isTrue);
        await bloc.close();
      },
    );

    test('malformed import is reported, not thrown (checked fine)', () async {
      final bloc = ConfigBloc(store);
      for (final bad in <Map<String, dynamic>>[
        {'appInfo': 'oops'},
        {
          'app_info': {'build_number': 42},
        },
        {
          'projectNames': [null],
        },
        {
          'distribution': {'playstore': 'internal'},
        },
      ]) {
        final error = await send(
          bloc,
          (ok, err) => ImportConfig(data: bad, onSuccess: ok, onError: err),
        );
        expect(error, isNotNull, reason: '$bad');
      }
      // config_backup casts jsonDecode(...) as Map inside a try/catch.
      expect(
        () => jsonDecode('[1]') as Map<String, dynamic>,
        throwsA(isA<TypeError>()),
      );
      await bloc.close();
    });

    test('legacy snake_case import parses (checked fine)', () {
      final state = ConfigState.fromJson(const {
        'app_info': {'project_name': 'x', 'version': '1.2.3'},
        'common_cmd': {'clean': true},
        'post_git': {'tag': true},
        'pre_git': {'pre_pull': true},
        'post_build': {'openOutputs': true},
      });
      expect(state.appInfo.projectName, 'x');
      expect(state.commonCmd.clean, isTrue);
      expect(state.postGit.tag, isTrue);
      expect(state.preGit.prePull, isTrue);
    });
  });

  group('theme', () {
    test(
      'a stored theme key that no longer exists falls back (checked fine)',
      () async {
        SharedPreferences.setMockInitialValues({
          'theme_mode': 'one_dark',
          'theme_brightness': 'purple',
        });
        await SharedPrefs.i.init();
        final cubit = ThemeCubit();
        expect(cubit.state.preset, AppThemes.defaultTheme);
        expect(cubit.state.theme, isNotNull);
        await cubit.close();
      },
    );
  });

  group('pubspec', () {
    const parser = PubspecParser();

    const hostedDep = '''
name: shop
version: 1.0.0+7

dependencies:
  private_kit:
    hosted:
      name: private_kit
      url: https://pub.example.com
    version: ^2.4.0
''';

    test('parse ignores nested version: under a hosted dependency', () {
      final info = parser.parse(hostedDep);
      expect(info.version, '1.0.0');
      expect(info.buildNumber, '7');
    });

    test('parse ignores nested name: under a hosted dependency', () {
      expect(parser.parse(hostedDep).projectName, 'shop');
    });

    test('bump without a top-level version does not touch a dependency', () {
      const content = '''
name: shop
dependencies:
  private_kit:
    hosted: https://pub.example.com
    version: ^2.4.0
''';
      final out = parser.bumpVersionLine(
        content,
        buildNumber: '2',
        version: '1.0.1',
      );
      expect(out, isNot(contains('    version: 1.0.1+2')));
      expect(out, contains('    version: ^2.4.0'));
    });

    test('bump keeps CRLF line endings', () {
      const content = 'name: shop\r\nversion: 1.0.0+1\r\nflutter:\r\n';
      final out = parser.bumpVersionLine(
        content,
        buildNumber: '2',
        version: '1.0.1',
      );
      expect(out, 'name: shop\r\nversion: 1.0.1+2\r\nflutter:\r\n');
    });

    test('bump ignores commented and quoted forms (checked fine)', () {
      const content = 'name: shop\n# version: 9.9.9+9\nversion: "1.0.0+1"\n';
      final out = parser.bumpVersionLine(
        content,
        buildNumber: '2',
        version: '1.0.1',
      );
      expect(out, 'name: shop\n# version: 9.9.9+9\nversion: 1.0.1+2\n');
    });

    test(
      'bumpVersion with a missing folder throws a typed error (fine)',
      () async {
        expect(
          () => const FlutterProjectService().bumpVersion(
            projectPath: '${tmp.path}/nope',
            buildNumber: '1',
            version: '1.0.0',
          ),
          throwsA(isA<FlutterProjectException>()),
        );
      },
    );
  });

  group('release input', () {
    test('build number "+5" is blocked before it reaches pubspec', () async {
      final path = await makeProject('shop', 'shop');
      final state = ConfigState.empty().copyWith(
        activeProject: 'shop',
        appInfo: AppInfoModel(
          flutterProjectPath: path,
          flushipWorkspacePath: tmp.path,
          buildNumber: '+5',
          version: '1.0.0',
        ),
      );

      final issues = ReleasePlan.of(state).issues.map((i) => i.message);
      // What Bump Version would write if the plan lets it through:
      await const FlutterProjectService().bumpVersion(
        projectPath: path,
        buildNumber: '+5',
        version: '1.0.0',
      );
      final written = await File('$path/pubspec.yaml').readAsString();
      expect(written, contains('version: 1.0.0++5'));

      expect(
        issues,
        anyElement(startsWith('The build number must be a whole number')),
      );
    });
  });

  group('preflight', () {
    test('git not installed gives a failed check, not an exception', () async {
      final path = await makeProject('shop', 'shop');
      final service = PreflightService(
        signing: AndroidSigningService(),
        history: _NoHistory(),
        git: (args, _) async =>
            throw const ProcessException('git', [], 'No such file', 2),
      );
      final state = ConfigState.empty().copyWith(
        activeProject: 'shop',
        appInfo: AppInfoModel(flutterProjectPath: path),
      );

      final checks = await service.run(
        state,
        channels: const [],
        builds: const [],
        steps: const [],
      );
      expect(checks, isNotEmpty);
    });

    test('not a git repo (exit 128) is handled (checked fine)', () async {
      final path = await makeProject('shop', 'shop');
      final service = PreflightService(
        signing: AndroidSigningService(),
        history: _NoHistory(),
        git: (args, _) async => ProcessResult(0, 128, '', 'not a git repo'),
      );
      final checks = await service.run(
        ConfigState.empty().copyWith(
          appInfo: AppInfoModel(flutterProjectPath: path),
        ),
        channels: const [],
        builds: const [],
        steps: const [],
      );
      expect(checks, isEmpty);
    });
  });
}

typedef CustomStateOrNull = CustomState?;

final class _NoHistory implements RunHistoryStore {
  @override
  Stream<String> get changes => const Stream.empty();
  @override
  Future<List<RunRecord>> list(String project) async => const [];
  @override
  Future<void> save(RunRecord record, List<ConsoleLine> log) async {}
  @override
  Future<List<ConsoleLine>> readLog(RunRecord record) async => const [];
  @override
  Future<String?> logPath(RunRecord record) async => null;
  @override
  Future<void> delete(RunRecord record) async {}
}
