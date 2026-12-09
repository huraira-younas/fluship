import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/features/config/bloc/config_context.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_text_field.dart';
import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fluship/shared/widgets/app_section.dart';

import '../widgets/release_grid.dart';
import '../models/version_bump.dart';

class const ReleaseVersionSection({required final ConfigState state, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final buildNumber = int.tryParse(state.buildNumber) ?? 0;

    void setBuildNumber(int value) => context.updateConfig(
      context.config.appInfo.copyWith(buildNumber: '$value'),
    );

    return AppSection(
      subtitle: 'What users see in the store, and the number of this binary.',
      title: 'Version',
      number: 1,
      children: [
        ReleaseGrid(
          minItemWidth: 180,
          maxColumns: 3,
          children: [
            AppTextField.label(
              onChanged: (value) => context.updateConfig(
                context.config.appInfo.copyWith(version: value.trim()),
              ),
              initialValue: state.version,
              label: 'Version',
              hint: '1.0.0',
            ),
            AppTextField.label(
              onChanged: (value) => context.updateConfig(
                context.config.appInfo.copyWith(buildNumber: value.trim()),
              ),
              suffixIcon: Row(
                mainAxisSize: .min,
                children: [
                  AppButton.icon(
                    onPressed: buildNumber > 1
                        ? () => setBuildNumber(buildNumber - 1)
                        : null,
                    leading: const Icon(Icons.remove_rounded, size: 16),
                    tooltip: 'Lower build number',
                    size: .sm,
                  ),
                  AppButton.icon(
                    onPressed: () => setBuildNumber(buildNumber + 1),
                    leading: const Icon(Icons.add_rounded, size: 16),
                    tooltip: 'Raise build number',
                    size: .sm,
                  ),
                ],
              ),
              initialValue: state.buildNumber,
              keyboardType: .number,
              label: 'Build number',
              hint: '1',
            ),
            AppTextField.label(
              onChanged: (value) {
                final branch = value.trim();
                final config = context.config;
                context.updateConfigs([
                  config.preGit.copyWith(targetBranch: branch),
                  config.postGit.copyWith(targetBranch: branch),
                ]);
              },
              initialValue: state.gitBranch,
              label: 'Branch',
              hint: 'master',
            ),
          ],
        ),
        Wrap(
          crossAxisAlignment: .center,
          runSpacing: ft.spacing.sm,
          spacing: ft.spacing.sm,
          children: [
            AppText(
              'Bump to',
              color: ft.colors.textDim,
              variant: .custom,
              size: .caption,
            ),
            for (final bump in VersionBump.values)
              if (bump.apply(state.version) case final next?)
                AppButton.outline(
                  onPressed: () => context.updateConfig(
                    context.config.appInfo.copyWith(
                      buildNumber: '${buildNumber + 1}',
                      version: next,
                    ),
                  ),
                  label: '${bump.label} $next',
                  size: .sm,
                ),
          ],
        ),
      ],
    );
  }
}
