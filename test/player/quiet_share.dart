import "dart:async";

import "package:amped/src/player/subtitle_files.dart";
import "package:amped_library/amped_library.dart";

import "quiet_outputs.dart";

/// A network share that copies and serves nothing, and writes down what it is
/// asked.
class QuietShare extends RemoteFiles {
  /// The locations asked for, each with whether a login may be asked for.
  final List<(String location, bool ask)> fetched = [];
  final List<(String location, bool ask)> streamed = [];
  final List<(String location, bool ask)> listed = [];

  /// The folder the copies are in.
  String copies = "/copy";

  /// The names of the files beside every file.
  List<String> beside = [];

  /// What a fetch and a stream fail with, given the location.
  Object? Function(String location)? failure;

  /// Holds every call back until it completes.
  Completer<void>? gate;

  /// Reports how the copy asked for last is coming along.
  void Function(RemoteProgress progress)? onProgress;

  Future<String> _name(String location) async {
    await gate?.future;
    if (failure?.call(location) case final error?) {
      Error.throwWithStackTrace(error, StackTrace.current);
    }
    return RemoteLocation.tryParse(location)!.name;
  }

  @override
  Future<String> fetch(
    String location, {
    void Function(RemoteProgress progress)? onProgress,
    bool ask = true,
  }) async {
    fetched.add((location, ask));
    this.onProgress = onProgress;
    return "$copies/${await _name(location)}";
  }

  @override
  Future<String> stream(String location, {bool ask = true}) async {
    streamed.add((location, ask));
    return "http://127.0.0.1/0/${await _name(location)}";
  }

  @override
  Future<List<MapEntry<String, String>>> neighbours(
    String location,
    List<String> subfolders, {
    bool ask = true,
  }) async {
    listed.add((location, ask));
    await gate?.future;
    final remote = RemoteLocation.tryParse(location)!;
    return [for (final name in beside) MapEntry(name, remote.sibling(name))];
  }
}

/// A [QuietVideo] that writes down the subtitles it is given.
class SubtitledVideo extends QuietVideo {
  final List<SubtitleFile> added = [];

  /// What adding subtitles fails with.
  Object? failure;

  @override
  Future<void> addSubtitleFiles(List<SubtitleFile> files) async {
    if (failure case final error?) {
      Error.throwWithStackTrace(error, StackTrace.current);
    }
    added.addAll(files);
  }
}
