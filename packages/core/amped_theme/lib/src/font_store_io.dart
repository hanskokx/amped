import "dart:io";
import "dart:isolate";
import "dart:typed_data";

import "package:path_provider/path_provider.dart";

import "font_files.dart";
import "font_store.dart";

/// The families installed in [folders], or in the computer's own font
/// folders, by name.
Future<List<FontFace>> scanFonts([List<String>? folders]) {
  final where = folders ?? _systemFolders();
  // Thousands of files, so not between two frames.
  return Isolate.run(() => _scan(where));
}

List<String> _systemFolders() {
  final env = Platform.environment;
  var home = env["HOME"] ?? "";
  // A sandboxed app's home is its container; the user's fonts are not.
  home = home.split("/Library/Containers/").first;
  if (Platform.isWindows) {
    return [
      "${env["WINDIR"] ?? r"C:\Windows"}\\Fonts",
      "${env["LOCALAPPDATA"]}\\Microsoft\\Windows\\Fonts",
    ];
  }
  if (Platform.isMacOS) {
    return [
      "/System/Library/Fonts",
      "/Library/Fonts",
      "$home/Library/Fonts",
    ];
  }
  return [
    "/usr/share/fonts",
    "/usr/local/share/fonts",
    "$home/.local/share/fonts",
    "$home/.fonts",
  ];
}

List<FontFace> _scan(List<String> folders) {
  final families = <String, FontKind>{};
  for (final folder in folders) {
    final List<FileSystemEntity> entries;
    try {
      entries = Directory(folder).listSync(recursive: true);
    } on FileSystemException {
      continue;
    }
    for (final entry in entries) {
      final path = entry.path.toLowerCase();
      if (entry is! File ||
          !(path.endsWith(".ttf") ||
              path.endsWith(".otf") ||
              path.endsWith(".ttc"))) {
        continue;
      }
      RandomAccessFile? file;
      try {
        final open = file = entry.openSync();
        final length = open.lengthSync();
        final faces = readFontFaces((offset, count) {
          if (offset + count > length) throw const FormatException("cut");
          open.setPositionSync(offset);
          return open.readSync(count);
        });
        for (final face in faces) {
          // One fixed-pitch face makes the family monospaced.
          if (face.kind == FontKind.monospaced ||
              !families.containsKey(face.family)) {
            families[face.family] = face.kind;
          }
        }
      } on FileSystemException {
        continue;
      } finally {
        file?.closeSync();
      }
    }
  }
  return [
    for (final MapEntry(:key, :value) in families.entries)
      (family: key, kind: value),
  ]..sort((a, b) => a.family.toLowerCase().compareTo(b.family.toLowerCase()));
}

/// Font files kept in the app's support folder.
class SupportFontStore extends FontStore {
  Future<Directory> get _folder async => Directory(
    "${(await getApplicationSupportDirectory()).path}/studio_fonts",
  );

  @override
  Future<Map<String, Uint8List>> kept() async {
    final folder = await _folder;
    if (!folder.existsSync()) return const {};
    return {
      for (final file in folder.listSync().whereType<File>())
        file.uri.pathSegments.last: await file.readAsBytes(),
    };
  }

  @override
  Future<void> keep(String name, Uint8List bytes) async {
    final folder = await (await _folder).create(recursive: true);
    await File("${folder.path}/$name").writeAsBytes(bytes);
  }

  @override
  Future<void> remove(String name) async {
    final file = File("${(await _folder).path}/$name");
    if (file.existsSync()) await file.delete();
  }
}
