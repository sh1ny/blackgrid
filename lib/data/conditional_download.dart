import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// The two successful responses to a bounded conditional GET.
sealed class ConditionalDownloadResult {
  const ConditionalDownloadResult();
}

/// A new representation and its validator, if the response supplied one.
final class DownloadedBody extends ConditionalDownloadResult {
  const DownloadedBody(this.response, this.etag);

  /// The complete, bounded `200` response with its content headers.
  final http.Response response;

  /// The new ETag, or null when the response did not supply one.
  final String? etag;
}

/// A `304` confirming the representation for the sent ETag.
final class DownloadNotModified extends ConditionalDownloadResult {
  const DownloadNotModified(this.etag);

  /// The response ETag, or the sent ETag if the response omitted it.
  final String etag;
}

/// A successful-status body exceeded its decoded byte limit.
final class DownloadTooLarge implements Exception {
  const DownloadTooLarge();
}

/// An HTTP status could not complete the download.
final class DownloadHttpFailure implements Exception {
  const DownloadHttpFailure(this.statusCode);

  /// The refused response status, including a `304` to an unconditional GET.
  final int statusCode;
}

/// Gets bounded decoded bytes or confirms a stored representation.
///
/// Sends [etag] only when nonempty. The caller owns the matching cached data,
/// allowed hosts and persistence. Redirects are not followed. [timeout] covers
/// both response headers and body. A chunk crossing [maxBytes] aborts the
/// request without being added to the buffer. [accept] sets the `Accept` header.
///
/// Catalog downloads use this reader. The live map and icon readers retain
/// their policies; `add-runtime-map-art` adds the next download path.
Future<ConditionalDownloadResult> fetchConditionalBytes(
  http.Client client,
  Uri uri, {
  required int maxBytes,
  required Duration timeout,
  String? etag,
  String? accept,
}) {
  final abort = Completer<void>();
  final sentEtag = etag != null && etag.isNotEmpty ? etag : null;
  final request = http.AbortableRequest('GET', uri, abortTrigger: abort.future)
    ..followRedirects = false
    ..headers.addAll({'Accept': ?accept, 'If-None-Match': ?sentEtag});

  Future<ConditionalDownloadResult> read() async {
    final response = await client.send(request);
    final status = response.statusCode;
    final header = response.headers['etag'];
    final responseEtag = header != null && header.isNotEmpty ? header : null;
    if (abort.isCompleted || status != 200) {
      unawaited(response.stream.listen(null, onError: (Object _) {}).cancel());
      if (abort.isCompleted) throw http.RequestAbortedException(uri);
      if (status == 304 && sentEtag != null) {
        return DownloadNotModified(responseEtag ?? sentEtag);
      }
      throw DownloadHttpFailure(status);
    }

    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.stream) {
      if (abort.isCompleted) throw http.RequestAbortedException(uri);
      if (chunk.length > maxBytes - bytes.length) {
        abort.complete();
        throw const DownloadTooLarge();
      }
      bytes.add(chunk);
    }
    return DownloadedBody(
      http.Response.bytes(bytes.takeBytes(), status, headers: response.headers),
      responseEtag,
    );
  }

  return read().timeout(
    timeout,
    onTimeout: () {
      if (!abort.isCompleted) abort.complete();
      throw TimeoutException('HTTP download timed out', timeout);
    },
  );
}
