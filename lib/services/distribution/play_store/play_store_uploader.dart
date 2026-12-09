import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:googleapis/androidpublisher/v3.dart' as androidpublisher;
import 'package:path/path.dart' as p;

import 'dart:io' show File;

import '../contracts/distribution_logger.dart';
import '../models/distribution_result.dart';
import '../upload/stall_timeout_client.dart';
import '../upload/counted_upload.dart';
import 'play_store_auth.dart';
import 'play_edit.dart';

abstract interface class PlayStoreUploader {
  Future<String> upload({
    required PlayStoreDistribution distribution,
    UploadByteProgress? onProgress,
    required String packageName,
    required String saJsonPath,
    DistributionLogger? logger,
    required String aabPath,
    String? releaseNotes,
  });
}

class const GooglePlayPublisherUploader({
  PlayStoreAuthClientFactory? authFactory,

  /// How long the network may stay silent before the upload fails.
  final Duration stallTimeout = StallTimeoutClient.defaultIdle,
}) implements PlayStoreUploader {
  final PlayStoreAuthClientFactory _authFactory =
      authFactory ?? const GooglePlayAuthClientFactory();

  @override
  Future<String> upload({
    required PlayStoreDistribution distribution,
    UploadByteProgress? onProgress,
    required String packageName,
    required String saJsonPath,
    DistributionLogger? logger,
    required String aabPath,
    String? releaseNotes,
  }) async {
    final aabFile = File(aabPath);
    if (!await aabFile.exists()) {
      throw StateError('AAB file not found at $aabPath.');
    }

    return PlayEdit.run(
      log: (message) => _log(logger, message),
      packageName: packageName,
      stallTimeout: stallTimeout,
      saJsonPath: saJsonPath,
      auth: _authFactory,
      (api, editId) async {
        final aabName = p.basename(aabPath);
        await _log(logger, 'Play Store: uploading $aabName');

        final length = await aabFile.length();
        final source = onProgress == null
            ? aabFile.openRead()
            : countedFileStream(
                aabFile,
                onProgress: onProgress,
                fileName: aabName,
                total: length,
              );
        final bundle = await api.edits.bundles.upload(
          packageName,
          editId,
          uploadMedia: androidpublisher.Media(
            contentType: 'application/octet-stream',
            source,
            length,
          ),
        );

        final versionCode = bundle.versionCode;
        if (versionCode == null) {
          throw StateError('Uploaded bundle did not return a version code.');
        }
        await _log(
          logger,
          'Play Store: uploaded $aabName (versionCode: $versionCode)',
        );

        final track = switch (distribution) {
          .production => PlayTrack.production,
          .internal => PlayTrack.internal,
        };
        await _log(logger, 'Play Store: assigning to ${track.id}');
        await api.edits.tracks.update(
          androidpublisher.Track(
            releases: [
              PlayEdit.release(versionCode: versionCode, notes: releaseNotes),
            ],
            track: track.id,
          ),
          packageName,
          editId,
          track.id,
        );
        return aabName;
      },
    );
  }

  Future<void> _log(DistributionLogger? logger, String message) async {
    if (logger == null) return;
    await logger.logLine(DistributionResult.success('$message\n'));
  }
}
