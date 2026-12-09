import 'package:fluship/shared/widgets/app_confirm_dialog.dart';
import 'package:material_ui/material_ui.dart';

Future<bool> confirmDeleteSelectedItems({
  required BuildContext context,
  required int count,
}) => AppConfirmDialog.show(
  message: 'This will permanently remove the selected files and folders from outputs.',
  title: 'Delete ${count == 1 ? '1 item' : '$count items'}?',
  confirmLabel: 'Delete',
  context,
);
