import "dart:io";

import "package:amped_native_fetch/amped_native_fetch.dart";
import "package:code_assets/code_assets.dart";
import "package:hooks/hooks.dart";
import "package:native_toolchain_c/native_toolchain_c.dart";

/// Compiles LAME's encoder, from the release `lame.json` pins, into a library
/// of its own that is linked beside the app (LGPL: the user can replace it).
///
/// The source is not committed: the hook fetches the release once and
/// unpacks it into the build's shared folder. It builds on the desktops that
/// read discs (macOS, Linux and Windows); phones never do.
Future<void> main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    final os = input.config.code.targetOS;
    // The systems that read discs; phones never do.
    if (os != OS.macOS && os != OS.linux && os != OS.windows) return;
    final pin = input.packageRoot.resolve("hook/lame.json");
    output.dependencies.add(pin);
    final shared = input.outputDirectoryShared;
    final archive = shared.resolve("lame-3.100.tar.gz");
    await fetchPinned(
      pin: pin,
      destination: archive,
      pinPath: "hook/lame.json",
    );
    final source = Directory.fromUri(shared.resolve("lame-3.100/"));
    if (!source.existsSync()) {
      final unpacked = await Process.run("tar", [
        "-xzf",
        archive.toFilePath(),
        "-C",
        shared.toFilePath(),
      ]);
      if (unpacked.exitCode != 0) {
        throw StateError("Could not unpack LAME: ${unpacked.stderr}");
      }
    }
    String lame(String path) => "${source.path}/$path";
    final encoder = [
      for (final file in Directory(
        lame("libmp3lame"),
      ).listSync().whereType<File>())
        if (file.path.endsWith(".c")) file.path,
    ];
    await CBuilder.library(
      name: "amped_lame",
      assetName: "amped_lame.dart",
      sources: ["src/amped_lame.c", ...encoder],
      includes: [lame("include"), lame("libmp3lame"), lame("."), "src"],
      defines: {
        "HAVE_STDINT_H": null,
        "STDC_HEADERS": null,
        "USE_FAST_LOG": null,
        "TAKEHIRO_IEEE754_HACK": null,
        "ieee754_float32_t": "float",
      },
      flags: os == OS.windows
          ? const []
          : const [
              "-fvisibility=hidden",
              // Harmless in LAME's own code, which is compiled as released:
              // fabs() on an int, `-1 << n` and an array compared to NULL.
              "-Wno-absolute-value",
              "-Wno-shift-negative-value",
              "-Wno-tautological-pointer-compare",
            ],
      libraries: os == OS.windows ? const [] : const ["m"],
      optimizationLevel: OptimizationLevel.o2,
    ).run(input: input, output: output);
  });
}
