import 'package:fluship/services/distribution/play_store/play_track_service.dart';
import 'package:fluship/services/distribution/play_store/play_edit.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/features/config/bloc/config_context.dart';
import 'package:fluship/shared/models/history/run_record.dart';
import 'package:fluship/shared/widgets/app_text_field.dart';
import 'package:fluship/shared/widgets/app_segmented.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_toast.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:fluship/di/locator.dart';
import 'package:material_ui/material_ui.dart';

/// Moves a past Play build to another track, or changes its rollout share.
class const PlayPromoteDialog({required final RunRecord run, super.key})
    extends StatefulWidget {
  static const _shares = [0.01, 0.05, 0.1, 0.2, 0.5, 1.0];

  static Future<void> show(BuildContext context, RunRecord run) =>
      showDialog<void>(
        builder: (_) => PlayPromoteDialog(run: run),
        context: context,
      );

  @override
  State<PlayPromoteDialog> createState() => _PlayPromoteDialogState();
}

class _PlayPromoteDialogState extends State<PlayPromoteDialog> {
  final _service = getIt<PlayTrackService>();

  late final String _packageName;
  late final String _saJsonPath;
  late final int _versionCode;
  late final Future<List<PlayPlacement>> _placements;
  late String _notes = widget.run.releaseNotes ?? '';

  PlayTrack? _track;
  double _share = 1;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final play = context.config.distribution.playstore;
    _packageName = play?.packageName ?? '';
    _saJsonPath = play?.saJsonPath ?? '';
    _versionCode = int.tryParse(widget.run.buildNumber) ?? 0;
    _placements = _service.placements(
      packageName: _packageName,
      saJsonPath: _saJsonPath,
      versionCode: _versionCode,
    )..then(_pickDefaults, onError: (_) {});
  }

  /// Suggests the track after the furthest one the build is on.
  void _pickDefaults(List<PlayPlacement> placements) {
    if (!mounted || _track != null) return;
    final furthest = placements.fold(
      -1,
      (index, p) => p.track.index > index ? p.track.index : index,
    );
    final next =
        PlayTrack.values[(furthest + 1).clamp(0, PlayTrack.values.length - 1)];
    setState(() => _select(next));
  }

  void _select(PlayTrack track) {
    _track = track;
    _share = track == .production ? 0.2 : 1;
  }

  Future<void> _submit() async {
    final track = _track;
    if (track == null) return;
    setState(() => _busy = true);
    try {
      await _service.release(
        packageName: _packageName,
        saJsonPath: _saJsonPath,
        versionCode: _versionCode,
        fraction: _share,
        notes: _notes,
        track: track,
      );
      AppToast.success(
        '${widget.run.label} is on ${track.label}'
        '${_share < 1 ? ' for ${_percent(_share)} of users' : ''}',
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      AppToast.error('$error'.replaceFirst('Bad state: ', ''));
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _percent(double share) => '${(share * 100).round()}%';

  static String _where(PlayPlacement placement) {
    final (:track, :status, :fraction) = placement;
    final share = fraction == null ? '' : '${_percent(fraction)} ';
    return '${track.label} ($share$status)';
  }

  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;
    final track = _track;

    AppText caption(String text, {Color? color}) => AppText(
      text,
      color: color ?? colors.textDim,
      variant: .custom,
      size: .caption,
    );

    return AlertDialog(
      backgroundColor: colors.cardBg,
      title: AppText.title('Promote ${widget.run.label} on Google Play'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: .stretch,
            mainAxisSize: .min,
            spacing: ft.spacing.md,
            children: [
              FutureBuilder<List<PlayPlacement>>(
                future: _placements,
                builder: (context, snapshot) => switch (snapshot) {
                  AsyncSnapshot(:final error?) => caption(
                    'Could not read the Play tracks: '
                    '${'$error'.replaceFirst('Bad state: ', '')}',
                    color: colors.danger,
                  ),
                  AsyncSnapshot(:final data?) when data.isEmpty => caption(
                    'Version code $_versionCode is not on any track yet.',
                  ),
                  AsyncSnapshot(:final data?) => caption(
                    'Now on: ${data.map(_where).join(', ')}',
                  ),
                  _ => const LinearProgressIndicator(),
                },
              ),
              const AppText.label('Track'),
              AppSegmented<PlayTrack>(
                onChanged: _busy ? null : (t) => setState(() => _select(t)),
                selected: track ?? .internal,
                labelFor: (t) => t.label.split(' ').first,
                values: PlayTrack.values,
              ),
              if (track != null && track != .internal) ...[
                const AppText.label('Rollout'),
                AppSegmented<double>(
                  onChanged: _busy ? null : (s) => setState(() => _share = s),
                  values: PlayPromoteDialog._shares,
                  labelFor: _percent,
                  selected: _share,
                ),
                caption(
                  _share < 1
                      ? 'A staged rollout. Raise it here later, or to 100% to '
                            'finish it.'
                      : 'Everyone on this track gets the build.',
                ),
              ],
              AppTextField.label(
                onChanged: (value) => _notes = value,
                hint: 'What changed in this release',
                initialValue: _notes,
                label: 'Release notes',
                maxLines: 3,
              ),
              if (track == .production)
                caption(
                  'Production releases reach users on Google Play, '
                  'and may go through review.',
                  color: colors.warn,
                ),
            ],
          ),
        ),
      ),
      actions: [
        AppButton.ghost(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          label: 'Cancel',
        ),
        AppButton.primary(
          onPressed: _busy || track == null || _versionCode < 1
              ? null
              : _submit,
          label: _busy ? 'Sending…' : 'Release to ${track?.label ?? '…'}',
        ),
      ],
    );
  }
}
