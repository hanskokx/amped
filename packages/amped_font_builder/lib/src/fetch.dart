import "dart:io";

import "package:crypto/crypto.dart";

/// The SHA-256 of [bytes], in lowercase hexadecimal.
String sha256Of(List<int> bytes) => sha256.convert(bytes).toString();

/// Downloads [url] (following redirects) and returns its bytes.
Future<List<int>> download(String url) async {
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
