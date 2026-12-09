import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

/// Rounded chip that toggles one option. A null [onChanged] shows it disabled.
class const AppToggleChip({
  required final ValueChanged<bool>? onChanged,
  required final bool selected,
  required final String label,
  final String? trailing,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;
    final onChanged = this.onChanged;
    final foreground = selected ? colors.accent : colors.textDim;

    return Semantics(
      selected: selected,
      button: true,
      child: Opacity(
        opacity: onChanged == null ? 0.5 : 1,
        child: Material(
          color: selected
              ? colors.accent.withValues(alpha: 0.12)
              : Colors.transparent,
          shape: StadiumBorder(
            side: BorderSide(
              color: selected ? colors.accent : colors.cardBorder,
            ),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onChanged == null ? null : () => onChanged(!selected),
            child: Row(
              mainAxisSize: .min,
              spacing: 6,
              children: [
                AppText(
                  label,
                  color: foreground,
                  variant: .custom,
                  size: .caption,
                  weight: .w600,
                ),
                if (trailing case final trailing?)
                  AppText(
                    trailing,
                    color: foreground.withValues(alpha: 0.75),
                    variant: .custom,
                    size: .caption,
                  ),
              ],
            ).padSym(h: 12, v: 7),
          ),
        ),
      ),
    );
  }
}
