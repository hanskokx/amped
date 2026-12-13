import "dart:typed_data";

/// Helpers that build small, valid MPEG-TS fixtures for tests.

Uint8List tsPacket({
  required int pid,
  bool pusi = false,
  List<int> payload = const [],
  List<int>? adaptation,
  int cc = 0,
}) {
  final p = Uint8List(188)..fillRange(0, 188, 0xFF);
  p[0] = 0x47;
  p[1] = (pusi ? 0x40 : 0) | ((pid >> 8) & 0x1F);
  p[2] = pid & 0xFF;
  final afc = adaptation == null ? 1 : (payload.isEmpty ? 2 : 3);
  p[3] = (afc << 4) | (cc & 0x0F);
  var o = 4;
  if (adaptation != null) {
    p[o++] = adaptation.length;
    for (final b in adaptation) {
      p[o++] = b;
    }
  }
  for (final b in payload) {
    p[o++] = b;
  }
  return p;
}

Uint8List patPacket(int pmtPid) => tsPacket(
  pid: 0,
  pusi: true,
  payload: [
    0x00, // pointer
    0x00, 0xB0, 0x0D, // table id, section length 13
    0x00, 0x01, 0xC1, 0x00, 0x00,
    0x00, 0x01, 0xE0 | (pmtPid >> 8), pmtPid & 0xFF,
    0, 0, 0, 0, // crc (unchecked by parsers)
  ],
);

/// [streams] is a list of (streamType, pid).
Uint8List pmtPacket(int pmtPid, int pcrPid, List<(int, int)> streams) {
  final loop = <int>[];
  for (final (t, pid) in streams) {
    loop.addAll([t, 0xE0 | (pid >> 8), pid & 0xFF, 0xF0, 0x00]);
  }
  final body = [
    0x00,
    0x01,
    0xC1,
    0x00,
    0x00,
    0xE0 | (pcrPid >> 8),
    pcrPid & 0xFF,
    0xF0,
    0x00,
    ...loop,
  ];
  final sl = body.length + 4;
  return tsPacket(
    pid: pmtPid,
    pusi: true,
    payload: [0x00, 0x02, 0xB0 | (sl >> 8), sl & 0xFF, ...body, 0, 0, 0, 0],
  );
}

List<int> encodePts(int pts) => [
  0x21 | (((pts >> 30) & 0x07) << 1),
  (pts >> 22) & 0xFF,
  (((pts >> 15) & 0x7F) << 1) | 1,
  (pts >> 7) & 0xFF,
  ((pts & 0x7F) << 1) | 1,
];

/// A video PES start packet carrying [pts] and an H.264 NAL of [nalType]
/// (5 = IDR keyframe, 1 = non-IDR).
Uint8List videoPesStart({
  int pid = 0x100,
  required int pts,
  int nalType = 5,
  bool withPts = true,
  int streamId = 0xE0,
}) {
  final header = [
    0x00,
    0x00,
    0x01,
    streamId,
    0x00,
    0x00,
    0x80,
    withPts ? 0x80 : 0x00,
    withPts ? 5 : 0,
    if (withPts) ...encodePts(pts) else ...[0xAA, 0xAA, 0xAA, 0xAA, 0xAA],
    0x00,
    0x00,
    0x00,
    0x01,
    0x60 | nalType,
    0x11,
    0x22,
  ];
  return tsPacket(pid: pid, pusi: true, payload: header);
}

/// A keyframe signalled by the adaptation field random access indicator.
Uint8List raiPacket({int pid = 0x100}) =>
    tsPacket(pid: pid, adaptation: [0x40], payload: [1, 2, 3]);

Uint8List filler({int pid = 0x100, int cc = 0}) =>
    tsPacket(pid: pid, payload: List.filled(100, 0x55), cc: cc);

Uint8List concat(Iterable<List<int>> parts) {
  final b = BytesBuilder();
  for (final p in parts) {
    b.add(p);
  }
  return b.toBytes();
}

/// A TS with PAT, PMT (H.264 video on 0x100, AAC on 0x101) and one keyframe
/// every 10 seconds, [fillers] filler packets between keyframes.
Uint8List keyframedTs({
  int keyframes = 6,
  int fillers = 10,
  int firstPts = 90000,
}) {
  final parts = <List<int>>[
    patPacket(0x1000),
    pmtPacket(0x1000, 0x100, [(0x1B, 0x100), (0x0F, 0x101)]),
  ];
  for (var k = 0; k < keyframes; k++) {
    parts.add(videoPesStart(pts: firstPts + k * 900000));
    for (var i = 0; i < fillers; i++) {
      parts.add(filler(cc: i));
    }
  }
  return concat(parts);
}
