import "dart:io";

import "package:amped_maki/amped_maki.dart";

/// Compiles a MAKI script:
///
///     dart run amped_maki:makic [-I includedir]... [-o out.maki] script.m
void main(List<String> arguments) {
  final includes = <String>[];
  String? out;
  String? source;
  for (var i = 0; i < arguments.length; i++) {
    switch (arguments[i]) {
      case "-I":
        includes.add(arguments[++i]);
      case "-o":
        out = arguments[++i];
      default:
        source = arguments[i];
    }
  }
  if (source == null) {
    stderr.writeln(
      "usage: makic [-I includedir]... [-o out.maki] script.m",
    );
    exit(64);
  }
  if (!File(source).existsSync()) {
    stderr.writeln("makic: $source: no such file");
    exit(66);
  }
  final target =
      out ??
      "${source.endsWith(".m") ? source.substring(0, source.length - 2) : source}.maki";
  try {
    File(
      target,
    ).writeAsBytesSync(
      compileMaki(
        source,
        includeDirectories: includes,
        onWarning: (warning) => stderr.writeln("makic: warning: $warning"),
      ),
    );
  } on MakiCompileError catch (error) {
    stderr.writeln("makic: $error");
    exit(1);
  }
}
