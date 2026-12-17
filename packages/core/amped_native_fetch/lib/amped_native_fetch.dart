import "dart:convert";
import "dart:io";

import "package:crypto/crypto.dart";

/// Writes the file at [destination] as the JSON pin at [pin] says — the
/// upstream [url] it names and the [sha256] the file must have — so every
/// build compiles the pinned upstream file and a clean checkout fetches it
/// once. [pinPath] is where the pin lives, as an error message names it.
///
/// The file is fetched only when it is missing or is not the pinned file. A
/// build that lists [pin] as one of its dependencies rebuilds when the pin
/// moves; the hook decides what to register, this only fetches.
Future<void> fetchPinned({
  required Uri pin,
  required Uri destination,
  required String pinPath,
}) async {
  final pinJson =
      jsonDecode(File.fromUri(pin).readAsStringSync()) as Map<String, Object?>;
  final url = pinJson["url"]! as String;
  final pinnedSha = pinJson["sha256"]! as String;
  final file = File.fromUri(destination);
  final name = destination.pathSegments.last;
  if (file.existsSync() &&
      sha256.convert(file.readAsBytesSync()).toString() == pinnedSha) {
    return;
  }
  final List<int> bytes;
  try {
    bytes = await _download(url);
  } on Object catch (error) {
    throw StateError(
      "Could not download $name from $url: $error\n"
      "The build hook fetches $name as $pinPath pins it; run the build "
      "again with a connection.",
    );
  }
  final actual = sha256.convert(bytes).toString();
  if (actual != pinnedSha) {
    throw StateError(
      "$name from $url is not the pinned file "
      "(expected $pinnedSha, got $actual). If upstream moved it on "
      "purpose, point $pinPath at the new file and hash.",
    );
  }
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes);
}

/// Downloads [url] (following redirects) and returns its bytes.
Future<List<int>> _download(String url) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(Uri.parse(url));
    final response = await request.close();
    if (response.statusCode != 200) {
      await response.drain<void>();
      throw HttpException("HTTP ${response.statusCode}", uri: Uri.parse(url));
    }
    final bytes = <int>[];
    await for (final chunk in response) {
      bytes.addAll(chunk);
    }
    return bytes;
  } finally {
    client.close();
  }
}
