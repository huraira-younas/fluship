import 'package:fluship/features/config/bloc/config_context.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/extensions/string_extensions.dart';
import 'package:fluship/shared/models/post_build_config.dart';
import 'package:fluship/shared/widgets/app_text_field.dart';
import 'package:fluship/shared/widgets/app_segmented.dart';
import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:fluship/shared/models/common_cmd.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fluship/shared/widgets/app_option_row.dart';

import 'package:fluship/shared/widgets/app_section.dart';

import '../models/release_plan.dart';

/// Optional steps around the build. Collapsed until the user opens it.
class const ReleaseGitSection({
  required final ConfigState state,
  required final ReleasePlan plan,
  super.key,
}) extends StatefulWidget {
  static const _steps = [
    PipelineStepId.prePull,
    PipelineStepId.preCommit,
    PipelineStepId.clean,
    PipelineStepId.pubGet,
    PipelineStepId.pubUpgrade,
    PipelineStepId.postCommit,
    PipelineStepId.postPush,
    PipelineStepId.postTag,
    PipelineStepId.openOutputs,
    PipelineStepId.power,
  ];

  @override
  State<ReleaseGitSection> createState() => _ReleaseGitSectionState();
}

class _ReleaseGitSectionState extends State<ReleaseGitSection> {
  var _open = false;

  /// Turning an option on also turns on the config group that holds it.
  static bool? _enableIf(bool on) => on ? true : null;

  @override
  Widget build(BuildContext context) {
    final ReleaseGitSection(:state, :plan) = widget;
    final branch = state.gitBranch;
    final count = ReleaseGitSection._steps.where(plan.runs).length;

    return AppSection(
      subtitle: count == 0 ? 'Nothing extra runs.' : '$count extra steps run.',
      trailing: AppButton.ghost(
        onPressed: () => setState(() => _open = !_open),
        label: _open ? 'Hide' : 'Show',
        size: .sm,
      ),
      title: 'Git and cleanup',
      number: 4,
      children: [
        if (_open) ...[
          AppOptionRow(
            onChanged: (on) => context.updateConfig(
              context.config.preGit.copyWith(
                enabled: _enableIf(on),
                prePull: on,
              ),
            ),
            subtitle: 'git pull origin $branch',
            value: plan.runs(.prePull),
            title: 'Pull latest first',
            monospaceSubtitle: true,
          ),
          AppOptionRow(
            onChanged: (on) => context.updateConfig(
              context.config.preGit.copyWith(
                enabled: _enableIf(on),
                preCommit: on,
              ),
            ),
            subtitle: 'Saves local changes before the build starts.',
            value: plan.runs(.preCommit),
            title: 'Commit before building',
            child: _CommitMessage(
              onChanged: (value) => context.updateConfig(
                context.config.preGit.copyWith(commitMessage: value),
              ),
              value: state.preGit.commitMessage,
              hint: 'pre-release cleanup',
            ),
          ),
          AppOptionRow(
            onChanged: (on) => context.updateConfig(
              context.config.commonCmd.copyWith(
                enabled: _enableIf(on),
                clean: on,
              ),
            ),
            value: plan.runs(.clean),
            subtitle: 'flutter clean',
            title: 'Clean build',
            monospaceSubtitle: true,
          ),
          AppOptionRow(
            onChanged: (on) => context.updateConfig(
              context.config.commonCmd.copyWith(
                enabled: _enableIf(on),
                clearType: !on,
                type: .get,
              ),
            ),
            subtitle: 'Gets or upgrades dependencies before the build.',
            value: plan.runs(.pubGet) || plan.runs(.pubUpgrade),
            title: 'Fetch packages',
            child: AppSegmented<FlutterGetType>(
              onChanged: (type) => context.updateConfig(
                context.config.commonCmd.copyWith(type: type),
              ),
              labelFor: (type) => 'pub ${type.name}',
              selected: state.commonCmd.type ?? .get,
              values: FlutterGetType.values,
            ),
          ),
          AppOptionRow(
            onChanged: (on) => context.updateConfig(
              context.config.postGit.copyWith(
                enabled: _enableIf(on),
                postCommit: on,
              ),
            ),
            subtitle: 'Commits the version bump when the build succeeds.',
            value: plan.runs(.postCommit),
            title: 'Commit after building',
            child: _CommitMessage(
              onChanged: (value) => context.updateConfig(
                context.config.postGit.copyWith(commitMessage: value),
              ),
              value: state.postGit.commitMessage,
              hint: 'release {version}',
            ),
          ),
          AppOptionRow(
            onChanged: (on) => context.updateConfig(
              context.config.postGit.copyWith(
                enabled: _enableIf(on),
                postPush: on,
              ),
            ),
            subtitle: 'git push origin $branch',
            value: plan.runs(.postPush),
            monospaceSubtitle: true,
            title: 'Push',
          ),
          AppOptionRow(
            onChanged: (on) => context.updateConfig(
              context.config.postGit.copyWith(enabled: _enableIf(on), tag: on),
            ),
            subtitle: state.postGit.postPush
                ? 'git tag ${state.releaseTag}, then pushes the tag'
                : 'git tag ${state.releaseTag}',
            value: plan.runs(.postTag),
            title: 'Tag the release',
            monospaceSubtitle: true,
          ),
          AppOptionRow(
            onChanged: (on) => context.updateConfig(
              context.config.postBuild.copyWith(
                enabled: _enableIf(on),
                openOutputs: on,
              ),
            ),
            subtitle: 'Shows the built files when the release ends.',
            value: plan.runs(.openOutputs),
            title: 'Open the output folder',
          ),
          AppOptionRow(
            onChanged: (on) => context.updateConfig(
              context.config.postBuild.copyWith(
                powerConfig: on ? const PowerConfig() : null,
                enabled: _enableIf(on),
                clearPowerConfig: !on,
              ),
            ),
            subtitle: 'Shuts down, sleeps or locks the computer afterwards.',
            value: plan.runs(.power),
            title: 'When it is done',
            child: _PowerOptions(power: state.postBuild.powerConfig),
          ),
        ],
      ],
    );
  }
}

class const _CommitMessage({
  required final ValueChanged<String> onChanged,
  required final String? value,
  required final String hint,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => AppTextField.label(
    label: 'Commit message',
    onChanged: onChanged,
    initialValue: value,
    hint: hint,
  );
}

class const _PowerOptions({required final PowerConfig? power})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final power = this.power ?? const PowerConfig();

    void update(PowerConfig next) => context.updateConfig(
      context.config.postBuild.copyWith(powerConfig: next),
    );

    return Row(
      spacing: 12,
      children: [
        AppSegmented<PowerAction>(
          onChanged: (action) => update(power.copyWith(action: action)),
          labelFor: (action) => action.name.capitalize,
          values: PowerAction.values,
          selected: power.action,
        ),
        SizedBox(
          width: 140,
          child: AppTextField.label(
            onChanged: (value) {
              if (int.tryParse(value.trim()) case final seconds?
                  when seconds >= 0) {
                update(power.copyWith(delay: Duration(seconds: seconds)));
              }
            },
            initialValue: '${power.delay.inSeconds}',
            keyboardType: .number,
            label: 'Delay (s)',
            hint: '10',
          ),
        ),
      ],
    );
  }
}
