import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

/// A top-level screen: a centered column with a title, a muted line under
/// it, and optional actions on the right.
///
/// With [scroll] the whole page scrolls. Without it [child] fills the
/// height left under the header and handles its own scrolling.
class const AppPage({
  required final String title,
  required final Widget child,
  final List<Widget> actions = const [],
  final double maxWidth = 1280,
  final bool scroll = false,
  final String? subtitle,
  super.key,
}) extends StatelessWidget {
  static const _narrow = 900.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < _narrow;
        final padding = EdgeInsets.fromLTRB(
          narrow ? 16 : 32,
          narrow ? 18 : 26,
          narrow ? 16 : 32,
          scroll ? 48 : 24,
        );
        final header = AppPageHeader(
          subtitle: subtitle,
          actions: actions,
          title: title,
        );

        if (scroll) {
          return SingleChildScrollView(
            padding: padding,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                crossAxisAlignment: .stretch,
                spacing: 22,
                children: [header, child],
              ),
            ).align(align: .topCenter),
          );
        }

        return Padding(
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              crossAxisAlignment: .stretch,
              spacing: 22,
              children: [header, child.expanded()],
            ),
          ).align(align: .topCenter),
        );
      },
    );
  }
}

/// The title row of an [AppPage].
class const AppPageHeader({
  required final String title,
  final List<Widget> actions = const [],
  final String? subtitle,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;

    return Wrap(
      crossAxisAlignment: .end,
      alignment: .spaceBetween,
      runSpacing: ft.spacing.md,
      spacing: ft.spacing.md,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 320),
          child: Column(
            crossAxisAlignment: .start,
            mainAxisSize: .min,
            spacing: 4,
            children: [
              AppText.headline(title, weight: .w700),
              if (subtitle case final subtitle?)
                AppText(subtitle, color: ft.colors.textDim, variant: .custom),
            ],
          ),
        ),
        if (actions.isNotEmpty)
          Row(mainAxisSize: .min, spacing: 10, children: actions),
      ],
    );
  }
}
