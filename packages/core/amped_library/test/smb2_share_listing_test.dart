import "dart:async";
import "dart:math";
import "dart:typed_data";

import "package:amped_library/src/remote/smb2_share_listing.dart";
import "package:flutter_test/flutter_test.dart";
// The package does not export the parts a share list is made of.
// ignore_for_file: implementation_imports
import "package:smb_connect/src/configuration.dart";
import "package:smb_connect/src/connect/common/common_server_message_block_request.dart";
import "package:smb_connect/src/connect/common/common_server_message_block_response.dart";
import "package:smb_connect/src/connect/impl/base_configuration.dart";
import "package:smb_connect/src/connect/impl/smb2/create/smb2_create_request.dart";
import "package:smb_connect/src/connect/impl/smb2/create/smb2_create_response.dart";
import "package:smb_connect/src/connect/impl/smb2/io/smb2_read_request.dart";
import "package:smb_connect/src/connect/impl/smb2/io/smb2_read_response.dart";
import "package:smb_connect/src/connect/impl/smb2/ioctl/smb2_ioctl_request.dart";
import "package:smb_connect/src/connect/impl/smb2/ioctl/smb2_ioctl_response.dart";
import "package:smb_connect/src/connect/smb_transport.dart";
import "package:smb_connect/src/connect/smb_tree.dart";
import "package:smb_connect/src/smb/ntlm_password_authenticator.dart";
import "package:smb_connect/src/smb/request_param.dart";

/// How much of an answer a Samba server puts in one message.
const _fragmentSize = 4280;

class _Tree implements SmbTree {
  @override
  void prepare(CommonServerMessageBlockRequest request) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A server's share pipe: it accepts the binding, then answers the question
/// for its shares with [messages], the first one at once and the rest to the
/// reads that follow.
class _Transport implements SmbTransport {
  _Transport(this.messages);

  final List<Uint8List> messages;
  int _transceived = 0;
  int _next = 0;

  @override
  final Configuration config = BaseConfiguration(
    credentials: NtlmPasswordAuthenticator(),
    username: "",
    password: "",
    domain: "",
  );

  @override
  String get host => "nas";

  @override
  Future<T> sendrecv<T extends CommonServerMessageBlockResponse>(
    CommonServerMessageBlockRequest request, {
    CommonServerMessageBlockResponse? response,
    Set<RequestParam>? params,
  }) async {
    switch (request) {
      case Smb2CreateRequest():
        return Smb2CreateResponse(config, r"\srvsvc") as T;
      case Smb2IoctlRequest(:final outputBuffer?):
        final message = _transceived++ == 0 ? _bindAck() : messages[_next++];
        final length = _copy(message, outputBuffer);
        return (Smb2IoctlResponse(config)..outputLength = length) as T;
      case Smb2ReadRequest(:final outputBuffer):
        final read = Smb2ReadResponse(config, outputBuffer, 0);
        if (_next < messages.length) {
          read.dataLength = _copy(messages[_next++], outputBuffer);
        }
        return read as T;
      default:
        throw StateError("Unexpected request: $request");
    }
  }

  static int _copy(Uint8List from, Uint8List to) {
    to.setRange(0, from.length, from);
    return from.length;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Little-endian bytes, as DCE/RPC is written here.
class _Bytes {
  final _bytes = <int>[];

  int get length => _bytes.length;

  void int8(int value) => _bytes.add(value & 0xFF);

  void int16(int value) {
    int8(value);
    int8(value >> 8);
  }

  void int32(int value) {
    int16(value);
    int16(value >> 16);
  }

  void add(List<int> bytes) => _bytes.addAll(bytes);

  /// A string as NDR has it: its sizes, its UTF-16 text and its end.
  void string(String value) {
    int32(value.length + 1);
    int32(0);
    int32(value.length + 1);
    for (final unit in value.codeUnits) {
      int16(unit);
    }
    int16(0);
    while (length % 4 != 0) {
      int8(0);
    }
  }

  Uint8List take() => Uint8List.fromList(_bytes);
}

/// One DCE/RPC message of [type] around [body].
Uint8List _message(int type, int flags, List<int> body) {
  final message = _Bytes()
    ..int8(5)
    ..int8(0)
    ..int8(type)
    ..int8(flags)
    ..int32(0x10)
    ..int16(16 + body.length)
    ..int16(0)
    ..int32(1)
    ..add(body);
  return message.take();
}

Uint8List _bindAck() {
  final body = _Bytes()
    ..int16(_fragmentSize)
    ..int16(_fragmentSize)
    ..int32(1)
    ..int16(0) // No secondary address.
    ..int16(0) // Alignment.
    ..int32(1) // One result,
    ..int16(0) // which accepts.
    ..int16(0)
    ..add(List.filled(20, 0));
  return _message(12, 3, body.take());
}

/// The answer naming [names], cut into messages as a server cuts it.
List<Uint8List> _shareList(List<String> names, {String comment = ""}) {
  final list = _Bytes()
    ..int32(1) // Level.
    ..int32(1) // The union's case.
    ..int32(0x20000) // The container,
    ..int32(names.length)
    ..int32(0x20004) // and its array.
    ..int32(names.length);
  for (var i = 0; i < names.length; i++) {
    list
      ..int32(0x20008)
      ..int32(0)
      ..int32(0x2000C);
  }
  for (final name in names) {
    list
      ..string(name)
      ..string(comment);
  }
  list
    ..int32(names.length)
    ..int32(0) // No resume handle.
    ..int32(0); // Success.

  final stub = list.take();
  const room = _fragmentSize - 24;
  return [
    for (var at = 0; at < stub.length; at += room)
      _message(
        2,
        (at == 0 ? 1 : 0) | (at + room >= stub.length ? 2 : 0),
        (_Bytes()
              ..int32(stub.length - at)
              ..int32(0) // Context and cancel count.
              ..add(stub.sublist(at, min(at + room, stub.length))))
            .take(),
      ),
  ];
}

Future<List<String>> _list(List<Uint8List> messages) async => [
  for (final share in await listSmb2Shares(_Tree(), _Transport(messages)))
    share.getName(),
];

void main() {
  test("reads a share list that fits one message", () async {
    final messages = _shareList(["Music", "Videos", r"IPC$"]);

    expect(messages, hasLength(1));
    expect(await _list(messages), ["Music", "Videos", r"IPC$"]);
  });

  test("reads a share list that takes several messages", () async {
    final names = [for (var i = 0; i < 120; i++) "Share $i"];
    final messages = _shareList(names, comment: "A folder of the server");

    expect(messages.length, greaterThan(2));
    expect(await _list(messages), names);
  });

  test("reads a share list whose messages arrive in pieces", () async {
    final names = [for (var i = 0; i < 120; i++) "Share $i"];
    final pieces = [
      for (final message in _shareList(names, comment: "A folder"))
        for (var at = 0; at < message.length; at += 1000)
          message.sublist(at, min(at + 1000, message.length)),
    ];

    expect(await _list(pieces), names);
  });

  test("a share list that breaks off is an error", () async {
    final names = [for (var i = 0; i < 120; i++) "Share $i"];
    final messages = _shareList(names, comment: "A folder of the server");

    expect(
      _list(messages.sublist(0, messages.length - 1)),
      throwsA(isA<TimeoutException>()),
    );
  });
}
