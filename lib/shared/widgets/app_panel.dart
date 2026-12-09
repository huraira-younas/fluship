import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

/// Bordered surface for a block of content that has its own header.
///
/// Use [AppCard] when the block is a titled settings card; use this when the
/// content draws its own header or needs no padding.
class const AppPanel({
  required final Widget child,
  final EdgeInsetsGeometry? padding,
  final Color? borderColor,
  final Color? color,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;

    return Container(
      clipBehavior: .antiAlias,
      padding: padding ?? .all(ft.spacing.lg),
      decoration: BoxDecoration(
        border: .all(color: borderColor ?? ft.colors.cardBorder),
        borderRadius: .circular(ft.radius.card),
        color: color ?? ft.colors.codeBg,
      ),
      child: child,
    );
  }
}
