import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/string_extensions.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

/// Underlined tabs over a full-width rule. Enum values show their name.
class const AppTabs<T>({
  required final ValueChanged<T> onChange,
  required final List<T> labels,
  required final T label,
  final bool disabled = false,
  super.key,
}) extends StatelessWidget {
  static String _text(Object? value) => switch (value) {
    final Enum value => value.name.capitalize,
    final String value => value,
    _ => value.toString(),
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.cardBorder)),
      ),
      child: SingleChildScrollView(
        scrollDirection: .horizontal,
        child: Row(
          spacing: 20,
          children: [
            for (final value in labels)
              _Tab(
                onTap: disabled ? null : () => onChange(value),
                selected: value == label,
                title: _text(value),
              ),
          ],
        ),
      ),
    );
  }
}

class const _Tab({
  required final VoidCallback? onTap,
  required final bool selected,
  required final String title,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;

    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 40,
          padding: const .symmetric(horizontal: 2),
          alignment: .center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? colors.accent : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: AppText(
            title,
            color: selected ? colors.text : colors.textDim,
            weight: selected ? .w600 : .w500,
          ),
        ),
      ),
    );
  }
}
