import "dart:async";
import "dart:io";

import "package:amped_media_source/amped_media_source.dart";

import "../classes/folder_kind.dart";
import "../files/folder_tags.dart";
import "../files/media_files.dart";
import "remote_file_system.dart";
import "remote_files.dart";
import "remote_location.dart";
import "share_probe.dart";

/// The files of a folder on a Samba or WebDAV share. Which of them are taken,
/// and how they are named, is up to the folder's [FolderKind].
///
/// An item's id is its path below the folder. A guest has an empty user, and
/// a server that refuses one is not asked twice.
class ShareSource extends RemoteLibrarySource implements HasBooks {
  ShareSource(
    this.connection,
    this.password, {
    this.kind = FolderKind.mixed,
    this.timeout = const Duration(seconds: 30),
    Map<RemoteScheme, RemoteFileSystemFactory>? factories,
  }) : _factories = factories ?? RemoteFiles.defaultFactories;

  /// [SourceConnection.server] is the folder's URL, without credentials.
  final SourceConnection connection;
  final String password;
  final FolderKind kind;

  /// How long connecting, and listing one folder, may take. There is no limit
  /// to a whole read.
  final Duration timeout;
  final Map<RemoteScheme, RemoteFileSystemFactory> _factories;

  /// Names a season that has no folder of its own.
  String Function(int season) seasonLabel = (season) => "Season $season";

  /// How deep the folder is searched, as deep as [RemoteFiles] does.
  static const _maxDepth = 16;

  /// The folder, signed in.
  RemoteLocation get _root {
    final folder = RemoteLocation.tryParse(connection.server);
    if (folder == null) {
      throw SourceException.problem(
        SourceProblem.notAFile,
        subject: connection.server,
      );
    }
    return connection.user.isEmpty
        ? folder
        : folder.withLogin(connection.user, password);
  }

  @override
  Future<void> check() => _connected(_listRoot);

  @override
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) async {
    if (kind.isMusic || kind == FolderKind.podcasts) {
      await _read(MediaFiles.isAudio, add, isCancelled);
    }
  }

  @override
  Future<void> loadBooks(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) async {
    if (kind == FolderKind.audiobooks) {
      await _read(MediaFiles.isAudio, add, isCancelled);
    }
  }

  @override
  Future<void> loadVideos(
    void Function(List<TrackTags> videos) add,
    bool Function() isCancelled,
  ) async {
    if (kind.takesVideo) await _read(MediaFiles.isVideo, add, isCancelled);
  }

  @override
  String streamUrl(String id) {
    final root = _root;
    return root.uri
        .replace(pathSegments: [...root.segments, ...id.split("/")])
        .toString();
  }

  /// Every call has a connection of its own, which it closes.
  @override
  void close() {}

  Future<void> _connected(
    Future<void> Function(RemoteFileSystem system, RemoteLocation root) body,
  ) async {
    final root = _root;
    final system = await ShareProbe.connect(
      _factories[root.scheme]!,
      root,
      timeout,
    );
    try {
      await body(system, root);
    } finally {
      // Not awaited: closing a dead connection must not hold up the read.
      unawaited(ShareProbe.close(system));
    }
  }

  /// What is in the source's own folder. One that may not be read is a
  /// [RemoteAuthException]: trying again would be refused again.
  Future<List<RemoteEntry>> _listRoot(
    RemoteFileSystem system,
    RemoteLocation root,
  ) async {
    try {
      return await ShareProbe.listChosen(system, root).timeout(timeout);
    } on RemoteAuthException {
      rethrow;
    } on Object catch (error) {
      if (ShareProbe.problemOf(ShareStep.folder, root, error) ==
          ShareProblem.folderForbidden) {
        throw RemoteAuthException("$error");
      }
      rethrow;
    }
  }

  /// Whether [error] says that one folder below the source's is closed or
  /// gone. Anything else may mean the rest of the share can't be read either.
  static bool _refusesFolder(Object error, RemoteLocation root) =>
      switch (error) {
        // A login that is no longer taken is not about one folder.
        RemoteAuthException(:final failure) =>
          failure.status == HttpStatus.forbidden,
        _ => switch (ShareProbe.problemOf(ShareStep.folder, root, error)) {
          ShareProblem.folderForbidden || ShareProblem.folderNotFound => true,
          _ => false,
        },
      };

  /// Hands the files [accept]ed to [add], a folder at a time.
  Future<void> _read(
    bool Function(String name) accept,
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) => _connected((system, root) async {
    Future<void> walk(List<String> below) async {
      if (isCancelled()) return;
      final List<RemoteEntry> entries;
      if (below.isEmpty) {
        entries = await _listRoot(system, root);
      } else {
        try {
          entries = await system
              .list("/${[...root.segments, ...below].join("/")}")
              .timeout(timeout);
        } on Object catch (error) {
          if (_refusesFolder(error, root)) return;
          rethrow;
        }
      }
      final found = [
        for (final entry in entries)
          if (!entry.isDirectory && accept(entry.name))
            _tags(root, [...below, entry.name]),
      ];
      if (found.isNotEmpty) add(found);
      if (below.length >= _maxDepth) return;
      for (final entry in entries) {
        // A name ending in `$` is a hidden share.
        if (entry.isDirectory && !entry.name.endsWith(r"$")) {
          await walk([...below, entry.name]);
        }
      }
    }

    await walk(const []);
  });

  /// What is known of the file at [parts] below the folder, from its names.
  TrackTags _tags(RemoteLocation root, List<String> parts) {
    final location = SourceLocation.build(connection.id, parts.join("/"));
    final file = parts.last;
    final dot = file.lastIndexOf(".");
    final stem = dot > 0 ? file.substring(0, dot) : file;
    if (kind.isMusic) {
      // Videos of which nothing is said are no one's and on no album.
      final folders = MediaFiles.isVideo(file)
          ? const <String>[]
          : parts.sublist(0, parts.length - 1);
      return TrackTags(
        location,
        artist: folders.length > 1 ? folders[folders.length - 2] : null,
        album: folders.lastOrNull,
        title: stem,
      );
    }
    final folder = "/${root.name.isEmpty ? root.host : root.name}";
    final named = folderTags(
      TrackTags("$folder/${parts.join("/")}"),
      folder: folder,
      kind: kind,
      seasonLabel: seasonLabel,
    );
    return TrackTags(
      location,
      artist: named.artist,
      album: named.album,
      title: named.title,
      trackNumber: named.trackNumber,
      discNumber: named.discNumber,
    );
  }
}
