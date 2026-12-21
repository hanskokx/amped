import "dart:io";

import "package:amped_maki/amped_maki.dart";
import "package:amped_maki/src/lsp/server.dart";

/// The MAKI language server, speaking the Language Server Protocol on
/// standard input and output:
///
///     dart run amped_maki:makils
///
/// Headers that replace the built-in ones are searched in the folders of the
/// `MAKI_INCLUDE` environment variable.
Future<void> main() async {
  final server = MakiLanguageServer(const MakiFileSources());
  final code = await server.serve(stdin, (bytes) {
    stdout.add(bytes);
  });
  await stdout.flush();
  exit(code);
}
