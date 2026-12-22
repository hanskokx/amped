/// Reading and writing a skin project as a folder on disk. Not for the web.
library;

import "dart:io";

import "package:amped_skin_project/amped_skin_project.dart";

/// The project in [folder]: every file under it, with `skin.xml` (if it has
/// one, in the folder or the one folder inside it) deciding that it is modern.
/// Its name is the folder's, unless the skin names itself.
SkinProject readSkinFolder(Directory folder) {
  final files = <String, List<int>>{};
  final times = <String, DateTime>{};
  final root = folder.absolute.path;
  for (final entity in folder.listSync(recursive: true, followLinks: false)) {
    if (entity is! File) continue;
    final relative = entity.absolute.path.substring(root.length + 1);
    files[relative] = entity.readAsBytesSync();
    times[relative] = entity.lastModifiedSync();
  }
  return SkinProject.fromFiles(
    files,
    modified: times,
    fallbackName: folder.uri.pathSegments.lastWhere(
      (s) => s.isNotEmpty,
      orElse: () => "",
    ),
  );
}

/// Writes the files of [project] under [folder], making the folders it needs.
/// A file already there is overwritten and nothing is deleted, so what the
/// project no longer has stays on disk.
void writeSkinFolder(SkinProject project, Directory folder) {
  for (final path in project.files.paths) {
    final file = File("${folder.path}/$path");
    file.parent.createSync(recursive: true);
    file
      ..writeAsBytesSync(project.files.read(path)!)
      ..setLastModifiedSync(project.files.modified(path)!);
  }
}
