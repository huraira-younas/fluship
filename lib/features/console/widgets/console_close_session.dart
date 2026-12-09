import 'package:fluship/features/console/models/console_session.dart';
import 'package:fluship/shared/widgets/app_confirm_dialog.dart';
import 'package:material_ui/material_ui.dart';

Future<bool> confirmCloseSession(
  BuildContext context,
  ConsoleSession session,
) async {
  if (!session.isRunning) return true;

  return AppConfirmDialog.show(
    message:
        'A command is still running in this tab. '
        'Closing will stop the process and remove its output.',
    title: 'Close ${session.title}?',
    confirmLabel: 'Close tab',
    cancelLabel: 'Keep open',
    context,
  );
}
