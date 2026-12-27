import "dart:io";

import "package:amped_preview_server/picture.dart";
import "package:amped_preview_server/server.dart";

Future<void> main() async {
  // The built studio page, which is deployed beside the server.
  final page = await File(Platform.environment["STUDIO_PAGE"] ?? "build/jaspr/studio/index.html").readAsString();
  final port = int.parse(Platform.environment["PORT"] ?? "8080");
  await serve(page: page, painter: Painter(), port: port);
  stdout.writeln("Listening on $port");
}
