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
    final text = file.existsSync() ? await file.readAsString() : "";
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
    await file.writeAsString(
      _eachLine(utf8.decode(data), context.paths.unpack),
    );
  }

  String _eachLine(String text, String Function(String) change) =>
      text.split("\n").map(change).join("\n");
}
