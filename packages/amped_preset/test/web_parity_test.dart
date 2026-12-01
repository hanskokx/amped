@Timeout(Duration(minutes: 10))
library;

import "dart:convert";
import "dart:io";

import "package:amped_preset/amped_preset.dart";
import "package:test/test.dart";

/// The website's studio runs this engine compiled to JavaScript, where whole
/// numbers are doubles and bit operations keep 32 bits. This renders every
/// bundled preset, and warps with extreme values, on the Dart VM and under
/// Node, and compares the pictures. It needs `dart` and `node`, and is
/// skipped without them.
void main() {
  final node = _find("node");
  final root = Directory("assets/visualizers").existsSync()
      ? Directory.current.uri.resolve("packages/amped_preset/")
      : Directory.current.uri;

  test(
    "renders the same compiled to JavaScript",
    () async {
      final presets = root.resolve("../../assets/visualizers/");
      final work = Directory.fromUri(root.resolve(".dart_tool/web_parity/"))
        ..createSync(recursive: true);
      String literal(String text) =>
          'utf8.decode(base64Decode("${base64Encode(utf8.encode(text))}"))';
      final bundled = [
        for (final name in bundledPresets)
          (
            name,
            literal(
              File.fromUri(presets.resolve("$name.ampvis")).readAsStringSync(),
            ),
          ),
      ];
      final main = File.fromUri(work.uri.resolve("main.dart"))
        ..writeAsStringSync('''
import "dart:convert";

import "../../test/web_parity/render.dart";

void main() {
  renderCases([
${[for (final (name, source) in bundled) '    Case("$name", $source, frames: 360),\n    Case("$name-tall", $source, width: 54, height: 96),\n'].join()}    ...extremeCases(),
  ], print);
}
''');
      final script = work.uri.resolve("main.js").toFilePath();
      Future<List<String>> run(String command, List<String> arguments) async {
        final result = await Process.run(
          command,
          arguments,
          workingDirectory: root.toFilePath(),
          stdoutEncoding: utf8,
        );
        expect(
          result.exitCode,
          0,
          reason: "$command $arguments\n${result.stdout}\n${result.stderr}",
        );
        return const LineSplitter().convert(result.stdout as String);
      }

      await run("dart", ["compile", "js", "-O2", "-o", script, main.path]);
      // The compiled code looks for a browser's `self`.
      final runner = File.fromUri(work.uri.resolve("run.cjs"))
        ..writeAsStringSync(
          "globalThis.self = globalThis;\nrequire('./main.js');\n",
        );
      final native = await run("dart", ["run", main.path]);
      final web = await run(node!, [runner.path]);

      expect(web, hasLength(native.length));
      final differences = <String, String>{};
      for (var i = 0; i < native.length; i++) {
        final a = native[i].split("|"), b = web[i].split("|");
        expect(b.take(2), a.take(2));
        if (a[2] == b[2] && a[3] == b[3]) continue;
        // Keep the first of each case.
        differences.putIfAbsent(a[0], () {
          final x = base64Decode(a[4]), y = base64Decode(b[4]);
          var pixels = 0, most = 0;
          for (var at = 0; at < x.length; at += 4) {
            var apart = 0;
            for (var c = 0; c < 4; c++) {
              final by = (x[at + c] - y[at + c]).abs();
              if (by > apart) apart = by;
            }
            if (apart > 0) pixels++;
            if (apart > most) most = apart;
          }
          return "from frame ${a[1]}: $pixels of ${x.length ~/ 4} pixels, "
              "by up to $most; title ${a[3]} / ${b[3]}";
        });
      }
      expect(
        differences,
        isEmpty,
        reason: [
          for (final MapEntry(:key, :value) in differences.entries)
            "$key $value",
        ].join("\n"),
      );
    },
    skip: node == null || _find("dart") == null
        ? "dart or node isn't on the PATH"
        : false,
  );
}

/// The path of the program [name], or null when there is none.
String? _find(String name) {
  final result = Process.runSync(Platform.isWindows ? "where" : "which", [
    name,
  ]);
  if (result.exitCode != 0) return null;
  final path = const LineSplitter().convert("${result.stdout}").firstOrNull;
  return path != null && File(path).existsSync() ? path : null;
}
