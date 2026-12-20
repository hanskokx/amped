import "dart:convert";
import "dart:typed_data";

import "package:archive/archive.dart";

import "skin_files.dart";
import "skin_issue.dart";

/// The two kinds of skin the studio makes.
enum SkinKind {
  /// A set of bitmaps the player lays out itself.
  classic,

  /// XML that lays out windows, with scripts that give them behavior.
  modern,
}

/// Why a skin could not be opened.
enum SkinOpenProblem {
  /// The bytes are not a zip archive (or not a readable one).
  notAnArchive,

  /// The archive holds no file.
  empty,

  /// The archive holds more than the studio takes.
  tooLarge,
}

/// The outcome of opening a skin: a project, or the reason there is none.
sealed class SkinOpen {
  const SkinOpen();
}

class SkinOpened extends SkinOpen {
  const SkinOpened(this.project);

  final SkinProject project;
}

class SkinOpenFailed extends SkinOpen {
  const SkinOpenFailed(this.problem);

  final SkinOpenProblem problem;
}

/// The most files and the most bytes (once unpacked) an archive may hold.
const int maxSkinFiles = 10000;
const int maxSkinBytes = 200 * 1024 * 1024;

/// A skin being made: its kind, its name and its files.
///
/// The files are edited in place and tell their listeners; the project is
/// opened from an archive or a folder (see `amped_skin_project_io.dart`),
/// checked with [validate] and packed with [exportArchive].
class SkinProject {
  SkinProject({required this.kind, required this.name, SkinFiles? files})
    : files = files ?? SkinFiles();

  final SkinKind kind;

  /// The skin's name as the person calls it.
  String name;
  final SkinFiles files;

  /// A skin with nothing in it. A modern one has the `skin.xml` every modern
  /// skin starts from, with its name.
  factory SkinProject.blank(SkinKind kind, String name) {
    final project = SkinProject(kind: kind, name: name);
    if (kind == SkinKind.modern) {
      project.files.writeText("skin.xml", _blankSkinXml(name));
    }
    return project;
  }

  /// Opens the zip [bytes] (a `.wsz` or a `.wal`). A skin with a `skin.xml` is
  /// modern, and its folder is the root, whatever folder it was zipped in;
  /// any other is classic. [fallbackName] names a skin that gives none, as a
  /// file name does, with its suffix cut off.
  static SkinOpen openArchive(Uint8List bytes, {String? fallbackName}) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } on Object {
      return const SkinOpenFailed(SkinOpenProblem.notAnArchive);
    }
    final entries = archive.files.where((f) => f.isFile).toList();
    if (entries.isEmpty) {
      // The decoder gives an empty archive for bytes that are no zip at all;
      // a real zip starts with `PK`.
      final zip = bytes.length >= 2 && bytes[0] == 0x50 && bytes[1] == 0x4B;
      return SkinOpenFailed(
        zip ? SkinOpenProblem.empty : SkinOpenProblem.notAnArchive,
      );
    }
    if (entries.length > maxSkinFiles) {
      return const SkinOpenFailed(SkinOpenProblem.tooLarge);
    }
    var total = 0;
    for (final entry in entries) {
      total += entry.size;
    }
    if (total > maxSkinBytes) {
      return const SkinOpenFailed(SkinOpenProblem.tooLarge);
    }
    final files = <String, List<int>>{};
    for (final entry in entries) {
      files[entry.name] = entry.content;
    }
    return SkinOpened(SkinProject.fromFiles(files, fallbackName: fallbackName));
  }

  /// A project from [files] (paths to bytes), told apart and named as
  /// [openArchive] does.
  factory SkinProject.fromFiles(
    Map<String, List<int>> files, {
    String? fallbackName,
  }) {
    final root = _modernRoot(files.keys);
    final kept = SkinFiles();
    for (final entry in files.entries) {
      var path = entry.key.replaceAll("\\", "/");
      if (root != null) {
        if (!path.toLowerCase().startsWith(root.toLowerCase())) continue;
        path = path.substring(root.length);
      }
      if (SkinFiles.normalize(path) == null) continue;
      kept.write(path, entry.value);
    }
    final kind = root == null ? SkinKind.classic : SkinKind.modern;
    var name = kind == SkinKind.modern ? _skinInfoName(kept) : null;
    name ??= _stripSuffix(fallbackName) ?? "Untitled";
    return SkinProject(kind: kind, name: name, files: kept);
  }

  /// The folder (with its trailing `/`, or empty) of the shallowest
  /// `skin.xml` among [paths], or null when there is none.
  static String? _modernRoot(Iterable<String> paths) {
    String? best;
    for (final raw in paths) {
      final path = raw.replaceAll("\\", "/");
      final lower = path.toLowerCase();
      if (lower != "skin.xml" && !lower.endsWith("/skin.xml")) continue;
      final folder = path.substring(0, path.length - "skin.xml".length);
      if (best == null || folder.length < best.length) best = folder;
    }
    return best;
  }

  static String? _skinInfoName(SkinFiles files) {
    final text = files.readText("skin.xml");
    if (text == null) return null;
    final match = RegExp(
      r"<name>\s*([^<]*?)\s*</name>",
      caseSensitive: false,
    ).firstMatch(text);
    final name = match?[1];
    return name == null || name.isEmpty ? null : name;
  }

  static String? _stripSuffix(String? fileName) {
    if (fileName == null || fileName.isEmpty) return null;
    final base = fileName.replaceAll("\\", "/").split("/").last;
    final cut = base.lastIndexOf(".");
    final name = cut > 0 ? base.substring(0, cut) : base;
    return name.isEmpty ? null : name;
  }

  static String _blankSkinXml(String name) {
    final escaped = const HtmlEscape(HtmlEscapeMode.element).convert(name);
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '<WasabiXML version="1.0">\n'
        "  <skininfo>\n"
        "    <version>1.0</version>\n"
        "    <name>$escaped</name>\n"
        "  </skininfo>\n"
        "</WasabiXML>\n";
  }

  /// The suffix the skin is packed under: `.wsz` for a classic skin, `.wal`
  /// for a modern one.
  String get archiveSuffix => kind == SkinKind.classic ? ".wsz" : ".wal";

  /// The project as a zip archive, the files at its root.
  ///
  /// Files are written in path order and with one fixed time, so the same
  /// project always gives the same bytes. [includeScriptSources] false leaves
  /// out the `.m` sources of a modern skin and keeps the compiled `.maki`.
  Uint8List exportArchive({bool includeScriptSources = true}) {
    final archive = Archive();
    for (final path in files.paths) {
      if (!includeScriptSources &&
          kind == SkinKind.modern &&
          path.toLowerCase().endsWith(".m")) {
        continue;
      }
      archive.add(
        ArchiveFile.bytes(path, files.read(path)!)..lastModTime = _fixedTime,
      );
    }
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  /// 2000-01-01, in seconds since the epoch.
  static const int _fixedTime = 946684800;

  /// The problems of the project, errors first.
  List<SkinIssue> validate() =>
      (kind == SkinKind.classic ? _validateClassic() : _validateModern())
        ..sort((a, b) => a.severity.index.compareTo(b.severity.index));

  // --- Classic -----------------------------------------------------------

  /// The bitmaps a classic player reads, by name without the suffix.
  static const Set<String> classicBitmaps = {
    "main",
    "titlebar",
    "cbuttons",
    "shufrep",
    "volume",
    "balance",
    "monoster",
    "posbar",
    "playpaus",
    "numbers",
    "nums_ex",
    "text",
    "eqmain",
    "eq_ex",
    "pledit",
    "mb",
    "avs",
    "video",
    "gen",
    "genex",
  };

  static const Set<String> _imageSuffixes = {".bmp", ".png", ".jpg", ".jpeg"};

  List<SkinIssue> _validateClassic() {
    final issues = <SkinIssue>[];
    if (files.length == 0) {
      issues.add(
        const SkinIssue(SkinIssueSeverity.warning, SkinIssueCode.emptySkin, ""),
      );
    }
    for (final path in files.paths) {
      final name = path.toLowerCase();
      final cut = name.lastIndexOf(".");
      if (cut < 0 || name.contains("/")) continue;
      if (!_imageSuffixes.contains(name.substring(cut))) continue;
      if (!classicBitmaps.contains(name.substring(0, cut))) {
        issues.add(
          SkinIssue(
            SkinIssueSeverity.warning,
            SkinIssueCode.unrecognizedFile,
            path,
          ),
        );
      }
    }
    return issues;
  }

  // --- Modern ------------------------------------------------------------

  /// The tags whose `file` must exist for the skin to load; any other tag's
  /// missing file (a font the system may have) is only a warning.
  static const Set<String> _mustExist = {
    "include",
    "bitmap",
    "script",
    "cursor",
    "color-theme",
    "colorthemes",
  };

  static final RegExp _reference = RegExp(
    r'<([A-Za-z_][\w:.-]*)\b[^>]*?\b(?:file|filename)\s*=\s*"([^"]*)"',
    dotAll: true,
  );

  List<SkinIssue> _validateModern() {
    final issues = <SkinIssue>[];
    if (!files.exists("skin.xml")) {
      issues.add(
        const SkinIssue(
          SkinIssueSeverity.error,
          SkinIssueCode.noSkinXml,
          "skin.xml",
        ),
      );
    }
    for (final path in files.paths) {
      final lower = path.toLowerCase();
      if (lower.endsWith(".xml")) {
        _checkReferences(path, issues);
      } else if (lower.endsWith(".m")) {
        final compiled = "${path.substring(0, path.length - 2)}.maki";
        if (!files.exists(compiled)) {
          issues.add(
            SkinIssue(
              SkinIssueSeverity.warning,
              SkinIssueCode.scriptNotCompiled,
              path,
              subject: compiled,
            ),
          );
        }
      }
    }
    return issues;
  }

  void _checkReferences(String xmlPath, List<SkinIssue> issues) {
    final text = files.readText(xmlPath);
    if (text == null) return;
    final folder = xmlPath.contains("/")
        ? xmlPath.substring(0, xmlPath.lastIndexOf("/") + 1)
        : "";
    for (final match in _reference.allMatches(text)) {
      final target = match[2]!.trim();
      if (target.isEmpty ||
          target.contains("://") ||
          target.contains("@") ||
          target.contains(r"$") ||
          target.contains("%") ||
          target.contains("*")) {
        continue;
      }
      // A file is looked for beside the XML that names it, then from the
      // skin's root.
      if (files.exists("$folder$target") || files.exists(target)) continue;
      final line = "\n".allMatches(text.substring(0, match.start)).length + 1;
      final tag = match[1]!.toLowerCase();
      issues.add(
        SkinIssue(
          _mustExist.contains(tag)
              ? SkinIssueSeverity.error
              : SkinIssueSeverity.warning,
          SkinIssueCode.missingReference,
          xmlPath,
          line: line,
          subject: target,
        ),
      );
    }
  }
}
