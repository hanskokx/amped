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
    this.locked = false,
    this.mask,
    this.group,
    this.art,
    this.blend,
  });

  /// What the person calls it; empty for one they have not named.
  final String name;
  final Uint8List png;
  final bool visible;

  /// Whether it is kept from being changed.
  final bool locked;

  /// From 0 (clear) to 1.
  final double opacity;

  /// A `.png` as large as the layer, black where the layer is hidden; null for
  /// a layer without one.
  final Uint8List? mask;

  /// The group the layer is in; null for none. Members are next to each other.
  final SkinLayerGroup? group;

  /// What the layer's pixels are drawn from, as the studio wrote it, for it to
  /// be changed again; null for plain pixels.
  final Map<String, Object?>? art;

  /// The name of how the layer mixes with those under it; null for plainly
  /// over them.
  final String? blend;
}

/// A group of layers, hidden and faded together.
class SkinLayerGroup {
  const SkinLayerGroup({
    required this.id,
    required this.name,
    this.visible = true,
    this.opacity = 1,
    this.parent,
  });

  /// Tells it apart from the picture's other groups.
  final int id;
  final String name;
  final bool visible;

  /// From 0 (clear) to 1.
  final double opacity;

  /// The group this one is in; null for none.
  final SkinLayerGroup? parent;

  @override
  bool operator ==(Object other) =>
      other is SkinLayerGroup &&
      other.id == id &&
      other.name == name &&
      other.visible == visible &&
      other.opacity == opacity &&
      other.parent == parent;

  @override
  int get hashCode => Object.hash(id, name, visible, opacity, parent);
}

/// What a picture is drawn with that is not part of it: its guides, and
/// whether its parts are shown.
class SkinMarks {
  const SkinMarks({
    this.columns = const [],
    this.rows = const [],
    this.map = true,
  });

  /// The upright guides, as pixel edges from the left.
  final List<int> columns;

  /// The level guides, as pixel edges from the top.
  final List<int> rows;

  /// Whether the parts are outlined and named.
  final bool map;

  /// Whether this is what a picture nothing was done to has.
  bool get isPlain => map && columns.isEmpty && rows.isEmpty;

  static bool _same(List<int> a, List<int> b) =>
      a.length == b.length &&
      Iterable<int>.generate(a.length).every((i) => a[i] == b[i]);

  @override
  bool operator ==(Object other) =>
      other is SkinMarks &&
      other.map == map &&
      _same(other.columns, columns) &&
      _same(other.rows, rows);

  @override
  int get hashCode =>
      Object.hash(map, Object.hashAll(columns), Object.hashAll(rows));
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
    this.marks = const {},
    this.openPaths = const [],
    this.activePath,
    this.breakpoints = const [],
    this.exported,
    this.saveExplained = false,
  });

  final SkinProject project;

  /// The fingerprint of the files last exported; null before the first export.
  final String? exported;

  /// Whether the person was told that saving does not export.
  final bool saveExplained;

  /// By the picture's path, from the bottom layer up.
  final Map<String, List<SkinLayer>> layers;

  /// By the picture's path, for those with guides or with the parts hidden.
  final Map<String, SkinMarks> marks;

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
            final mask = layer.mask;
            final maskFile = mask == null ? null : "layers/${at++}.png";
            if (maskFile != null) add(maskFile, mask!);
            final group = layer.group;
            return {
              if (maskFile != null) "mask": maskFile,
              if (group != null) "group": _groupJson(group),
              if (layer.art != null) "art": layer.art,
              if (layer.locked) "locked": true,
              if (layer.blend != null) "blend": layer.blend,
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
          "version": _version,
          "kind": project.kind.name,
          "name": project.name,
          "modified": modified,
          "layers": layered,
          if (marks.isNotEmpty)
            "marks": {
              for (final MapEntry(key: path, value: each) in marks.entries)
                path: {
                  "columns": each.columns,
                  "rows": each.rows,
                  "map": each.map,
                },
            },
          "open": openPaths,
          "active": activePath,
          if (exported != null) "exported": exported,
          if (saveExplained) "saveExplained": true,
          "breakpoints": [
            for (final (file, line) in breakpoints)
              {"file": file, "line": line},
          ],
        }),
      ),
    );
    return ZipEncoder().encodeBytes(archive);
  }

  static Map<String, Object?> _groupJson(SkinLayerGroup group) => {
    "id": group.id,
    "name": group.name,
    "visible": group.visible,
    "opacity": group.opacity,
    if (group.parent case final parent?) "parent": _groupJson(parent),
  };

  static SkinLayerGroup? _group(Object? json) => json is Map<String, Object?>
      ? SkinLayerGroup(
          id: json["id"]! as int,
          name: json["name"]! as String,
          visible: json["visible"]! as bool,
          opacity: (json["opacity"]! as num).toDouble(),
          parent: _group(json["parent"]),
        )
      : null;

  // The first version that holds all of this: an older studio must refuse a
  // project it would lose something of.
  int get _version =>
      layers.values.expand((stack) => stack).any((l) => l.group?.parent != null)
      ? 2
      : 1;

  static SkinMarks _marks(Map<String, Object?> json) => SkinMarks(
    columns: (json["columns"]! as List).cast<int>().toList(),
    rows: (json["rows"]! as List).cast<int>().toList(),
    map: json["map"] != false,
  );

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
      if (json["format"] != _format ||
          (json["version"] != 1 && json["version"] != 2)) {
        return null;
      }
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
                  locked: layer["locked"] == true,
                  opacity: (layer["opacity"]! as num).toDouble(),
                  png: entries[layer["file"]]!.content,
                  mask: layer["mask"] == null
                      ? null
                      : entries[layer["mask"]]!.content,
                  group: _group(layer["group"]),
                  art: layer["art"] as Map<String, Object?>?,
                  blend: layer["blend"] as String?,
                ),
            ],
        },
        marks: {
          for (final MapEntry(key: path, value: each)
              in ((json["marks"] ?? <String, Object?>{})
                      as Map<String, Object?>)
                  .entries)
            path: _marks(each! as Map<String, Object?>),
        },
        openPaths: (json["open"]! as List).cast<String>(),
        activePath: json["active"] as String?,
        exported: json["exported"] as String?,
        saveExplained: json["saveExplained"] == true,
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
