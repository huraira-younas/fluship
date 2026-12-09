import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

/// Themed on/off switch. A null [onChanged] shows it disabled.
class const AppSwitch({
  required final ValueChanged<bool>? onChanged,
  required final bool value,
  final String? semanticLabel,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;
    final onChanged = this.onChanged;

    return Semantics(
      label: semanticLabel,
      child: Switch(
        inactiveTrackColor: colors.cardBorder,
        inactiveThumbColor: colors.textDim,
        activeThumbColor: colors.accent,
        value: value,
        onChanged: onChanged == null
            ? null
            : (next) {
                HapticFeedback.lightImpact();
                onChanged(next);
              },
      ),
    );
  }
}
