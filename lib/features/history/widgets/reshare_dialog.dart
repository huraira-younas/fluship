import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/models/release/release_target.dart';
import 'package:fluship/features/config/bloc/config_context.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/models/history/run_record.dart';
import 'package:fluship/services/history/reshare_service.dart';
import 'package:fluship/shared/widgets/recipient_chips.dart';
import 'package:fluship/shared/widgets/app_text_field.dart';
import 'package:fluship/shared/widgets/app_option_row.dart';
import 'package:fluship/shared/widgets/app_segmented.dart';
import 'package:fluship/shared/widgets/app_switch.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/history_bloc.dart';

/// Picks where to send a past run's files and starts the reshare.
class const ReshareDialog({required final RunRecord run, super.key})
    extends StatefulWidget {
  static const _channels = [
    ReleaseChannel.play,
    ReleaseChannel.testFlight,
    ReleaseChannel.drive,
    ReleaseChannel.email,
    ReleaseChannel.whatsapp,
  ];

  static Future<void> show(BuildContext context, RunRecord run) => showDialog(
    builder: (_) => BlocProvider.value(
      value: context.read<HistoryBloc>(),
      child: ReshareDialog(run: run),
    ),
    context: context,
  );

  @override
  State<ReshareDialog> createState() => _ReshareDialogState();
}

class _ReshareDialogState extends State<ReshareDialog> {
  late final DistributionConfigModel _config;
  late List<DistributionEmail> _emails;
  late PlayStoreDistribution _track;
  late bool _postToSlack;
  late String _notes;

  final _selected = <ReleaseChannel>{};
  Set<ReleaseBuild>? _files;

  @override
  void initState() {
    super.initState();
    _config = context.config.distribution;
    _emails = _config.reportRecipient?.emails ?? const [];
    _track = _config.playstore?.distribution ?? .internal;
    _postToSlack = _config.slackConfig?.enabled ?? false;
    _notes = widget.run.releaseNotes ?? _config.releaseNotes ?? '';

    ReshareService.availableArtifacts(widget.run).then((paths) {
      if (!mounted) return;
      setState(
        () => _files = {
          for (final build in ReleaseBuild.values)
            if (paths.any((path) => path.endsWith(build.extension))) build,
        },
      );
    });
  }

  /// Why [channel] cannot be picked, or null when it can.
  String? _blocker(ReleaseChannel channel) {
    if (!channel.isConnected(_config)) return 'Connect it in Settings first.';
    if (channel.needs case final build?
        when !(_files?.contains(build) ?? false)) {
      return 'No ${build.label} from this release is left on disk.';
    }
    return null;
  }

  void _send() {
    var config = _config;
    for (final channel in _selected) {
      config = channel.toggled(config, true);
    }
    config = config.copyWith(
      reportRecipient: (config.reportRecipient ?? const ReportRecipientConfig())
          .copyWith(emails: _emails),
      playstore: config.playstore?.copyWith(distribution: _track),
      slackConfig: config.slackConfig?.copyWith(enabled: _postToSlack),
      releaseNotes: _notes,
    );

    context.read<HistoryBloc>().add(
      ReshareRun(
        channels: [
          for (final channel in ReshareDialog._channels)
            if (_selected.contains(channel)) channel,
        ],
        record: widget.run,
        config: config,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;

    return AlertDialog(
      backgroundColor: ft.colors.cardBg,
      title: AppText.title('Reshare ${widget.run.label}'),
      content: SizedBox(
        width: 520,
        child: _files == null
            ? const CircularProgressIndicator().center()
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: .stretch,
                  mainAxisSize: .min,
                  spacing: ft.spacing.sm,
                  children: [
                    AppText(
                      'Sends the files from this release again. '
                      'Nothing is rebuilt.',
                      color: ft.colors.textDim,
                      variant: .custom,
                      size: .caption,
                    ),
                    for (final channel in ReshareDialog._channels)
                      if (channel.isAvailable) _option(channel),
                  ],
                ),
              ),
      ),
      actions: [
        AppButton.ghost(
          onPressed: () => Navigator.of(context).pop(),
          label: 'Cancel',
        ),
        AppButton.primary(
          onPressed: _selected.isEmpty ? null : _send,
          leading: const Icon(Icons.send_rounded, size: 16),
          label: 'Send',
        ),
      ],
    );
  }

  Widget _option(ReleaseChannel channel) {
    final blocker = _blocker(channel);

    return AppOptionRow(
      onChanged: blocker != null
          ? null
          : (on) => setState(
              () => on ? _selected.add(channel) : _selected.remove(channel),
            ),
      subtitle: blocker ?? channel.description,
      value: _selected.contains(channel),
      title: channel.label,
      child: switch (channel) {
        .play => Column(
          crossAxisAlignment: .stretch,
          spacing: 8,
          children: [
            AppSegmented<PlayStoreDistribution>(
              onChanged: (track) => setState(() => _track = track),
              values: PlayStoreDistribution.values,
              labelFor: (track) => track.label,
              selected: _track,
            ),
            AppTextField.label(
              onChanged: (value) => _notes = value,
              hint: 'Bug fixes and improvements…',
              label: 'Release notes',
              initialValue: _notes,
              maxLines: 3,
            ),
          ],
        ),
        .drive => Column(
          crossAxisAlignment: .stretch,
          spacing: 8,
          children: [
            RecipientChips(
              onChanged: (emails) => setState(() => _emails = emails),
              emails: _emails,
            ),
            if (ReleaseChannel.slack.isConnected(_config))
              Row(
                spacing: 8,
                children: [
                  const AppText('Also post the link to Slack').expanded(),
                  AppSwitch(
                    onChanged: (on) => setState(() => _postToSlack = on),
                    semanticLabel: 'Post to Slack',
                    value: _postToSlack,
                  ),
                ],
              ),
          ],
        ),
        _ => null,
      },
    );
  }
}
