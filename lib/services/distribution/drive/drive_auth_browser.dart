import 'dart:async' show Completer, TimeoutException;

import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'drive_auth.dart';

/// GUI Drive auth. Opens a browser when no refresh token exists.
class const GoogleDriveAuthClientFactory({
  /// How long to wait for the user to finish signing in. An upload step
  /// can't be cancelled, so the wait must end on its own.
  final Duration consentTimeout = const Duration(minutes: 5),
}) implements DriveAuthClientFactory {
  @override
  Future<http.Client> createClient({
    required String oauthJsonPath,
    String? tokenJsonPath,
  }) async {
    final clientId = await loadDriveClientId(oauthJsonPath);
    final scopes = [driveScope];
    final httpClient = http.Client();

    final tokenPath = tokenJsonPath?.trim();
    if (tokenPath != null && tokenPath.isNotEmpty) {
      final refreshToken = await loadDriveRefreshToken(tokenPath);
      if (refreshToken != null) {
        return clientViaRefreshToken(
          baseClient: httpClient,
          clientId,
          refreshToken,
          scopes,
        );
      }
    }

    // The consent prompt is a `void` callback, so an error thrown inside it
    // is never awaited. Report a browser that won't open through this
    // completer instead, so it fails the step rather than escaping.
    final launchFailed = Completer<AccessCredentials>();
    void fail(Object error) {
      if (!launchFailed.isCompleted) launchFailed.completeError(error);
    }

    final consent = obtainAccessCredentialsViaUserConsent(
      clientId,
      scopes,
      httpClient,
      (url) => launchUrl(Uri.parse(url), mode: .externalApplication).then((
        opened,
      ) {
        if (!opened) {
          fail(
            StateError('Could not open browser for Google Drive auth: $url'),
          );
        }
      }, onError: fail),
    );

    final AccessCredentials credentials;
    try {
      credentials = await Future.any([consent, launchFailed.future])
          .timeout(consentTimeout);
    } on TimeoutException {
      httpClient.close();
      throw StateError(
        'Google Drive sign-in was not finished within '
        '${consentTimeout.inMinutes} minutes. Run the release again and '
        'complete the sign-in in the browser.',
      );
    } catch (_) {
      httpClient.close();
      rethrow;
    }

    if (credentials.refreshToken == null) {
      throw StateError('No refresh token received; cannot reuse credentials.');
    }

    if (tokenPath != null && tokenPath.isNotEmpty) {
      await persistDriveCredentials(credentials, tokenPath);
    }

    return autoRefreshingClient(clientId, credentials, httpClient);
  }
}
