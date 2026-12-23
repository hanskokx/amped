import "dart:io";

import "package:amped_preset/preset_language_server.dart";

/// The preset language server, speaking the Language Server Protocol on
/// standard input and output:
///
///     dart run amped_preset:presetls
Future<void> main() async {
  final code = await PresetLanguageServer().serve(stdin, stdout.add);
  await stdout.flush();
  exit(code);
}
