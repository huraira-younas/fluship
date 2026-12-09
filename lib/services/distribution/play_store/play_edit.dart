import 'package:googleapis/androidpublisher/v3.dart' as androidpublisher;
import 'package:http/http.dart' as http;

import '../upload/stall_timeout_client.dart';
import 'play_store_auth.dart';

/// A Play Console track a release can be on.
enum PlayTrack(final String id, final String label) {
  internal('internal', 'Internal testing'),
  alpha('alpha', 'Closed testing'),
  beta('beta', 'Open testing'),
  production('production', 'Production');

  static PlayTrack? byId(String? id) =>
      values.where((track) => track.id == id).firstOrNull;
}

/// Runs [body] inside one Play Console edit and commits it, or discards it
/// when [commit] is false, for reads. Play asks for
/// `changesNotSentForReview` on some apps; the commit retries with it.
abstract final class PlayEdit {
  static Future<T> run<T>(
    Future<T> Function(androidpublisher.AndroidPublisherApi api, String editId)
    body, {
    required PlayStoreAuthClientFactory auth,
    required String saJsonPath,
    required String packageName,
    Future<void> Function(String message)? log,
    Duration stallTimeout = StallTimeoutClient.defaultIdle,
    bool commit = true,
  }) async {
    final http.Client client = StallTimeoutClient(
      await auth.createClient(saJsonPath: saJsonPath),
      idle: stallTimeout,
    );
    try {
      final api = androidpublisher.AndroidPublisherApi(client);
      await log?.call('Play Store: creating edit for $packageName');
      final edit = await api.edits.insert(
        androidpublisher.AppEdit(),
        packageName,
      );
      final editId = edit.id;
      if (editId == null || editId.isEmpty) {
        throw StateError('Play Store edit was created without an id.');
      }

      final result = await body(api, editId);
      if (!commit) {
        await api.edits.delete(packageName, editId);
        return result;
      }

      await log?.call('Play Store: committing edit');
      try {
        await api.edits.commit(packageName, editId);
      } on androidpublisher.DetailedApiRequestError catch (error) {
        final needsFlag =
            error.status == 400 &&
            (error.message?.contains('changesNotSentForReview') ?? false);
        if (!needsFlag) rethrow;

        await log?.call(
          'Play Store: retrying commit with changesNotSentForReview',
        );
        await api.edits.commit(
          changesNotSentForReview: true,
          packageName,
          editId,
        );
      }
      return result;
    } on androidpublisher.DetailedApiRequestError catch (error) {
      final hint = error.status == 403
          ? ' Ensure the service account has release permissions in Play Console.'
          : '';
      throw StateError(
        'Play Store API error (${error.status}): ${error.message}$hint',
      );
    } finally {
      client.close();
    }
  }

  /// A release of [versionCode]. A [fraction] under 1 is a staged rollout.
  static androidpublisher.TrackRelease release({
    required int versionCode,
    double fraction = 1,
    String? notes,
  }) {
    final text = notes?.trim() ?? '';
    final staged = fraction > 0 && fraction < 1;
    return androidpublisher.TrackRelease(
      releaseNotes: text.isEmpty
          ? null
          : [androidpublisher.LocalizedText(language: 'en-US', text: text)],
      status: staged ? 'inProgress' : 'completed',
      userFraction: staged ? fraction : null,
      versionCodes: ['$versionCode'],
    );
  }
}
