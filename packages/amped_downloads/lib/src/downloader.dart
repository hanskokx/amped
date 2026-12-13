import "dart:async";
import "dart:io";

/// Fetches one URL into a file.
abstract interface class Downloader {
  /// Saves [url] to [target], continuing a partial file when the server
  /// allows it. [onProgress] gets the bytes on disk and the total when known.
  /// Throws when it fails or [isCancelled] turns true. Returns the size.
  Future<int> fetch(
    Uri url,
    File target, {
    required void Function(int received, int? total) onProgress,
    required bool Function() isCancelled,
  });
}

/// Thrown by [Downloader.fetch] when cancelled.
class DownloadCancelled implements Exception {
  const DownloadCancelled();
  @override
  String toString() => "DownloadCancelled";
}

/// A [Downloader] over `dart:io`.
class HttpDownloader implements Downloader {
  HttpDownloader({HttpClient? client}) : _client = client ?? HttpClient();

  final HttpClient _client;

  @override
  Future<int> fetch(
    Uri url,
    File target, {
    required void Function(int received, int? total) onProgress,
    required bool Function() isCancelled,
  }) async {
    final have = target.existsSync() ? target.lengthSync() : 0;
    final request = await _client.getUrl(url);
    if (have > 0) request.headers.set(HttpHeaders.rangeHeader, "bytes=$have-");
    final response = await request.close();
    final resumed = response.statusCode == HttpStatus.partialContent;
    if (response.statusCode != HttpStatus.ok && !resumed) {
      await response.drain<void>();
      throw HttpException("HTTP ${response.statusCode}", uri: url);
    }
    var received = resumed ? have : 0;
    final length = response.contentLength;
    final total = length < 0 ? null : received + length;
    final sink = target.openWrite(
      mode: resumed ? FileMode.append : FileMode.write,
    );
    try {
      await for (final chunk in response) {
        if (isCancelled()) throw const DownloadCancelled();
        sink.add(chunk);
        received += chunk.length;
        onProgress(received, total);
      }
    } finally {
      await sink.close();
    }
    return received;
  }
}
