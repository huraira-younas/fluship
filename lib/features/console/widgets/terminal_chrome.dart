import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/core/app_theme/terminal_colors.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

/// The dark rounded frame around a terminal or log.
class const TerminalPanel({required final Widget child, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: .antiAlias,
      decoration: BoxDecoration(
        border: .all(color: TerminalColors.border),
        borderRadius: .circular(12),
        color: TerminalColors.bg,
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: TerminalColors.text),
        child: child,
      ),
    );
  }
}

/// The bar across the top of a [TerminalPanel].
class const TerminalBar({
  required final List<Widget> children,
  final Color color = TerminalColors.bar,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const .symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        border: const Border(bottom: BorderSide(color: TerminalColors.border)),
        color: color,
      ),
      child: Row(spacing: 8, children: children),
    );
  }
}

/// A small outlined button on a dark terminal surface.
class const TerminalButton({
  required final VoidCallback? onPressed,
  required final String label,
  final bool pill = false,
  final bool mono = false,
  final bool on = false,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(pill ? 999 : 6);

    return Opacity(
      opacity: onPressed == null ? 0.45 : 1,
      child: Material(
        color: on ? TerminalColors.tab : TerminalColors.bg,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: TerminalColors.control),
          borderRadius: radius,
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onPressed,
          child: SizedBox(
            height: 26,
            child: AppText(
              label,
              color: on ? TerminalColors.bright : TerminalColors.text,
              variant: mono ? .code : .custom,
              size: .caption,
            ).center(widthFactor: 1).padSym(h: 10),
          ),
        ),
      ),
    );
  }
}
