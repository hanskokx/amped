import "dart:convert";
import "dart:typed_data";

import "package:archive/archive.dart";

import "skin_files.dart";
import "skin_project.dart";

/// The suffix of a studio project file.
const String skinStudioFileSuffix = ".ampskin";

const String _format = "amped-skin-studio";
const String _manifest = "studio.json";
const String _skinFolder = "skin/";

/// One layer of a picture being drawn: a `.png` with its transparency.
class SkinLayer {
  const SkinLayer({
    required this.name,
    required this.png,
    this.visible = true,
    this.opacity = 1,
  });

  /// What the person calls it; empty for one they have not named.
  final String name;
  final Uint8List png;
  final bool visible;

  /// From 0 (clear) to 1.
  final double opacity;
}

/// A skin that is still being made, as it is saved: the skin's files, the
/// layers of the pictures that have more than one, and what was open.
///
/// A picture in [project] is its layers laid over each other, so exporting a
/// skin needs nothing of the layers.
class SkinStudioFile {
  SkinStudioFile(
    this.project, {
    this.layers = const {},
    this.openPaths = const [],
    this.activePath,
    this.breakpoints = const [],
  });

  final SkinProject project;

  /// By the picture's path, from the bottom layer up.
  final Map<String, List<SkinLayer>> layers;

  /// The files open in tabs, and the one shown.
  final List<String> openPaths;
  final String? activePath;

  /// The lines scripts stop at, by file.
  final List<(String, int)> breakpoints;

  /// The bytes of the project file: a zip with the skin's files under
  /// `skin/` and `studio.json` for the rest.
  Uint8List encode() {
    final archive = Archive();
    void add(String path, List<int> bytes) =>
        archive.add(ArchiveFile(path, bytes.length, bytes));

    final modified = <String, int>{};
    for (final path in project.files.paths) {
      add("$_skinFolder$path", project.files.read(path)!);
      final time = project.files.modified(path);
      if (time != null) modified[path] = time.millisecondsSinceEpoch;
    }
    final layered = <String, Object>{};
    var at = 0;
    for (final MapEntry(key: path, value: stack) in layers.entries) {
      layered[path] = [
        for (final layer in stack)
          () {
            final file = "layers/${at++}.png";
            add(file, layer.png);
            return {
              "name": layer.name,
              "visible": layer.visible,
              "opacity": layer.opacity,
              "file": file,
            };
          }(),
      ];
    }
    add(
      _manifest,
      utf8.encode(
        jsonEncode({
          "format": _format,
          "version": 1,
          "kind": project.kind.name,
          "name": project.name,
          "modified": modified,
          "layers": layered,
          "open": openPaths,
          "active": activePath,
          "breakpoints": [
            for (final (file, line) in breakpoints)
              {"file": file, "line": line},
          ],
        }),
      ),
    );
    return ZipEncoder().encodeBytes(archive);
  }

  /// Reads a project file; null for bytes that are not one, or one too large.
  static SkinStudioFile? decode(Uint8List bytes) {
    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      final entries = {
        for (final f in archive.files)
          if (f.isFile) f.name: f,
      };
      final size = entries.values.fold<int>(0, (sum, f) => sum + f.size);
      if (entries.length > maxSkinFiles || size > maxSkinBytes) return null;
      final json =
          jsonDecode(utf8.decode(entries[_manifest]!.content))
              as Map<String, Object?>;
      if (json["format"] != _format || json["version"] != 1) return null;
      final modified = json["modified"]! as Map<String, Object?>;
      final files = SkinFiles();
      for (final MapEntry(key: name, value: entry) in entries.entries) {
        if (!name.startsWith(_skinFolder)) continue;
        final path = name.substring(_skinFolder.length);
        if (SkinFiles.normalize(path) == null) continue;
        files.write(
          path,
          entry.content,
          modified: DateTime.fromMillisecondsSinceEpoch(
            modified[path] as int? ?? 0,
          ),
        );
      }
      final layered = json["layers"]! as Map<String, Object?>;
      return SkinStudioFile(
        SkinProject(
          kind: SkinKind.values.byName(json["kind"]! as String),
          name: json["name"]! as String,
          files: files,
        ),
        layers: {
          for (final MapEntry(key: path, value: stack) in layered.entries)
            path: [
              for (final layer in (stack! as List).cast<Map<String, Object?>>())
                SkinLayer(
                  name: layer["name"]! as String,
                  visible: layer["visible"]! as bool,
                  opacity: (layer["opacity"]! as num).toDouble(),
                  png: entries[layer["file"]]!.content,
                ),
            ],
        },
        openPaths: (json["open"]! as List).cast<String>(),
        activePath: json["active"] as String?,
        breakpoints: [
          for (final b
              in (json["breakpoints"]! as List).cast<Map<String, Object?>>())
            (b["file"]! as String, b["line"]! as int),
        ],
      );
    } on Object {
      // A damaged archive or manifest makes the decoders and casts throw.
      return null;
    }
  }
}
