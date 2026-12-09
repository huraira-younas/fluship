import 'package:material_ui/material_ui.dart';

/// Terminal surfaces stay dark in both light and dark mode.
abstract final class TerminalColors {
  static const strip = Color(0xFF09090B);
  static const bg = Color(0xFF0E0E11);
  static const bar = Color(0xFF141417);
  static const tab = Color(0xFF18181C);
  static const border = Color(0xFF26262B);
  static const control = Color(0xFF36363D);
  static const text = Color(0xFFD9D9DE);
  static const bright = Color(0xFFEDEDF0);
  static const dim = Color(0xFF8B8B95);
  static const info = Color(0xFFD4D4DA);
  static const cmd = Color(0xFF8AB4FF);
  static const ok = Color(0xFF4ADE80);
  static const warn = Color(0xFFFBBF24);
  static const err = Color(0xFFF87171);
  static const errBg = Color(0xFF2C1414);
  static const errText = Color(0xFFFCA5A5);
  static const danger = Color(0xFFDC2626);

  static const mono = TextStyle(
    fontFamily: 'monospace',
    fontFeatures: [.tabularFigures()],
    fontSize: 12.5,
    height: 1.7,
    color: info,
  );
}
