import "dart:async";
import "dart:io";

import "package:amped_media_source/amped_media_source.dart";
// The package does not export the parts a listing is made of.
// ignore_for_file: implementation_imports
import "package:smb_connect/smb_connect.dart";
import "package:smb_connect/src/configuration.dart";
import "package:smb_connect/src/connect/common/common_server_message_block_request.dart";
import "package:smb_connect/src/connect/common/common_server_message_block_response.dart";
import "package:smb_connect/src/connect/impl/smb1/smb1_files_enumerator.dart";
import "package:smb_connect/src/connect/impl/smb1/trans/smb_com_transaction.dart";
import "package:smb_connect/src/connect/impl/smb1/trans/smb_com_transaction_response.dart";
import "package:smb_connect/src/connect/smb_transport.dart";
import "package:smb_connect/src/connect/smb_tree.dart";
import "package:smb_connect/src/exceptions.dart" show SmbException;
import "package:smb_connect/src/smb/file_entry.dart";
import "package:smb_connect/src/smb/nt_status.dart";
import "package:smb_connect/src/smb/request_param.dart";
import "package:smb_connect/src/smb_constants.dart";

import "remote_file_system.dart";

/// What is in [folder], over SMB 1.
///
/// `SmbConnect.listFiles` asks for pages until its enumerator says the search
/// ended, which it never does after a refusal or a lost answer. No request is
/// sent then either, so that loop stops the whole isolate. Here a refusal is
/// thrown, and [readSmb1Pages] ends whatever else goes on without an end.
Future<List<FileEntry>> listSmb1Folder(
  SmbTree tree,
  SmbTransport transport,
  SmbFile folder,
) async {
  final checked = _CheckedTransport(transport, folder.path);
  final search = Smb1FilesEnumerator(
    tree,
    checked,
    folder,
    "*",
    SmbConstants.ATTR_DIRECTORY |
        SmbConstants.ATTR_HIDDEN |
        SmbConstants.ATTR_SYSTEM,
  );
  try {
    return await readSmb1Pages(
      next: search.next,
      canNext: () => !checked.ended && search.canNext(),
    );
  } finally {
    // Only a search the server opened is there to close.
    if (checked.opened) {
      try {
        await search.close().timeout(transport.waitResponseTimeout);
      } on Object {
        // The listing has its answer; there is nothing to add to it.
      }
    }
  }
}

/// Joins the pages [next] gives while [canNext], and always ends: a page that
/// is missing, or that is the one before it again, is a [TimeoutException],
/// and a later page with nothing on it is the last.
Future<List<T>> readSmb1Pages<T>({
  required Future<List<T>?> Function() next,
  required bool Function() canNext,
}) async {
  final all = <T>[];
  List<T>? previous;
  while (canNext()) {
    final page = await next();
    if (page == null || identical(page, previous)) {
      throw TimeoutException("The folder's listing broke off");
    }
    if (previous != null && page.isEmpty) break;
    all.addAll(page);
    previous = page;
  }
  return all;
}

/// The transport of a search, which throws what the server answers instead of
/// files. `smb_connect` drops both that and an answer that never came.
class _CheckedTransport implements SmbTransport {
  _CheckedTransport(this._transport, this._path);

  final SmbTransport _transport;
  final String _path;

  /// Whether the server has begun the search.
  bool opened = false;

  /// Whether the server said there are no files, or no more of them.
  bool ended = false;

  @override
  Configuration get config => _transport.config;

  @override
  Future<SmbComTransactionResponse> sendrecvComTransaction(
    SmbComTransaction request,
    SmbComTransactionResponse response, [
    Set<RequestParam>? params,
  ]) async {
    await _transport.sendrecvComTransaction(request, response, params);
    if (!response.isReceived()) {
      throw TimeoutException("No answer to the folder's listing");
    }
    final code = response.errorCode;
    if (code == NtStatus.NT_STATUS_OK) {
      opened = true;
      return response;
    }
    switch (SmbException.getStatusByCode(code)) {
      // A folder without even "." and "..", such as the top of a drive.
      case NtStatus.NT_STATUS_NO_SUCH_FILE || NtStatus.NT_STATUS_NO_MORE_FILES:
        ended = true;
        response.results = [];
        return response;
      case NtStatus.NT_STATUS_ACCESS_DENIED ||
          NtStatus.NT_STATUS_NETWORK_ACCESS_DENIED:
        throw const RemoteAuthException.problem(
          SourceProblem.serverAnswered,
          status: HttpStatus.forbidden,
        );
      case final status when SmbConnect.responseStatusNotFound(status):
        throw RemoteFileException.problem(
          SourceProblem.fileNotFound,
          subject: _path,
        );
      case final status:
        throw SmbException(SmbException.getMessageByCode(status));
    }
  }

  @override
  Future<T> sendrecv<T extends CommonServerMessageBlockResponse>(
    CommonServerMessageBlockRequest request, {
    CommonServerMessageBlockResponse? response,
    Set<RequestParam>? params,
  }) => _transport.sendrecv<T>(request, response: response, params: params);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
