import "dart:async";
import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
// The package does not export what it throws.
// ignore: implementation_imports
import "package:smb_connect/src/exceptions.dart" show SmbConnectException;

import "../classes/folder_kind.dart";
import "../files/media_files.dart";
import "remote_file_system.dart";
import "remote_files.dart";
import "remote_location.dart";

/// The tests a share goes through, in order.
enum ShareStep { server, signIn, folder, contents }

/// Why a test failed.
enum ShareProblem {
  hostNotFound,
  unreachable,
  timedOut,
  badCertificate,
  loginRefused,
  guestRefused,
  noCommonVersion,
  folderNotFound,

  /// The account may not read the folder.
  folderForbidden,
  other,
}

/// The test [step] failed with [problem].
class ShareFailure implements Exception {
  const ShareFailure(this.step, this.problem, [this.reason]);

  final ShareStep step;
  final ShareProblem problem;

  /// What was thrown, for a screen to word, or null when nothing was.
  final SourceFailure? reason;

  /// The English of [reason], for the log.
  String get detail => reason?.english ?? "";

  @override
  String toString() => "ShareFailure: ${step.name}, ${problem.name} $detail";
}

/// Opens a connection to [port] on [host] and drops it again.
typedef PortOpener = Future<void> Function(
  String host,
  int port,
  Duration timeout,
);

/// Tests a network share one step at a time, so that what is wrong with an
/// address, a login or a folder can be told apart. Each step gets [timeout]
/// and ends its own connection; what goes wrong is a [ShareFailure].
class ShareProbe {
  ShareProbe({
    Map<RemoteScheme, RemoteFileSystemFactory>? factories,
    PortOpener? open,
    this.timeout = const Duration(seconds: 15),
  }) : _factories = factories ?? RemoteFiles.defaultFactories,
       _open = open ?? _openSocket;

  final Map<RemoteScheme, RemoteFileSystemFactory> _factories;
  final PortOpener _open;

  /// How long one step may take.
  final Duration timeout;

  /// How many folders below the chosen one [hasPlayable] looks into.
  static const _depthLimit = 16;

  /// Checks that the server answers on the share's port. For Samba that is
  /// always 445: `smb_connect` connects there whatever the address says.
  Future<void> reach(RemoteLocation location) => _step(
    ShareStep.server,
    location,
    () {
      final port = switch (location.scheme) {
        RemoteScheme.smb => 445,
        RemoteScheme.webdav => location.port ?? (location.secure ? 443 : 80),
      };
      return _open(location.host, port, timeout).timeout(timeout);
    },
  );

  /// Signs in and names the folders at [location]; null when a Samba server
  /// will not list its shares, or names none a user could pick.
  Future<List<String>?> signIn(RemoteLocation location) => _step(
    ShareStep.signIn,
    location,
    () => _connected(location, (system) => _listed(system, location)),
  );

  /// Subfolder names of [location], sorted without regard to case; null as
  /// [signIn] gives it, for the shares of a Samba server.
  Future<List<String>?> folders(RemoteLocation location) => _step(
    ShareStep.folder,
    location,
    () => _connected(location, (system) => _listed(system, location)),
  );

  /// The folders at [location], or null where there is no list of shares to be
  /// had, which leaves the share to be typed.
  static Future<List<String>?> _listed(
    RemoteFileSystem system,
    RemoteLocation location,
  ) async {
    final listsShares =
        location.scheme == RemoteScheme.smb && location.path == "/";
    try {
      final names = await _folderNames(system, location);
      // smb_connect also names no shares when asking for them failed.
      return listsShares && names.isEmpty ? null : names;
    } on TimeoutException {
      rethrow;
    } on SocketException {
      rethrow;
    } on RemoteAuthException {
      rethrow;
    } on Object catch (error, stackTrace) {
      if (!listsShares) rethrow;
      Arcane.log(
        "Could not list the server's shares",
        metadata: {"server": location.host, "error": "$error"},
        stackTrace: stackTrace,
        level: Level.warning,
        module: "ShareProbe",
      );
      return null;
    }
  }

  /// Whether there is a file [kind] takes in [location] or below it; null
  /// when that can't be told: the time ran out first, or nothing was found
  /// and a folder below could not be listed.
  Future<bool?> hasPlayable(RemoteLocation location, FolderKind kind) async {
    final clock = Stopwatch()..start();
    try {
      return await _step(
        ShareStep.contents,
        location,
        () => _connected(
          location,
          (system) => _search(system, location, kind, clock),
        ),
      );
    } on ShareFailure catch (failure) {
      if (failure.problem == ShareProblem.timedOut) return null;
      rethrow;
    }
  }

  /// [hasPlayable], breadth first from [location].
  Future<bool?> _search(
    RemoteFileSystem system,
    RemoteLocation location,
    FolderKind kind,
    Stopwatch clock,
  ) async {
    final root = location.path;
    var folders = [root];
    var skipped = false;
    for (var depth = 0; depth <= _depthLimit && folders.isNotEmpty; depth++) {
      final below = <String>[];
      for (final folder in folders) {
        // The caller has given up: don't keep listing behind its back.
        if (clock.elapsed >= timeout) return null;
        final List<RemoteEntry> entries;
        try {
          entries = folder == root
              ? await listChosen(system, location)
              : await system.list(folder);
        } on Object {
          if (folder == root) rethrow;
          skipped = true;
          continue;
        }
        for (final entry in entries) {
          if (!entry.isDirectory) {
            if (_takes(kind, entry.name)) return true;
          } else if (!entry.name.endsWith(r"$")) {
            below.add(
              folder == "/" ? "/${entry.name}" : "$folder/${entry.name}",
            );
          }
        }
      }
      folders = below;
    }
    return skipped ? null : false;
  }

  static bool _takes(FolderKind kind, String name) =>
      (kind.takesAudio && MediaFiles.isAudio(name)) ||
      (kind.takesVideo && MediaFiles.isVideo(name));

  /// What is in the folder at [location]. A Samba share the account may not
  /// use answers as if it weren't there, so that is told apart here, as a
  /// [RemoteAuthException].
  static Future<List<RemoteEntry>> listChosen(
    RemoteFileSystem system,
    RemoteLocation location,
  ) async {
    try {
      return await system.list(location.path);
    } on RemoteFileException catch (error) {
      if (location.scheme == RemoteScheme.smb &&
          error.failure.problem == SourceProblem.fileNotFound &&
          location.segments.isNotEmpty &&
          await _isClosedShare(system, location.segments.first)) {
        throw const RemoteAuthException.problem(
          SourceProblem.serverAnswered,
          status: HttpStatus.forbidden,
        );
      }
      rethrow;
    }
  }

  /// Whether the server lists [share] but its root cannot be found.
  static Future<bool> _isClosedShare(
    RemoteFileSystem system,
    String share,
  ) async {
    final String name;
    try {
      final wanted = share.toLowerCase();
      final shares = await system.list("/");
      name = shares
          .firstWhere((entry) => entry.name.toLowerCase() == wanted)
          .name;
    } on Object {
      // Not listed, or no list to be had: there is nothing to go on.
      return false;
    }
    try {
      await system.list("/$name");
      return false;
    } on RemoteFileException catch (error) {
      return error.failure.problem == SourceProblem.fileNotFound;
    }
  }

  /// The folders at [location], without the hidden shares, whose names end in
  /// `$`.
  static Future<List<String>> _folderNames(
    RemoteFileSystem system,
    RemoteLocation location,
  ) async => [
    for (final entry in await listChosen(system, location))
      if (entry.isDirectory && !entry.name.endsWith(r"$")) entry.name,
  ]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

  /// Runs [body] on a connection to [location], which is closed afterwards,
  /// within [timeout] for both.
  Future<T> _connected<T>(
    RemoteLocation location,
    Future<T> Function(RemoteFileSystem system) body,
  ) async {
    final clock = Stopwatch()..start();
    final system = await connect(
      _factories[location.scheme]!,
      location,
      timeout,
    );
    try {
      return await body(system).timeout(timeout - clock.elapsed);
    } finally {
      // Not awaited: closing a dead connection must not hold up the answer.
      unawaited(close(system));
    }
  }

  /// Opens a connection to [location] with [factory], within [timeout].
  static Future<RemoteFileSystem> connect(
    RemoteFileSystemFactory factory,
    RemoteLocation location,
    Duration timeout,
  ) async {
    final opening = factory(location);
    try {
      return await opening.timeout(timeout);
    } on TimeoutException {
      // It may still open, and then has to be closed.
      unawaited(opening.then(close, onError: (Object _) {}));
      rethrow;
    }
  }

  /// Closes [system], whatever comes of it.
  static Future<void> close(RemoteFileSystem system) async {
    try {
      await system.close();
    } on Object {
      // What was asked of it has its answer; there is nothing to add.
    }
  }

  /// Runs [body], turning what it throws into a [ShareFailure] of [step].
  Future<T> _step<T>(
    ShareStep step,
    RemoteLocation location,
    Future<T> Function() body,
  ) async {
    try {
      return await body();
    } on Object catch (error) {
      throw ShareFailure(
        step,
        problemOf(step, location, error),
        sourceFailureOf(error),
      );
    }
  }

  /// What [error], thrown in [step] at [location], says is wrong.
  static ShareProblem problemOf(
    ShareStep step,
    RemoteLocation location,
    Object error,
  ) => switch (error) {
    TimeoutException() => ShareProblem.timedOut,
    SocketException(:final message)
        when message.contains("Failed host lookup") =>
      ShareProblem.hostNotFound,
    SocketException() => ShareProblem.unreachable,
    TlsException() => ShareProblem.badCertificate,
    RemoteAuthException(:final failure)
        when failure.status == HttpStatus.forbidden =>
      ShareProblem.folderForbidden,
    RemoteAuthException() when step != ShareStep.signIn =>
      ShareProblem.folderForbidden,
    RemoteAuthException() =>
      location.user == null
          ? ShareProblem.guestRefused
          : ShareProblem.loginRefused,
    RemoteFileException(:final failure)
        when failure.problem == SourceProblem.fileNotFound =>
      ShareProblem.folderNotFound,
    HttpException(message: "HTTP 404") => ShareProblem.folderNotFound,
    HttpException(message: "HTTP 403") => ShareProblem.folderForbidden,
    // Past signing in a version is agreed on, so what the library throws there
    // is about something else.
    SmbConnectException() when step == ShareStep.signIn =>
      ShareProblem.noCommonVersion,
    String() when error.startsWith("Can't connect") =>
      ShareProblem.noCommonVersion,
    // smb_connect throws the server's status as its message.
    String() when error.contains("ccess is denied") =>
      ShareProblem.folderForbidden,
    _ => ShareProblem.other,
  };

  static Future<void> _openSocket(
    String host,
    int port,
    Duration timeout,
  ) async => (await Socket.connect(host, port, timeout: timeout)).destroy();
}
