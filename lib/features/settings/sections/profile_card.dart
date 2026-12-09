import 'package:fluship/features/settings/widgets/project_switcher_sheet.dart';
import 'package:fluship/features/settings/widgets/project_profile_tile.dart';
import 'package:fluship/features/settings/views/add_project_screen.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_confirm_dialog.dart';
import 'package:fluship/shared/widgets/app_cta_button.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_toast.dart';
import 'package:fluship/shared/widgets/app_card.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class const ProfileCard({super.key}) extends StatelessWidget {
  void _addProfile(BuildContext context, ConfigState state) {
    context.read<ConfigBloc>().add(
      StartNewProfile(
        onSuccess: (_) {
          if (!context.mounted) return;
          AddProjectScreen.open(previousProject: state.activeProject, context);
        },
        onError: (error) => AppToast.error(error.message),
      ),
    );
  }

  Future<void> _deleteProfile(BuildContext context, String projectName) async {
    final confirmed = await AppConfirmDialog.show(
      message: 'Delete "$projectName" and its saved pipeline settings?',
      title: 'Delete project profile?',
      confirmLabel: 'Delete',
      context,
    );
    if (!confirmed || !context.mounted) return;

    context.read<ConfigBloc>().add(
      DeleteProjectProfile(
        onSuccess: (_) => AppToast.success('Project profile deleted'),
        onError: (error) => AppToast.error(error.message),
        projectName: projectName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ConfigBloc, ConfigState>(
      builder: (context, state) {
        final activeProject = state.activeProject;
        if (activeProject == null) {
          return AppCard(
            description:
                'Connect a Flutter project to save its pipeline settings.',
            spacing: 12,
            title: 'Project',
            children: [
              const SizedBox(height: 12),
              AppCtaButton(
                text: 'Choose a Flutter project to save its pipeline settings.',
                onTap: () => _addProfile(context, state),
                title: 'No project selected',
                btnText: 'Choose project',
                icon: Icons.add_rounded,
                iconSize: 60,
              ),
              const SizedBox(height: 12),
            ],
          );
        }

        final path = state.appInfo.flutterProjectPath ?? 'Not selected';

        return AppCard(
          description: 'Project-specific pipeline settings.',
          title: 'Project',
          spacing: 12,
          children: [
            ProjectProfileTile(
              appIconPath: state.appInfo.appIconPath,
              projectName: activeProject,
              projectPath: path,
              trailing: _ProjectSwitcher(loading: state.loading),
            ),
            Row(
              mainAxisAlignment: .end,
              spacing: 12,
              children: [
                AppButton.icon(
                  onPressed: state.loading
                      ? null
                      : () => _deleteProfile(context, activeProject),
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.red,
                  ),
                  tooltip: 'Delete project',
                  variant: .secondary,
                ),
                AppButton.primary(
                  onPressed: () => _addProfile(context, state),
                  leading: const Icon(Icons.add_rounded),
                  label: 'New project',
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class const _ProjectSwitcher({required final bool loading})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;

    return AppButton.icon(
      onPressed: loading
          ? null
          : () => ProjectSwitcherSheet.pickAndSwitch(context),
      tooltip: 'Switch project',
      leading: loading
          ? SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                color: ft.colors.accent,
                strokeWidth: 2,
              ),
            )
          : Icon(Icons.swap_horiz_rounded, color: ft.colors.textDim, size: 22),
      size: .sm,
    );
  }
}
