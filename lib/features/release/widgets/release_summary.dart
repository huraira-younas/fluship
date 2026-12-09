import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/features/config/bloc/config_context.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/features/pipeline/bloc/pipeline_bloc.dart';
import 'package:fluship/shared/app_layout/navigator_cubit.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_panel.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:fluship/shared/widgets/app_toast.dart';
import 'package:fluship/services/release/preflight_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fluship/di/locator.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fluship/shared/models/release/release_target.dart';

import '../models/release_plan.dart';
import 'preflight_dialog.dart';

/// What the release will do, what needs fixing first, and the start button.
class const ReleaseSummary({
  required final ConfigState state,
  required final ReleasePlan plan,
  final bool showStart = true,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;

    String join(Iterable<String> labels) =>
        labels.isEmpty ? 'Nothing' : labels.join(', ');

    return AppPanel(
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: ft.spacing.md,
        children: [
          Column(
            crossAxisAlignment: .start,
            spacing: 4,
            children: [
              AppText(
                'Release summary',
                color: colors.textDim,
                size: .caption,
                weight: .w600,
              ),
              Text.rich(
                TextSpan(
                  text: 'v${state.version} ',
                  children: [
                    TextSpan(
                      text: '(${state.buildNumber})',
                      style: TextStyle(
                        fontWeight: .w500,
                        color: colors.textDim,
                      ),
                    ),
                  ],
                ),
                style: TextStyle(
                  letterSpacing: -0.5,
                  fontWeight: .w700,
                  color: colors.text,
                  fontSize: 24,
                ),
              ),
              AppText(state.gitBranch, variant: .code, size: .caption),
            ],
          ),
          Divider(height: 1, color: colors.cardBorder),
          _Row(
            value: join(plan.builds.map((build) => build.label)),
            label: 'Builds',
          ),
          _Row(
            value: join(
              ReleaseChannel.stores
                  .where(plan.channels.contains)
                  .map((channel) => channel.label),
            ),
            label: 'Ships to',
          ),
          _Row(
            value: join(
              ReleaseChannel.notifiers
                  .where(plan.channels.contains)
                  .map((channel) => channel.label),
            ),
            label: 'Tells',
          ),
          _Row(label: 'Takes', value: '${plan.steps.length} steps'),
          for (final issue in plan.issues) _Issue(issue: issue),
          if (showStart) ReleaseStartButton(plan: plan),
        ],
      ),
    );
  }
}

/// Bottom bar with the start button for narrow windows.
class const ReleaseStartBar({required final ReleasePlan plan, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;
    final blocking = plan.issues.where((issue) => issue.blocking).length;

    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.cardBorder)),
        color: colors.codeBg,
      ),
      padding: .symmetric(horizontal: ft.spacing.lg, vertical: ft.spacing.md),
      child: SafeArea(
        top: false,
        child: Row(
          spacing: ft.spacing.md,
          children: [
            AppText(
              blocking == 0
                  ? '${plan.steps.length} steps ready'
                  : 'Fix $blocking ${blocking == 1 ? 'thing' : 'things'} first',
              color: blocking == 0 ? colors.textDim : colors.danger,
              variant: .custom,
              size: .caption,
            ).expanded(),
            ReleaseStartButton(plan: plan, expanded: false),
          ],
        ),
      ),
    );
  }
}

/// Runs the pre-flight checks, then starts the release. Problems show in a
/// dialog first; warnings can be accepted, failures cannot.
class const ReleaseStartButton({
  required final ReleasePlan plan,
  final bool expanded = true,
  super.key,
}) extends StatefulWidget {
  @override
  State<ReleaseStartButton> createState() => _ReleaseStartButtonState();
}

class _ReleaseStartButtonState extends State<ReleaseStartButton> {
  var _checking = false;

  Future<void> _start() async {
    final ReleasePlan(:channels, :builds, :steps) = widget.plan;
    final pipeline = context.read<PipelineBloc>();
    setState(() => _checking = true);

    final List<PreflightCheck> checks;
    try {
      checks = await getIt<PreflightService>().run(
        context.config,
        channels: channels,
        builds: builds,
        steps: steps,
      );
    } catch (e) {
      // Without this the button just stops spinning and nothing happens.
      AppToast.error('$e', title: 'Pre-flight checks failed');
      return;
    } finally {
      if (mounted) setState(() => _checking = false);
    }
    if (!mounted) return;

    final clear = checks.every((check) => check.level == .ok);
    if (clear || await PreflightDialog.show(context, checks)) {
      pipeline.add(const RunPipeline());
    }
  }

  @override
  Widget build(BuildContext context) => AppButton.primary(
    onPressed: widget.plan.canStart && !_checking ? _start : null,
    leading: _checking
        ? const SizedBox.square(
            dimension: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.send_rounded, size: 16),
    label: _checking ? 'Checking…' : 'Start release',
    isExpanded: widget.expanded,
  );
}

class const _Row({required final String label, required final String value})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;

    return Row(
      crossAxisAlignment: .start,
      spacing: 12,
      children: [
        SizedBox(
          width: 64,
          child: AppText(
            label,
            color: colors.textDim,
            variant: .custom,
            size: .caption,
          ),
        ),
        AppText(value, size: .caption, weight: .w500).expanded(),
      ],
    );
  }
}

class const _Issue({required final ReleaseIssue issue})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final color = issue.blocking ? ft.colors.danger : ft.colors.warn;
    final ReleaseIssue(:fixLabel, :fix, :settingsTab) = issue;

    return Container(
      padding: const .all(10),
      decoration: BoxDecoration(
        border: .all(color: color.withValues(alpha: 0.3)),
        borderRadius: .circular(ft.radius.input),
        color: color.withValues(alpha: 0.08),
      ),
      child: Column(
        crossAxisAlignment: .start,
        spacing: 8,
        children: [
          Row(
            crossAxisAlignment: .start,
            spacing: 8,
            children: [
              Icon(
                issue.blocking
                    ? Icons.error_outline_rounded
                    : Icons.warning_amber_rounded,
                color: color,
                size: 16,
              ),
              AppText(issue.message, size: .caption).expanded(),
            ],
          ),
          if (fixLabel != null)
            AppButton.secondary(
              onPressed: () => settingsTab != null
                  ? context.openSettings(settingsTab)
                  : context.updateConfigs(fix),
              label: fixLabel,
              size: .sm,
            ),
        ],
      ),
    );
  }
}
