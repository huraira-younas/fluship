import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

/// Asks the user to confirm an action that is hard to undo.
abstract final class AppConfirmDialog {
  /// True only when the user pressed [confirmLabel].
  static Future<bool> show(
    BuildContext context, {
    required String confirmLabel,
    required String message,
    required String title,
    String cancelLabel = 'Cancel',
    bool destructive = true,
  }) async {
    final ft = context.flushipTheme;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: ft.colors.cardBg,
        title: AppText.title(title),
        content: AppText.body(message),
        actions: [
          AppButton.ghost(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            label: cancelLabel,
          ),
          AppButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            variant: destructive ? .danger : .primary,
            label: confirmLabel,
          ),
        ],
      ),
    );

    return confirmed ?? false;
  }
}
