import "dart:async";
import "dart:convert";

/// One message the session sent through the channel.
class SentMessage {
  SentMessage(this.namespace, this.sourceId, this.destinationId, this.payload);
  final String namespace;
  final String sourceId;
  final String destinationId;
  final String payload;
  Map<String, dynamic> get json => jsonDecode(payload) as Map<String, dynamic>;
  String get type => json["type"] as String;
}

const connNs = "urn:x-cast:com.google.cast.tp.connection";
const hbNs = "urn:x-cast:com.google.cast.tp.heartbeat";
const recvNs = "urn:x-cast:com.google.cast.receiver";
const mediaNs = "urn:x-cast:com.google.cast.media";

/// A stand-in for the CASTv2 channel plus a scriptable receiver.
///
/// Messages travel as `{namespace, payload}` maps, the shape the session's
/// test seam accepts.
class FakeCastChannel {
  final StreamController<dynamic> controller = StreamController.broadcast();
  final List<SentMessage> sent = [];
  String? host;
  int? port;
  bool closed = false;
  bool throwOnSend = false;
  Set<String> throwForNamespaces = {};

  // Receiver behavior.
  bool answerLaunch = true;
  double volume = 0.5;
  int _nextSession = 100;

  /// How to answer a LOAD. Receives the LOAD request id and the new media
  /// session id; returns the messages to deliver (null = stay silent).
  List<Map<String, dynamic>>? Function(int requestId, int sessionId)? onLoad;

  Stream<dynamic> get messageStream => controller.stream;

  Future<void> connect(String host, {int port = 8009}) async {
    this.host = host;
    this.port = port;
  }

  Future<void> close() async {
    closed = true;
  }

  void sendMessage({
    required String namespace,
    required String sourceId,
    required String destinationId,
    required String payload,
  }) {
    if (throwOnSend || throwForNamespaces.contains(namespace)) {
      throw StateError("send failed");
    }
    final m = SentMessage(namespace, sourceId, destinationId, payload);
    sent.add(m);
    if (namespace == recvNs && m.type == "LAUNCH" && answerLaunch) {
      Future.microtask(() => emitReceiverStatus());
    }
    if (namespace == mediaNs && m.type == "LOAD") {
      final id = m.json["requestId"] as int;
      final sid = _nextSession++;
      final replies = onLoad != null ? onLoad!(id, sid) : [playing(id, sid)];
      if (replies != null) {
        Future.microtask(() {
          for (final r in replies) {
            emit(mediaNs, r);
          }
        });
      }
    }
  }

  void emit(String namespace, Map<String, dynamic> payload) {
    controller.add({"namespace": namespace, "payload": payload});
  }

  void emitReceiverStatus({double? level, bool muted = false}) {
    emit(recvNs, {
      "type": "RECEIVER_STATUS",
      "status": {
        "applications": [
          {"transportId": "tp-1", "sessionId": "sess-1", "appId": "CC1AD845"},
        ],
        "volume": {"level": level ?? volume, "muted": muted},
      },
    });
  }

  void emitMediaStatus(
    int sessionId,
    String state, {
    int requestId = 0,
    double currentTime = 0,
    double? duration,
    String? idleReason,
  }) {
    emit(
      mediaNs,
      mediaStatus(
        sessionId,
        state,
        requestId: requestId,
        currentTime: currentTime,
        duration: duration,
        idleReason: idleReason,
      ),
    );
  }

  static Map<String, dynamic> mediaStatus(
    int sessionId,
    String state, {
    int requestId = 0,
    double currentTime = 0,
    double? duration,
    String? idleReason,
  }) => {
    "type": "MEDIA_STATUS",
    "requestId": requestId,
    "status": [
      {
        "mediaSessionId": sessionId,
        "playerState": state,
        "currentTime": currentTime,
        if (duration != null) "media": {"duration": duration},
        if (idleReason != null) "idleReason": idleReason,
        "volume": {"level": 1.0, "muted": false},
      },
    ],
  };

  static Map<String, dynamic> playing(int requestId, int sessionId) =>
      mediaStatus(
        sessionId,
        "PLAYING",
        requestId: requestId,
        currentTime: 2.5,
        duration: 120,
      );

  List<SentMessage> sentOfType(String type, {String? ns}) =>
      sent
          .where((m) => m.type == type && (ns == null || m.namespace == ns))
          .toList();
}
