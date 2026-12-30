import "dart:convert";
import "dart:io";

import "package:amped_native_fetch/amped_native_fetch.dart";
import "package:code_assets/code_assets.dart";
import "package:crypto/crypto.dart";
import "package:hooks/hooks.dart";

/// What FFmpeg is built with: enough to read the usual video files.
const Map<String, List<String>> _parts = {
  "protocol": ["file", "http", "tcp"],
  "demuxer": [
    "mov", "matroska", "avi", "mpegts", "mpegps", "ogg", "flv", "asf", //
    "wav", "mp3", "aac", "flac",
  ],
  "decoder": [
    "h264", "hevc", "mpeg4", "msmpeg4v2", "msmpeg4v3", "mpeg1video", //
    "mpeg2video", "vp8", "vp9", "theora", "mjpeg", "wmv1", "wmv2", "wmv3",
    "vc1", "flv", "h263", "aac", "aac_latm", "mp3", "mp2", "ac3", "eac3",
    "dca", "vorbis", "opus", "flac", "alac", "wmav1", "wmav2", "pcm_s16le",
    "pcm_s16be", "pcm_s24le", "pcm_u8", "pcm_bluray", "pcm_dvd",
  ],
  "parser": [
    "h264", "hevc", "mpeg4video", "mpegvideo", "vp8", "vp9", "vc1", //
    "h263", "aac", "aac_latm", "mpegaudio", "ac3", "dca", "vorbis", "opus",
    "flac",
  ],
  "bsf": ["h264_mp4toannexb", "hevc_mp4toannexb", "vp9_superframe_split"],
};

/// Builds FFmpeg and `src/webos_video.c` into one library, for webOS alone:
/// 32-bit ARM Linux, which no other build of the app is for.
Future<void> main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    final code = input.config.code;
    if (code.targetOS != OS.linux ||
        code.targetArchitecture != Architecture.arm) {
      return;
    }
    final compiler = code.cCompiler;
    if (compiler == null) {
      throw StateError("The webOS build gave no C compiler.");
    }
    final pin = input.packageRoot.resolve("hook/ffmpeg.json");
    final source = input.packageRoot.resolve("src/webos_video.c");
    output.dependencies.addAll([pin, source]);

    final shared = input.outputDirectoryShared;
    final archive = shared.resolve("ffmpeg.tar.xz");
    await fetchPinned(
      pin: pin,
      destination: archive,
      pinPath: "hook/ffmpeg.json",
    );
    final pinned =
        jsonDecode(File.fromUri(pin).readAsStringSync())
            as Map<String, Object?>;
    final cc = compiler.compiler.toFilePath();
    final arguments = [
      "--enable-cross-compile",
      "--arch=arm",
      "--cpu=armv7-a",
      "--target-os=linux",
      "--enable-neon",
      "--enable-pic",
      "--cc=$cc",
      "--ar=${compiler.archiver.toFilePath()}",
      "--ranlib=${compiler.compiler.resolve("llvm-ranlib").toFilePath()}",
      "--disable-autodetect",
      "--enable-pthreads",
      "--disable-everything",
      "--disable-programs",
      "--disable-doc",
      "--disable-avdevice",
      "--disable-avfilter",
      "--disable-postproc",
      "--disable-stripping",
      "--disable-debug",
      "--enable-static",
      "--disable-shared",
      "--enable-network",
      for (final MapEntry(key: kind, value: names) in _parts.entries)
        "--enable-$kind=${names.join(",")}",
    ];
    // A build made with these options by this compiler is used again.
    final stamp = sha256
        .convert(utf8.encode("${pinned["sha256"]}\n${arguments.join("\n")}"))
        .toString()
        .substring(0, 16);
    final work = Directory.fromUri(shared.resolve("$stamp/"));
    final installed = work.uri.resolve("installed/");
    final complete = File.fromUri(installed.resolve(".complete"));
    if (!complete.existsSync()) {
      if (work.existsSync()) work.deleteSync(recursive: true);
      work.createSync(recursive: true);
      await _run("tar", ["-xf", archive.toFilePath()], work.uri);
      final tree = work.uri.resolve("ffmpeg-${pinned["version"]}/");
      await _run("./configure", [
        "--prefix=${installed.toFilePath()}",
        ...arguments,
      ], tree);
      await _run("make", ["-j${Platform.numberOfProcessors}"], tree);
      await _run("make", ["install"], tree);
      complete.createSync();
      Directory.fromUri(tree).deleteSync(recursive: true);
    }

    final library = input.outputDirectory.resolve("libwebos_video.so");
    await _run(cc, [
      "-shared",
      "-fPIC",
      "-O2",
      "-fvisibility=hidden",
      "-I${installed.resolve("include").toFilePath()}",
      source.toFilePath(),
      for (final name in [
        "avformat",
        "swscale",
        "swresample",
        "avcodec",
        "avutil",
      ])
        installed.resolve("lib/lib$name.a").toFilePath(),
      "-Wl,-Bsymbolic",
      "-Wl,--exclude-libs,ALL",
      "-lm",
      "-lpthread",
      "-o",
      library.toFilePath(),
    ], input.outputDirectory);
    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        name: "webos_video.dart",
        linkMode: DynamicLoadingBundled(),
        file: library,
      ),
    );
  });
}

Future<void> _run(String program, List<String> arguments, Uri folder) async {
  final result = await Process.run(
    program,
    arguments,
    workingDirectory: folder.toFilePath(),
  );
  if (result.exitCode != 0) {
    throw StateError(
      "$program failed in ${folder.toFilePath()}:\n"
      "${result.stdout}\n${result.stderr}",
    );
  }
}
