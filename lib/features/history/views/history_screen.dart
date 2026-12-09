import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/features/file_manager/routes.dart';
import 'package:fluship/shared/app_layout/navigator_cubit.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_cta_button.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/history_run_detail.dart';
import '../widgets/history_run_list.dart';
import '../bloc/history_bloc.dart';

/// Past releases of the active project, with their files, logs and reshare.
class const HistoryScreen({super.key}) extends StatefulWidget {
  static const _wideWidth = 1000.0;
  static const _listWidth = 340.0;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  /// On narrow windows the detail replaces the list until Back.
  var _showDetail = false;

  @override
  void initState() {
    super.initState();
    _load(context.read<ConfigBloc>().state.activeProject);
  }

  void _load(String? project) =>
      context.read<HistoryBloc>().add(LoadHistory(project: project));

  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;

    return BlocListener<ConfigBloc, ConfigState>(
      listenWhen: (previous, current) =>
          previous.activeProject != current.activeProject,
      listener: (_, state) => _load(state.activeProject),
      child: BlocBuilder<HistoryBloc, HistoryState>(
        builder: (context, state) {
          if (state.project == null) {
            return AppCtaButton(
              onTap: () => context.openSettings(),
              text: 'Add a Flutter project to keep a history of its releases.',
              icon: Icons.create_new_folder_outlined,
              btnText: 'Add a project',
              title: 'No project yet',
            ).padAll(ft.spacing.lg).center();
          }
          if (state.runs.isEmpty) {
            return state.loading
                ? const CircularProgressIndicator().center()
                : const _NoRuns().padAll(ft.spacing.lg).center();
          }

          return LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= HistoryScreen._wideWidth) {
                return Row(
                  crossAxisAlignment: .stretch,
                  children: [
                    SizedBox(
                      width: HistoryScreen._listWidth,
                      child: HistoryRunList(state: state),
                    ),
                    VerticalDivider(width: 1, color: ft.colors.cardBorder),
                    HistoryRunDetail(state: state).expanded(),
                  ],
                );
              }

              if (_showDetail) {
                return HistoryRunDetail(
                  onBack: () => setState(() => _showDetail = false),
                  state: state,
                );
              }
              return HistoryRunList(
                onOpen: () => setState(() => _showDetail = true),
                state: state,
              );
            },
          );
        },
      ),
    );
  }
}

class const _NoRuns() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        AppCtaButton(
          onTap: () => context.read<NavigatorCubit>().navigate(.release),
          text:
              'Each release you start shows up here, with its files, logs '
              'and a way to send it again without rebuilding.',
          icon: Icons.history_rounded,
          btnText: 'Plan a release',
          title: 'No releases yet',
        ),
        const AppButton.ghost(
          onPressed: FileManagerRoutes.openFileManager,
          label: 'Browse output files',
          size: .sm,
        ),
      ],
    );
  }
}
