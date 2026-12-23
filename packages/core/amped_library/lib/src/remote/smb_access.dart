import "dart:async";
import "dart:io";

import "package:amped_media_source/amped_media_source.dart";
import "package:smb_connect/smb_connect.dart";
// The package does not export what it throws.
// ignore: implementation_imports
import "package:smb_connect/src/exceptions.dart" show SmbException;

import "remote_file_system.dart";
import "remote_location.dart";

/// Signs in to a Samba server, as [SmbConnect.connectAuth] does.
typedef SmbConnector = Future<SmbConnect> Function({
  required String host,
  required String username,
  required String password,
  required String domain,
  bool forceSmb1,
});

/// Connects to the server of [location] with its login, as a guest without
/// one, and over SMB 1 where the location asks for it. A login the server
/// refuses is a [RemoteAuthException]; not reaching it is thrown as it is.
Future<SmbConnect> connectToSamba(
  RemoteLocation location, {
  SmbConnector connect = SmbConnect.connectAuth,
}) async {
  try {
    return await connect(
      host: location.host,
      domain: location.domain,
      username: location.userName ?? "guest",
      password: location.password ?? "",
      forceSmb1: location.smb1Only,
    );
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

/// The file or folder at [path] on [connection]. One that is not there is a
/// [SourceProblem.fileNotFound], which names it as [subject] ([path] without
/// one).
Future<SmbFile> existingSmbFile(
  SmbConnect connection,
  String path, {
  String? subject,
}) async {
  final file = await connection.file(path);
  if (!file.isExists) {
    throw RemoteFileException.problem(
      SourceProblem.fileNotFound,
      subject: subject ?? path,
    );
  }
  return file;
}
