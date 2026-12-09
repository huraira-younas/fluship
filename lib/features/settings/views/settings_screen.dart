import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/app_layout/navigator_cubit.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_cta_button.dart';
import 'package:fluship/shared/widgets/app_tabs.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../sections/integrations_section.dart';
import '../sections/testers_section.dart';
import '../sections/signing_section.dart';
import '../sections/exports.dart';

/// Settings for the active project, split into tabs, plus app appearance.
class const SettingsScreen({super.key}) extends StatelessWidget {
  static const _maxWidth = 860.0;

  @override
  Widget build(BuildContext context) {
    final tab = context.watch<SettingsTabCubit>().state;
    final hasProject = context.select(
      (ConfigBloc bloc) => bloc.state.activeProject != null,
    );
    final spacing = context.flushipTheme.spacing;
    final needsProject = !hasProject && tab != .project && tab != .appearance;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _maxWidth),
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: spacing.md,
        children: [
          const Column(
            crossAxisAlignment: .start,
            spacing: 2,
            children: [
              AppText.headline('Settings'),
              AppText.caption('Changes save as you make them.'),
            ],
          ),
          AppTabs<SettingsTab>(
            onChange: context.read<SettingsTabCubit>().select,
            labels: SettingsTab.values,
            label: tab,
          ),
          if (needsProject)
            AppCtaButton(
              onTap: () => context.read<SettingsTabCubit>().select(.project),
              text: 'Add a Flutter project first. These settings belong to it.',
              icon: Icons.folder_open_rounded,
              title: 'No project yet',
              btnText: 'Add project',
              iconSize: 56,
            ).padSym(v: spacing.lg * 2)
          else
            ...switch (tab) {
              .project => [
                const ProfileCard(),
                if (hasProject) ...const [ProjectPaths(), ConfigBackup()],
              ],
              .integrations => const [IntegrationsSection()],
              .testers => const [TestersSection()],
              .signing => const [SigningSection()],
              .appearance => [ThemeSelector(spacing: spacing.md)],
            },
        ],
      ),
    ).align(align: .topCenter);
  }
}
