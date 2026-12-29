import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:sqlite3/sqlite3.dart";

import "disc_metadata_store.dart";

/// What is kept about discs in the database at [databasePath], as a backup
/// carries it: a cover is base64.
List<Map<String, Object?>> readDiscRecords(String databasePath) {
  if (!File(databasePath).existsSync()) return const [];
  final db = sqlite3.open(databasePath)..execute(discsTable);
  try {
    return [
      for (final row in db.select(
        "SELECT disc_id, found, cover, edits FROM discs",
      ))
        {
          "disc_id": row["disc_id"],
          "found": row["found"],
          "cover": switch (row["cover"]) {
            final Uint8List bytes => base64Encode(bytes),
            _ => null,
          },
          "edits": row["edits"],
        },
    ];
  } finally {
    db.close();
  }
}

/// Replaces what is kept about discs with [records], all or none.
void writeDiscRecords(
  String databasePath,
  List<Map<String, Object?>> records,
) {
  File(databasePath).parent.createSync(recursive: true);
  final db = sqlite3.open(databasePath)..execute(discsTable);
  try {
    db.execute("BEGIN");
    try {
      db.execute("DELETE FROM discs");
      for (final record in records) {
        db.execute(
          "INSERT OR REPLACE INTO discs (disc_id, found, cover, edits) "
          "VALUES (?, ?, ?, ?)",
          [
            record["disc_id"],
            record["found"],
            switch (record["cover"]) {
              final String text => base64Decode(text),
              _ => null,
            },
            record["edits"],
          ],
        );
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
