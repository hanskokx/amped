import "dart:convert";
import "dart:typed_data";

import "classic_layout.dart";
import "classic_sprites.dart";
import "skin_files.dart";
import "skin_project.dart";

/// Why a skin could not be converted, without words: the studio words each
/// one in the user's language.
enum ConversionBlockerCode {
  /// The project is not of the kind the conversion starts from.
  wrongKind,

  /// A modern skin has no `skin.xml`.
  noSkinXml,

  /// The skin has a script (a `script` element, or a `.m` or `.maki` file).
  scriptsPresent,

  /// An XML file is not there, or an include names a file that is not.
  missingFile,

  /// An XML element no classic window has (`group`, `text`, `vis`, ...).
  unsupportedElement,

  /// An element has an attribute a classic window cannot express.
  unsupportedAttribute,

  /// A container that is none of the classic windows.
  unknownWindow,

  /// Two containers for one classic window.
  duplicateWindow,

  /// The skin has no main window.
  missingMainWindow,

  /// A window has a layout other than the one classic layout.
  extraLayout,

  /// A window is not the classic size.
  wrongWindowSize,

  /// A `bitmap` that is not one of the classic sprites.
  unknownBitmap,

  /// A classic sprite defined at another place, size or bitmap than the
  /// classic one.
  bitmapMismatch,

  /// Two bitmaps files for one classic bitmap (a `.bmp` and a `.png`).
  ambiguousSheet,

  /// An element the classic window does not have.
  unexpectedElement,

  /// An element the classic window has, but with another place, size,
  /// picture or action.
  elementMismatch,

  /// An element the classic window has and the layout leaves out.
  missingElement,
}

/// One reason a conversion is refused.
class ConversionBlocker {
  const ConversionBlocker(this.code, this.path, {this.subject});

  final ConversionBlockerCode code;

  /// The file the reason is in or about.
  final String path;

  /// What it names: an element or bitmap id, a tag, an attribute.
  final String? subject;

  @override
  String toString() => "$code $path${subject == null ? "" : " ($subject)"}";
}

/// Whether a modern skin is a pure re-skin of the classic windows.
sealed class ClassicEligibility {
  const ClassicEligibility();
}

/// The skin lays out the classic windows with the classic sprites and
/// nothing else, so it can become a classic skin.
class ClassicEligible extends ClassicEligibility {
  const ClassicEligible();
}

/// The skin cannot become a classic skin, for each of these reasons.
class ClassicIneligible extends ClassicEligibility {
  const ClassicIneligible(this.blockers);

  final List<ConversionBlocker> blockers;
}

/// What a conversion did to a file or part of the skin.
enum ConversionAction {
  /// It is in the new skin as it was.
  kept,

  /// It is not in the new skin.
  dropped,

  /// It is in the new skin and was not in the old one.
  generated,
}

/// What a [ConversionEntry] is about.
enum ConversionSubject {
  /// A classic bitmap, or the file of a bitmap sheet.
  sheet,

  /// Any other file (a text file, a cursor, a region).
  file,

  /// A script.
  script,

  /// The skin's main XML file.
  skinXml,

  /// The XML file that defines the sprites as bitmaps.
  bitmapDefinitions,

  /// A window's layout, as XML.
  window,
}

/// One line of a [ConversionReport].
class ConversionEntry {
  const ConversionEntry(this.action, this.subject, this.path, {this.count});

  final ConversionAction action;
  final ConversionSubject subject;

  /// The file, or for a window its container id.
  final String path;

  /// How many things there are in it (bitmaps defined, elements laid out).
  final int? count;

  @override
  String toString() => "$action $subject $path";
}

/// What a conversion kept, dropped and generated.
class ConversionReport {
  const ConversionReport(this.entries);

  final List<ConversionEntry> entries;

  List<ConversionEntry> get kept => _of(ConversionAction.kept);
  List<ConversionEntry> get dropped => _of(ConversionAction.dropped);
  List<ConversionEntry> get generated => _of(ConversionAction.generated);

  List<ConversionEntry> _of(ConversionAction action) => [
    for (final entry in entries)
      if (entry.action == action) entry,
  ];
}

/// The outcome of a conversion: a new project and what was done to make it,
/// or the reasons there is none.
sealed class ConversionResult {
  const ConversionResult();
}

class ConversionDone extends ConversionResult {
  const ConversionDone(this.project, this.report);

  final SkinProject project;
  final ConversionReport report;
}

class ConversionRefused extends ConversionResult {
  const ConversionRefused(this.blockers);

  final List<ConversionBlocker> blockers;
}

/// The folder a converted skin keeps the classic files in.
const String classicFolder = "classic";

/// Turns a skin of one kind into one of the other.
extension SkinConversion on SkinProject {
  /// A modern skin that shows this classic skin: its bitmaps, a layout for
  /// each window and the buttons and sliders laid over them. It has no
  /// script; every classic file is kept in the folder `classic`. Always
  /// works for a classic project.
  ConversionResult toModern() {
    if (kind != SkinKind.classic) {
      return ConversionRefused([
        ConversionBlocker(ConversionBlockerCode.wrongKind, name),
      ]);
    }
    return _ToModern(this).run();
  }

  /// Whether this modern skin can become a classic skin: it must be a pure
  /// re-skin of the classic windows (see [ClassicEligibility]).
  ClassicEligibility classicEligibility() {
    final blockers = _Eligibility(this).check();
    return blockers.isEmpty
        ? const ClassicEligible()
        : ClassicIneligible(blockers);
  }

  /// This modern skin as a classic one, when [classicEligibility] says it
  /// can be; else the reasons it cannot.
  ConversionResult toClassic() {
    final blockers = _Eligibility(this).check();
    if (blockers.isNotEmpty) return ConversionRefused(blockers);
    return _toClassicFiles(this);
  }
}

/// The path of the classic bitmap [stem] in [files] (a file at the root),
/// or null.
String? classicSheetPath(SkinFiles files, String stem) {
  for (final suffix in classicImageSuffixes) {
    final path = files.resolve("$stem$suffix");
    if (path != null) return path;
  }
  return null;
}

String _stemOf(String path) {
  final base = path.split("/").last;
  final cut = base.lastIndexOf(".");
  return (cut < 0 ? base : base.substring(0, cut)).toLowerCase();
}

bool _isSheetName(String path) {
  final lower = path.toLowerCase();
  if (lower.contains("/")) return false;
  final cut = lower.lastIndexOf(".");
  return cut > 0 &&
      classicImageSuffixes.contains(lower.substring(cut)) &&
      SkinProject.classicBitmaps.contains(lower.substring(0, cut));
}

const HtmlEscape _escape = HtmlEscape(HtmlEscapeMode.attribute);

// --- Classic to modern ---------------------------------------------------

class _ToModern {
  _ToModern(this.source);

  final SkinProject source;

  ConversionResult run() {
    final files = SkinFiles();
    final entries = <ConversionEntry>[];
    // The classic stem to the path of its bitmap in the new skin.
    final sheets = <String, String>{};

    for (final path in source.files.paths) {
      final bytes = source.files.read(path)!;
      files.write("$classicFolder/$path", bytes);
      final sheet = _isSheetName(path);
      if (sheet) sheets[_stemOf(path)] = "$classicFolder/$path";
      entries.add(
        ConversionEntry(
          ConversionAction.kept,
          sheet ? ConversionSubject.sheet : ConversionSubject.file,
          path,
        ),
      );
    }

    final bitmaps = StringBuffer();
    var bitmapCount = 0;
    for (final sprite in classicSprites) {
      final file = sheets[sprite.sheet];
      if (file == null) continue;
      bitmapCount++;
      bitmaps.writeln(
        '<bitmap id="${sprite.bitmapId}" file="${_escape.convert(file)}" '
        'x="${sprite.x}" y="${sprite.y}" w="${sprite.w}" h="${sprite.h}"/>',
      );
    }
    files.writeText("xml/bitmaps.xml", bitmaps.toString());
    entries.add(
      ConversionEntry(
        ConversionAction.generated,
        ConversionSubject.bitmapDefinitions,
        "xml/bitmaps.xml",
        count: bitmapCount,
      ),
    );

    final includes = <String>["xml/bitmaps.xml"];
    for (final window in ClassicWindow.values) {
      final required = switch (window) {
        ClassicWindow.main => true,
        ClassicWindow.eq => sheets.containsKey("eqmain"),
        ClassicWindow.playlist => sheets.containsKey("pledit"),
      };
      if (!required) continue;
      final path = "xml/${window.container}.xml";
      final count = _writeWindow(files, path, window, sheets);
      includes.add(path);
      entries.add(
        ConversionEntry(
          ConversionAction.generated,
          ConversionSubject.window,
          window.container,
          count: count,
        ),
      );
    }

    final xml = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..writeln('<WasabiXML version="1.0">')
      ..writeln("  <skininfo>")
      ..writeln("    <version>1.0</version>")
      ..writeln(
        "    <name>${const HtmlEscape(HtmlEscapeMode.element).convert(source.name)}</name>",
      )
      ..writeln("  </skininfo>");
    for (final include in includes) {
      xml.writeln('  <include file="$include"/>');
    }
    xml.writeln("</WasabiXML>");
    files.writeText("skin.xml", xml.toString());
    entries.add(
      const ConversionEntry(
        ConversionAction.generated,
        ConversionSubject.skinXml,
        "skin.xml",
      ),
    );

    return ConversionDone(
      SkinProject(kind: SkinKind.modern, name: source.name, files: files),
      ConversionReport(entries),
    );
  }

  int _writeWindow(
    SkinFiles files,
    String path,
    ClassicWindow window,
    Map<String, String> sheets,
  ) {
    final xml = StringBuffer()
      ..writeln('<container id="${window.container}">')
      ..writeln(
        '  <layout id="${ClassicWindow.layoutId}" '
        'w="${window.width}" h="${window.height}">',
      );
    var count = 0;
    for (final element in window.elements) {
      final present = element.sprites.every(
        (id) => sheets.containsKey(classicSprite(id)!.sheet),
      );
      if (!present) continue;
      count++;
      xml.write('    <${element.kind.tag} id="${element.id}"');
      for (final entry in element.attributes.entries) {
        xml.write(
          ' ${_attributeName(entry.key)}="${_escape.convert(entry.value)}"',
        );
      }
      xml.writeln("/>");
    }
    xml
      ..writeln("  </layout>")
      ..writeln("</container>");
    files.writeText(path, xml.toString());
    return count;
  }

  /// The camel-cased spelling of a lower-cased attribute the XML uses.
  static String _attributeName(String lower) => switch (lower) {
    "downimage" => "downImage",
    "activeimage" => "activeImage",
    "downthumb" => "downThumb",
    _ => lower,
  };
}

// --- Modern to classic ---------------------------------------------------

/// The classic files of an eligible [project]: the bitmaps its XML names and
/// every file in the folder `classic`.
ConversionResult _toClassicFiles(SkinProject project) {
  final files = SkinFiles();
  final entries = <ConversionEntry>[];
  final taken = <String>{};
  final blockers = <ConversionBlocker>[];

  void keep(String from, String to, ConversionSubject subject) {
    final bytes = project.files.read(from)!;
    final existing = files.read(to);
    if (existing != null) {
      if (_same(existing, bytes)) return;
      blockers.add(
        ConversionBlocker(
          ConversionBlockerCode.ambiguousSheet,
          from,
          subject: to,
        ),
      );
      return;
    }
    files.write(to, bytes);
    taken.add(project.files.resolve(from)!.toLowerCase());
    entries.add(ConversionEntry(ConversionAction.kept, subject, to));
  }

  for (final path in project.files.paths) {
    final lower = path.toLowerCase();
    if (lower.startsWith("$classicFolder/")) {
      final inside = path.substring(classicFolder.length + 1);
      keep(
        path,
        inside,
        _isSheetName(inside) ? ConversionSubject.sheet : ConversionSubject.file,
      );
    }
  }
  // Bitmaps the XML names from elsewhere (a hand-made skin).
  for (final reference in _Eligibility(project).sheetFiles()) {
    if (taken.contains(reference.toLowerCase())) continue;
    keep(reference, reference.split("/").last, ConversionSubject.sheet);
  }
  if (blockers.isNotEmpty) return ConversionRefused(blockers);

  for (final path in project.files.paths) {
    if (taken.contains(path.toLowerCase())) continue;
    final lower = path.toLowerCase();
    entries.add(
      ConversionEntry(
        ConversionAction.dropped,
        lower.endsWith(".xml")
            ? (lower == "skin.xml"
                  ? ConversionSubject.skinXml
                  : ConversionSubject.window)
            : ConversionSubject.file,
        path,
      ),
    );
  }

  return ConversionDone(
    SkinProject(kind: SkinKind.classic, name: project.name, files: files),
    ConversionReport(entries),
  );
}

bool _same(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

// --- Eligibility ---------------------------------------------------------

class _Tag {
  _Tag(this.name, this.attributes, this.path);

  final String name;
  final Map<String, String> attributes;
  final String path;

  String? operator [](String key) => attributes[key];
}

class _Eligibility {
  _Eligibility(this.project);

  final SkinProject project;
  final List<ConversionBlocker> _blockers = [];

  // The bitmaps by lower-cased id.
  final Map<String, _Tag> _bitmaps = {};

  // Container id to its tag and its layouts' tags with their elements.
  final List<_Container> _containers = [];
  _Container? _container;
  _Layout? _layout;

  static final RegExp _comment = RegExp(r"<!--.*?-->", dotAll: true);
  static final RegExp _tag = RegExp(
    r"""<(/?)([A-Za-z_][\w:.-]*)((?:"[^"]*"|'[^']*'|[^>"'])*?)(/?)>""",
    dotAll: true,
  );
  static final RegExp _attribute = RegExp(
    r"""([A-Za-z_][\w:.-]*)\s*=\s*(?:"([^"]*)"|'([^']*)')""",
  );

  static const Set<String> _elementTags = {
    "layer",
    "button",
    "togglebutton",
    "slider",
  };
  static const Set<String> _bitmapAttributes = {
    "id",
    "file",
    "x",
    "y",
    "w",
    "h",
  };

  List<ConversionBlocker> check() {
    if (project.kind != SkinKind.modern) {
      return [ConversionBlocker(ConversionBlockerCode.wrongKind, project.name)];
    }
    if (!project.files.exists("skin.xml")) {
      return [
        const ConversionBlocker(ConversionBlockerCode.noSkinXml, "skin.xml"),
      ];
    }
    for (final path in project.files.paths) {
      final lower = path.toLowerCase();
      if (lower.endsWith(".m") || lower.endsWith(".maki")) {
        _blockers.add(
          ConversionBlocker(ConversionBlockerCode.scriptsPresent, path),
        );
      }
    }
    _read("skin.xml", const []);
    _checkBitmaps();
    _checkWindows();
    return _blockers;
  }

  /// The files the bitmap elements name, resolved; for the converter.
  List<String> sheetFiles() {
    final saved = [..._blockers];
    _read("skin.xml", const []);
    final found = <String>{};
    for (final bitmap in _bitmaps.values) {
      final file = _resolve(bitmap["file"] ?? "", bitmap.path);
      if (file != null && _isSheetName(file.split("/").last)) found.add(file);
    }
    _blockers
      ..clear()
      ..addAll(saved);
    return found.toList()..sort();
  }

  void _read(String path, List<String> stack) {
    final text = project.files.readText(path);
    if (text == null || stack.length > 8) {
      _blockers.add(ConversionBlocker(ConversionBlockerCode.missingFile, path));
      return;
    }
    final here = [...stack, path.toLowerCase()];
    final open = <String>[];
    for (final match in _tag.allMatches(text.replaceAll(_comment, ""))) {
      final closing = match[1] == "/";
      final name = match[2]!.toLowerCase();
      final self = match[4] == "/";
      if (closing) {
        final at = open.lastIndexOf(name);
        if (at >= 0) open.removeRange(at, open.length);
        if (name == "layout") _layout = null;
        if (name == "container") _container = null;
        continue;
      }
      final attributes = <String, String>{
        for (final a in _attribute.allMatches(match[3]!))
          a[1]!.toLowerCase(): a[2] ?? a[3]!,
      };
      final tag = _Tag(name, attributes, path);
      if (!open.contains("skininfo")) _open(tag, here);
      if (!self) open.add(name);
      if (self) {
        if (name == "layout") _layout = null;
        if (name == "container") _container = null;
      }
    }
  }

  void _open(_Tag tag, List<String> stack) {
    switch (tag.name) {
      case "wasabixml" || "skininfo":
        return;
      case "include":
        final target = _resolve(tag["file"] ?? "", tag.path);
        if (target == null) {
          _blockers.add(
            ConversionBlocker(
              ConversionBlockerCode.missingFile,
              tag.path,
              subject: tag["file"],
            ),
          );
        } else if (!stack.contains(target.toLowerCase())) {
          _read(target, stack);
        }
      case "bitmap":
        _bitmaps[(tag["id"] ?? "").toLowerCase()] = tag;
      case "container":
        _container = _Container(tag);
        _containers.add(_container!);
      case "layout":
        if (_container == null) {
          _unsupported(tag);
        } else {
          _layout = _Layout(tag);
          _container!.layouts.add(_layout!);
        }
      case _ when _elementTags.contains(tag.name):
        if (_layout == null) {
          _unsupported(tag);
        } else {
          _layout!.elements.add(tag);
        }
      case "script":
        _blockers.add(
          ConversionBlocker(
            ConversionBlockerCode.scriptsPresent,
            tag.path,
            subject: tag["file"],
          ),
        );
      default:
        _unsupported(tag);
    }
  }

  void _unsupported(_Tag tag) => _blockers.add(
    ConversionBlocker(
      ConversionBlockerCode.unsupportedElement,
      tag.path,
      subject: tag.name,
    ),
  );

  /// The path of [target] named in the XML file [from]: beside it, else from
  /// the root; null when there is no such file.
  String? _resolve(String target, String from) {
    if (target.isEmpty) return null;
    final folder = from.contains("/")
        ? from.substring(0, from.lastIndexOf("/") + 1)
        : "";
    return project.files.resolve("$folder$target") ??
        project.files.resolve(target);
  }

  void _checkBitmaps() {
    final stems = <String, String>{};
    for (final MapEntry(key: id, value: tag) in _bitmaps.entries) {
      final sprite = classicSpriteForBitmap(id);
      if (sprite == null) {
        _blockers.add(
          ConversionBlocker(
            ConversionBlockerCode.unknownBitmap,
            tag.path,
            subject: tag["id"],
          ),
        );
        continue;
      }
      final file = _resolve(tag["file"] ?? "", tag.path);
      if (file == null) {
        _blockers.add(
          ConversionBlocker(
            ConversionBlockerCode.missingFile,
            tag.path,
            subject: tag["file"],
          ),
        );
        continue;
      }
      final rect =
          tag["x"] == "${sprite.x}" &&
          tag["y"] == "${sprite.y}" &&
          tag["w"] == "${sprite.w}" &&
          tag["h"] == "${sprite.h}";
      final onSheet =
          _stemOf(file) == sprite.sheet && _isSheetName(file.split("/").last);
      final plain = tag.attributes.keys.every(_bitmapAttributes.contains);
      if (!rect || !onSheet || !plain) {
        _blockers.add(
          ConversionBlocker(
            ConversionBlockerCode.bitmapMismatch,
            tag.path,
            subject: tag["id"],
          ),
        );
        continue;
      }
      final earlier = stems.putIfAbsent(sprite.sheet, () => file);
      if (earlier.toLowerCase() != file.toLowerCase()) {
        _blockers.add(
          ConversionBlocker(
            ConversionBlockerCode.ambiguousSheet,
            tag.path,
            subject: sprite.sheet,
          ),
        );
      }
    }
  }

  void _checkWindows() {
    final seen = <ClassicWindow>{};
    for (final container in _containers) {
      final id = container.tag["id"] ?? "";
      final window = ClassicWindow.forContainer(id);
      if (window == null) {
        _blockers.add(
          ConversionBlocker(
            ConversionBlockerCode.unknownWindow,
            container.tag.path,
            subject: id,
          ),
        );
        continue;
      }
      if (!seen.add(window)) {
        _blockers.add(
          ConversionBlocker(
            ConversionBlockerCode.duplicateWindow,
            container.tag.path,
            subject: id,
          ),
        );
        continue;
      }
      _checkWindow(window, container);
    }
    if (!seen.contains(ClassicWindow.main)) {
      _blockers.add(
        const ConversionBlocker(
          ConversionBlockerCode.missingMainWindow,
          "skin.xml",
        ),
      );
    }
  }

  void _checkWindow(ClassicWindow window, _Container container) {
    final path = container.tag.path;
    if (container.layouts.length != 1 ||
        (container.layouts.first.tag["id"] ?? "").toLowerCase() !=
            ClassicWindow.layoutId) {
      for (final layout in container.layouts) {
        if ((layout.tag["id"] ?? "").toLowerCase() != ClassicWindow.layoutId ||
            container.layouts.length != 1) {
          _blockers.add(
            ConversionBlocker(
              ConversionBlockerCode.extraLayout,
              layout.tag.path,
              subject: layout.tag["id"],
            ),
          );
        }
      }
    }
    if (container.layouts.isEmpty) return;
    final layout = container.layouts.first;
    if (layout.tag["w"] != "${window.width}" ||
        layout.tag["h"] != "${window.height}") {
      _blockers.add(
        ConversionBlocker(
          ConversionBlockerCode.wrongWindowSize,
          layout.tag.path,
          subject: window.container,
        ),
      );
    }

    final expected = {
      for (final element in window.elements)
        if (element.sprites.every(
          (id) => _bitmaps.containsKey("classic.$id".toLowerCase()),
        ))
          element.id.toLowerCase(): element,
    };
    final found = <String>{};
    for (final tag in layout.elements) {
      final id = (tag["id"] ?? "").toLowerCase();
      final element = expected[id];
      if (element == null || !found.add(id)) {
        _blockers.add(
          ConversionBlocker(
            ConversionBlockerCode.unexpectedElement,
            tag.path,
            subject: tag["id"],
          ),
        );
        continue;
      }
      if (!_matches(element, tag)) {
        _blockers.add(
          ConversionBlocker(
            ConversionBlockerCode.elementMismatch,
            tag.path,
            subject: tag["id"],
          ),
        );
      }
    }
    for (final id in expected.keys) {
      if (!found.contains(id)) {
        _blockers.add(
          ConversionBlocker(
            ConversionBlockerCode.missingElement,
            path,
            subject: expected[id]!.id,
          ),
        );
      }
    }
  }

  bool _matches(ClassicElement element, _Tag tag) {
    if (tag.name != element.kind.tag) return false;
    final want = element.attributes;
    final have = {...tag.attributes}..remove("id");
    if (have.length != want.length) return false;
    for (final entry in want.entries) {
      if (have[entry.key]?.toLowerCase() != entry.value.toLowerCase()) {
        return false;
      }
    }
    return true;
  }
}

class _Container {
  _Container(this.tag);

  final _Tag tag;
  final List<_Layout> layouts = [];
}

class _Layout {
  _Layout(this.tag);

  final _Tag tag;
  final List<_Tag> elements = [];
}
