import "dart:async";
import "dart:io";

import "package:amped_media_source/amped_media_source.dart";
import "package:smb_connect/smb_connect.dart";
// The package does not export what it throws.
// ignore: implementation_imports
import "package:smb_connect/src/exceptions.dart" show SmbException;

import "remote_file_system.dart";
import "remote_location.dart";
import "smb1_listing.dart";

/// A Samba (SMB 1 / 2) share, through the pure-Dart `smb_connect`.
class SmbFileSystem implements RemoteFileSystem {
  SmbFileSystem._(this._connection);

  final SmbConnect _connection;

  static Future<SmbFileSystem> connect(RemoteLocation location) async {
    final user = location.userName;
    try {
      final connection = await SmbConnect.connectAuth(
        host: location.host,
        domain: location.domain,
        username: user ?? "guest",
        password: location.password ?? "",
        forceSmb1: location.smb1Only,
      );
      return SmbFileSystem._(connection);
    } on Object catch (error) {
      // Not reaching the server is not a login problem; the rest (a
      // refused logon, no guest access) is.
      if (error is SocketException ||
          error is TimeoutException ||
          error.toString().startsWith("Can't connect")) {
        rethrow;
      }
      // Its text is only its type; the message is the server's status.
      throw RemoteAuthException(
        error is SmbException ? error.message : "$error",
      );
    }
  }

  @override
  Future<List<RemoteEntry>> list(String path) async {
    // The root of a server holds its shares.
    final List<SmbFile> files;
    if (path == "/") {
      files = await _connection.listShares();
    } else {
      final folder = await _connection.file(_folder(path));
      if (!folder.isExists) {
        throw RemoteFileException.problem(
          SourceProblem.fileNotFound,
          subject: path,
        );
      }
      files = _connection.transport.isSMB2()
          ? await _connection.listFiles(folder)
          // The tree the folder was found on: the connection ends it. Ending
          // one here would leave an unread answer in the way of the next.
          : _connection.mapFileEntries(
              folder,
              await listSmb1Folder(
                await _connection.shareTree(folder.share),
                _connection.transport,
                folder,
              ),
            );
    }
    return [
      for (final file in files)
        if (_name(file.name) case final name
            when name.isNotEmpty && name != "." && name != "..")
          RemoteEntry(name, isDirectory: path == "/" || file.isDirectory()),
    ];
  }

  @override
  Future<void> download(
    String path,
    File destination, {
    void Function(int received, int? total)? onProgress,
  }) async {
    final file = await _connection.file(path);
    if (!file.isExists)
      throw RemoteFileException.problem(
        SourceProblem.fileNotFound,
        subject: path,
      );
    final sink = destination.openWrite();
    var received = 0;
    try {
      await sink.addStream(
        (await _connection.openRead(file)).map((chunk) {
          received += chunk.length;
          onProgress?.call(received, file.size);
          return chunk;
        }),
      );
    } finally {
      await sink.close();
    }
  }

  @override
  Future<int> size(String path) async {
    final file = await _connection.file(path);
    if (!file.isExists)
      throw RemoteFileException.problem(
        SourceProblem.fileNotFound,
        subject: path,
      );
    return file.size;
  }

  @override
  Stream<List<int>> openRead(String path, int start, [int? end]) async* {
    final file = await _connection.file(path);
    if (!file.isExists)
      throw RemoteFileException.problem(
        SourceProblem.fileNotFound,
        subject: path,
      );
    yield* await _connection.openRead(file, start, end);
  }

  @override
  Future<void> close() => _connection.close();

  static String _folder(String path) => path.endsWith("/") ? path : "$path/";

  static String _name(String name) =>
      name.endsWith("/") ? name.substring(0, name.length - 1) : name;
}
