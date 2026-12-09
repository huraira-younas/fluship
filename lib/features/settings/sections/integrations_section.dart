import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/models/release/release_target.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_status_pill.dart';
import 'package:fluship/shared/widgets/app_section.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'google_play_console.dart';
import 'ios_credentials.dart';
import 'whatsapp_agent.dart';
import 'slack_webhook.dart';
import 'google_drive.dart';
import 'email_report.dart';

extension on ReleaseChannel {
  Widget get form => switch (this) {
    .play => const GooglePlayConsole(),
    .testFlight => const IosCredentials(),
    .whatsapp => const WhatsAppAgent(),
    .slack => const SlackWebhook(),
    .drive => const GoogleDrive(),
    .email => const EmailReport(),
  };

  IconData get icon => switch (this) {
    .whatsapp => Icons.forum_outlined,
    .testFlight => Icons.phone_iphone,
    .slack => Icons.tag_rounded,
    .drive => Icons.cloud_outlined,
    .email => Icons.mail_outline,
    .play => Icons.shop_outlined,
  };
}

/// Every store and notifier, whether it is connected, and its form.
class const IntegrationsSection({super.key}) extends StatelessWidget {
  static Future<void> open(BuildContext context, ReleaseChannel channel) {
    final ft = context.flushipTheme;

    return showDialog<void>(
      context: context,
      builder: (dialog) => Dialog(
        backgroundColor: ft.colors.bg,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: SingleChildScrollView(
            padding: .all(ft.spacing.md),
            child: Column(
              crossAxisAlignment: .stretch,
              spacing: ft.spacing.md,
              children: [
                channel.form,
                AppButton.primary(
                  onPressed: () => Navigator.of(dialog).pop(),
                  label: 'Done',
                ).align(align: .centerRight),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dist = context.select((ConfigBloc bloc) => bloc.state.distribution);
    final connected = ReleaseChannel.values.where((c) => c.isConnected(dist));

    return AppSection(
      title: 'Integrations',
      subtitle:
          '${connected.length} of ${ReleaseChannel.values.length} connected. '
          'Changes save as you type.',
      children: [
        for (final (title, channels) in [
          ('Stores', ReleaseChannel.stores),
          ('Notify', ReleaseChannel.notifiers),
        ]) ...[
          AppText(title, variant: .secondary, weight: .w600, size: .caption),
          for (final channel in channels)
            _IntegrationTile(
              connected: channel.isConnected(dist),
              channel: channel,
            ),
        ],
      ],
    );
  }
}

class const _IntegrationTile({
  required final ReleaseChannel channel,
  required final bool connected,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;
    final available = channel.isAvailable;

    return Container(
      decoration: BoxDecoration(
        borderRadius: .circular(ft.radius.input),
        border: .all(color: colors.cardBorder),
        color: colors.consoleBg,
      ),
      child: Row(
        spacing: ft.spacing.md,
        children: [
          Icon(channel.icon, color: colors.accent, size: 22),
          Column(
            crossAxisAlignment: .start,
            spacing: 2,
            children: [
              AppText(channel.label, weight: .w600),
              AppText(
                available ? channel.description : 'Needs a Mac with Xcode.',
                color: colors.textDim,
                variant: .custom,
                size: .caption,
              ),
            ],
          ).expanded(),
          AppStatusPill(
            color: connected ? colors.success : colors.textDim,
            label: connected ? 'Connected' : 'Not set up',
          ),
          AppButton.secondary(
            onPressed: () => IntegrationsSection.open(context, channel),
            label: connected ? 'Edit' : 'Set up',
          ),
        ],
      ).padSym(h: ft.spacing.md, v: ft.spacing.sm + 2),
    );
  }
}
