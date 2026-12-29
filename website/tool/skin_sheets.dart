// Writes each bitmap of the starter classic skin as a PNG for the skin guide,
// whose pictures they are. Run it before building or serving the site:
// `dart run tool/skin_sheets.dart`.
import "dart:io";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:image/image.dart";

void main() {
  final Directory folder = Directory("web/skin_sheets")..createSync(recursive: true);
  for (final MapEntry(:key, :value) in classicStarterFiles().entries) {
    if (!key.endsWith(".bmp")) continue;
    final String name = key.substring(0, key.length - ".bmp".length);
    File("${folder.path}/$name.png").writeAsBytesSync(encodePng(decodeBmp(value)!));
  }
  stdout.writeln("Wrote ${folder.path}");
}
