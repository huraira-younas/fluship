import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_status_pill.dart';
import 'package:fluship/services/process/process.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_sheet.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

/// Column layout shared by the header and every row of the process table.
class const ProcessColumns({
  required final Widget process,
  required final Widget command,
  required final Widget owner,
  required final Widget memory,
  required final Widget action,
  required final bool compact,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 12,
      children: [
        process.expanded(flex: 10),
        if (!compact) ...[
          command.expanded(flex: 18),
          SizedBox(width: 110, child: owner.align(align: .centerLeft)),
        ],
        SizedBox(width: 80, child: memory.align(align: .centerRight)),
        SizedBox(width: 70, child: action.align(align: .centerRight)),
      ],
    );
  }
}

/// One process: name and PID, command, owner, memory, and Stop.
class const ProcessTableRow({
  required final VoidCallback onKill,
  required final ProcessRow row,
  required final bool compact,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;
    final (owner, ownerColor) = switch (row.kind) {
      .active => (row.sessionLabel ?? 'Fluship', colors.accent),
      .orphan => ('Nobody', colors.warn),
    };

    return InkWell(
      onTap: () => _showDetails(context),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.cardBorder)),
        ),
        child: ProcessColumns(
          compact: compact,
          process: Column(
            crossAxisAlignment: .start,
            spacing: 1,
            children: [
              AppText(
                row.displayName,
                overflow: .ellipsis,
                weight: .w600,
                maxLines: 1,
              ),
              AppText(
                'PID ${row.pid}',
                color: colors.textDim,
                variant: .code,
                size: .caption,
              ),
            ],
          ).padOnly(l: row.depth * 16.0),
          command: AppText(
            row.command,
            color: colors.textDim,
            overflow: .ellipsis,
            variant: .code,
            size: .caption,
            maxLines: 1,
          ),
          owner: AppStatusPill(label: owner, color: ownerColor),
          memory: AppText(
            row.memoryLabel,
            color: colors.textDim,
            variant: .code,
            size: .caption,
          ),
          action: AppButton.ghost(onPressed: onKill, label: 'Stop', size: .sm),
        ).padSym(h: 18, v: 10),
      ),
    );
  }

  void _showDetails(BuildContext context) {
    final ft = context.flushipTheme;

    AppSheet.show<void>(
      subtitle: row.kindDescription,
      title: row.displayName,
      maxWidth: 640,
      // A command line can be thousands of characters long.
      builder: (_) => SingleChildScrollView(
        child: Column(
          crossAxisAlignment: .stretch,
          spacing: ft.spacing.md,
          mainAxisSize: .min,
          children: [
            AppText(
              'PID ${row.pid} · parent ${row.ppid} · ${row.memoryLabel}',
              color: ft.colors.textDim,
            ),
            AppText(row.command, variant: .code, selectable: true),
          ],
        ),
      ),
      context,
    );
  }
}
