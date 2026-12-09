import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/app_layout/navigator_cubit.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_cta_button.dart';
import 'package:fluship/shared/extensions/date_extensions.dart';
import 'package:fluship/features/history/bloc/history_bloc.dart';
import 'package:fluship/shared/widgets/app_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../sections/release_version_section.dart';
import '../sections/release_build_section.dart';
import '../sections/release_ship_section.dart';
import '../sections/release_git_section.dart';
import '../widgets/release_summary.dart';
import '../models/release_plan.dart';

/// The form for the next release, with its summary beside or below it.
class const ReleaseSetupView({super.key}) extends StatelessWidget {
  static const _wideWidth = 1000.0;
  static const _summaryWidth = 340.0;

  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;

    return BlocBuilder<ConfigBloc, ConfigState>(
      builder: (context, state) {
        if (state.loading) {
          return const CircularProgressIndicator().center();
        }
        if (state.error case final error?) {
          return AppCtaButton(
            onTap: () => context.read<ConfigBloc>().add(const LoadConfig()),
            text: error.message,
            icon: Icons.error_outline_rounded,
            title: 'Could not load the project',
            btnText: 'Retry',
          ).padAll(ft.spacing.lg).center();
        }
        if (state.activeProject == null) {
          return AppCtaButton(
            onTap: () => context.openSettings(),
            text: 'Add a Flutter project to plan and run releases.',
            icon: Icons.create_new_folder_outlined,
            btnText: 'Add a project',
            title: 'No project yet',
          ).padAll(ft.spacing.lg).center();
        }

        final plan = ReleasePlan.of(state);

        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= _wideWidth;
            final form = _Form(
              summary: wide
                  ? null
                  : ReleaseSummary(state: state, plan: plan, showStart: false),
              state: state,
              plan: plan,
            );

            if (!wide) {
              return Column(
                children: [
                  AppPage(
                    subtitle: _subtitle(context, state),
                    title: 'New release',
                    scroll: true,
                    child: form,
                  ).expanded(),
                  ReleaseStartBar(plan: plan),
                ],
              );
            }

            return AppPage(
              subtitle: _subtitle(context, state),
              title: 'New release',
              child: Row(
                crossAxisAlignment: .start,
                spacing: 20,
                children: [
                  SingleChildScrollView(
                    padding: const .only(bottom: 24),
                    child: form,
                  ).expanded(),
                  SizedBox(
                    width: _summaryWidth,
                    child: SingleChildScrollView(
                      padding: const .only(bottom: 24),
                      child: ReleaseSummary(state: state, plan: plan),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  static String _subtitle(BuildContext context, ConfigState state) {
    final name = state.appInfo.appName ?? state.activeProject ?? 'Your app';
    final last = context.select(
      (HistoryBloc bloc) => bloc.state.runs
          .where((run) => run.status == .completed)
          .firstOrNull
          ?.startedAt,
    );
    return last == null
        ? '$name · not released with Fluship yet'
        : '$name · last released ${last.ago()}';
  }
}

class const _Form({
  required final ConfigState state,
  required final ReleasePlan plan,
  required final Widget? summary,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 16,
      children: [
        ReleaseVersionSection(state: state),
        ReleaseBuildSection(state: state),
        ReleaseShipSection(state: state),
        ReleaseGitSection(state: state, plan: plan),
        ?summary,
      ],
    );
  }
}
