import "dart:io";

import "package:crypto/crypto.dart";

import "update_info.dart";

/// Opens the bytes at a URL.
typedef OpenDownload = Future<Stream<List<int>>> Function(Uri url);

/// Downloads a release's files, keeping only those that are what the
/// release.json says they are.
class UpdateDownloader {
  UpdateDownloader({required this.source, OpenDownload? open})
    : _open = open ?? _get;

  /// Where every file has to come from: the start of its address.
  final String source;

  final OpenDownload _open;

  /// Saves [asset] in [folder] and returns the file, which has its size and
  /// SHA-256 digest. One already there is used as it is. A different file
  /// under its name is left alone, and the download numbered beside it.
  /// [onProgress] gets how much has arrived, from 0 to 1.
  ///
  /// Throws, leaving nothing behind, when the address is not under [source],
  /// the download fails or the bytes are not the ones listed.
  Future<File> download(
    UpdateAsset asset,
    Directory folder, {
    void Function(double progress)? onProgress,
  }) async {
    // Normalized first, so `..` can't climb out of [source].
    if (!asset.url.normalizePath().toString().startsWith(source)) {
      throw FormatException("Not a release's address", "${asset.url}");
    }
    await folder.create(recursive: true);
    final dot = asset.name.lastIndexOf(".");
    var file = File("${folder.path}${Platform.pathSeparator}${asset.name}");
    for (var copy = 1; await file.exists(); copy++) {
      if (await _matches(file, asset)) return file;
      file = File(
        "${folder.path}${Platform.pathSeparator}"
        "${asset.name.substring(0, dot)} ($copy)${asset.name.substring(dot)}",
      );
    }
    // Under another name until it is known to be whole and right.
    final part = File("${file.path}.part");
    try {
      final bytes = await _open(asset.url);
      final sink = await part.open(mode: FileMode.write);
      var received = 0;
      try {
        await for (final chunk in bytes) {
          received += chunk.length;
          if (received > asset.size) {
            throw const FormatException("The download is too long");
          }
          await sink.writeFrom(chunk);
          onProgress?.call(received / asset.size);
        }
      } finally {
        await sink.close();
      }
      if (!await _matches(part, asset)) {
        throw const FormatException("The download doesn't match the release");
      }
      return await part.rename(file.path);
    } on Object {
      if (await part.exists()) await part.delete();
      rethrow;
    }
  }

  static Future<bool> _matches(File file, UpdateAsset asset) async =>
      await file.length() == asset.size &&
      "${await sha256.bind(file.openRead()).first}" == asset.sha256;

  static Future<Stream<List<int>>> _get(Uri url) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..userAgent = "Amped";
    try {
      final request = await client.getUrl(url);
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      if (response.statusCode != 200) {
        throw HttpException("HTTP ${response.statusCode}", uri: url);
      }
      // A connection that stops sending is given up on.
      return _closing(client, response.timeout(const Duration(seconds: 60)));
    } on Object {
      client.close(force: true);
      rethrow;
    }
  }

  static Stream<List<int>> _closing(
    HttpClient client,
    Stream<List<int>> bytes,
  ) async* {
    try {
      yield* bytes;
    } finally {
      client.close(force: true);
    }
  }
}
