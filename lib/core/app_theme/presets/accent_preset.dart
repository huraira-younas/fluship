import 'package:material_ui/material_ui.dart' show Color, Colors;

import '../interfaces/theme_preset_module.dart';
import '../utils/color_from_hex.dart';
import '../models/app_themes.dart';
import '../models/theme.dart';

/// The neutral Fluship base with one accent on top.
final class const AccentPreset(@override final AppThemes id)
    implements ThemePresetModule {
  @override
  AppTheme get lightTheme {
    final accent = colorFromHex(id.lightAccent);

    return AppTheme(
      palette: ThemePalette(
        accentHover: Color.lerp(accent, Colors.black, 0.12)!,
        consoleBorder: colorFromHex('#e6e6e9'),
        consoleInner: colorFromHex('#ffffff'),
        dangerHover: colorFromHex('#991b1b'),
        cardBorder: colorFromHex('#e6e6e9'),
        consoleBg: colorFromHex('#f2f2f4'),
        disabled: colorFromHex('#f2f2f4'),
        textDim: colorFromHex('#5d5d68'),
        section: colorFromHex('#3f3f46'),
        success: colorFromHex('#15803d'),
        cardBg: colorFromHex('#ffffff'),
        danger: colorFromHex('#b91c1c'),
        error: colorFromHex('#b91c1c'),
        hover: colorFromHex('#f2f2f4'),
        muted: colorFromHex('#71717a'),
        text: colorFromHex('#18181b'),
        warn: colorFromHex('#8a4b08'),
        cmd: colorFromHex('#5d5d68'),
        bg: colorFromHex('#f6f6f7'),
        accent: accent,
      ),
    );
  }

  @override
  AppTheme get darkTheme {
    final accent = colorFromHex(id.darkAccent);

    return AppTheme(
      palette: ThemePalette(
        accentHover: Color.lerp(accent, Colors.white, 0.12)!,
        consoleBorder: colorFromHex('#26262b'),
        consoleInner: colorFromHex('#141417'),
        dangerHover: colorFromHex('#ef4444'),
        cardBorder: colorFromHex('#26262b'),
        consoleBg: colorFromHex('#1d1d22'),
        disabled: colorFromHex('#1d1d22'),
        textDim: colorFromHex('#a1a1ab'),
        section: colorFromHex('#d4d4da'),
        success: colorFromHex('#4ade80'),
        cardBg: colorFromHex('#141417'),
        danger: colorFromHex('#f87171'),
        error: colorFromHex('#f87171'),
        hover: colorFromHex('#1d1d22'),
        muted: colorFromHex('#7c7c87'),
        text: colorFromHex('#ededf0'),
        warn: colorFromHex('#fbbf24'),
        cmd: colorFromHex('#a1a1ab'),
        bg: colorFromHex('#0b0b0d'),
        accent: accent,
      ),
    );
  }
}
