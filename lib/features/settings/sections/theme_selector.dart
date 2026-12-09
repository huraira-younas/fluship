import 'package:fluship/core/app_theme/registry/app_theme_registry.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/core/app_theme/models/app_themes.dart';
import 'package:fluship/shared/widgets/app_segmented.dart';
import 'package:fluship/core/app_theme/theme_cubit.dart';
import 'package:fluship/shared/widgets/app_panel.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Light or dark mode, and the accent color.
class const ThemeSelector({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final cubit = context.read<ThemeCubit>();

    return BlocBuilder<ThemeCubit, ThemeState>(
      builder: (context, state) {
        return AppPanel(
          child: Column(
            crossAxisAlignment: .start,
            spacing: ft.spacing.lg,
            children: [
              Column(
                crossAxisAlignment: .start,
                spacing: ft.spacing.sm,
                children: [
                  const AppText('Mode', size: .caption, weight: .w600),
                  AppSegmented<ThemeMode>(
                    labelFor: (mode) => mode == .light ? 'Light' : 'Dark',
                    onChanged: cubit.setThemeMode,
                    values: const [.light, .dark],
                    selected: state.mode,
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: .stretch,
                spacing: ft.spacing.sm,
                children: [
                  const AppText('Accent', size: .caption, weight: .w600),
                  Wrap(
                    spacing: ft.spacing.sm,
                    runSpacing: ft.spacing.sm,
                    children: [
                      for (final theme in AppThemeRegistry.availableThemes)
                        _AccentTile(
                          accent: AppThemeRegistry.get(
                            brightness: state.brightness,
                            theme,
                          ).palette.accent,
                          onTap: () => cubit.setTheme(theme),
                          active: theme == state.activeTheme,
                          theme: theme,
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class const _AccentTile({
  required final VoidCallback onTap,
  required final AppThemes theme,
  required final Color accent,
  required final bool active,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;
    final shape = RoundedRectangleBorder(
      borderRadius: .circular(ft.radius.card),
      side: BorderSide(
        color: active ? colors.accent : colors.cardBorder,
        width: active ? 2 : 1,
      ),
    );

    return Semantics(
      selected: active,
      button: true,
      child: SizedBox(
        width: 160,
        height: 44,
        child: Material(
          color: colors.cardBg,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: Row(
              spacing: 10,
              children: [
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(color: accent, shape: .circle),
                ),
                AppText(
                  theme.displayName,
                  overflow: .ellipsis,
                  weight: .w500,
                  maxLines: 1,
                ).flexible(),
              ],
            ).padSym(h: 12),
          ),
        ),
      ),
    );
  }
}
