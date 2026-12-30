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

/// What hides parts of a layer or group, and how it is used.
class SkinMask {
  const SkinMask(
    this.png, {
    this.enabled = true,
    this.linked = true,
    this.density = 1,
    this.feather = 0,
  });

  /// A `.png` as large as the picture, black where it hides.
  final Uint8List png;
  final bool enabled;

  /// Whether it moves with what it masks.
  final bool linked;

  /// From 0, hiding nothing, to 1.
  final double density;

  /// Over how many pixels its edges are softened.
  final double feather;

  @override
  bool operator ==(Object other) =>
      other is SkinMask &&
      _sameBytes(other.png, png) &&
      other.enabled == enabled &&
      other.linked == linked &&
      other.density == density &&
      other.feather == feather;

  static bool _sameBytes(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(png.length, enabled, linked, density, feather);

  /// Whether its picture says all there is to say of it.
  bool get isPlain => enabled && linked && density == 1 && feather == 0;
}

/// A drawing that hides what is outside it, and how it is used.
class SkinVectorMask {
  const SkinVectorMask(
    this.path, {
    this.enabled = true,
    this.linked = true,
    this.density = 1,
    this.feather = 0,
    this.hides = false,
  });

  /// The drawing, as the studio wrote it.
  final Map<String, Object?> path;
  final bool enabled;
  final bool linked;
  final double density;
  final double feather;

  /// Whether, with nothing drawn yet, all is hidden rather than shown.
  final bool hides;

  Map<String, Object?> _toJson() => {
    "path": path,
    if (!enabled) "enabled": false,
    if (!linked) "linked": false,
    if (density != 1) "density": density,
    if (feather != 0) "feather": feather,
    if (hides) "hides": true,
  };

  static SkinVectorMask? _fromJson(Object? json) =>
      json is! Map<String, Object?>
      ? null
      : SkinVectorMask(
          json["path"]! as Map<String, Object?>,
          enabled: json["enabled"] != false,
          linked: json["linked"] != false,
          density: (json["density"] as num? ?? 1).toDouble(),
          feather: (json["feather"] as num? ?? 0).toDouble(),
          hides: json["hides"] == true,
        );

  @override
  bool operator ==(Object other) =>
      other is SkinVectorMask && jsonEncode(other._toJson()) == _encoded;

  String get _encoded => jsonEncode(_toJson());

  @override
  int get hashCode => _encoded.hashCode;
}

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
    this.style,
    this.clipped = false,
    this.vector,
    this.workPath,
    this.windowArt = false,
  });

  /// Whether the studio writes it, from the art drawn across the windows.
  final bool windowArt;

  /// What the person calls it; empty for one they have not named.
  final String name;
  final Uint8List png;
  final bool visible;

  /// Whether it is kept from being changed.
  final bool locked;

  /// From 0 (clear) to 1.
  final double opacity;

  /// What hides parts of the layer; null for a layer without a mask.
  final SkinMask? mask;

  /// Whether it shows only where the layer under it does.
  final bool clipped;

  /// A drawing that hides what is outside it; null for none.
  final SkinVectorMask? vector;

  /// The picture's work path, kept with its bottom layer.
  final Map<String, Object?>? workPath;

  /// The group the layer is in; null for none. Members are next to each other.
  final SkinLayerGroup? group;

  /// What the layer's pixels are drawn from, as the studio wrote it, for it to
  /// be changed again; null for plain pixels.
  final Map<String, Object?>? art;

  /// The name of how the layer mixes with those under it; null for plainly
  /// over them.
  final String? blend;

  /// The effects drawn on it, as the studio wrote them; null for none.
  final Map<String, Object?>? style;
}

/// A group of layers, hidden and faded together.
class SkinLayerGroup {
  const SkinLayerGroup({
    required this.id,
    required this.name,
    this.visible = true,
    this.opacity = 1,
    this.parent,
    this.mask,
    this.vector,
  });

  /// Tells it apart from the picture's other groups.
  final int id;
  final String name;
  final bool visible;

  /// From 0 (clear) to 1.
  final double opacity;

  /// The group this one is in; null for none.
  final SkinLayerGroup? parent;

  /// What hides parts of the group as a whole; null for none.
  final SkinMask? mask;
  final SkinVectorMask? vector;

  @override
  bool operator ==(Object other) =>
      other is SkinLayerGroup &&
      other.id == id &&
      other.name == name &&
      other.visible == visible &&
      other.opacity == opacity &&
      other.parent == parent &&
      other.mask == mask &&
      other.vector == vector;

  @override
  int get hashCode =>
      Object.hash(id, name, visible, opacity, parent, mask, vector);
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
    this.windowArt = const [],
    this.windowArtToggled = const [],
  });

  final SkinProject project;

  /// The layers of the art drawn across a classic skin's windows, from the
  /// bottom up, and the parts switched from how they start.
  final List<SkinLayer> windowArt;
  final List<String> windowArtToggled;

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
    String picture(Uint8List png) {
      final file = "layers/${at++}.png";
      add(file, png);
      return file;
    }

    Map<String, Object?> maskJson(SkinMask mask) => {
      "file": picture(mask.png),
      if (!mask.enabled) "enabled": false,
      if (!mask.linked) "linked": false,
      if (mask.density != 1) "density": mask.density,
      if (mask.feather != 0) "feather": mask.feather,
    };

    // A group's mask is kept once, however many layers are in it.
    final groupMasks = <SkinMask, Map<String, Object?>>{};
    Map<String, Object?> groupJson(SkinLayerGroup group) => {
      "id": group.id,
      "name": group.name,
      "visible": group.visible,
      "opacity": group.opacity,
      if (group.mask case final mask?)
        "mask": groupMasks.putIfAbsent(mask, () => maskJson(mask)),
      if (group.vector case final vector?) "vector": vector._toJson(),
      if (group.parent case final parent?) "parent": groupJson(parent),
    };

    List<Map<String, Object?>> stackJson(List<SkinLayer> stack) {
      groupMasks.clear();
      return [
        for (final layer in stack)
          () {
            final file = picture(layer.png);
            final mask = layer.mask;
            final group = layer.group;
            return {
              // A mask with nothing to say but its picture is kept as
              // version 1 keeps it.
              if (mask != null)
                "mask": mask.isPlain ? picture(mask.png) : maskJson(mask),
              if (layer.clipped) "clipped": true,
              if (layer.windowArt) "windowArt": true,
              if (layer.vector case final vector?) "vector": vector._toJson(),
              if (layer.workPath != null) "workPath": layer.workPath,
              if (group != null) "group": groupJson(group),
              if (layer.art != null) "art": layer.art,
              if (layer.locked) "locked": true,
              if (layer.blend != null) "blend": layer.blend,
              if (layer.style != null) "style": layer.style,
              "name": layer.name,
              "visible": layer.visible,
              "opacity": layer.opacity,
              "file": file,
            };
          }(),
      ];
    }

    for (final MapEntry(key: path, value: stack) in layers.entries) {
      layered[path] = stackJson(stack);
    }
    add(
      _manifest,
      utf8.encode(
        jsonEncode({
          "format": _format,
          "version": version,
          "kind": project.kind.name,
          "name": project.name,
          "modified": modified,
          "layers": layered,
          if (windowArt.isNotEmpty) "windowArt": stackJson(windowArt),
          if (windowArtToggled.isNotEmpty) "windowArtToggled": windowArtToggled,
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

  /// The first version of the file that holds all of this: an older studio
  /// must refuse a project it would lose something of.
  int get version =>
      windowArt.isNotEmpty ||
          layers.values
              .expand((stack) => stack)
              .any(
                (l) =>
                    l.clipped ||
                    l.mask?.isPlain == false ||
                    l.group?.parent != null ||
                    l.group?.mask != null ||
                    l.vector != null ||
                    l.style != null ||
                    l.group?.vector != null ||
                    l.workPath != null ||
                    l.windowArt ||
                    // A gradient over a soft selection.
                    (l.art?.containsKey("cover") ?? false),
              )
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
      // Version 1 names a mask's picture alone.
      SkinMask? mask(Object? json) => switch (json) {
        final String file => SkinMask(entries[file]!.content),
        final Map<String, Object?> json => SkinMask(
          entries[json["file"]]!.content,
          enabled: json["enabled"] != false,
          linked: json["linked"] != false,
          density: (json["density"] as num? ?? 1).toDouble(),
          feather: (json["feather"] as num? ?? 0).toDouble(),
        ),
        _ => null,
      };
      // Group ids start over in each picture, so each has its own masks.
      SkinLayerGroup? group(Object? json, Map<int, SkinMask?> masks) {
        if (json is! Map<String, Object?>) return null;
        final id = json["id"]! as int;
        return SkinLayerGroup(
          id: id,
          name: json["name"]! as String,
          visible: json["visible"]! as bool,
          opacity: (json["opacity"]! as num).toDouble(),
          mask: masks.putIfAbsent(id, () => mask(json["mask"])),
          parent: group(json["parent"], masks),
          vector: SkinVectorMask._fromJson(json["vector"]),
        );
      }

      List<SkinLayer> stackOf(Object? stack) {
        final groupMasks = <int, SkinMask?>{};
        return [
          for (final layer in (stack! as List).cast<Map<String, Object?>>())
            SkinLayer(
              name: layer["name"]! as String,
              visible: layer["visible"]! as bool,
              locked: layer["locked"] == true,
              opacity: (layer["opacity"]! as num).toDouble(),
              png: entries[layer["file"]]!.content,
              mask: mask(layer["mask"]),
              clipped: layer["clipped"] == true,
              windowArt: layer["windowArt"] == true,
              vector: SkinVectorMask._fromJson(layer["vector"]),
              workPath: layer["workPath"] as Map<String, Object?>?,
              group: group(layer["group"], groupMasks),
              art: layer["art"] as Map<String, Object?>?,
              style: layer["style"] as Map<String, Object?>?,
              blend: layer["blend"] as String?,
            ),
        ];
      }

      return SkinStudioFile(
        SkinProject(
          kind: SkinKind.values.byName(json["kind"]! as String),
          name: json["name"]! as String,
          files: files,
        ),
        layers: {
          for (final MapEntry(key: path, value: stack) in layered.entries)
            path: stackOf(stack),
        },
        windowArt: stackOf(json["windowArt"] ?? const <Object?>[]),
        windowArtToggled: (json["windowArtToggled"] as List? ?? const [])
            .cast<String>(),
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
