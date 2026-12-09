import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

/// Inline single-choice control for two to four short options.
class const AppSegmented<T>({
  required final String Function(T value) labelFor,
  required final ValueChanged<T>? onChanged,
  required final List<T> values,
  required final T selected,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;
    final onChanged = this.onChanged;

    return Container(
      padding: const .all(3),
      decoration: BoxDecoration(
        borderRadius: .circular(ft.radius.input),
        color: colors.bg,
      ),
      child: Row(
        mainAxisSize: .min,
        spacing: 2,
        children: [
          for (final value in values)
            Semantics(
              selected: value == selected,
              button: true,
              child: Material(
                color: value == selected ? colors.cardBg : Colors.transparent,
                borderRadius: .circular(ft.radius.input - 2),
                child: InkWell(
                  borderRadius: .circular(ft.radius.input - 2),
                  onTap: onChanged == null ? null : () => onChanged(value),
                  child: AppText(
                    labelFor(value),
                    color: value == selected ? colors.text : colors.textDim,
                    variant: .custom,
                    size: .caption,
                    weight: .w600,
                  ).padSym(h: 12, v: 7),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
