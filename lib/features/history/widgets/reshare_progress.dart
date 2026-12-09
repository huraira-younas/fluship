import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/models/release/release_target.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_section.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/history_bloc.dart';

/// How a reshare is going, one row per channel.
class const ReshareProgress({
  required final Map<ReleaseChannel, ReshareStatus> statuses,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final busy = statuses.values.any((status) => status.stage.isOpen);

    return AppSection(
      subtitle: busy ? 'Sending the saved files…' : 'Done.',
      title: 'Reshare',
      trailing: busy
          ? null
          : AppButton.ghost(
              onPressed: () =>
                  context.read<HistoryBloc>().add(const ClearReshare()),
              label: 'Dismiss',
              size: .sm,
            ),
      children: [
        for (final MapEntry(key: channel, value: status) in statuses.entries)
          _Row(channel: channel, status: status),
      ],
    );
  }
}

class const _Row({
  required final ReleaseChannel channel,
  required final ReshareStatus status,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;
    final ReshareStatus(:stage, :message, :progress) = status;

    final (icon, color) = switch (stage) {
      .waiting => (Icons.schedule_rounded, colors.textDim),
      .sending => (Icons.upload_rounded, colors.accent),
      .sent => (Icons.check_circle_rounded, colors.success),
      .skipped => (Icons.remove_circle_outline_rounded, colors.warn),
      .failed => (Icons.error_rounded, colors.danger),
    };

    return Row(
      crossAxisAlignment: .start,
      spacing: 10,
      children: [
        Icon(icon, color: color, size: 18),
        Column(
          crossAxisAlignment: .stretch,
          spacing: 4,
          children: [
            AppText(channel.label, weight: .w500),
            if (message.isNotEmpty)
              AppText(
                color: stage == .failed ? colors.danger : colors.textDim,
                variant: .custom,
                size: .caption,
                maxLines: 3,
                message,
              ),
            if (stage == .sending)
              LinearProgressIndicator(
                backgroundColor: colors.cardBorder,
                borderRadius: .circular(4),
                value: progress,
                color: color,
              ),
          ],
        ).expanded(),
      ],
    );
  }
}
