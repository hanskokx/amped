import "dart:io";
import "dart:typed_data";

import "package:amped_playlist/amped_playlist.dart";
import "package:amped_tags/amped_tags.dart";

/// The name to import the skin in [bytes] under, which the picker handed
/// over as [name]. Android's names its copy for the file's MIME type, so a
/// `.wsz`, which has none of its own, arrives as `.bin`. A `.zip` keeps its
/// name, so a zip that arrives so was a `.wsz` (or a modern skin, which is
/// told by what is in it).
String pickedSkinName(String name, Uint8List bytes) {
  const renamed = ".bin";
  final zip = bytes.length > 1 && bytes[0] == 0x50 && bytes[1] == 0x4B;
  return zip && name.toLowerCase().endsWith(renamed)
      ? "${name.substring(0, name.length - renamed.length)}.wsz"
      : name;
}

/// Whether the handheld app can play the file at [path]: by its name, and for
/// an Ogg file by what is in it, as the phones have no Speex decoder.
bool isHandheldPlayable(String path) {
  if (!isHandheldName(path)) return false;
  final extension = Playlist.extensionOf(path);
  if (extension != "ogg" && extension != "oga") return true;
  return detectFormat(path) != TagFormat.oggSpeex;
}

/// Whether the name of [path] is that of a sound the handheld app plays.
bool isHandheldName(String path) => handheldExtensions.contains(
  Playlist.extensionOf(path),
);

/// The extensions of the sounds the handheld app plays. SoLoud can't decode
/// [Playlist.decodedExtensions] itself; the video engine does it first, all
/// but Speex, which the phones' builds of it have no decoder for.
final Set<String> handheldExtensions = Set.unmodifiable(
  {
    ...Playlist.audioExtensions,
    ...Playlist.decodedExtensions,
    ...Playlist.systemAudioExtensions,
  }.difference(const {"spx"}),
);

/// [location] as it is now. iOS moves the app's own folder when it updates the
/// app, so a path under [support] saved earlier is looked for there.
String relocatedLocation(String location, String support) {
  if (location.contains("://") || File(location).existsSync()) return location;
  const own = "/amped/Music/";
  final at = location.indexOf(own);
  return at < 0 ? location : "$support${location.substring(at)}";
}

/// Keeps copies of picked tracks in the app's own [folder]. What a phone's
/// file picker hands over is a temporary copy, which the system deletes
/// whenever it likes, so the playlist can't point at it.
class ImportedTracks {
  const ImportedTracks(this.folder);

  final Directory folder;

  /// Copies the file at [source] into [folder] as [name] and returns the
  /// copy's path. The same file picked again is not copied twice; another
  /// file of the same name gets a number.
  Future<String> keep(String source, String name) async {
    await folder.create(recursive: true);
    final safe = name.split(RegExp(r"[\\/]")).last;
    final dot = safe.lastIndexOf(".");
    final stem = dot > 0 ? safe.substring(0, dot) : safe;
    final suffix = dot > 0 ? safe.substring(dot) : "";
    for (var n = 1; ; n++) {
      final candidate = File(
        "${folder.path}/${n == 1 ? safe : "$stem ($n)$suffix"}",
      );
      if (!candidate.existsSync()) {
        await File(source).copy(candidate.path);
        return candidate.path;
      }
      if (await _sameBytes(candidate, File(source))) return candidate.path;
    }
  }

  static Future<bool> _sameBytes(File a, File b) async {
    if (await a.length() != await b.length()) return false;
    final first = await a.open();
    final second = await b.open();
    try {
      const chunk = 64 * 1024;
      while (true) {
        final Uint8List x = await first.read(chunk);
        final Uint8List y = await second.read(chunk);
        if (x.length != y.length) return false;
        if (x.isEmpty) return true;
        for (var i = 0; i < x.length; i++) {
          if (x[i] != y[i]) return false;
        }
      }
    } finally {
      await first.close();
      await second.close();
    }
  }
}
