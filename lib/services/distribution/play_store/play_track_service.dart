import 'package:googleapis/androidpublisher/v3.dart' as androidpublisher;

import 'play_store_auth.dart';
import 'play_edit.dart';

/// Where a version code is on Play: its track, status and rollout share.
typedef PlayPlacement = ({PlayTrack track, String status, double? fraction});

/// Moves an uploaded build between Play tracks and stages its rollout.
abstract interface class PlayTrackService {
  Future<List<PlayPlacement>> placements({
    required String packageName,
    required String saJsonPath,
    required int versionCode,
  });

  /// Puts [versionCode] on [track] for a [fraction] of users.
  Future<void> release({
    required String packageName,
    required String saJsonPath,
    required PlayTrack track,
    required int versionCode,
    double fraction = 1,
    String? notes,
  });
}

final class GooglePlayTrackService({
  final PlayStoreAuthClientFactory _auth = const GooglePlayAuthClientFactory(),
}) implements PlayTrackService {
  @override
  Future<List<PlayPlacement>> placements({
    required String packageName,
    required String saJsonPath,
    required int versionCode,
  }) => PlayEdit.run(
    packageName: packageName,
    saJsonPath: saJsonPath,
    commit: false,
    auth: _auth,
    (api, editId) async {
      final response = await api.edits.tracks.list(packageName, editId);
      return [
        for (final track in response.tracks ?? <androidpublisher.Track>[])
          if (PlayTrack.byId(track.track) case final playTrack?)
            for (final release
                in track.releases ?? <androidpublisher.TrackRelease>[])
              if (release.versionCodes?.contains('$versionCode') ?? false)
                (
                  status: release.status ?? 'unknown',
                  fraction: release.userFraction,
                  track: playTrack,
                ),
      ];
    },
  );

  @override
  Future<void> release({
    required String packageName,
    required String saJsonPath,
    required PlayTrack track,
    required int versionCode,
    double fraction = 1,
    String? notes,
  }) => PlayEdit.run(
    packageName: packageName,
    saJsonPath: saJsonPath,
    auth: _auth,
    (api, editId) => api.edits.tracks.update(
      androidpublisher.Track(
        releases: [
          PlayEdit.release(
            versionCode: versionCode,
            fraction: fraction,
            notes: notes,
          ),
        ],
        track: track.id,
      ),
      packageName,
      editId,
      track.id,
    ),
  );
}
