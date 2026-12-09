import '../interfaces/theme_preset_module.dart';
import '../presets/exports.dart';
import '../models/app_themes.dart';
import 'app_theme_registry.dart';

class ThemePresetRegistry._() {
  static final List<ThemePresetModule> modules = [
    for (final id in AppThemes.values) AccentPreset(id),
  ];

  static void registerAll() {
    if (!AppThemeRegistry.isEmpty) return;

    for (final module in modules) {
      AppThemeRegistry.registerPreset(
        light: module.lightTheme,
        dark: module.darkTheme,
        id: module.id,
      );
    }
  }
}
