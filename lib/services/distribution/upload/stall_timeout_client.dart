import 'dart:async' show Completer, Timer, TimeoutException;

import 'package:http/http.dart' as http;

/// Ends a request when the network stops moving, instead of waiting forever
/// on a half-open socket (Wi-Fi drop, sleep and wake).
///
/// Uploads go up as one request, so a total time limit would cut off a big
/// file on a slow line. This waits only while nothing happens: each chunk of
/// the request body and of the response resets the clock. Closing this
/// client closes the one it wraps, which aborts the stalled request.
final class StallTimeoutClient(
  final http.Client _inner, {
  final Duration idle = defaultIdle,
}) extends http.BaseClient {
  static const defaultIdle = Duration(minutes: 3);

  TimeoutException _stalled() => TimeoutException(
    'No network progress for ${idle.inSeconds} s. Check the connection and '
    'try again.',
    idle,
  );

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final stalled = Completer<http.StreamedResponse>();
    Timer? timer;
    void touch() {
      timer?.cancel();
      timer = Timer(idle, () {
        if (!stalled.isCompleted) stalled.completeError(_stalled());
      });
    }

    touch();
    try {
      final response = await Future.any([
        _inner.send(_WatchedRequest(request, touch)),
        stalled.future,
      ]);
      return http.StreamedResponse(
        response.stream.timeout(
          idle,
          onTimeout: (sink) => sink
            ..addError(_stalled())
            ..close(),
        ),
        response.statusCode,
        persistentConnection: response.persistentConnection,
        contentLength: response.contentLength,
        reasonPhrase: response.reasonPhrase,
        isRedirect: response.isRedirect,
        headers: response.headers,
        request: response.request,
      );
    } finally {
      timer?.cancel();
    }
  }

  @override
  void close() => _inner.close();
}

/// [_source] with a body that calls [_onChunk] as the inner client pulls each
/// chunk. The client pulls only as fast as the socket takes the bytes, so a
/// stalled socket stops the calls.
final class _WatchedRequest(
  final http.BaseRequest _source,
  final void Function() _onChunk,
) extends http.BaseRequest {
  this : super(_source.method, _source.url) {
    persistentConnection = _source.persistentConnection;
    followRedirects = _source.followRedirects;
    contentLength = _source.contentLength;
    maxRedirects = _source.maxRedirects;
    headers.addAll(_source.headers);
  }

  @override
  http.ByteStream finalize() {
    super.finalize();
    return http.ByteStream(
      _source.finalize().map((chunk) {
        _onChunk();
        return chunk;
      }),
    );
  }
}
