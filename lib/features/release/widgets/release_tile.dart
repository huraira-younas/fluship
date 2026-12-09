import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_switch.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

/// Selectable card for a platform or a destination.
///
/// With [action] set the tile cannot be switched on yet, and the button says
/// what to do first, such as connecting an account.
class const ReleaseTile({
  required final ValueChanged<bool>? onChanged,
  required final String subtitle,
  required final String badge,
  required final String title,
  required final bool value,
  final List<Widget> children = const [],
  final ({String label, VoidCallback onPressed})? action,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;
    final active = value && action == null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: .all(ft.spacing.md),
      decoration: BoxDecoration(
        borderRadius: .circular(ft.radius.card),
        border: .all(
          color: active ? colors.accent : colors.cardBorder,
          width: active ? 1.5 : 1,
        ),
        color: colors.cardBg,
      ),
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: ft.spacing.sm,
        children: [
          Row(
            spacing: 10,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: .center,
                decoration: BoxDecoration(
                  borderRadius: .circular(ft.radius.input),
                  color: colors.bg,
                ),
                child: AppText(badge, size: .caption, weight: .w700),
              ),
              Column(
                crossAxisAlignment: .start,
                spacing: 2,
                children: [
                  AppText(title, weight: .w600),
                  AppText(
                    subtitle,
                    color: colors.textDim,
                    variant: .custom,
                    size: .caption,
                    maxLines: 2,
                  ),
                ],
              ).expanded(),
              if (action == null)
                AppSwitch(
                  onChanged: onChanged,
                  semanticLabel: title,
                  value: value,
                ),
            ],
          ),
          if (action case (:final label, :final onPressed))
            AppButton.secondary(
              label: label,
              onPressed: onPressed,
              size: .sm,
            ).align(align: .centerLeft),
          if (active) ...children,
        ],
      ),
    );
  }
}
