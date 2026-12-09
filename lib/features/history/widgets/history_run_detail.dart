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
    final run = state.selected;
    if (run == null) return const SizedBox.shrink();
    final busy = state.isResharing;

    return ListView(
      children: [
        _Header(run: run, onBack: onBack),
        if (state.reshare.isNotEmpty)
          _Block(children: [ReshareProgress(statuses: state.reshare)]),
        _Block(
          title: 'Build files',
          trailing: AppButton.primary(
            onPressed: busy || run.artifacts.isEmpty
                ? null
                : () => ReshareDialog.show(context, run),
            leading: const Icon(Icons.ios_share_rounded, size: 15),
            label: 'Share again',
            size: .sm,
          ),
          children: [
            if (run.artifacts.isEmpty)
              AppText(
                'No build files kept for this release.',
                color: context.flushipTheme.colors.textDim,
                size: .caption,
              ),
            for (final path in run.artifacts) _FileRow(path: path),
          ],
        ),
        if (run.links.isNotEmpty) _Links(run: run),
        if (run.releaseNotes case final notes? when notes.trim().isNotEmpty)
          _Block(title: "What's new", children: [AppText(notes)]),
        _Block(
          title: 'Steps',
          trailing: AppText(
            'Tap a step for its log',
            color: context.flushipTheme.colors.textDim,
            size: .caption,
          ),
          children: [
            PipelineTimeline(
              detailFor: (index) =>
                  ConsoleLinesView(lines: run.stepLog(state.log, index)),
              steps: run.stepViews,
              scrollable: false,
            ),
          ],
        ),
        _Actions(run: run, busy: busy),
      ],
    );
  }
}

/// A part of the details panel, with a small heading and a rule under it.
class const _Block({
  required final List<Widget> children,
  final Widget? trailing,
  final String? title,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.cardBorder)),
      ),
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: 8,
        children: [
          if (title != null || trailing != null)
            Row(
              spacing: 8,
              children: [
                AppText(
                  title ?? '',
                  color: colors.textDim,
                  size: .caption,
                  weight: .w600,
                ).expanded(),
                ?trailing,
              ],
            ),
          ...children,
        ],
      ).padSym(h: 18, v: 14),
    );
  }
}

class const _Header({
  required final VoidCallback? onBack,
  required final RunRecord run,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;
    final color = run.status.color(colors);
    final failure = run.steps
        .where((step) => step.status == .failed && step.errorMessage != null)
        .firstOrNull
        ?.errorMessage;

    return _Block(
      children: [
        Row(
          spacing: 8,
          children: [
            if (onBack case final onBack?)
              AppButton.icon(
                leading: const Icon(Icons.arrow_back_rounded),
                tooltip: 'All releases',
                onPressed: onBack,
              ),
            AppText(run.label, weight: .w700, size: .subtitle).flexible(),
            AppStatusPill(label: run.status.label, color: color),
          ],
        ),
        AppText(
          [
            run.startedLabel,
            PipelineUtils.formatPipelineDuration(run.elapsed),
            if (run.branch.isNotEmpty) run.branch,
          ].join(' · '),
          color: colors.textDim,
          size: .caption,
        ),
        if (run.summary.isNotEmpty)
          AppText(run.summary, color: colors.textDim, size: .caption),
        if (failure != null)
          Container(
            padding: const .symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: colors.danger.withValues(alpha: 0.12),
              borderRadius: .circular(8),
            ),
            child: AppText(failure, color: colors.danger, size: .caption),
          ),
      ],
    );
  }
}

class const _Actions({required final RunRecord run, required final bool busy})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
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

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (canPromote)
          AppButton.secondary(
            onPressed: () => PlayPromoteDialog.show(context, run),
            label: 'Promote on Play',
          ),
        if (run.artifactsDir case final dir?)
          AppButton.secondary(
            onPressed: () => FileRevealer.reveal(dir),
            label: 'Show files',
          ),
        AppButton.ghost(
          onPressed: busy ? null : delete,
          label: 'Remove from History',
        ),
      ],
    ).padSym(h: 18, v: 14);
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

        return Container(
          padding: const .symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            border: .all(color: colors.cardBorder),
            borderRadius: .circular(8),
          ),
          child: Row(
            spacing: 10,
            children: [
              Icon(Icons.inventory_2_outlined, color: colors.textDim, size: 16),
              Column(
                crossAxisAlignment: .start,
                children: [
                  AppText(
                    color: missing ? colors.textDim : null,
                    overflow: .ellipsis,
                    p.basename(path),
                    variant: .code,
                    size: .caption,
                    maxLines: 1,
                  ),
                  AppText(
                    missing ? 'No longer on disk' : _format(bytes ?? 0),
                    color: missing ? colors.warn : colors.textDim,
                    size: .caption,
                  ),
                ],
              ).expanded(),
              if (!missing) ...[
                AppButton.ghost(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: path));
                    AppToast.success('Path copied');
                  },
                  label: 'Copy path',
                  size: .sm,
                ),
                AppButton.secondary(
                  onPressed: () => FileRevealer.reveal(path),
                  label: 'Show',
                  size: .sm,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class const _Links({required final RunRecord run}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;

    return _Block(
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
