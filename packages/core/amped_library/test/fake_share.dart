import "dart:async";

import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";

/// A share kept in memory, built from the paths of its files.
class FakeShare implements RemoteFileSystem {
  FakeShare(Iterable<String> files) {
    files.forEach(add);
  }

  final Map<String, List<RemoteEntry>> tree = {"/": []};

  /// What listing a path throws, instead of answering.
  final Map<String, Object> failures = {};

  /// Paths whose listing never answers.
  final Set<String> silent = {};

  /// Whether connecting never answers.
  bool unreachable = false;

  /// What closing throws.
  Object? closeFailure;

  /// How long each listing takes.
  Duration? delay;

  /// Listing waits for this.
  Future<void>? gate;

  /// What connecting throws, instead of answering.
  Object? refuse;

  /// Says what connecting to a location throws; null for nothing.
  Object? Function(RemoteLocation location)? accepts;

  /// What connecting to a location waits for.
  Future<void>? Function(RemoteLocation location)? slowTo;

  final List<RemoteLocation> connections = [];
  int closed = 0;

  /// Puts the file at [path] (`/Music/a.mp3`) and its folders on the share.
  void add(String path) {
    final parts = path.split("/").where((part) => part.isNotEmpty).toList();
    var folder = "/";
    for (var i = 0; i < parts.length; i++) {
      final isDirectory = i < parts.length - 1;
      final entries = tree.putIfAbsent(folder, () => []);
      if (!entries.any((entry) => entry.name == parts[i])) {
        entries.add(RemoteEntry(parts[i], isDirectory: isDirectory));
      }
      folder = folder == "/" ? "/${parts[i]}" : "$folder/${parts[i]}";
    }
  }

  Future<RemoteFileSystem> connect(RemoteLocation location) async {
    connections.add(location);
    if (unreachable) return Completer<RemoteFileSystem>().future;
    await slowTo?.call(location);
    // The share libraries throw strings and errors, not only exceptions.
    // ignore: only_throw_errors
    if (refuse ?? accepts?.call(location) case final error?) throw error;
    return this;
  }

  Map<RemoteScheme, RemoteFileSystemFactory> get factories => {
    RemoteScheme.smb: connect,
    RemoteScheme.webdav: connect,
  };

  @override
  Future<List<RemoteEntry>> list(String path) async {
    await gate;
    if (delay case final delay?) await Future<void>.delayed(delay);
    if (silent.contains(path)) return Completer<List<RemoteEntry>>().future;
    // ignore: only_throw_errors
    if (failures[path] case final failure?) throw failure;
    final entries = tree[path];
    if (entries == null) {
      throw RemoteFileException.problem(
        SourceProblem.fileNotFound,
        subject: path,
      );
    }
    return entries;
  }

  @override
  Future<void> close() async {
    closed++;
    // ignore: only_throw_errors
    if (closeFailure case final failure?) throw failure;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
