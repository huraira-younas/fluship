import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_switch.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

/// One on/off option with a short explanation.
///
/// [child] shows under the row while the option is on, for example a commit
/// message. With [action] set, a button replaces the switch.
class const AppOptionRow({
  required final ValueChanged<bool>? onChanged,
  required final String subtitle,
  required final String title,
  required final bool value,
  final ({String label, VoidCallback onPressed})? action,
  final bool monospaceSubtitle = false,
  final Widget? child,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;

    return Column(
      crossAxisAlignment: .stretch,
      spacing: ft.spacing.sm,
      children: [
        Row(
          spacing: ft.spacing.md,
          children: [
            Column(
              crossAxisAlignment: .start,
              spacing: 2,
              children: [
                AppText(title, weight: .w500),
                AppText(
                  subtitle,
                  variant: monospaceSubtitle ? .code : .custom,
                  color: colors.textDim,
                  overflow: .ellipsis,
                  size: .caption,
                  maxLines: 2,
                ),
              ],
            ).expanded(),
            if (action case (:final label, :final onPressed))
              AppButton.secondary(label: label, onPressed: onPressed, size: .sm)
            else
              AppSwitch(
                onChanged: onChanged,
                semanticLabel: title,
                value: value,
              ),
          ],
        ),
        if (value && action == null) ?child,
      ],
    ).padSym(v: 4);
  }
}
