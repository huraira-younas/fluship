import 'dart:io' show Directory, File;

import 'package:fluship/services/project_service.dart/project_profiles_store.dart';
import 'package:fluship/features/console/models/console_line.dart';
import 'package:fluship/services/history/run_history_store.dart';
import 'package:fluship/shared/models/history/run_record.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluship/core/shared_prefs/shared_prefs.dart';
import 'package:fluship/shared/models/app_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:fluship/di/locator.dart';
import 'package:fluship/app.dart';

void main() {
  late Directory tempDir;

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
    tempDir = await Directory.systemTemp.createTemp('fluship_history_ui_');
    final projectDir = Directory('${tempDir.path}/shop');
    await projectDir.create();
    await File('${projectDir.path}/pubspec.yaml').writeAsString('''
name: shop
version: 1.4.2+17
''');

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

  Future<void> saveRun() async {
    final apk = File('${tempDir.path}/app-release.apk');
    await apk.writeAsBytes(const [1, 2, 3]);

    await getIt<RunHistoryStore>().save(
      RunRecord(
        steps: const [
          RunStepRecord(
            elapsed: Duration(seconds: 4),
            description: 'flutter clean',
            status: .completed,
            name: 'Clean',
            logStart: 0,
            id: .clean,
            logEnd: 2,
          ),
        ],
        finishedAt: DateTime(2026, 12, 9, 14, 35),
        startedAt: DateTime(2026, 12, 9, 14, 30),
        summary: 'Pipeline completed successfully.',
        artifacts: [apk.path],
        buildNumber: '17',
        status: .completed,
        version: '1.4.2',
        appName: 'shop',
        project: 'shop',
        branch: 'main',
        id: '1',
      ),
      const [
        ConsoleLine(stream: .input, text: '> flutter clean'),
        ConsoleLine(stream: .system, text: 'Clean finished in 4s'),
      ],
    );
  }

  /// Lets real file reads finish between frames. A plain pumpAndSettle cannot
  /// wait for file I/O, which only moves inside runAsync.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future.pause(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final width in [1600.0, 1000.0, 700.0]) {
    testWidgets('History shows a run at $width px wide', (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.runAsync(saveProject);
      await tester.pumpWidget(const App());
      await settle(tester);
      await tester.runAsync(saveRun);

      final nav = find.byTooltip('History');
      await tester.tap(nav.evaluate().isEmpty ? find.text('History') : nav);
      await settle(tester);

      // Narrow layouts show the list first and open a run on tap.
      if (find.text('app-release.apk').evaluate().isEmpty) {
        await tester.tap(find.text('v1.4.2 (17)'));
        await settle(tester);
      }

      expect(find.text('v1.4.2 (17)'), findsWidgets);
      expect(find.text('app-release.apk'), findsOneWidget);

      await tester.ensureVisible(find.text('Clean'));
      await tester.tap(find.text('Clean'));
      await settle(tester);
      expect(find.text('Clean finished in 4s'), findsOneWidget);

      await tester.tap(find.text('Share again'));
      await settle(tester);
      expect(find.text('Reshare v1.4.2 (17)'), findsOneWidget);
      expect(find.text('Connect it in Settings first.'), findsWidgets);
    });
  }

  testWidgets('History filters runs by result and search', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.runAsync(saveProject);
    await tester.pumpWidget(const App());
    await settle(tester);
    await tester.runAsync(saveRun);

    await tester.tap(find.text('History'));
    await settle(tester);
    expect(find.text('No releases match.'), findsNothing);

    await tester.tap(find.text('Failed'));
    await settle(tester);
    expect(find.text('No releases match.'), findsOneWidget);

    await tester.tap(find.text('All'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'release/9');
    await settle(tester);
    expect(find.text('No releases match.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'main');
    await settle(tester);
    expect(find.text('No releases match.'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
