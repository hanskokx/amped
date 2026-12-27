import "dart:async";
import "dart:convert";

import "package:flutter/services.dart";

/// webOS's service bus, which `flutter_webos_ce` carries over the
/// `flutter_webos/bus` channel: a request is `id\nsubscribe\nuri\njson`, and
/// each answer `id\njson`.
class WebOSBus {
  factory WebOSBus({BinaryMessenger? messenger}) {
    if (messenger != null) return WebOSBus._(messenger);
    return WebOSBus._(ServicesBinding.instance.defaultBinaryMessenger);
  }

  WebOSBus._(this._messenger) {
    _messenger.setMessageHandler(_channel, _answered);
  }

  static const String _channel = "flutter_webos/bus";

  final BinaryMessenger _messenger;
  final Map<int, void Function(Map<String, Object?>)> _waiting = {};
  int _asked = 0;

  /// The first answer of the service at [uri]. Throws
  /// [MissingPluginException] where there is no bus.
  Future<Map<String, Object?>> call(
    String uri, [
    Map<String, Object?> arguments = const {},
  ]) async {
    final answer = Completer<Map<String, Object?>>();
    final id = ++_asked;
    _waiting[id] = (heard) {
      if (!answer.isCompleted) answer.complete(heard);
    };
    try {
      await _send(id, uri, arguments, subscribe: false);
      return await answer.future.timeout(const Duration(seconds: 5));
    } finally {
      _waiting.remove(id);
    }
  }

  /// Every answer of a subscription to [uri].
  Stream<Map<String, Object?>> subscribe(
    String uri, [
    Map<String, Object?> arguments = const {},
  ]) {
    final id = ++_asked;
    late final StreamController<Map<String, Object?>> answers;
    answers = StreamController(
      onListen: () async {
        _waiting[id] = answers.add;
        try {
          await _send(id, uri, {
            ...arguments,
            "subscribe": true,
          }, subscribe: true);
        } on MissingPluginException catch (error) {
          answers.addError(error);
        }
      },
      // The service keeps answering; its answers are dropped from here on.
      onCancel: () {
        _waiting.remove(id);
        unawaited(answers.close());
      },
    );
    return answers.stream;
  }

  Future<void> _send(
    int id,
    String uri,
    Map<String, Object?> arguments, {
    required bool subscribe,
  }) async {
    final request = "$id\n${subscribe ? 1 : 0}\n$uri\n${jsonEncode(arguments)}";
    final taken = await _messenger.send(
      _channel,
      ByteData.sublistView(utf8.encode(request)),
    );
    if (taken == null) throw MissingPluginException("No webOS service bus");
  }

  Future<ByteData?> _answered(ByteData? message) async {
    if (message == null) return null;
    final text = utf8.decode(
      Uint8List.sublistView(message),
      allowMalformed: true,
    );
    final split = text.indexOf("\n");
    final waiting = _waiting[int.tryParse(text.substring(0, split + 1).trim())];
    if (waiting == null) return null;
    try {
      waiting(jsonDecode(text.substring(split + 1)) as Map<String, Object?>);
    } on FormatException {
      // Not an answer.
    }
    return null;
  }
}
