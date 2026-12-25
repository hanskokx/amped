import "package:amped_skin_project/amped_skin_project.dart";

/// What a part is called: a classic sprite's id is read out as words, so
/// `titlebar.clutter` is "Titlebar · clutter". Other parts are named by the
/// skin.
String spriteLabel(String id) {
  if (classicSprite(id) == null && !id.startsWith("text.")) return id;
  final words = id.split(".").map(_words).join(" · ");
  return words[0].toUpperCase() + words.substring(1);
}

/// The name a part has on its own bitmap's map: `main.kbps` is "Kbps", and
/// the bitmap's own name is left out.
String partName(String id) {
  final words = id.split(".").skip(1).map(_words).join(" · ");
  return words.isEmpty ? id : words[0].toUpperCase() + words.substring(1);
}

String _words(String part) => part
    .replaceAll("_", " ")
    .replaceAllMapped(
      RegExp("([a-z0-9])([A-Z])"),
      (m) => "${m[1]} ${m[2]!.toLowerCase()}",
    );
