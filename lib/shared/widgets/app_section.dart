import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_panel.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

/// A titled panel, optionally numbered as a step of a form.
class const AppSection({
  required final List<Widget> children,
  required final String title,
  final String? subtitle,
  final Widget? trailing,
  final int? number,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;

    return AppPanel(
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: ft.spacing.md,
        children: [
          Row(
            spacing: 10,
            children: [
              if (number case final number?)
                Container(
                  width: 24,
                  height: 24,
                  alignment: .center,
                  decoration: BoxDecoration(
                    color: colors.cardBorder,
                    shape: .circle,
                  ),
                  child: AppText('$number', size: .caption, weight: .w700),
                ),
              Column(
                crossAxisAlignment: .start,
                spacing: 2,
                children: [
                  AppText.subtitle(title, weight: .w600),
                  if (subtitle case final subtitle?)
                    AppText(
                      subtitle,
                      color: colors.textDim,
                      variant: .custom,
                      size: .caption,
                    ),
                ],
              ).expanded(),
              ?trailing,
            ],
          ),
          ...children,
        ],
      ),
    );
  }
}
