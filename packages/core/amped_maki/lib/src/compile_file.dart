import "dart:typed_data";

import "compiler.dart";
import "file_sources.dart";

/// Compiles the script at [path] and returns the `.maki` binary.
///
/// An include (`"x.m"` or `<lib/std.mi>`, which the original compiler treats
/// alike) is looked for next to the including file, then in
/// [includeDirectories], then in the folders of the `MAKI_INCLUDE`
/// environment variable, and finally among the Wasabi headers built in
/// ([wasabiHeaders]), so a script needs no setup. A
/// header found first replaces the built-in one of the same name, which is
/// how newer headers are used.
///
/// A script that calls a function, or handles an event, which Amped's
/// runtime does not name is still compiled; [onWarning] is told about each
/// such member (once), since the call will do nothing or the handler never
/// run.
///
/// Throws the first [MakiCompileError]; [analyzeMaki] reports all of them.
Uint8List compileMaki(
  String path, {
  List<String> includeDirectories = const [],
  void Function(String warning)? onWarning,
}) => compileMakiSources(
  const MakiFileSources(),
  path,
  includeDirectories: includeDirectories,
  onWarning: onWarning,
);
