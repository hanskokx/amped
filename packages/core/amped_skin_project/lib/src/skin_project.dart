import "dart:convert";
import "dart:typed_data";

import "package:amped_maki/amped_maki_core.dart";
import "package:archive/archive.dart";
import "package:crypto/crypto.dart";

import "classic_sheets.dart";
import "image_size.dart";
import "skin_files.dart";
import "skin_issue.dart";
import "skin_usage.dart";
import "skin_xml_service.dart";
import "starter/classic_starter.dart";
import "xml_check.dart";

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

  // A file's bytes are copied when written and never changed, so one hashed
  // once stays hashed, and a change costs only the file it was made to.
  static final Expando<List<int>> _hashes = Expando();

  /// Tells one state of the skin's files from another: their paths and bytes,
  /// not their times.
  String get fingerprint {
    final all = BytesBuilder(copy: false);
    // Each part after its length, so that no two sets of files run together.
    void add(List<int> part) => all
      ..add(utf8.encode("${part.length}:"))
      ..add(part);
    for (final path in files.paths) {
      add(utf8.encode(path));
      final bytes = files.read(path)!;
      add(_hashes[bytes] ??= sha1.convert(bytes).bytes);
    }
    return sha1.convert(all.takeBytes()).toString();
  }

  /// A skin to start from. A modern one has the `skin.xml` every modern skin
  /// starts from, with its name; a classic one has a plain picture for every
  /// bitmap the player draws, ready to be drawn over.
  factory SkinProject.blank(SkinKind kind, String name) {
    final project = SkinProject(kind: kind, name: name);
    if (kind == SkinKind.modern) {
      project.files.writeText("skin.xml", _blankSkinXml(name));
    } else {
      for (final MapEntry(:key, :value) in classicStarterFiles().entries) {
        project.files.write(key, value);
      }
    }
    return project;
  }

  /// A new modern skin [name] that starts as a copy of the skin in the archive
  /// [bytes], with everything it has to build on.
  factory SkinProject.startingFrom(Uint8List bytes, String name) {
    final opened = openArchive(bytes);
    if (opened is! SkinOpened || opened.project.kind != SkinKind.modern) {
      throw ArgumentError.value(bytes, "bytes", "Not a modern skin");
    }
    final files = opened.project.files;
    final escaped = const HtmlEscape(HtmlEscapeMode.element).convert(name);
    files.writeText(
      "skin.xml",
      files
          .readText("skin.xml")!
          .replaceFirstMapped(
            RegExp(r"(<skininfo\b[\s\S]*?<name>)[^<]*(</name>)"),
            (m) => "${m[1]}$escaped${m[2]}",
          ),
    );
    return SkinProject(kind: SkinKind.modern, name: name, files: files);
  }

  /// A copy of the project whose `skin.xml` loads the compiled script [maki],
  /// for running it; the project itself where an XML file already names it.
  SkinProject loading(String maki) {
    final name = maki.split("/").last.toLowerCase();
    final named = RegExp(
      "file\\s*=\\s*[\"'](?:[^\"']*[/\\\\])?${RegExp.escape(name)}[\"']",
      caseSensitive: false,
    );
    for (final path in files.paths) {
      if (path.toLowerCase().endsWith(".xml") &&
          named.hasMatch(files.readText(path) ?? "")) {
        return this;
      }
    }
    final copy = SkinProject.fromFiles({
      for (final path in files.paths) path: files.read(path)!,
    }, fallbackName: this.name);
    final xml = copy.files.readText("skin.xml") ?? "";
    final end = xml.lastIndexOf("</");
    if (end >= 0) {
      copy.files.writeText(
        "skin.xml",
        '${xml.substring(0, end)}<script file="$maki"/>\n${xml.substring(end)}',
      );
    }
    return copy;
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
    final times = <String, DateTime>{};
    for (final entry in entries) {
      files[entry.name] = entry.content;
      times[entry.name] = entry.lastModDateTime;
    }
    return SkinOpened(
      SkinProject.fromFiles(files, fallbackName: fallbackName, modified: times),
    );
  }

  /// A project from [files] (paths to bytes), told apart and named as
  /// [openArchive] does. [modified] gives the files' times, by the same
  /// paths.
  factory SkinProject.fromFiles(
    Map<String, List<int>> files, {
    String? fallbackName,
    Map<String, DateTime> modified = const {},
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
      // A file of unknown age is the oldest there is.
      kept.write(
        path,
        entry.value,
        modified: modified[entry.key] ?? DateTime.fromMillisecondsSinceEpoch(0),
      );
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
  /// [onlyUsed] leaves out the images and fonts of [unusedFiles], and takes
  /// the declarations of those fonts out of the XML.
  Uint8List exportArchive({
    bool includeScriptSources = true,
    bool onlyUsed = false,
  }) {
    final usage = onlyUsed ? _usage() : null;
    final unused = {...?usage?.unused};
    final archive = Archive();
    final stale = _staleBinaries();
    for (final path in files.paths) {
      if (!includeScriptSources &&
          kind == SkinKind.modern &&
          path.toLowerCase().endsWith(".m")) {
        continue;
      }
      if (unused.contains(path)) continue;
      // A binary that is behind its source stays behind it in the archive,
      // so the skin is still known to be out of date when opened again.
      final time = stale.contains(path) ? _fixedTime - 2 : _fixedTime;
      archive.add(
        ArchiveFile.bytes(path, usage?.rewritten[path] ?? files.read(path)!)
          ..lastModTime = time,
      );
    }
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  /// The images and fonts of the project that the skin does not use.
  List<String> unusedFiles() => _usage().unused;

  SkinUsage _usage() => kind == SkinKind.classic
      ? classicSkinUsage(files)
      : modernSkinUsage(files);

  /// 2000-01-01, in seconds since the epoch.
  static const int _fixedTime = 946684800;

  /// The problems of the project, errors first.
  ///
  /// An error means the skin should not be exported as it is.
  List<SkinIssue> validate() {
    final issues = kind == SkinKind.classic
        ? _validateClassic()
        : _validateModern();
    final errors = <SkinIssue>[];
    final warnings = <SkinIssue>[];
    for (final issue in issues) {
      (issue.severity == SkinIssueSeverity.error ? errors : warnings).add(
        issue,
      );
    }
    return [...errors, ...warnings];
  }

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
    // The Album Art window's picture for what has no cover.
    "notfound",
  };

  // In the order the loader looks for them.
  static const Set<String> _imageSuffixes = {
    ".bmp",
    ".png",
    ".jpg",
    ".jpeg",
    ".gif",
  };

  List<SkinIssue> _validateClassic() {
    final issues = <SkinIssue>[];
    if (name.trim().isEmpty) {
      issues.add(
        const SkinIssue(SkinIssueSeverity.error, SkinIssueCode.missingName, ""),
      );
    }
    for (final sheet in classicSheets) {
      _checkSheet(sheet, issues);
    }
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

  // The player takes the first of the suffixes there is a file for.
  void _checkSheet(ClassicSheet sheet, List<SkinIssue> issues) {
    final path = _imageSuffixes
        .map((suffix) => files.resolve("${sheet.name}$suffix"))
        .nonNulls
        .firstOrNull;
    if (path == null) return;
    final size = imageSizeOf(files.read(path)!);
    if (size == null) {
      issues.add(
        SkinIssue(
          SkinIssueSeverity.error,
          SkinIssueCode.unreadableImage,
          path,
        ),
      );
      return;
    }
    final (width, height) = size;
    if (width >= sheet.width && height >= sheet.height) return;
    final tooSmall = width < sheet.minWidth || height < sheet.minHeight;
    issues.add(
      SkinIssue(
        tooSmall ? SkinIssueSeverity.error : SkinIssueSeverity.warning,
        tooSmall ? SkinIssueCode.sheetTooSmall : SkinIssueCode.sheetIncomplete,
        path,
        subject: sheet.size,
        found: "${width}x$height",
      ),
    );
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
    if (files.exists("skin.xml") && _skinInfoName(files) == null) {
      issues.add(
        const SkinIssue(
          SkinIssueSeverity.error,
          SkinIssueCode.missingName,
          "skin.xml",
        ),
      );
    }
    // Read once: telling which sources are scripts reads them all.
    final sources = _scriptSources();
    final scripts = _scriptsIn(sources);
    _checkScripts(sources, scripts, issues);
    for (final path in files.paths) {
      final lower = path.toLowerCase();
      if (lower.endsWith(".xml")) {
        _checkMarkup(path, issues);
        _checkReferences(path, issues);
      } else if (lower.endsWith(".m") && scripts.contains(path)) {
        final compiled = _binaryOf(path);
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

  static String _binaryOf(String source) =>
      "${source.substring(0, source.length - 2)}.maki";

  static final RegExp _include = RegExp(
    r'^[ \t]*#include[ \t]+["<]([^">]+)[">]',
    multiLine: true,
  );

  MakiMemorySources _scriptSources() => MakiMemorySources({
    for (final path in files.paths)
      if (path.toLowerCase().endsWith(".m") ||
          path.toLowerCase().endsWith(".mi"))
        path: files.readText(path)!,
  });

  // The files of the project that [source] includes, however deep.
  Set<String> _includesOf(String source, MakiMemorySources sources) {
    final found = <String>{};
    final queue = [source];
    while (queue.isNotEmpty) {
      final from = queue.removeLast();
      final text = sources.read(from) ?? "";
      for (final match in _include.allMatches(text)) {
        final name = match[1]!;
        final path = [
          sources.join(sources.parent(from), name),
          for (final base in sources.enclosingBases(from, name))
            sources.join(base, name),
          name,
        ].map(files.resolve).nonNulls.firstOrNull;
        if (path != null && found.add(path)) queue.add(path);
      }
    }
    return found;
  }

  /// The script sources that are compiled to a `.maki` of their own: every
  /// `.m` but those that only other scripts include.
  List<String> get scripts => _scriptsIn(_scriptSources());

  List<String> _scriptsIn(MakiMemorySources sources) {
    final included = {
      for (final path in sources.paths) ..._includesOf(path, sources),
    };
    return [
      for (final path in files.paths)
        if (path.toLowerCase().endsWith(".m") &&
            (!included.contains(path) || files.exists(_binaryOf(path))))
          path,
    ];
  }

  // Whether the script or a file of the project it includes was written after
  // its binary.
  bool _isStale(String source, MakiMemorySources sources) {
    final built = files.modified(_binaryOf(source));
    if (built == null) return false;
    return [source, ..._includesOf(source, sources)].any((path) {
      final written = files.modified(path);
      return written != null && written.isAfter(built);
    });
  }

  Set<String> _staleBinaries() {
    if (kind != SkinKind.modern) return const {};
    final sources = _scriptSources();
    return {
      for (final path in _scriptsIn(sources))
        if (_isStale(path, sources)) files.resolve(_binaryOf(path))!,
    };
  }

  void _checkScripts(
    MakiMemorySources sources,
    List<String> scripts,
    List<SkinIssue> issues,
  ) {
    for (final path in scripts) {
      final result = analyzeMaki(sources, path);
      for (final d in result.diagnostics) {
        final error = d.severity == MakiSeverity.error;
        issues.add(
          SkinIssue(
            error ? SkinIssueSeverity.error : SkinIssueSeverity.warning,
            error ? SkinIssueCode.scriptError : SkinIssueCode.scriptWarning,
            d.path ?? path,
            line: d.line,
            column: d.column,
            subject: d.message,
          ),
        );
      }
      if (result.binary != null && _isStale(path, sources)) {
        issues.add(
          SkinIssue(
            SkinIssueSeverity.error,
            SkinIssueCode.scriptOutOfDate,
            path,
            subject: _binaryOf(path),
          ),
        );
      }
    }
  }

  void _checkMarkup(String xmlPath, List<SkinIssue> issues) {
    final read = files.readText(xmlPath);
    if (read == null) return;
    final oneRoot = xmlPath.toLowerCase() == "skin.xml";
    for (final fault in checkXml(read, oneRoot: oneRoot)) {
      issues.add(
        SkinIssue(
          SkinIssueSeverity.error,
          switch (fault.kind) {
            XmlFaultKind.declarationNotFirst =>
              SkinIssueCode.xmlDeclarationNotFirst,
            XmlFaultKind.secondRoot => SkinIssueCode.xmlSecondRoot,
            XmlFaultKind.unclosed => SkinIssueCode.xmlUnclosed,
            XmlFaultKind.unopened => SkinIssueCode.xmlUnopened,
            XmlFaultKind.unterminated => SkinIssueCode.xmlUnterminated,
          },
          xmlPath,
          line: fault.line,
          column: fault.column,
          subject: fault.name,
        ),
      );
    }
  }

  void _checkReferences(String xmlPath, List<SkinIssue> issues) {
    final read = files.readText(xmlPath);
    if (read == null) return;
    for (final missing in skinXmlMissingFiles(files, xmlPath, read)) {
      issues.add(
        SkinIssue(
          _mustExist.contains(missing.tag)
              ? SkinIssueSeverity.error
              : SkinIssueSeverity.warning,
          SkinIssueCode.missingReference,
          xmlPath,
          line: missing.line,
          subject: missing.file,
        ),
      );
    }
  }
}
