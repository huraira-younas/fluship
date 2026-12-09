import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/models/release/release_target.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_status_pill.dart';
import 'package:fluship/shared/widgets/app_panel.dart';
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
}

/// Every store and notifier, whether it is connected, and its form.
class const IntegrationsSection({super.key}) extends StatelessWidget {
  static const _minCardWidth = 260.0;
  static const _gap = 14.0;

  /// Slides [channel]'s form in from the right.
  static Future<void> open(BuildContext context, ReleaseChannel channel) {
    return showGeneralDialog<void>(
      transitionDuration: const Duration(milliseconds: 220),
      barrierColor: Colors.black.withValues(alpha: 0.4),
      barrierLabel: 'Close ${channel.label}',
      barrierDismissible: true,
      context: context,
      transitionBuilder: (_, animation, _, child) => SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        ),
        child: child,
      ),
      pageBuilder: (_, _, _) => _IntegrationPanel(channel: channel),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dist = context.select((ConfigBloc bloc) => bloc.state.distribution);

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = ((constraints.maxWidth + _gap) / (_minCardWidth + _gap))
            .floor()
            .clamp(1, 3);
        final width = (constraints.maxWidth - _gap * (columns - 1)) / columns;

        return Wrap(
          runSpacing: _gap,
          spacing: _gap,
          children: [
            for (final channel in ReleaseChannel.values)
              SizedBox(
                width: width,
                child: _IntegrationCard(
                  connected: channel.isConnected(dist),
                  channel: channel,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// The square badge with a channel's short name.
class const _Badge({required final ReleaseChannel channel})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      alignment: .center,
      decoration: BoxDecoration(
        color: context.flushipTheme.colors.hover,
        borderRadius: .circular(9),
      ),
      child: AppText(channel.abbr, size: .caption, weight: .w700),
    );
  }
}

class const _IntegrationCard({
  required final ReleaseChannel channel,
  required final bool connected,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;
    final available = channel.isAvailable;

    return AppPanel(
      padding: const .all(16),
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: 12,
        children: [
          Row(
            spacing: 10,
            children: [
              _Badge(channel: channel),
              AppText(channel.label, weight: .w600).expanded(),
              AppStatusPill(
                color: connected ? colors.success : colors.textDim,
                label: connected ? 'Connected' : 'Not set up',
              ),
            ],
          ),
          SizedBox(
            height: 40,
            child: AppText(
              available ? channel.description : 'Needs a Mac with Xcode.',
              color: colors.textDim,
              overflow: .ellipsis,
              size: .caption,
              maxLines: 2,
            ),
          ),
          AppButton.secondary(
            onPressed: () => IntegrationsSection.open(context, channel),
            label: connected ? 'Edit' : 'Connect',
            size: .sm,
          ).align(align: .centerRight),
        ],
      ),
    );
  }
}

/// A channel's form in a panel on the right edge of the window.
class const _IntegrationPanel({required final ReleaseChannel channel})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;
    final connected = context.select(
      (ConfigBloc bloc) => channel.isConnected(bloc.state.distribution),
    );
    final close = Navigator.of(context).pop;

    return Align(
      alignment: .centerRight,
      child: Material(
        color: colors.cardBg,
        elevation: 16,
        child: SizedBox(
          width: 460,
          height: .infinity,
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: colors.cardBorder)),
                ),
                child: Row(
                  spacing: 10,
                  children: [
                    _Badge(channel: channel),
                    Column(
                      crossAxisAlignment: .start,
                      children: [
                        AppText(channel.label, weight: .w600),
                        AppText(
                          connected ? 'Connected' : 'Not set up',
                          color: colors.textDim,
                          size: .caption,
                        ),
                      ],
                    ).expanded(),
                    AppButton.icon(
                      leading: const Icon(Icons.close_rounded),
                      onPressed: close,
                      tooltip: 'Close',
                    ),
                  ],
                ).padSym(h: 20, v: 16),
              ),
              SingleChildScrollView(
                padding: const .all(20),
                child: channel.form,
              ).expanded(),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: colors.cardBorder)),
                ),
                child: AppButton.primary(
                  onPressed: close,
                  label: 'Done',
                ).align(align: .centerRight).padSym(h: 20, v: 14),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
