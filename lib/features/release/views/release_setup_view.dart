import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/app_layout/navigator_cubit.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_cta_button.dart';
import 'package:fluship/shared/widgets/app_text.dart';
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
  static const _formMaxWidth = 780.0;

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
                  form.expanded(),
                  ReleaseStartBar(plan: plan),
                ],
              );
            }

            return Row(
              crossAxisAlignment: .start,
              children: [
                form.expanded(),
                SizedBox(
                  width: _summaryWidth,
                  child: SingleChildScrollView(
                    padding: .fromLTRB(
                      0,
                      ft.spacing.lg,
                      ft.spacing.lg,
                      ft.spacing.lg,
                    ),
                    child: ReleaseSummary(state: state, plan: plan),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class const _Form({
  required final ConfigState state,
  required final ReleasePlan plan,
  required final Widget? summary,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final project = state.appInfo.flutterProjectPath ?? '';

    return SingleChildScrollView(
      padding: .all(ft.spacing.lg),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: ReleaseSetupView._formMaxWidth,
        ),
        child: Column(
          crossAxisAlignment: .stretch,
          spacing: ft.spacing.md,
          children: [
            Column(
              crossAxisAlignment: .start,
              spacing: 4,
              children: [
                const AppText.headline('New release', weight: .w700),
                AppText(
                  project,
                  color: ft.colors.textDim,
                  overflow: .ellipsis,
                  variant: .custom,
                  size: .caption,
                  maxLines: 1,
                ),
              ],
            ),
            ReleaseVersionSection(state: state),
            ReleaseBuildSection(state: state),
            ReleaseShipSection(state: state),
            ReleaseGitSection(state: state, plan: plan),
            ?summary,
          ],
        ),
      ).align(align: .topCenter),
    );
  }
}
