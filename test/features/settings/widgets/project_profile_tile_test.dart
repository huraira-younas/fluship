import 'package:fluship/core/app_theme/mappers/app_theme_data_mapper.dart';
import 'package:fluship/core/app_theme/presets/accent_preset.dart';
import 'package:fluship/core/app_theme/models/app_themes.dart';
import 'package:fluship/features/settings/widgets/project_profile_tile.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('renders tile colors and ink on a Material surface', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: const AccentPreset(AppThemes.defaultTheme).lightTheme
            .toThemeData(brightness: .light),
        home: const Scaffold(
          body: ProjectProfileTile(
            detail: 'com.example.reelstay',
            title: 'ReelStay',
            selected: true,
          ),
        ),
      ),
    );

    await tester.pump();

    expect(find.byType(Material), findsWidgets);
    expect(find.text('ReelStay'), findsOneWidget);
    expect(find.text('com.example.reelstay'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
