import "dart:io";

import "package:path/path.dart" as p;

/// Copies the file, folder or link at [from] to [to], a link as a link.
/// Nothing is copied when there is nothing there.
Future<void> copyEntity(String from, String to) async {
  switch (FileSystemEntity.typeSync(from, followLinks: false)) {
    case FileSystemEntityType.link:
      await Directory(p.dirname(to)).create(recursive: true);
      await Link(to).create(await Link(from).target());
    case FileSystemEntityType.directory:
      await Directory(to).create(recursive: true);
      await for (final entity in Directory(from).list(followLinks: false)) {
        await copyEntity(entity.path, p.join(to, p.basename(entity.path)));
      }
    case FileSystemEntityType.file:
      await Directory(p.dirname(to)).create(recursive: true);
      await File(from).copy(to);
    default:
      return;
  }
}

/// Deletes whatever is at [path], following no link.
Future<void> deleteEntity(String path) async {
  switch (FileSystemEntity.typeSync(path, followLinks: false)) {
    case FileSystemEntityType.link:
      await Link(path).delete();
    case FileSystemEntityType.directory:
      await Directory(path).delete(recursive: true);
    case FileSystemEntityType.file:
      await File(path).delete();
    default:
      return;
  }
}
