import 'dart:io' show File;

import 'package:fluship/features/pipeline/widgets/pipeline_status_style.dart';
import 'package:fluship/features/pipeline/widgets/pipeline_timeline.dart';
import 'package:fluship/features/console/widgets/console_output.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_confirm_dialog.dart';
import 'package:fluship/shared/models/history/run_record.dart';
import 'package:fluship/shared/models/release/release_target.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_status_pill.dart';
import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:fluship/shared/widgets/app_section.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/services/file_revealer.dart';
import 'package:fluship/shared/widgets/app_toast.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../models/run_record_view.dart';
import 'reshare_progress.dart';
import '../bloc/history_bloc.dart';
import 'play_promote_dialog.dart';
import 'reshare_dialog.dart';

/// Everything about one run: files, links, notes, steps with their logs.
class const HistoryRunDetail({
  required final HistoryState state,
  final VoidCallback? onBack,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final run = state.selected;
    if (run == null) return const SizedBox.shrink();

    return ListView(
      padding: .all(ft.spacing.lg),
      children: [
        Column(
          crossAxisAlignment: .stretch,
          spacing: ft.spacing.md,
          children: [
            _Header(run: run, onBack: onBack, busy: state.isResharing),
            if (state.reshare.isNotEmpty)
              ReshareProgress(statuses: state.reshare),
            _Files(run: run),
            if (run.links.isNotEmpty) _Links(run: run),
            if (run.releaseNotes case final notes? when notes.trim().isNotEmpty)
              AppSection(title: 'Release notes', children: [AppText(notes)]),
            AppSection(
              subtitle: 'Tap a step to see its log.',
              title: 'Steps',
              children: [
                PipelineTimeline(
                  detailFor: (index) =>
                      ConsoleLinesView(lines: run.stepLog(state.log, index)),
                  steps: run.stepViews,
                  scrollable: false,
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class const _Header({
  required final VoidCallback? onBack,
  required final RunRecord run,
  required final bool busy,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;
    final color = run.status.color(colors);
    final bloc = context.read<HistoryBloc>();
    final playConnected = context.select(
      (ConfigBloc config) =>
          ReleaseChannel.play.isConnected(config.state.distribution),
    );
    final canPromote =
        playConnected && run.shippedTo.contains(ReleaseChannel.play);

    Future<void> delete() async {
      final confirmed = await AppConfirmDialog.show(
        message:
            'Removes ${run.label} and its log from History. '
            'The built files stay in the outputs folder.',
        title: 'Remove this release from History?',
        confirmLabel: 'Remove',
        context,
      );
      if (confirmed) bloc.add(DeleteRun(run));
    }

    return Column(
      crossAxisAlignment: .stretch,
      spacing: ft.spacing.sm,
      children: [
        Wrap(
          crossAxisAlignment: .center,
          alignment: .spaceBetween,
          runSpacing: ft.spacing.sm,
          spacing: ft.spacing.md,
          children: [
            Row(
              mainAxisSize: .min,
              spacing: ft.spacing.sm,
              children: [
                if (onBack case final onBack?)
                  AppButton.icon(
                    leading: const Icon(Icons.arrow_back_rounded),
                    tooltip: 'All releases',
                    onPressed: onBack,
                  ),
                AppText.headline(run.label, weight: .w700),
                AppStatusPill(
                  leading: Icon(run.status.icon, size: 14, color: color),
                  label: run.status.name.toUpperCase(),
                  color: color,
                ),
              ],
            ),
            Row(
              mainAxisSize: .min,
              spacing: ft.spacing.sm,
              children: [
                AppButton.icon(
                  leading: Icon(
                    Icons.delete_outline_rounded,
                    color: colors.danger,
                  ),
                  onPressed: busy ? null : delete,
                  tooltip: 'Remove from History',
                  variant: .secondary,
                ),
                if (run.artifactsDir case final dir?)
                  AppButton.secondary(
                    leading: const Icon(Icons.folder_open_rounded, size: 16),
                    onPressed: () => FileRevealer.reveal(dir),
                    label: 'Show files',
                  ),
                if (canPromote)
                  AppButton.secondary(
                    leading: const Icon(Icons.trending_up_rounded, size: 16),
                    onPressed: () => PlayPromoteDialog.show(context, run),
                    label: 'Promote',
                  ),
                AppButton.primary(
                  onPressed: busy || run.artifacts.isEmpty
                      ? null
                      : () => ReshareDialog.show(context, run),
                  leading: const Icon(Icons.send_rounded, size: 16),
                  label: 'Reshare',
                ),
              ],
            ),
          ],
        ),
        AppText(
          [
            run.startedLabel,
            PipelineUtils.formatPipelineDuration(run.elapsed),
            if (run.branch.isNotEmpty) run.branch,
            run.appName,
          ].join(' · '),
          color: colors.textDim,
          variant: .custom,
          size: .caption,
        ),
        if (run.summary.isNotEmpty) AppText(run.summary),
      ],
    );
  }
}

class const _Files({required final RunRecord run}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AppSection(
      subtitle: 'Built by this release. Reshare sends these again.',
      title: 'Files',
      children: [
        if (run.artifacts.isEmpty)
          AppText(
            'This release did not build any files.',
            color: context.flushipTheme.colors.textDim,
            variant: .custom,
            size: .caption,
          ),
        for (final path in run.artifacts) _FileRow(path: path),
      ],
    );
  }
}

class const _FileRow({required final String path}) extends StatefulWidget {
  @override
  State<_FileRow> createState() => _FileRowState();
}

class _FileRowState extends State<_FileRow> {
  /// Size in bytes, or null once the file turns out to be gone.
  late final Future<int?> _size = _sizeOf(widget.path);

  static Future<int?> _sizeOf(String path) async {
    final file = File(path);
    return await file.exists() ? file.length() : null;
  }

  static String _format(int bytes) => switch (bytes) {
    < 1024 * 1024 => '${(bytes / 1024).toStringAsFixed(0)} KB',
    _ => '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB',
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;
    final path = widget.path;

    return FutureBuilder<int?>(
      future: _size,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        final missing = snapshot.connectionState == .done && bytes == null;

        return Row(
          spacing: 12,
          children: [
            Icon(
              Icons.insert_drive_file_outlined,
              color: missing ? colors.textDim : colors.accent,
              size: 18,
            ),
            Column(
              crossAxisAlignment: .start,
              children: [
                AppText(
                  color: missing ? colors.textDim : null,
                  overflow: .ellipsis,
                  p.basename(path),
                  weight: .w500,
                  maxLines: 1,
                ),
                AppText(
                  missing ? 'No longer on disk' : _format(bytes ?? 0),
                  color: missing ? colors.warn : colors.textDim,
                  variant: .custom,
                  size: .caption,
                ),
              ],
            ).expanded(),
            if (!missing)
              AppButton.icon(
                leading: const Icon(Icons.folder_open_rounded, size: 16),
                onPressed: () => FileRevealer.reveal(path),
                tooltip: 'Show in folder',
                size: .sm,
              ),
          ],
        );
      },
    );
  }
}

class const _Links({required final RunRecord run}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;

    return AppSection(
      subtitle: 'Where this release can be downloaded.',
      title: 'Links',
      children: [
        for (final (:label, :url) in run.links)
          Row(
            spacing: 8,
            children: [
              Column(
                crossAxisAlignment: .start,
                children: [
                  AppText(label, weight: .w500),
                  AppText(
                    color: colors.textDim,
                    overflow: .ellipsis,
                    variant: .custom,
                    size: .caption,
                    maxLines: 1,
                    url,
                  ),
                ],
              ).expanded(),
              AppButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: url));
                  AppToast.success('Link copied');
                },
                leading: const Icon(Icons.copy_rounded, size: 16),
                tooltip: 'Copy link',
                size: .sm,
              ),
              AppButton.icon(
                onPressed: () =>
                    launchUrl(mode: .externalApplication, Uri.parse(url)),
                leading: const Icon(Icons.open_in_new_rounded, size: 16),
                tooltip: 'Open link',
                size: .sm,
              ),
            ],
          ),
      ],
    );
  }
}
