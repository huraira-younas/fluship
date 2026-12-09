import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

/// Lays [children] out in equal columns that fold into one on narrow widths.
class const ReleaseGrid({
  required final List<Widget> children,
  final double minItemWidth = 280,
  final int maxColumns = 2,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final spacing = context.flushipTheme.spacing.md;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = (width ~/ minItemWidth).clamp(1, maxColumns);
        final itemWidth = (width - spacing * (columns - 1)) / columns;

        return Wrap(
          runSpacing: spacing,
          spacing: spacing,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}

/// A wrapping row of option chips.
class const ReleaseChips({required final List<Widget> children, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Wrap(runSpacing: 6, spacing: 6, children: children);
}
