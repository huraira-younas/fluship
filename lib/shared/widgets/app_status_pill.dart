import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

/// Small tinted label for a status, a count or a badge.
class const AppStatusPill({
  required final String label,
  required final Color color,
  final Widget? leading,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const .symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: .circular(6),
      ),
      child: Row(
        mainAxisSize: .min,
        spacing: 5,
        children: [
          ?leading,
          AppText(
            label,
            variant: .custom,
            size: .caption,
            weight: .w600,
            color: color,
            maxLines: 1,
          ),
        ],
      ),
    );
  }
}
