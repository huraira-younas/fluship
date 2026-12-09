import 'package:fluship/services/project_service.dart/project_profiles_store.dart';
import 'package:fluship/core/app_theme/mappers/app_theme_data_mapper.dart';
import 'package:fluship/features/settings/views/add_project_screen.dart';
import 'package:fluship/core/app_theme/presets/accent_preset.dart';
import 'package:fluship/core/app_theme/models/app_themes.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/core/shared_prefs/shared_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late ConfigBloc bloc;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.i.init();
    bloc = ConfigBloc(ProjectProfilesStore());
  });

  tearDown(() => bloc.close());

  for (final size in const [Size(500, 800), Size(1440, 900)]) {
    testWidgets('shows paths and backup at ${size.width}px', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: const AccentPreset(AppThemes.defaultTheme).darkTheme
              .toThemeData(brightness: .dark),
          home: BlocProvider<ConfigBloc>.value(
            value: bloc,
            child: const AddProjectScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Add project'), findsOneWidget);
      expect(find.text('Paths'), findsOneWidget);
      expect(find.text('Config Backup'), findsOneWidget);
      expect(find.text('Google Play Console'), findsNothing);
      expect(tester.takeException(), isNull);

      final save = tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'Save project'),
      );
      expect(save.onPressed, isNull);
    });
  }
}
