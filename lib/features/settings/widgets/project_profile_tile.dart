import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/project_icon.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

/// A saved project: its icon, app name, and package ID or folder.
class const ProjectProfileTile({
  required final String title,
  final bool selected = false,
  final String? appIconPath,
  final String? detail,
  final Widget? trailing,
  final VoidCallback? onTap,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final detail = this.detail;
    final shape = RoundedRectangleBorder(
      borderRadius: .circular(ft.radius.input),
      side: BorderSide(
        color: selected ? ft.colors.accent : ft.colors.cardBorder,
      ),
    );

    return Material(
      color: selected
          ? ft.colors.accent.withValues(alpha: 0.08)
          : ft.colors.cardBg,
      clipBehavior: .antiAlias,
      shape: shape,
      child: ListTile(
        shape: shape,
        leading: ProjectIcon(iconPath: appIconPath, name: title).padAll(4),
        title: AppText.subtitle(title, weight: .w600),
        subtitle: detail == null || detail.isEmpty
            ? null
            : AppText.label(
                overflow: .ellipsis,
                selectable: true,
                maxLines: 1,
                detail,
              ).padOnly(t: 7),
        trailing: trailing,
        onTap: onTap,
      ),
    );
  }
}
