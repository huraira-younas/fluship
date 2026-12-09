import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/features/config/bloc/config_context.dart';
import 'package:fluship/shared/app_layout/navigator_cubit.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/recipient_chips.dart';
import 'package:fluship/shared/widgets/app_text_field.dart';
import 'package:fluship/shared/widgets/app_segmented.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fluship/shared/widgets/app_option_row.dart';

import 'package:fluship/shared/widgets/app_section.dart';

import '../widgets/release_grid.dart';

import 'package:fluship/shared/models/release/release_target.dart';

import '../widgets/release_tile.dart';

class const ReleaseShipSection({required final ConfigState state, super.key})
    extends StatelessWidget {
  /// A store stays off, and cannot be switched on, while the file it uploads
  /// is not being built.
  bool _buildOff(ReleaseChannel channel) =>
      !(channel.needs?.isOn(state) ?? true);

  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final dist = state.distribution;
    final recipient = dist.reportRecipient?.reportRecipient;

    ({String label, VoidCallback onPressed})? connect(ReleaseChannel channel) =>
        channel.isConnected(dist)
        ? null
        : (
            onPressed: () => context.openSettings(.integrations),
            label: 'Connect',
          );

    void toggle(ReleaseChannel channel, bool on) =>
        context.updateConfig(channel.toggled(context.config.distribution, on));

    return AppSection(
      subtitle: 'Where the build goes and who hears about it.',
      title: 'Ship',
      number: 3,
      children: [
        ReleaseGrid(
          children: [
            for (final channel in ReleaseChannel.stores)
              if (channel.isAvailable)
                ReleaseTile(
                  onChanged: _buildOff(channel)
                      ? null
                      : (on) => toggle(channel, on),
                  subtitle: switch (channel.needs) {
                    final build? when _buildOff(channel) =>
                      'Turn on the ${build.label} build first.',
                    _ => channel.description,
                  },
                  value: channel.isOn(dist) && !_buildOff(channel),
                  action: connect(channel),
                  title: channel.label,
                  badge: channel.abbr,
                  children: [
                    if (channel == .play)
                      AppSegmented<PlayStoreDistribution>(
                        onChanged: (track) => context.updateConfig(
                          dist.copyWith(
                            playstore: dist.playstore?.copyWith(
                              distribution: track,
                            ),
                          ),
                        ),
                        selected: dist.playstore?.distribution ?? .internal,
                        values: PlayStoreDistribution.values,
                        labelFor: (track) => track.label,
                      ),
                    if (channel == .drive)
                      RecipientChips(
                        emails: dist.reportRecipient?.emails ?? const [],
                        onChanged: (emails) => context.updateConfig(
                          dist.copyWith(
                            reportRecipient:
                                (dist.reportRecipient ??
                                        const ReportRecipientConfig())
                                    .copyWith(emails: emails),
                          ),
                        ),
                      ),
                  ],
                ),
          ],
        ),
        if (ReleaseChannel.play.isActive(state))
          AppTextField.label(
            onChanged: (value) => context.updateConfig(
              context.config.distribution.copyWith(releaseNotes: value),
            ),
            hint: 'Bug fixes and improvements…',
            initialValue: dist.releaseNotes,
            label: 'Release notes',
            maxLines: 4,
          ),
        AppText(
          'Tell the team',
          color: ft.colors.textDim,
          variant: .custom,
          size: .caption,
          weight: .w600,
        ),
        for (final channel in ReleaseChannel.notifiers)
          AppOptionRow(
            onChanged:
                channel == .slack && !ReleaseChannel.drive.isActive(state)
                ? null
                : (on) => toggle(channel, on),
            subtitle: switch (channel) {
              .email when recipient != null =>
                'Sends an HTML summary to $recipient, even when a release fails.',
              .slack when !ReleaseChannel.drive.isActive(state) =>
                'Turn on Google Drive first. Slack posts the Drive link.',
              _ => channel.description,
            },
            value: channel.isOn(dist),
            action: connect(channel),
            title: channel.label,
          ),
      ],
    );
  }
}
