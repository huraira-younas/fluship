import 'dart:io' show Directory, File;

import 'package:fluship/services/project_service.dart/project_profiles_store.dart';
import 'package:fluship/features/console/widgets/console_input.dart';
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
    tempDir = await Directory.systemTemp.createTemp('fluship_terminal_ui_');
  });

  tearDown(() async {
    await getIt.reset();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Future<void> saveProject() async {
    final projectDir = Directory('${tempDir.path}/shop');
    await projectDir.create();
    await File('${projectDir.path}/pubspec.yaml').writeAsString('''
name: shop
version: 1.0.0+1
''');

    final config = ConfigState.empty().copyWith(
      activeProject: 'shop',
      appInfo: AppInfoModel(
        flushipWorkspacePath: tempDir.path,
        flutterProjectPath: projectDir.path,
        projectName: 'shop',
        buildNumber: '1',
        version: '1.0.0',
      ),
    );
    await getIt<ProjectProfilesStore>().saveProfile('shop', config.toJson());
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
        () => Future.pause(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final width in [1600.0, 800.0]) {
    testWidgets('Terminal shows a shell at $width px wide', (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.runAsync(saveProject);
      await tester.pumpWidget(const App());
      await settle(tester);

      final nav = find.byTooltip('Terminal');
      await tester.tap(nav.evaluate().isEmpty ? find.text('Terminal') : nav);
      await settle(tester);

      // The first shell starts a real process, which can be slow under load.
      for (var i = 0; i < 50 && find.text('Shell 1').evaluate().isEmpty; i++) {
        await settle(tester);
      }

      expect(
        find.text(
          'The full release log, plus shells that open in your project '
          'folder.',
        ),
        findsOneWidget,
      );
      expect(find.text('Shell 1'), findsOneWidget);
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Clear'), findsOneWidget);
      for (final command in consoleQuickCommands) {
        expect(find.text(command), findsOneWidget);
      }
      expect(find.text('Run'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
