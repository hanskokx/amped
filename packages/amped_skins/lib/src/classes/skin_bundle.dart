import "dart:typed_data";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:archive/archive.dart";

/// One skin found in a bundle: the archive's bytes and the file name it is
/// installed under.
typedef BundledSkin = ({String fileName, Uint8List bytes});

/// How many layers of bundle are opened: a bundle, and the bundles in it.
const int _bundleDepth = 2;

/// The most skins taken from one bundle.
const int bundleSkinLimit = 500;

/// The most bytes of inner archives unpacked from one bundle.
const int bundleByteLimit = 256 * 1024 * 1024;

/// The skin archives inside [bytes], an archive of skin archives such as a
/// download of one skin in several colors. They are listed in the order of
/// their paths. A bundle inside the bundle is opened too, but no deeper.
///
/// Returns nothing when [bytes] is no archive or holds no skins. This is meant
/// for an archive that is not a skin itself. Anything past [maxSkins] skins,
/// or [maxBytes] of unpacked inner archives, is left out.
List<BundledSkin> skinsInBundle(
  Uint8List bytes, {
  required SkinFormats formats,
  int maxSkins = bundleSkinLimit,
  int maxBytes = bundleByteLimit,
}) {
  final skins = <BundledSkin>[];
  final labels = <String>{};
  var unpacked = 0;

  void open(Archive archive, int depth) {
    final members = [
      for (final file in archive.files)
        if (file.isFile && _isSkinArchiveName(file.name)) file,
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    for (final member in members) {
      if (skins.length >= maxSkins) return;
      // Checked against the declared size first, so that an oversized file is
      // never unpacked.
      if (member.size > maxBytes - unpacked) continue;
      final Uint8List content;
      try {
        content = Uint8List.fromList(member.content as List<int>);
      } on Object {
        continue;
      }
      unpacked += content.length;
      if (WasabiArchive.tryOpen(content) != null) {
        skins.add((fileName: _unused(member.name, labels), bytes: content));
        continue;
      }
      final Archive inner;
      try {
        inner = formats.decode(content);
        if (isSkinArchive(inner, formats: formats)) {
          skins.add((fileName: _unused(member.name, labels), bytes: content));
        } else if (depth < _bundleDepth) {
          open(inner, depth + 1);
        }
      } on Object {
        // Not a readable archive; the others may still be skins.
      }
    }
  }

  try {
    open(formats.decode(bytes), 1);
  } on Object {
    // Not an archive at all.
  }
  return skins;
}

/// Whether the entry at [path] is named like a skin archive (or a bundle of
/// them). Hidden files and macOS resource forks are not.
bool _isSkinArchiveName(String path) {
  final segments = path.split(RegExp(r"[\\/]"));
  if (segments.first == "__MACOSX" || segments.last.startsWith(".")) {
    return false;
  }
  return SkinFileType.values.any((type) => type.matches(segments.last));
}

/// The file name of [path], numbered when an earlier skin in the bundle would
/// be installed under the same name and so be replaced.
String _unused(String path, Set<String> labels) {
  final fileName = path.split(RegExp(r"[\\/]")).last;
  final label = skinLabel(fileName);
  final suffix = fileName.substring(label.length);
  var candidate = label;
  for (var n = 2; !labels.add(candidate.toLowerCase()); n++) {
    candidate = "$label ($n)";
  }
  return "$candidate$suffix";
}

/// [fileName] without its skin archive suffix.
String skinLabel(String fileName) {
  for (final type in SkinFileType.values) {
    for (final suffix in type.suffixes) {
      if (fileName.toLowerCase().endsWith(suffix)) {
        return fileName.substring(0, fileName.length - suffix.length);
      }
    }
  }
  return fileName;
}
