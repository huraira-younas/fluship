import 'package:fluship/core/shared_prefs/shared_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluship/di/locator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:fluship/app.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.i.init();
    AppLocator.initialize();
  });

  tearDown(() async {
    await getIt.reset();
  });

  for (final (width, sidebarLabels) in [
    (1600.0, true),
    (1000.0, false),
    (700.0, false),
  ]) {
    testWidgets('App shell renders at $width px wide', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const App());
      await tester.pumpAndSettle();

      expect(find.text('No project yet'), findsOneWidget);
      expect(
        find.text('Release'),
        sidebarLabels ? findsOneWidget : findsNothing,
      );
      expect(
        find.byTooltip('Release'),
        sidebarLabels ? findsNothing : findsOneWidget,
      );
    });
  }
}
