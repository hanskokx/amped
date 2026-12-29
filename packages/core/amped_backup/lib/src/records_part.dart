import "archive.dart";
import "part.dart";
import "portable_paths.dart";
import "scrub.dart";

/// Rows of a database, as one JSON document. Whoever owns the database reads
/// and writes them, so a backup depends on no database layout.
class RecordsPart extends BackupPart {
  RecordsPart(
    this.name, {
    required this._read,
    required this._write,
    required this.paths,
  });

  /// The document's name, such as `library.json`.
  final String name;

  final Object Function() _read;
  final void Function(Object records) _write;
  final PortablePaths paths;

  @override
  Future<void> export(BackupWriter out) async =>
      out.json(name, mapStrings(_read(), paths.pack)!);

  @override
  Future<void> restore(BackupReader input, RestoreContext context) async {
    final records = input.json(name);
    if (records == null) return;
    _write(mapStrings(records, context.paths.unpack)!);
  }
}
