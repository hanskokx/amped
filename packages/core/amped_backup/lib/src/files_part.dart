import "dart:convert";
import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:path/path.dart" as p;

import "archive.dart";
import "part.dart";
import "portable_paths.dart";

/// Files the user added, carried as they are.
abstract class FilesPart extends BackupPart {
  FilesPart._();

  /// Everything under [folder], as `name/...`. Restoring replaces the folder.
  factory FilesPart.folder(String name, Directory folder) = _FolderPart;

  /// A playlist file, whose lines are moved with Amped's folder and lose any
  /// credential.
  factory FilesPart.playlist(String name, File file, PortablePaths paths) =
      _PlaylistPart;
}

class _FolderPart extends FilesPart {
  _FolderPart(this.name, this.folder) : super._();

  /// Marks that the backup holds the folder, even an empty one.
  static const String _marker = ".present";

  final String name;
  final Directory folder;

  @override
  Iterable<String> get files => [folder.path];

  @override
  Future<void> export(BackupWriter out) async {
    out.bytes("$name/$_marker", utf8.encode(""));
    if (!folder.existsSync()) return;
    final files = folder
        .listSync(recursive: true, followLinks: false)
        .whereType<File>();
    for (final file in files) {
      final relative = p.split(p.relative(file.path, from: folder.path));
      out.bytes("$name/${relative.join("/")}", await file.readAsBytes());
    }
  }

  @override
  Future<void> restore(BackupReader input, RestoreContext context) async {
    if (input.bytes("$name/$_marker") == null) return;
    // Written beside the folder first, so a failure leaves it as it was.
    final staged = Directory("${folder.path}.restoring");
    if (staged.existsSync()) await staged.delete(recursive: true);
    await staged.create(recursive: true);
    for (final entry in input.names("$name/")) {
      final relative = entry.substring(name.length + 1);
      if (relative == _marker) continue;
      final file = File(p.joinAll([staged.path, ...relative.split("/")]));
      await file.parent.create(recursive: true);
      await file.writeAsBytes(input.bytes(entry)!);
    }
    if (folder.existsSync()) await folder.delete(recursive: true);
    await staged.rename(folder.path);
  }
}

class _PlaylistPart extends FilesPart {
  _PlaylistPart(this.name, this.file, this.paths) : super._();

  final String name;
  final File file;
  final PortablePaths paths;

  @override
  Iterable<String> get files => [file.path];

  @override
  Iterable<String> locations(BackupReader input, RestoreContext context) {
    final data = input.bytes(name);
    if (data == null) return const [];
    return [
      for (final line in utf8.decode(data, allowMalformed: true).split("\n"))
        if (line.trim() case final entry
            when entry.isNotEmpty && !entry.startsWith("#"))
          context.paths.unpack(entry),
    ];
  }

  @override
  Future<void> export(BackupWriter out) async {
    var text = file.existsSync() ? await file.readAsString() : "";
    if (_isPls) text = _m3u(text);
    out.bytes(
      name,
      utf8.encode(
        _eachLine(
          text,
          (line) => line.startsWith("#")
              ? textWithoutSecrets(line)
              : paths.pack(withoutSecrets(line)),
        ),
      ),
    );
  }

  @override
  Future<void> restore(BackupReader input, RestoreContext context) async {
    final data = input.bytes(name);
    if (data == null) return;
    await file.parent.create(recursive: true);
    final text = _eachLine(utf8.decode(data), context.paths.unpack);
    await file.writeAsString(_isPls ? _pls(text) : text);
  }

  /// Phones keep their list as `.pls`; a backup always holds `.m3u8`, so that
  /// it restores on either.
  bool get _isPls => file.path.toLowerCase().endsWith(".pls");

  /// The `.pls` list [text] as `.m3u8`, its paths made absolute.
  String _m3u(String text) {
    final items = ListFiles.parse(text, isPls: true, folder: file.parent.path);
    return [
      "#EXTM3U",
      for (final item in items) ...[
        if (item.title case final title?)
          "#EXTINF:${item.duration?.inSeconds ?? -1},$title",
        item.location,
      ],
      "",
    ].join("\n");
  }

  /// The `.m3u8` list [text] as `.pls`, naming the files below the list's
  /// folder relative to it: iOS moves the app's folder when it updates it.
  String _pls(String text) {
    final items = ListFiles.parse(text, isPls: false);
    final folder = "${file.parent.path}/";
    final lines = ["[playlist]"];
    for (final (index, item) in items.indexed) {
      final number = index + 1;
      final location = item.location.startsWith(folder)
          ? item.location.substring(folder.length)
          : item.location;
      lines.add("File$number=$location");
      if (item.title case final title?) {
        lines
          ..add("Title$number=$title")
          ..add("Length$number=${item.duration?.inSeconds ?? -1}");
      }
    }
    lines
      ..add("NumberOfEntries=${items.length}")
      ..add("Version=2")
      ..add("");
    return lines.join("\r\n");
  }

  String _eachLine(String text, String Function(String) change) =>
      text.split("\n").map(change).join("\n");
}
