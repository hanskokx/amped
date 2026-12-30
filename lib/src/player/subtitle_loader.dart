import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";

import "subtitle_files.dart";
import "video_engine.dart";

/// Gives a video the subtitle files that are beside it.
class SubtitleLoader {
  /// Reads network shares through [remoteFiles].
  const SubtitleLoader({required this._remoteFiles});

  static const String _module = "SubtitleLoader";

  final RemoteFiles _remoteFiles;

  /// Adds the subtitle files beside the video at [location], on this machine
  /// or on a share, to [video] as tracks to choose from. A share may ask for a
  /// login only with [ask]. A video that is no longer wanted, as [isWanted]
  /// says, gets none, which is no failure.
  FutureResult<void, AppError> add(
    String location,
    VideoEngine video, {
    required bool ask,
    required bool Function() isWanted,
  }) async {
    try {
      final Result<List<SubtitleFile>, AppError> found = await _beside(
        location,
        ask: ask,
      );
      if (found.isFailure) return Result.error(found.error, found.stackTrace);
      final List<SubtitleFile> local = [];
      for (final SubtitleFile file in found.value) {
        if (!isWanted()) return const Result.ok(null);
        local.add(
          SubtitleFile(
            location: RemoteFiles.isRemote(file.location)
                ? await _remoteFiles.fetch(file.location, ask: ask)
                : file.location,
            title: file.title,
            language: file.language,
          ),
        );
      }
      if (local.isEmpty || !isWanted()) return const Result.ok(null);
      Arcane.log(
        "Adding the subtitle files beside the video",
        level: Level.debug,
        module: _module,
        method: "add",
        metadata: {"count": "${local.length}"},
      );
      await video.addSubtitleFiles(local);
      return const Result.ok(null);
    } on Object catch (error, stackTrace) {
      // A share's URL, and an error quoting it, hold the password.
      final String text = Redaction.redactError(error);
      Arcane.log(
        "Could not look for subtitles",
        level: Level.warning,
        module: _module,
        method: "add",
        stackTrace: stackTrace,
        metadata: {"location": Redaction.redact(location), "error": text},
      );
      return Result.error(UnexpectedError(text), stackTrace);
    }
  }

  /// The subtitle files beside the video at [location]. There are none for one
  /// that is streamed from an address.
  FutureResult<List<SubtitleFile>, AppError> _beside(
    String location, {
    required bool ask,
  }) async {
    final RemoteLocation? remote = RemoteLocation.tryParse(location);
    if (remote == null) {
      return location.contains("://")
          ? const Result.ok([])
          : await SubtitleFiles.beside(location);
    }
    final List<MapEntry<String, String>> neighbours = await _remoteFiles
        .neighbours(location, SubtitleFiles.folders, ask: ask);
    final Map<String, String> urls = Map.fromEntries(neighbours);
    return Result.ok([
      for (final match in SubtitleFiles.match(
        remote.name,
        [for (final file in neighbours) file.key],
        (name) => urls[name]!,
      ))
        match.value,
    ]);
  }
}
