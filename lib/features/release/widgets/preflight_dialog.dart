import 'package:fluship/services/release/preflight_service.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/app_layout/navigator_cubit.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

/// The pre-flight results. Returns true when the user starts anyway.
class const PreflightDialog({
  required final List<PreflightCheck> checks,
  super.key,
}) extends StatelessWidget {
  static Future<bool> show(
    BuildContext context,
    List<PreflightCheck> checks,
  ) async =>
      await showDialog<bool>(
        builder: (_) => PreflightDialog(checks: checks),
        context: context,
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;
    final failed = checks.where((c) => c.level == .fail).length;
    final ordered = [...checks]
      ..sort((a, b) => b.level.index.compareTo(a.level.index));

    return AlertDialog(
      backgroundColor: colors.cardBg,
      title: AppText.title(
        failed > 0 ? 'Fix these before releasing' : 'Check before releasing',
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: .stretch,
            mainAxisSize: .min,
            spacing: ft.spacing.md,
            children: [
              for (final check in ordered)
                Row(
                  crossAxisAlignment: .start,
                  spacing: 10,
                  children: [
                    Icon(
                      switch (check.level) {
                        .ok => Icons.check_circle_rounded,
                        .warn => Icons.warning_amber_rounded,
                        .fail => Icons.error_outline_rounded,
                      },
                      color: switch (check.level) {
                        .ok => colors.success,
                        .warn => colors.warn,
                        .fail => colors.danger,
                      },
                      size: 18,
                    ),
                    Column(
                      crossAxisAlignment: .start,
                      spacing: 2,
                      children: [
                        AppText(check.label, weight: .w600),
                        if (check.detail.isNotEmpty)
                          AppText(
                            check.detail,
                            color: colors.textDim,
                            variant: .custom,
                            size: .caption,
                          ),
                      ],
                    ).expanded(),
                  ],
                ),
            ],
          ),
        ),
      ),
      actions: [
        if (checks.any((c) => c.label == 'Android signing' && c.level != .ok))
          AppButton.ghost(
            onPressed: () {
              Navigator.of(context).pop(false);
              context.openSettings(.signing);
            },
            label: 'Open signing',
          ),
        AppButton.secondary(
          onPressed: () => Navigator.of(context).pop(false),
          label: 'Cancel',
        ),
        AppButton.primary(
          onPressed: failed > 0 ? null : () => Navigator.of(context).pop(true),
          label: 'Start anyway',
        ),
      ],
    );
  }
}
