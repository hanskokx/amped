import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:flutter/foundation.dart";

/// A subtitle file found beside a video.
@immutable
class SubtitleFile {
  /// A file listed as [title].
  const SubtitleFile({
    required this.location,
    required this.title,
    this.language,
  });

  /// Where to read it: a path, or a URL on a network share.
  final String location;

  /// What to list it as: its file name.
  final String title;

  /// A language code taken from the name (`Movie.en.srt`), if there is one.
  final String? language;
}

/// What a folder holds that matters here.
typedef _Listing = ({List<File> files, List<Directory> subfolders});

/// Finds the subtitle files that belong to a video.
abstract final class SubtitleFiles {
  static const String _module = "SubtitleFiles";

  /// The folders beside a video where its subtitles are also kept.
  /// Compared in lower case.
  static const List<String> folders = ["subs", "subtitles"];

  /// Subtitle formats that are text, which the player can draw.
  static const Set<String> extensions = {".srt", ".ass", ".ssa", ".vtt"};

  /// The names in [names] that are subtitles of the video called [videoName]:
  /// the same name with a subtitle extension, optionally with dotted tags in
  /// between (`Movie.en.forced.srt`).
  static List<MapEntry<String, SubtitleFile>> match(
    String videoName,
    Iterable<String> names,
    String Function(String name) locate,
  ) {
    final base = _withoutExtension(_baseName(videoName)).toLowerCase();
    final found = <MapEntry<String, SubtitleFile>>[];
    for (final name in names) {
      final extension = _extension(name).toLowerCase();
      if (!extensions.contains(extension)) continue;
      final stem = _withoutExtension(name);
      final lower = stem.toLowerCase();
      if (lower != base && !lower.startsWith("$base.")) continue;
      final tags = lower == base
          ? <String>[]
          : lower.substring(base.length + 1).split(".");
      String? language;
      for (final tag in tags) {
        if (RegExp(r"^[a-z]{2,3}(-[a-z0-9]{2,4})?$").hasMatch(tag)) {
          language = tag;
          break;
        }
      }
      found.add(
        MapEntry(
          name,
          SubtitleFile(location: locate(name), title: name, language: language),
        ),
      );
    }
    found.sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));
    return found;
  }

  /// The subtitle files beside the video at [videoPath], and in a `Subs`
  /// folder next to it. Read without blocking, as the folder may be on a
  /// network volume. A `Subs` folder that can't be read adds nothing.
  static FutureResult<List<SubtitleFile>, AppError> beside(
    String videoPath,
  ) async {
    final String videoName = _baseName(videoPath);
    final Result<_Listing, AppError> listed = await _list(
      File(videoPath).parent,
    );
    if (listed.isFailure) return Result.error(listed.error, listed.stackTrace);
    final _Listing listing = listed.value;
    final List<SubtitleFile> found = _matching(videoName, listing.files);
    for (final Directory folder in listing.subfolders) {
      final Result<_Listing, AppError> nested = await _list(folder);
      nested.fold(
        onSuccess: (inside) => found.addAll(_matching(videoName, inside.files)),
        onError: (_, _) => Arcane.log(
          "Going on without a folder of subtitles",
          level: Level.debug,
          module: _module,
          method: "beside",
        ),
      );
    }
    return Result.ok(found);
  }

  /// The files in [folder], and the folders in it that hold subtitles.
  static FutureResult<_Listing, AppError> _list(Directory folder) => Guard.run(
    () async {
      final List<File> files = [];
      final List<Directory> subfolders = [];
      await for (final entry in folder.list(followLinks: false)) {
        if (entry is File) {
          files.add(entry);
        } else if (entry is Directory &&
            folders.contains(_baseName(entry.path).toLowerCase())) {
          subfolders.add(entry);
        }
      }
      return (files: files, subfolders: subfolders);
    },
    module: _module,
    method: "beside",
    metadata: {"folder": folder.path},
  );

  /// Those of [files], all in one folder, that are subtitles of the video
  /// called [videoName].
  static List<SubtitleFile> _matching(String videoName, List<File> files) {
    final Map<String, String> paths = {
      for (final file in files) _baseName(file.path): file.path,
    };
    return [
      for (final found in match(videoName, paths.keys, (name) => paths[name]!))
        found.value,
    ];
  }

  static String _extension(String name) {
    final dot = name.lastIndexOf(".");
    return dot <= 0 ? "" : name.substring(dot);
  }

  static String _withoutExtension(String name) {
    final dot = name.lastIndexOf(".");
    return dot <= 0 ? name : name.substring(0, dot);
  }

  static String _baseName(String path) {
    final cut = path.lastIndexOf(RegExp(r"[/\\]"));
    return cut < 0 ? path : path.substring(cut + 1);
  }
}
