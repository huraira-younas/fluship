import 'dart:io' show Directory, File;

import 'package:fluship/services/project_service.dart/project_profiles_store.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluship/core/shared_prefs/shared_prefs.dart';
import 'package:fluship/shared/models/android_config.dart';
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
    tempDir = await Directory.systemTemp.createTemp('fluship_release_test_');
    final projectDir = Directory('${tempDir.path}/shop');
    await projectDir.create();
    await File('${projectDir.path}/pubspec.yaml').writeAsString('''
name: shop
version: 1.4.2+17
''');

    final config = ConfigState.empty().copyWith(
      android: const AndroidConfigModel(buildAab: true, buildType: .apk),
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

  for (final width in [1600.0, 1000.0, 700.0]) {
    testWidgets('Release form renders at $width px wide', (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.runAsync(saveProject);
      await tester.pumpWidget(const App());
      await tester.runAsync(
        () => Future.pause(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();

      expect(find.text('New release'), findsOneWidget);
      expect(find.text('Start release'), findsOneWidget);
      expect(find.text('Patch 1.4.3'), findsOneWidget);

      await tester.ensureVisible(find.text('Show'));
      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();
      expect(find.text('Pull latest first'), findsOneWidget);
    });
  }
}
