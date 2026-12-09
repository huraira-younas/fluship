import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/widgets/app_toggle_chip.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

/// Testers who get a shared build, each one switched on or off. Group chips
/// switch on exactly one group.
class const RecipientChips({
  required final void Function(List<DistributionEmail> emails) onChanged,
  required final List<DistributionEmail> emails,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;
    if (emails.isEmpty) {
      return AppText(
        'Add testers in Settings to share the APK.',
        color: colors.textDim,
        variant: .custom,
        size: .caption,
      );
    }

    final groups = emails.groupNames;
    final everyone = emails.every((e) => e.enabled);

    return Column(
      crossAxisAlignment: .start,
      spacing: 8,
      children: [
        if (groups.isNotEmpty)
          Wrap(
            crossAxisAlignment: .center,
            runSpacing: 6,
            spacing: 6,
            children: [
              AppText(
                'Send to',
                color: colors.textDim,
                variant: .custom,
                size: .caption,
              ),
              AppToggleChip(
                onChanged: (_) => onChanged([
                  for (final e in emails) e.copyWith(enabled: !everyone),
                ]),
                selected: everyone,
                label: 'Everyone',
              ),
              for (final group in groups)
                AppToggleChip(
                  onChanged: (_) => onChanged(emails.onlyGroup(group)),
                  selected: !everyone && emails.isOnlyGroup(group),
                  label: group,
                ),
            ],
          ),
        Wrap(
          runSpacing: 6,
          spacing: 6,
          children: [
            for (final email in emails)
              Tooltip(
                message: email.email,
                child: AppToggleChip(
                  onChanged: (on) => onChanged([
                    for (final other in emails)
                      other.email == email.email
                          ? other.copyWith(enabled: on)
                          : other,
                  ]),
                  selected: email.enabled,
                  label: email.name,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
