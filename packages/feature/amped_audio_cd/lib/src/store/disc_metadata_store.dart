import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_logging/amped_logging.dart";
import "package:sqlite3/sqlite3.dart";

import "../classes/disc_edits.dart";
import "../classes/disc_metadata.dart";

/// What is kept about a disc between the times it is in the drive.
class StoredDisc {
  const StoredDisc({this.found, this.cover, this.edits = DiscEdits.none});

  /// What a lookup found, or null if none did.
  final DiscMetadata? found;

  /// The front cover that was found.
  final Uint8List? cover;

  /// What the user set by hand.
  final DiscEdits edits;
}

/// Where what is known about discs is kept, by the disc's MusicBrainz ID, so
/// that a disc that is put back is known again without the network.
abstract interface class DiscMetadataStore {
  /// What is kept for [discId], or null for a disc never seen.
  Future<StoredDisc?> load(String discId);

  /// Keeps what a lookup found, with the cover if it brought one; the user's
  /// edits are left alone.
  Future<void> saveFound(
    String discId,
    DiscMetadata found, {
    Uint8List? cover,
  });

  /// Keeps [edits] in place of the earlier ones.
  Future<void> saveEdits(String discId, DiscEdits edits);

  void close();
}

/// A [DiscMetadataStore] that keeps nothing past the run.
class MemoryDiscMetadataStore implements DiscMetadataStore {
  final Map<String, StoredDisc> _discs = {};

  @override
  Future<StoredDisc?> load(String discId) async => _discs[discId];

  @override
  Future<void> saveFound(
    String discId,
    DiscMetadata found, {
    Uint8List? cover,
  }) async {
    final before = _discs[discId];
    _discs[discId] = StoredDisc(
      found: found,
      cover: cover ?? before?.cover,
      edits: before?.edits ?? DiscEdits.none,
    );
  }

  @override
  Future<void> saveEdits(String discId, DiscEdits edits) async {
    final before = _discs[discId];
    _discs[discId] = StoredDisc(
      found: before?.found,
      cover: before?.cover,
      edits: edits,
    );
  }

  @override
  void close() {}
}

/// Creates the table discs are kept in.
const String discsTable = """
  CREATE TABLE IF NOT EXISTS discs (
    disc_id TEXT NOT NULL PRIMARY KEY,
    found TEXT,
    cover BLOB,
    edits TEXT
  )
""";

/// A [DiscMetadataStore] in an SQLite file. The rows are a few hundred bytes
/// and a cover, read once when a disc is put in, so the calls are made on the
/// caller's isolate.
class SqliteDiscMetadataStore implements DiscMetadataStore {
  SqliteDiscMetadataStore._(this._db);

  final Database _db;

  /// Opens (creating if need be) the database at [path], or an in-memory one
  /// for `":memory:"`. Returns null, after logging, when it can't be opened:
  /// discs are then known only while they are in the drive.
  static SqliteDiscMetadataStore? tryOpen(String path) {
    try {
      if (path != ":memory:") File(path).parent.createSync(recursive: true);
      final db = sqlite3.open(path)..execute(discsTable);
      return SqliteDiscMetadataStore._(db);
    } on Object catch (error) {
      Arcane.log(
        "Could not open the disc metadata database",
        level: Level.warning,
        module: "SqliteDiscMetadataStore",
        metadata: {"error": "$error"},
      );
      return null;
    }
  }

  @override
  Future<StoredDisc?> load(String discId) async {
    try {
      final rows = _db.select(
        "SELECT found, cover, edits FROM discs WHERE disc_id = ?",
        [discId],
      );
      if (rows.isEmpty) return null;
      final row = rows.first;
      final found = row["found"] as String?;
      final edits = row["edits"] as String?;
      return StoredDisc(
        found: found == null
            ? null
            : DiscMetadata.fromJson(
                jsonDecode(found) as Map<String, Object?>,
              ),
        cover: row["cover"] as Uint8List?,
        edits: edits == null
            ? DiscEdits.none
            : DiscEdits.fromJson(jsonDecode(edits) as Map<String, Object?>),
      );
    } on Object catch (error) {
      _log("read", error);
      return null;
    }
  }

  @override
  Future<void> saveFound(
    String discId,
    DiscMetadata found, {
    Uint8List? cover,
  }) async {
    try {
      _db.execute(
        """
        INSERT INTO discs (disc_id, found, cover) VALUES (?, ?, ?)
        ON CONFLICT(disc_id) DO UPDATE SET
          found = excluded.found,
          cover = COALESCE(excluded.cover, discs.cover)
        """,
        [discId, jsonEncode(found.toJson()), cover],
      );
    } on Object catch (error) {
      _log("write", error);
    }
  }

  @override
  Future<void> saveEdits(String discId, DiscEdits edits) async {
    try {
      _db.execute(
        """
        INSERT INTO discs (disc_id, edits) VALUES (?, ?)
        ON CONFLICT(disc_id) DO UPDATE SET edits = excluded.edits
        """,
        [discId, jsonEncode(edits.toJson())],
      );
    } on Object catch (error) {
      _log("write", error);
    }
  }

  void _log(String what, Object error) => Arcane.log(
    "Could not $what the disc metadata",
    level: Level.warning,
    module: "SqliteDiscMetadataStore",
    metadata: {"error": "$error"},
  );

  @override
  void close() => _db.close();
}

/// A [DiscMetadataStore] that is opened when first used, for a host that
/// finds where to keep it asynchronously. [open] may give null, as
/// [SqliteDiscMetadataStore.tryOpen] does: nothing is then kept.
class LazyDiscMetadataStore implements DiscMetadataStore {
  LazyDiscMetadataStore(this._open);

  final Future<DiscMetadataStore?> Function() _open;
  Future<DiscMetadataStore?>? _store;

  Future<DiscMetadataStore?> get _opened => _store ??= _open();

  @override
  Future<StoredDisc?> load(String discId) async =>
      (await _opened)?.load(discId);

  @override
  Future<void> saveFound(
    String discId,
    DiscMetadata found, {
    Uint8List? cover,
  }) async => (await _opened)?.saveFound(discId, found, cover: cover);

  @override
  Future<void> saveEdits(String discId, DiscEdits edits) async =>
      (await _opened)?.saveEdits(discId, edits);

  @override
  void close() {
    final store = _store;
    if (store != null) unawaited(store.then((opened) => opened?.close()));
  }
}
