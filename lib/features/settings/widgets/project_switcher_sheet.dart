import 'package:fluship/features/settings/widgets/project_profile_tile.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_toast.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:fluship/shared/models/app_info.dart';
import 'package:material_ui/material_ui.dart';

class const ProjectSwitcherSheet({
  required final Map<String, AppInfoModel> profileAppInfo,
  required final String activeProject,
  required final List<String> projectNames,
  super.key,
}) extends StatelessWidget {
  /// Lets the user pick a saved project and makes it the active one.
  static Future<void> pickAndSwitch(BuildContext context) async {
    final bloc = context.read<ConfigBloc>();
    final activeProject = bloc.state.activeProject ?? '';
    final profileAppInfo = await bloc.resolveProjectAppInfo();
    if (!context.mounted) return;

    final selected = await show(
      projectNames: bloc.state.projectNames,
      profileAppInfo: profileAppInfo,
      activeProject: activeProject,
      context,
    );
    if (selected == null || selected == activeProject) return;

    bloc.add(
      SwitchProjectProfile(
        onSuccess: (_) => AppToast.success('Opened $selected'),
        onError: (error) => AppToast.error(error.message),
        projectName: selected,
      ),
    );
  }

  static Future<String?> show(
    BuildContext context, {
    required Map<String, AppInfoModel> profileAppInfo,
    required String activeProject,
    required List<String> projectNames,
  }) {
    return showModalBottomSheet<String>(
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      context: context,
      builder: (_) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: ProjectSwitcherSheet(
          profileAppInfo: profileAppInfo,
          activeProject: activeProject,
          projectNames: projectNames,
        ),
      ).align(align: .bottomCenter),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;

    return Material(
      color: ft.colors.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: .all(.circular(ft.radius.card)),
        side: BorderSide(color: ft.colors.cardBorder),
      ),
      child: Padding(
        padding: .fromLTRB(
          ft.spacing.lg,
          ft.spacing.md,
          ft.spacing.lg,
          ft.spacing.lg,
        ),
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: .circular(99),
                color: ft.colors.cardBorder,
              ),
              height: 4,
              width: 40,
            ).center(),
            SizedBox(height: ft.spacing.lg),
            const AppText.title('Switch project'),
            const SizedBox(height: 6),
            const AppText.label(
              'Choose the project profile you want to work with.',
            ),
            SizedBox(height: ft.spacing.md),
            ListView.separated(
              separatorBuilder: (_, _) => SizedBox(height: ft.spacing.sm),
              itemCount: projectNames.length,
              shrinkWrap: true,
              itemBuilder: (_, index) {
                final projectName = projectNames[index];
                final appInfo = profileAppInfo[projectName];
                final selected = projectName == activeProject;

                return ProjectProfileTile(
                  projectPath: appInfo?.flutterProjectPath,
                  appIconPath: appInfo?.appIconPath,
                  projectName: projectName,
                  selected: selected,
                  trailing: selected
                      ? Icon(
                          Icons.check_rounded,
                          color: ft.colors.accent,
                          size: 20,
                        )
                      : Icon(
                          Icons.chevron_right_rounded,
                          color: ft.colors.textDim,
                          size: 20,
                        ),
                  onTap: selected
                      ? null
                      : () => Navigator.of(context).pop(projectName),
                );
              },
            ).flexible(),
          ],
        ),
      ),
    ).padAll(ft.spacing.sm);
  }
}
