import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_status_pill.dart';
import 'package:fluship/shared/widgets/project_icon.dart';
import 'package:fluship/shared/widgets/app_panel.dart';
import 'package:fluship/shared/models/app_info.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:fluship/features/settings/views/add_project_screen.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_confirm_dialog.dart';
import 'package:fluship/shared/widgets/app_cta_button.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_toast.dart';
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
        final colors = context.flushipTheme.colors;
        final activeProject = state.activeProject;

        return AppPanel(
          padding: .zero,
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              Wrap(
                crossAxisAlignment: .center,
                alignment: .spaceBetween,
                runSpacing: 12,
                spacing: 12,
                children: [
                  Column(
                    crossAxisAlignment: .start,
                    mainAxisSize: .min,
                    spacing: 3,
                    children: [
                      const AppText('Projects', size: .subtitle, weight: .w600),
                      AppText(
                        'Each Flutter project keeps its own release settings.',
                        color: colors.textDim,
                        size: .caption,
                      ),
                    ],
                  ),
                  AppButton.primary(
                    onPressed: state.loading
                        ? null
                        : () => _addProfile(context, state),
                    label: 'Add project',
                  ),
                ],
              ).padSym(h: 20, v: 16),
              if (activeProject == null)
                AppCtaButton(
                  text:
                      'Choose a Flutter project to save its release settings.',
                  onTap: () => _addProfile(context, state),
                  title: 'No project yet',
                  btnText: 'Choose project',
                  icon: Icons.add_rounded,
                  iconSize: 56,
                ).padOnly(b: 24),
              _ProjectList(
                onDelete: (name) => _deleteProfile(context, name),
                state: state,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Every saved project, with app names and icons read from each folder.
class const _ProjectList({
  required final ValueChanged<String> onDelete,
  required final ConfigState state,
}) extends StatefulWidget {
  @override
  State<_ProjectList> createState() => _ProjectListState();
}

class _ProjectListState extends State<_ProjectList> {
  late Future<Map<String, AppInfoModel>> _info = _resolve();

  Future<Map<String, AppInfoModel>> _resolve() =>
      context.read<ConfigBloc>().resolveProjectAppInfo();

  @override
  void didUpdateWidget(covariant _ProjectList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.state;
    final after = widget.state;
    if (before.projectNames != after.projectNames ||
        before.appInfo != after.appInfo) {
      _info = _resolve();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;

    return FutureBuilder(
      future: _info,
      builder: (context, snapshot) {
        final info = snapshot.data ?? const {};
        return Column(
          crossAxisAlignment: .stretch,
          children: [
            for (final name in state.projectNames)
              _ProjectRow(
                info: name == state.activeProject ? state.appInfo : info[name],
                onDelete: () => widget.onDelete(name),
                active: name == state.activeProject,
                loading: state.loading,
                name: name,
              ),
          ],
        );
      },
    );
  }
}

/// One saved project: icon, app name, package ID, and Open or Delete.
class const _ProjectRow({
  required final VoidCallback onDelete,
  required final AppInfoModel? info,
  required final bool loading,
  required final bool active,
  required final String name,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;
    final title = info?.displayName(name) ?? name;
    final detail = info?.detail ?? '';

    void open() => context.read<ConfigBloc>().add(
      SwitchProjectProfile(
        onSuccess: (_) => AppToast.success('Opened $title'),
        onError: (error) => AppToast.error(error.message),
        projectName: name,
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.cardBorder)),
      ),
      child: Row(
        spacing: 12,
        children: [
          ProjectIcon(iconPath: info?.appIconPath, name: title, size: 34),
          Column(
            crossAxisAlignment: .start,
            spacing: 2,
            children: [
              Row(
                spacing: 8,
                children: [
                  AppText(title, weight: .w600, overflow: .ellipsis).flexible(),
                  if (active)
                    AppStatusPill(label: 'Open', color: colors.success),
                ],
              ),
              if (detail.isNotEmpty)
                AppText(
                  detail,
                  color: colors.textDim,
                  overflow: .ellipsis,
                  variant: .code,
                  size: .caption,
                  maxLines: 1,
                ),
            ],
          ).expanded(),
          if (!active) ...[
            AppButton.secondary(
              onPressed: loading ? null : open,
              label: 'Open',
              size: .sm,
            ),
            AppButton.ghost(
              onPressed: loading ? null : onDelete,
              label: 'Delete',
              size: .sm,
            ),
          ],
        ],
      ).padSym(h: 20, v: 12),
    );
  }
}
