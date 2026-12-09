import 'package:fluship/services/project_service.dart/project_profiles_store.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluship/core/shared_prefs/shared_prefs.dart';
import 'package:fluship/shared/models/app_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:fluship/di/locator.dart';
import 'package:fluship/app.dart';

import 'dart:io' show Directory, File;

void main() {
  Directory? tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.i.init();
    AppLocator.initialize();
  });

  tearDown(() async {
    await getIt.reset();
    await tempDir?.delete(recursive: true);
    tempDir = null;
  });

  Future<void> saveProject() async {
    final dir = tempDir = await Directory.systemTemp.createTemp('fluship_set_');
    final projectDir = Directory('${dir.path}/shop');
    await Directory('${projectDir.path}/android/app').create(recursive: true);
    await File('${projectDir.path}/pubspec.yaml')
        .writeAsString('name: shop\nversion: 1.4.2+17\n');

    final config = ConfigState.empty().copyWith(
      activeProject: 'shop',
      appInfo: AppInfoModel(
        flushipWorkspacePath: dir.path,
        flutterProjectPath: projectDir.path,
        projectName: 'shop',
        buildNumber: '17',
        version: '1.4.2',
      ),
    );
    await getIt<ProjectProfilesStore>().saveProfile('shop', config.toJson());
  }

  /// File reads only move inside runAsync, so pumpAndSettle cannot wait.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future.pause(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openSettings(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const App());
    await settle(tester);
    final nav = find.byTooltip('Settings');
    await tester.tap(nav.evaluate().isEmpty ? find.text('Settings') : nav);
    await settle(tester);
  }

  for (final width in [1600.0, 1000.0, 700.0]) {
    testWidgets('Settings tabs work at $width px wide', (tester) async {
      await tester.runAsync(saveProject);
      await openSettings(tester, width);

      expect(find.text('Paths'), findsOneWidget);

      await tester.tap(find.text('Integrations').last);
      await settle(tester);
      expect(
        find.text('0 of 6 connected. Changes save as you type.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Set up').first);
      await settle(tester);
      expect(find.text('Google Play Console'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await settle(tester);

      await tester.tap(find.text('Testers'));
      await settle(tester);
      expect(find.text('No testers yet'), findsOneWidget);

      await tester.tap(find.text('Signing'));
      await settle(tester);
      expect(find.text('android/key.properties'), findsOneWidget);
      expect(find.text('Create upload keystore'), findsOneWidget);

      await tester.tap(find.text('Appearance'));
      await settle(tester);
      expect(find.text('Theme'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('project tabs ask for a project first', (tester) async {
    await openSettings(tester, 1400);

    await tester.tap(find.text('Signing'));
    await settle(tester);
    expect(find.text('No project yet'), findsOneWidget);
  });
}
