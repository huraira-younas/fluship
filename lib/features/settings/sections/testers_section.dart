import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/features/config/bloc/config_context.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_status_pill.dart';
import 'package:fluship/shared/widgets/app_cta_button.dart';
import 'package:fluship/shared/widgets/app_section.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_toast.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/tester_sheet.dart';

/// The people who get shared builds, and the groups they are in.
class const TestersSection({super.key}) extends StatelessWidget {
  static List<DistributionEmail> _testers(ConfigState state) =>
      state.distribution.reportRecipient?.emails ?? const [];

  void _save(BuildContext context, List<DistributionEmail> testers) {
    final dist = context.config.distribution;
    final report = dist.reportRecipient ?? const ReportRecipientConfig();
    context.updateConfig(
      dist.copyWith(reportRecipient: report.copyWith(emails: testers)),
    );
  }

  Future<void> _edit(BuildContext context, [int? index]) async {
    final testers = _testers(context.config);
    final tester = await TesterSheet.show(
      initial: index == null ? null : testers[index],
      knownGroups: testers.groupNames,
      context,
    );
    if (!context.mounted || tester == null) return;

    final email = tester.email.toLowerCase();
    final clash = testers.indexed.any(
      (e) => e.$2.email.toLowerCase() == email && e.$1 != index,
    );
    if (clash) {
      AppToast.warning('${tester.email} is already a tester');
      return;
    }

    _save(context, [
      for (final (i, other) in testers.indexed) i == index ? tester : other,
      if (index == null) tester,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final testers = context.select((ConfigBloc bloc) => _testers(bloc.state));
    final ft = context.flushipTheme;
    final groups = testers.groupNames;

    return AppSection(
      title: 'Testers',
      subtitle:
          'People who get the APK when it is shared through Google Drive. '
          'Put them in groups to pick a whole team for a release.',
      trailing: testers.isEmpty
          ? null
          : AppButton.secondary(
              leading: const Icon(Icons.person_add_alt_rounded, size: 18),
              onPressed: () => _edit(context),
              label: 'Add tester',
            ),
      children: [
        if (testers.isEmpty)
          AppCtaButton(
            text: 'Add the people who should get test builds.',
            icon: Icons.people_outline_rounded,
            onTap: () => _edit(context),
            title: 'No testers yet',
            btnText: 'Add tester',
            iconSize: 56,
          ).padSym(v: ft.spacing.lg)
        else ...[
          if (groups.isNotEmpty)
            AppText(
              'Groups: ${groups.map((g) {
                final count = testers.where((t) => t.isIn(g)).length;
                return '$g ($count)';
              }).join(', ')}',
              color: ft.colors.textDim,
              variant: .custom,
              size: .caption,
            ),
          for (final (i, tester) in testers.indexed)
            _TesterTile(
              onRemove: () => _save(context, [...testers]..removeAt(i)),
              onEdit: () => _edit(context, i),
              tester: tester,
            ),
        ],
      ],
    );
  }
}

class const _TesterTile({
  required final DistributionEmail tester,
  required final VoidCallback onRemove,
  required final VoidCallback onEdit,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;

    return Material(
      color: colors.consoleBg,
      shape: RoundedRectangleBorder(
        borderRadius: .circular(ft.radius.input),
        side: BorderSide(color: colors.cardBorder),
      ),
      child: InkWell(
        borderRadius: .circular(ft.radius.input),
        onTap: onEdit,
        child: Row(
          spacing: ft.spacing.md,
          children: [
            CircleAvatar(
              backgroundColor: colors.accent.withValues(alpha: 0.14),
              radius: 16,
              child: AppText(
                tester.name.isEmpty ? '?' : tester.name[0].toUpperCase(),
                color: colors.accent,
                variant: .custom,
                weight: .w700,
              ),
            ),
            Column(
              crossAxisAlignment: .start,
              spacing: 2,
              children: [
                AppText(tester.name, weight: .w600, maxLines: 1),
                AppText(
                  tester.email,
                  color: colors.textDim,
                  variant: .custom,
                  size: .caption,
                  maxLines: 1,
                ),
              ],
            ).expanded(),
            for (final group in tester.groups)
              AppStatusPill(label: group, color: colors.accent),
            AppButton.icon(
              leading: Icon(
                Icons.close_rounded,
                color: colors.danger,
                size: 18,
              ),
              tooltip: 'Remove ${tester.name}',
              onPressed: onRemove,
              variant: .ghost,
              size: .sm,
            ),
          ],
        ).padSym(h: ft.spacing.md, v: ft.spacing.sm),
      ),
    );
  }
}
