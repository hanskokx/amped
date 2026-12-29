import "archive.dart";
import "failure.dart";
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
    this.locationColumns = const {},
    this.database,
    this.tables = false,
  });

  /// Whether the document holds rows by table, rather than the rows of one.
  final bool tables;

  @override
  BackupFailure? check(BackupReader input) {
    final records = input.json(name);
    if (records == null) return null;
    final valid = tables
        ? records is Map<String, Object?> && records.values.every(_isRows)
        : _isRows(records);
    return valid ? null : BackupFailure.damaged;
  }

  static bool _isRows(Object? rows) =>
      rows is List<Object?> &&
      rows.every(
        (row) =>
            row is Map<String, Object?> &&
            row.values.every(
              (value) =>
                  value == null ||
                  value is num ||
                  value is String ||
                  value is bool,
            ),
      );

  /// The database the rows are in, which a failed restore puts back whole.
  final String? database;

  @override
  Iterable<String> get files => [
    if (database case final path?)
      for (final suffix in ["", "-wal", "-shm", "-journal"]) "$path$suffix",
  ];

  /// The document's name, such as `library.json`.
  final String name;

  final Object Function() _read;
  final void Function(Object records) _write;
  final PortablePaths paths;

  /// The column of each table that names a file.
  final Map<String, String> locationColumns;

  @override
  Iterable<String> locations(BackupReader input, RestoreContext context) {
    final records = input.json(name);
    if (records is! Map<String, Object?>) return const [];
    return [
      for (final MapEntry(key: table, value: column) in locationColumns.entries)
        if (records[table] case final List<Object?> rows)
          for (final row in rows)
            if (row case final Map<Object?, Object?> row)
              if (row[column] case final String location)
                context.paths.unpack(location),
    ];
  }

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
