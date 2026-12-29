part of "tag_cache.dart";

/// The columns a backup carries of each table that is the user's own.
const Map<String, List<String>> _recordColumns = {
  "library": ["path", "added_at"],
  "playback_progress": [
    "location",
    "position_ms",
    "duration_ms",
    "finished",
    "updated_at",
  ],
  "play_stats": [
    "location",
    "kind",
    "title",
    "artist",
    "album",
    "plays",
    "last_played",
  ],
  "ratings": ["location", "rating"],
  "playlists": ["id", "name"],
  "playlist_items": [
    "playlist_id",
    "position",
    "location",
    "title",
    "duration_ms",
  ],
  "bookmarks": [
    "id",
    "location",
    "title",
    "kind",
    "added_at",
    "artist",
    "duration_ms",
    "position_ms",
    "note",
    "folder_id",
    "origin",
    "remote_key",
    "dirty",
    "remote_owner",
  ],
  "bookmark_folders": ["id", "name", "kind"],
};

/// The user's own rows of the database at [databasePath], without any
/// credential in an address. Every table is named; one that isn't there yet is
/// empty.
Map<String, List<Map<String, Object?>>> readLibraryRecords(
  String databasePath,
) {
  final records = <String, List<Map<String, Object?>>>{
    for (final table in _recordColumns.keys) table: [],
  };
  if (!File(databasePath).existsSync()) return records;
  final db = sqlite3.open(databasePath);
  try {
    for (final MapEntry(key: table, value: columns) in _recordColumns.entries) {
      if (!_hasTable(db, table)) continue;
      for (final row in db.select("SELECT * FROM $table")) {
        records[table]!.add({
          for (final column in columns)
            if (row.containsKey(column)) column: _cleaned(column, row[column]),
        });
      }
    }
  } finally {
    db.close();
  }
  return records;
}

Object? _cleaned(String column, Object? value) => switch ((column, value)) {
  ("location" || "path", final String text) => withoutSecrets(text),
  ("title" || "artist" || "album" || "name" || "note", final String text) =>
    textWithoutSecrets(text),
  _ => value,
};

/// Replaces the rows of each table [records] names, all or none. Tags and
/// artwork stay, and so does a table [records] doesn't name. Bookmarks come in
/// with nothing left to send to a server, so an old backup deletes and
/// overwrites nothing there.
void writeLibraryRecords(
  String databasePath,
  Map<String, List<Map<String, Object?>>> records,
) {
  File(databasePath).parent.createSync(recursive: true);
  final db = sqlite3.open(databasePath);
  try {
    _ensureUserTables(db);
    _ensureRatingsTable(db);
    _ensurePlaylistTables(db);
    _ensureBookmarkTables(db);
    db.execute("BEGIN");
    try {
      for (final MapEntry(key: table, value: columns)
          in _recordColumns.entries) {
        final rows = records[table];
        if (rows == null) continue;
        db.execute("DELETE FROM $table");
        for (final row in rows) {
          final values = <String, Object?>{
            if (table == "bookmarks") "note": "",
            for (final column in columns)
              if (row.containsKey(column)) column: row[column],
            if (table == "bookmarks") "dirty": 0,
          };
          db.execute(
            "INSERT OR REPLACE INTO $table (${values.keys.join(", ")}) "
            "VALUES (${List.filled(values.length, "?").join(", ")})",
            values.values.toList(),
          );
        }
      }
      if (records.containsKey("bookmarks")) {
        db.execute("DELETE FROM bookmark_removals");
      }
      db.execute("COMMIT");
    } on Object {
      db.execute("ROLLBACK");
      rethrow;
    }
  } finally {
    db.close();
  }
}
