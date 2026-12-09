import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:path/path.dart' as p;

import 'dart:io' show File;

import '../upload/stall_timeout_client.dart';
import '../upload/counted_upload.dart';
import 'drive_upload_outcome.dart';
import 'drive_auth.dart';
import 'drive_mime.dart';

abstract interface class DriveUploader {
  Future<DriveUploadOutcome> upload({
    Future<void> Function(String fileName)? onFileUploaded,
    required GoogleDriveConfig driveConfig,
    UploadByteProgress? onProgress,
    required List<String> files,
    required String buildNumber,
    required String appName,
    required String version,
  });
}

class const GoogleDriveUploader({
  DriveAuthClientFactory? authFactory,

  /// How long the network may stay silent before the upload fails.
  final Duration stallTimeout = StallTimeoutClient.defaultIdle,
}) implements DriveUploader {
  static const _folderMime = 'application/vnd.google-apps.folder';

  final DriveAuthClientFactory _authFactory =
      authFactory ?? const GoogleDriveTokenAuthClientFactory();

  @override
  Future<DriveUploadOutcome> upload({
    Future<void> Function(String fileName)? onFileUploaded,
    required GoogleDriveConfig driveConfig,
    UploadByteProgress? onProgress,
    required List<String> files,
    required String buildNumber,
    required String appName,
    required String version,
  }) async {
    final oauthPath = driveConfig.oauthJson?.trim() ?? '';
    if (oauthPath.isEmpty) {
      throw StateError('OAuth client JSON path is missing.');
    }

    final uploads = await _sortedExistingFiles(files);
    if (uploads.isEmpty) {
      throw StateError('None of this run\'s artifacts exist on disk.');
    }

    final client = StallTimeoutClient(
      await _authFactory.createClient(
        tokenJsonPath: driveConfig.tokenJson,
        oauthJsonPath: oauthPath,
      ),
      idle: stallTimeout,
    );

    try {
      final folderName = '$appName v$version+$buildNumber';
      final parentId = driveConfig.folderId?.trim();
      final api = drive.DriveApi(client);

      // Always a new folder. Replacing an earlier one of the same version
      // would break the links its run left in History and in emails.
      final folder = await api.files.create(
        drive.File()
          ..name = folderName
          ..mimeType = _folderMime
          ..parents = parentId != null && parentId.isNotEmpty
              ? [parentId]
              : null,
      );

      final folderId = folder.id;
      if (folderId == null || folderId.isEmpty) {
        throw StateError('Drive folder was created without an id.');
      }

      final uploadedNames = <String>[];
      for (final file in uploads) {
        final name = p.basename(file.path);
        await onFileUploaded?.call(name);

        final length = await file.length();
        final mime = driveMimeForPath(file.path) ?? 'application/octet-stream';

        final source = onProgress == null
            ? file.openRead()
            : countedFileStream(
                file,
                onProgress: onProgress,
                fileName: name,
                total: length,
              );
        await api.files.create(
          uploadMedia: drive.Media(source, length, contentType: mime),
          drive.File()
            ..name = name
            ..parents = [folderId],
        );

        uploadedNames.add(name);
      }

      await api.permissions.create(
        drive.Permission()
          ..type = 'anyone'
          ..role = 'reader',
        folderId,
      );

      return DriveUploadOutcome(
        link: 'https://drive.google.com/drive/folders/$folderId',
        fileNames: uploadedNames,
        label: appName,
      );
    } finally {
      client.close();
    }
  }

  Future<List<File>> _sortedExistingFiles(List<String> paths) async {
    final files = <File>[];
    for (final path in paths) {
      final file = File(path);
      if (await file.exists()) files.add(file);
    }

    files.sort((a, b) => p.basename(a.path).compareTo(p.basename(b.path)));
    return files;
  }
}
