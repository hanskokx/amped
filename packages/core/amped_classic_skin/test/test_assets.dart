import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:archive/archive.dart";

/// Built-in skin assets, served to tests as the app's asset bundle would list
/// them: the package's own archives under their `packages/...` keys, and a few
/// that must be left out.
final Map<String, Uint8List> builtInSkinAssets = {
  "${AmpedClassicSkinLoader.assetFolder}named.wsz": namedSkinBytes,
  "${AmpedClassicSkinLoader.assetFolder}plain.wsz": unnamedSkinBytes,
  "${AmpedClassicSkinLoader.assetFolder}base.wsz": baseSkinBytes,
  "${AmpedClassicSkinLoader.assetFolder}modern.wal": namedSkinBytes,
  "assets/images/ignored.wsz": unnamedSkinBytes,
  "packages/another_package/assets/skins/ignored.wsz": unnamedSkinBytes,
};

/// The base skin the package ships, `assets/skins/Amped-Classic.wsz`.
final Uint8List baseSkinBytes = File(
  "assets/skins/Amped-Classic.wsz",
).readAsBytesSync();

/// An archive with a `skin.xml` display name.
final Uint8List namedSkinBytes = _archive({
  "skin.xml": '<skin id="Test Classic" />',
});

/// An archive without a `skin.xml`, named after its file.
final Uint8List unnamedSkinBytes = _archive({
  "readme.txt": "no skin.xml here",
});

Uint8List _archive(Map<String, String> files) {
  final archive = Archive();
  for (final entry in files.entries) {
    final bytes = utf8.encode(entry.value);
    archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
