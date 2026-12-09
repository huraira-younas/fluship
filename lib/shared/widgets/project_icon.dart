import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

import 'dart:io' show File;

/// A project's app icon, or its first letter when there is no icon.
class const ProjectIcon({
  required final String name,
  final double size = 42,
  final String? iconPath,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final fallback = ColoredBox(
      color: ft.colors.accent.withValues(alpha: 0.14),
      child: AppText.accent(
        name.isEmpty ? '?' : name[0].toUpperCase(),
        size: size < 40 ? .body : .subtitle,
        weight: .w700,
      ).center(),
    );

    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: .circular(size < 40 ? 8 : ft.radius.input),
        child: switch (iconPath) {
          final path? => Image.file(
            errorBuilder: (_, _, _) => fallback,
            cacheWidth: (size * 3).round(),
            File(path),
            fit: .cover,
          ),
          null => fallback,
        },
      ),
    );
  }
}
