import "dart:async";
import "dart:math";
import "dart:typed_data";

// The package does not export the parts a share list is made of.
// ignore_for_file: implementation_imports
import "package:smb_connect/smb_connect.dart";
import "package:smb_connect/src/connect/dcerpc.dart";
import "package:smb_connect/src/connect/impl/smb2/create/smb2_create_request.dart";
import "package:smb_connect/src/connect/impl/smb2/create/smb2_create_response.dart";
import "package:smb_connect/src/connect/impl/smb2/dcerpc.dart";
import "package:smb_connect/src/connect/impl/smb2/io/smb2_read_request.dart";
import "package:smb_connect/src/connect/impl/smb2/io/smb2_read_response.dart";
import "package:smb_connect/src/connect/impl/smb2/smb2_constants.dart";
import "package:smb_connect/src/connect/smb_transport.dart";
import "package:smb_connect/src/connect/smb_tree.dart";
import "package:smb_connect/src/dcerpc/msrpc/msrpc_share_enum.dart";
import "package:smb_connect/src/smb/file_entry.dart";
import "package:smb_connect/src/smb/request_param.dart";
import "package:smb_connect/src/smb_constants.dart";

/// The shares of the server [tree] is connected to, over SMB 2.
///
/// A server cuts a long list into several messages. `SmbConnect.listShares`
/// never reads past the first, and fails on such a list.
Future<List<FileEntry>> listSmb2Shares(
  SmbTree tree,
  SmbTransport transport,
) async {
  final host = transport.host;
  const pipe = r"\srvsvc";
  final open = Smb2CreateRequest(transport.config, pipe)
    ..setCreateDisposition(Smb2Constants.FILE_OPEN)
    ..setCreateOptions(0)
    ..setFileAttributes(SmbConstants.ATTR_NORMAL)
    ..setDesiredAccess(DcerpcBase.pipeAccess)
    ..setShareAccess(SmbConstants.DEFAULT_SHARING)
    ..setFullUNCPath(null, host, "\\$host\\${SmbConnect.IPC_SHARE}$pipe");
  tree.prepare(open);
  final opened = await transport.sendrecv<Smb2CreateResponse>(open);
  final question = MsrpcShareEnum(host);
  final answered = await _WholeAnswers(
    transport,
    tree,
    opened,
  ).sendrecv(question);
  return answered ? question.getEntries() : [];
}

/// The share pipe, handing the package each answer as one message, however
/// many the server sent it in.
class _WholeAnswers extends DcerpcSmb2 {
  _WholeAnswers(super.transport, super.tree, super.req);

  /// The header of a message, and of an answer, which each repeats.
  static const _header = 16;
  static const _answerHeader = 24;

  /// Where a message says what it is, and how long it is.
  static const _flagsAt = 3;
  static const _lengthAt = 8;
  static const _lastFlag = 0x02;

  @override
  Future<int> doSendRecieve(
    Uint8List buf,
    int offset,
    int length,
    Uint8List inB,
  ) async {
    final received = await super.doSendRecieve(buf, offset, length, inB);
    if (received == 0) return 0;
    var pending = inB.sublist(0, received);

    /// The next whole message, read on until all of it is here.
    Future<Uint8List> take() async {
      while (pending.length < _header || pending.length < _lengthOf(pending)) {
        pending = Uint8List.fromList([...pending, ...await _read()]);
      }
      final size = _lengthOf(pending);
      if (size < _header) throw const FormatException("A broken share list");
      final message = pending.sublist(0, size);
      pending = pending.sublist(size);
      return message;
    }

    var message = await take();
    var total = message.length;
    inB.setAll(0, message);
    while (inB[_flagsAt] & _lastFlag == 0) {
      message = await take();
      final added = message.length - _answerHeader;
      // The length of a message has two bytes to be said in.
      if (added <= 0 || total + added > min(0xFFFF, inB.length)) {
        throw const FormatException("The share list is too long to read");
      }
      inB.setRange(total, total + added, message, _answerHeader);
      total += added;
      inB[_flagsAt] |= message[_flagsAt] & _lastFlag;
    }
    ByteData.sublistView(inB).setUint16(_lengthAt, total, Endian.little);
    return total;
  }

  static int _lengthOf(Uint8List message) =>
      ByteData.sublistView(message).getUint16(_lengthAt, Endian.little);

  Future<Uint8List> _read() async {
    final into = Uint8List(DcerpcBase.maxRecv);
    final request = Smb2ReadRequest(
      transport.config,
      req.fileId,
      into,
      0,
      readLength: into.length,
    );
    tree.prepare(request);
    final answer = await transport.sendrecv<Smb2ReadResponse>(
      request,
      params: {RequestParam.NO_RETRY},
    );
    if (answer.dataLength <= 0) {
      throw TimeoutException("The share list broke off");
    }
    return Uint8List.sublistView(into, 0, answer.dataLength);
  }
}
