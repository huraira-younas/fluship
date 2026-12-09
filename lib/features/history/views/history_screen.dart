import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/features/pipeline/models/pipeline_step_view.dart';
import 'package:fluship/shared/app_layout/navigator_cubit.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/models/history/run_record.dart';
import 'package:fluship/shared/widgets/app_text_field.dart';
import 'package:fluship/shared/widgets/app_cta_button.dart';
import 'package:fluship/shared/widgets/app_segmented.dart';
import 'package:fluship/features/file_manager/routes.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_panel.dart';
import 'package:fluship/shared/widgets/app_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/history_run_detail.dart';
import '../widgets/history_run_list.dart';
import '../bloc/history_bloc.dart';

/// Which runs the History table lists.
enum HistoryFilter(final String label, final PipelineRunStatus? status) {
  all('All', null),
  released('Released', .completed),
  failed('Failed', .failed),
  cancelled('Cancelled', .cancelled);

  bool accepts(RunRecord run) => status == null || run.status == status;
}

/// Past releases of the active project, with their files, logs and reshare.
class const HistoryScreen({super.key}) extends StatefulWidget {
  static const _wideWidth = 1100.0;
  static const _detailWidth = 400.0;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  var _filter = HistoryFilter.all;
  var _query = '';

  /// On narrow windows the details replace the table until Back.
  var _showDetail = false;

  @override
  void initState() {
    super.initState();
    final project = context.read<ConfigBloc>().state.activeProject;
    context.read<HistoryBloc>().add(LoadHistory(project: project));
  }

  List<RunRecord> _visible(List<RunRecord> runs) {
    final query = _query.trim().toLowerCase();
    return [
      for (final run in runs)
        if (_filter.accepts(run) &&
            (query.isEmpty ||
                '${run.label} ${run.branch}'.toLowerCase().contains(query)))
          run,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final name = context.select(
      (ConfigBloc bloc) =>
          bloc.state.appInfo.appName ?? bloc.state.activeProject ?? 'your app',
    );

    return BlocBuilder<HistoryBloc, HistoryState>(
      builder: (context, state) {
        final Widget body;
        if (state.project == null) {
          body = AppCtaButton(
            onTap: () => context.openSettings(),
            text: 'Add a Flutter project to keep a history of its releases.',
            icon: Icons.create_new_folder_outlined,
            btnText: 'Add a project',
            title: 'No project yet',
          ).center();
        } else if (state.runs.isEmpty) {
          body = state.loading
              ? const CircularProgressIndicator().center()
              : const _NoRuns().center();
        } else {
          body = LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= HistoryScreen._wideWidth;
              if (!wide && _showDetail) {
                return AppPanel(
                  padding: .zero,
                  child: HistoryRunDetail(
                    onBack: () => setState(() => _showDetail = false),
                    state: state,
                  ),
                );
              }

              final table = HistoryRunTable(
                onOpen: wide ? null : () => setState(() => _showDetail = true),
                compact: constraints.maxWidth < 600,
                runs: _visible(state.runs),
                selectedId: wide ? state.selected?.id : null,
              );

              return Column(
                crossAxisAlignment: .stretch,
                spacing: 16,
                children: [
                  _Filters(
                    onQuery: (query) => setState(() => _query = query),
                    onFilter: (filter) => setState(() => _filter = filter),
                    filter: _filter,
                  ),
                  if (wide)
                    Row(
                      crossAxisAlignment: .start,
                      spacing: 20,
                      children: [
                        table.expanded(),
                        SizedBox(
                          width: HistoryScreen._detailWidth,
                          child: AppPanel(
                            padding: .zero,
                            child: HistoryRunDetail(state: state),
                          ),
                        ),
                      ],
                    ).expanded()
                  else
                    table.expanded(),
                ],
              );
            },
          );
        }

        return AppPage(
          subtitle: 'Every release of $name, with its build files and logs.',
          title: 'History',
          actions: const [
            AppButton.secondary(
              leading: Icon(Icons.folder_open_rounded, size: 16),
              onPressed: FileManagerRoutes.openFileManager,
              label: 'All files',
            ),
          ],
          child: body.padOnly(b: ft.spacing.sm),
        );
      },
    );
  }
}

class const _Filters({
  required final ValueChanged<HistoryFilter> onFilter,
  required final ValueChanged<String> onQuery,
  required final HistoryFilter filter,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;

    return Wrap(
      crossAxisAlignment: .center,
      alignment: .spaceBetween,
      runSpacing: 10,
      spacing: 10,
      children: [
        AppSegmented<HistoryFilter>(
          labelFor: (filter) => filter.label,
          values: HistoryFilter.values,
          onChanged: onFilter,
          selected: filter,
        ),
        SizedBox(
          width: 260,
          child: AppTextField.custom(
            decoration: InputDecoration(
              prefixIcon: Icon(
                Icons.search_rounded,
                color: colors.textDim,
                size: 18,
              ),
              contentPadding: const .symmetric(vertical: 10),
              hintText: 'Search version or branch',
              isDense: true,
            ),
            onChanged: onQuery,
          ),
        ),
      ],
    );
  }
}

class const _NoRuns() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AppCtaButton(
      onTap: () => context.read<NavigatorCubit>().navigate(.release),
      text:
          'Each release you start shows up here, with its files, logs '
          'and a way to send it again without rebuilding.',
      icon: Icons.history_rounded,
      btnText: 'Plan a release',
      title: 'No releases yet',
    );
  }
}
