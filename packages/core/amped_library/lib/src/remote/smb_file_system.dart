import "dart:async";
import "dart:io";

import "package:smb_connect/smb_connect.dart";

import "remote_file_system.dart";
import "remote_location.dart";
import "smb1_listing.dart";
import "smb2_share_listing.dart";
import "smb_access.dart";

/// A Samba (SMB 1 / 2) share, through the pure-Dart `smb_connect`.
class SmbFileSystem implements RemoteFileSystem {
  SmbFileSystem._(this._connection);

  final SmbConnect _connection;

  static Future<SmbFileSystem> connect(RemoteLocation location) async =>
      SmbFileSystem._(await connectToSamba(location));

  @override
  Future<List<RemoteEntry>> list(String path) async {
    // The root of a server holds its shares.
    final List<SmbFile> files;
    if (path == "/" && _connection.transport.isSMB2()) {
      final shares = await listSmb2Shares(
        await _connection.shareTree(SmbConnect.IPC_SHARE),
        _connection.transport,
      );
      return [
        for (final share in shares)
          if (_name(share.getName()) case final name when name.isNotEmpty)
            RemoteEntry(name, isDirectory: true),
      ];
    } else if (path == "/") {
      files = await _connection.listShares();
    } else {
      final folder = await existingSmbFile(
        _connection,
        _folder(path),
        subject: path,
      );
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
    final file = await existingSmbFile(_connection, path);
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
    final file = await existingSmbFile(_connection, path);
    return file.size;
  }

  @override
  Stream<List<int>> openRead(String path, int start, [int? end]) async* {
    final file = await existingSmbFile(_connection, path);
    yield* await _connection.openRead(file, start, end);
  }

  @override
  Future<void> close() => _connection.close();

  static String _folder(String path) => path.endsWith("/") ? path : "$path/";

  static String _name(String name) =>
      name.endsWith("/") ? name.substring(0, name.length - 1) : name;
}
