import "dart:convert";
import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:path_provider/path_provider.dart";

/// The visualizer presets: those that come with the app, and the user's own,
/// each a file in the `presets` folder of the app's support directory.
class PresetStore {
  PresetStore({
    Future<Directory> Function()? folder,
    AssetBundle? bundle,
  }) : _folder = folder ?? _supportFolder,
       _bundle = bundle ?? rootBundle;

  final Future<Directory> Function() _folder;
  final AssetBundle _bundle;

  /// The files in `amped_preset`'s `assets/visualizers`, in the order they are listed. The
  /// first is the one selected until the user picks another.
  static const List<String> bundled = bundledPresets;

  static const String _assetFolder = "packages/amped_preset/assets/visualizers";
  static const String _bundledPrefix = "preset.bundled.";
  static const String _userPrefix = "preset.user.";

  /// Whether [plugin] is a preset the user added, so can remove.
  static bool isUserPreset(VisPlugin plugin) =>
      plugin.id.startsWith(_userPrefix);

  /// The extension of the file behind [plugin]: the one a user's preset was
  /// added with, or else [Preset.extension].
  static String extensionFor(VisPlugin plugin) => isUserPreset(plugin)
      ? Preset.extensionOf(_fileOf(plugin.id)) ?? Preset.extension
      : Preset.extension;

  static Future<Directory> _supportFolder() async {
    final support = await getApplicationSupportDirectory();
    return Directory("${support.path}/amped/presets");
  }

  static bool _licensed = false;

  /// Lists, with the app's licenses, the notice that the MilkDrop preset
  /// carries. Only the first call does.
  void registerLicenses() {
    if (_licensed) return;
    _licensed = true;
    LicenseRegistry.addLicense(() async* {
      final source = await _bundle.loadString(
        "$_assetFolder/milkdrop.ampvis",
      );
      yield LicenseEntryWithLineBreaks(const [
        "MilkDrop 2",
      ], licenseNotice(source));
    });
  }

  /// The notice in a preset's comments: from the line with its copyright to
  /// the end of that run of comment lines.
  @visibleForTesting
  static String licenseNotice(String source) => const LineSplitter()
      .convert(source)
      .skipWhile((line) => !line.startsWith("// Copyright"))
      .takeWhile((line) => line.startsWith("//"))
      .map((line) => line.replaceFirst(RegExp("^// ?"), ""))
      .join("\n");

  /// Every preset that loads; the others are logged and left out.
  Future<List<PresetVisPlugin>> load() async {
    final presets = <PresetVisPlugin>[];
    for (final name in bundled) {
      try {
        presets.add(
          PresetVisPlugin.parse(
            "$_bundledPrefix$name",
            await _bundle.loadString("$_assetFolder/$name.ampvis"),
          ),
        );
      } on Object catch (error) {
        _log("Could not load a bundled preset", name, error);
      }
    }
    try {
      final folder = await _folder();
      if (!folder.existsSync()) return presets;
      final files =
          folder
              .listSync()
              .whereType<File>()
              .where((file) => Preset.extensionOf(file.path) != null)
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      for (final file in files) {
        try {
          presets.add(
            PresetVisPlugin.parse(_userId(file.path), await _read(file)),
          );
        } on Object catch (error) {
          _log("Could not load a preset", file.path, error);
        }
      }
    } on Object catch (error) {
      _log("Could not read the presets folder", "", error);
    }
    return presets;
  }

  /// Copies the preset at [path] into the folder, once it has loaded without
  /// errors. A file already there with the same text is used as it is.
  /// Throws a [PresetError], [FormatException] or [FileSystemException].
  Future<PresetVisPlugin> add(String path) async {
    final source = await _read(File(path));
    Preset.parse(source);
    final folder = await (await _folder()).create(recursive: true);
    final base = _fileName(path);
    // The copy keeps the kind of file it was.
    final extension = Preset.extensionOf(path) ?? Preset.extension;
    var file = File("${folder.path}/$base.$extension");
    for (var n = 2; ; n++) {
      if (!file.existsSync()) {
        await file.writeAsString(source);
        break;
      }
      if (await file.readAsString() == source) break;
      file = File("${folder.path}/$base-$n.$extension");
    }
    return PresetVisPlugin.parse(_userId(file.path), source);
  }

  /// Saves [source], which must load, as a new preset of the user's, in a
  /// file named after [fileName] or else after the preset, that no other
  /// preset has. Throws a [PresetError] or [FileSystemException].
  Future<PresetVisPlugin> create(String source, {String? fileName}) async {
    final preset = _parse(source);
    final folder = await (await _folder()).create(recursive: true);
    // A slash in the name is not a folder's.
    final base = _fileName(
      "${(fileName ?? preset.name).replaceAll(RegExp(r"[/\\.]"), " ")}"
      ".${Preset.extension}",
    );
    var file = File("${folder.path}/$base.${Preset.extension}");
    for (var n = 2; file.existsSync(); n++) {
      file = File("${folder.path}/$base-$n.${Preset.extension}");
    }
    await file.writeAsString(source, flush: true);
    return PresetVisPlugin.parse(_userId(file.path), source);
  }

  /// Writes [source], which must load, over the file of a preset the user
  /// added. The preset keeps its ID. Throws a [PresetError] or
  /// [FileSystemException].
  Future<PresetVisPlugin> save(PresetVisPlugin plugin, String source) async {
    if (!isUserPreset(plugin)) {
      throw ArgumentError.value(plugin.id, "plugin", "Not the user's preset");
    }
    _parse(source);
    final folder = await (await _folder()).create(recursive: true);
    final path = "${folder.path}/${_fileOf(plugin.id)}";
    // Written beside and moved into place, so that a failed write leaves the
    // preset as it was.
    final next = File("$path.saving");
    await next.writeAsString(source, flush: true);
    await next.rename(path);
    return PresetVisPlugin.parse(plugin.id, source);
  }

  /// Writes [source], which must load, to a file called [base] in place of
  /// the file of the preset [plugin], which the user added. The preset gets
  /// the ID of its new file. Throws a [PresetError] or [FileSystemException],
  /// as when another file has that name.
  Future<PresetVisPlugin> saveAs(
    PresetVisPlugin plugin,
    String base,
    String source,
  ) async {
    if (!isUserPreset(plugin)) {
      throw ArgumentError.value(plugin.id, "plugin", "Not the user's preset");
    }
    _parse(source);
    final folder = await (await _folder()).create(recursive: true);
    final extension = extensionFor(plugin);
    final target = File("${folder.path}/${_fileName(base)}.$extension");
    final old = File("${folder.path}/${_fileOf(plugin.id)}");
    if (target.path != old.path && target.existsSync()) {
      throw FileSystemException(
        "A preset with that file name already exists",
        target.path,
      );
    }
    final next = File("${target.path}.saving");
    await next.writeAsString(source, flush: true);
    await next.rename(target.path);
    if (target.path != old.path && old.existsSync()) await old.delete();
    return PresetVisPlugin.parse(_userId(target.path), source);
  }

  /// [source] compiled, once it is known to be small enough to load again.
  static Preset _parse(String source) {
    if (utf8.encode(source).length > Preset.maxBytes) {
      throw const PresetError(1, 1, "A preset can be at most 64 KiB.");
    }
    return Preset.parse(source);
  }

  /// Deletes the file of a preset the user added.
  Future<void> remove(PresetVisPlugin plugin) async {
    if (!isUserPreset(plugin)) return;
    final file = File("${(await _folder()).path}/${_fileOf(plugin.id)}");
    if (file.existsSync()) await file.delete();
  }

  static Future<String> _read(File file) async {
    // Checked before reading, so that a huge file isn't read at all.
    if (await file.length() > Preset.maxBytes) {
      throw const PresetError(1, 1, "A preset can be at most 64 KiB.");
    }
    return utf8.decode(await file.readAsBytes());
  }

  /// A file name without its folders and extension, safe to use in an id
  /// (which the saved selection splits at `:`).
  static String _fileName(String path) {
    var name = path.split(RegExp(r"[/\\]")).last;
    final dot = name.lastIndexOf(".");
    if (dot > 0) name = name.substring(0, dot);
    name = name.toLowerCase().replaceAll(RegExp("[^a-z0-9_-]+"), "_");
    if (name.length > 64) name = name.substring(0, 64);
    return name.isEmpty ? "preset" : name;
  }

  /// The id of the preset in the folder's file at [path]: its name, then,
  /// unless it ends in [Preset.extension], a slash (which no file name can
  /// hold) and the extension, so that `a.ampvis` and `a.avz` stay apart.
  static String _userId(String path) {
    final name = path.split(RegExp(r"[/\\]")).last;
    final dot = name.lastIndexOf(".");
    final extension = name.substring(dot + 1);
    final kind = extension == Preset.extension ? "" : "/$extension";
    return "$_userPrefix${name.substring(0, dot)}$kind";
  }

  /// The name of the file behind the user's preset [id].
  static String _fileOf(String id) {
    final name = id.substring(_userPrefix.length);
    final slash = name.indexOf("/");
    return slash < 0
        ? "$name.${Preset.extension}"
        : "${name.substring(0, slash)}.${name.substring(slash + 1)}";
  }

  static void _log(String message, String name, Object error) => Arcane.log(
    message,
    metadata: {"preset": name, "error": "$error"},
    level: Level.warning,
    module: "PresetStore",
  );
}
