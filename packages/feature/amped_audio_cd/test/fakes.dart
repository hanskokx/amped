import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_disc/amped_disc.dart";
import "package:flutter/foundation.dart";

/// Two tracks, the first 10 seconds, the second 20.
AudioToc twoTrackToc() => AudioToc(
  tracks: const [
    AudioTocTrack(number: 1, startFrame: 0),
    AudioTocTrack(number: 2, startFrame: 750),
  ],
  leadOutFrame: 2250,
);

InsertedDisc disc({String name = "Audio CD", AudioToc? toc}) => InsertedDisc(
  mountPath: "/Volumes/$name",
  volumeName: name,
  audio: toc ?? twoTrackToc(),
);

class FakeMonitor extends ChangeNotifier implements DiscMonitor {
  List<InsertedDisc> _discs = const [];

  @override
  List<InsertedDisc> get value => _discs;

  /// Puts exactly [discs] in the drives.
  void insert(List<InsertedDisc> discs) {
    _discs = discs;
    notifyListeners();
  }

  @override
  Future<void> refresh() async {}

  @override
  void start() {}
}

class FakePcm implements TrackPcm {
  FakePcm(this.chunks, {this.failAfter});

  final List<Uint8List> chunks;

  /// Throws a read error after this many chunks.
  final int? failAfter;

  @override
  int get dataLength => chunks.fold(0, (sum, c) => sum + c.length);

  @override
  Stream<Uint8List> readPcm() async* {
    for (final (i, chunk) in chunks.indexed) {
      if (i == failAfter) throw const DiscReadException("scratch");
      yield chunk;
    }
  }
}

class FakeReader implements DiscAudioReader {
  FakeReader({this.scratched = const {}});

  /// Tracks that can't be read.
  final Set<int> scratched;
  final List<int> opened = [];

  @override
  Future<TrackPcm> open(InsertedDisc disc, int number) async {
    opened.add(number);
    // Two chunks, the first cut in the middle of a frame.
    final bytes = Uint8List.fromList(List.generate(4000, (i) => i % 256));
    return FakePcm(
      [bytes.sublist(0, 1999), bytes.sublist(1999)],
      failAfter: scratched.contains(number) ? 1 : null,
    );
  }
}

/// A reader whose 1000-byte track is read as the test lets it.
class GatedReader implements DiscAudioReader {
  final Uint8List bytes = Uint8List.fromList(
    List.generate(1000, (i) => i % 256),
  );
  int opened = 0;
  bool cancelled = false;
  int _released = 0;
  bool _failed = false;
  Completer<void> _wake = Completer<void>();
  Completer<void> _done = Completer<void>();

  /// Completes when the current read has ended, however it did.
  Future<void> get finished => _done.future;

  /// Lets [count] more bytes be read.
  void release(int count) {
    _released += count;
    _poke();
  }

  /// Makes the read fail where it is.
  void fail() {
    _failed = true;
    _poke();
  }

  /// Ends the stream where it is, short of the track's length.
  void endShort() {
    _short = true;
    _poke();
  }

  bool _short = false;

  void _poke() {
    final wake = _wake;
    _wake = Completer<void>();
    if (!wake.isCompleted) wake.complete();
  }

  @override
  Future<TrackPcm> open(InsertedDisc disc, int number) async {
    opened++;
    _done = Completer<void>();
    return _GatedPcm(this);
  }
}

class _GatedPcm implements TrackPcm {
  _GatedPcm(this.reader);

  final GatedReader reader;

  @override
  int get dataLength => reader.bytes.length;

  @override
  Stream<Uint8List> readPcm() async* {
    final bytes = reader.bytes;
    var sent = 0;
    try {
      while (sent < bytes.length) {
        while (sent >= reader._released && !reader._failed && !reader._short) {
          await reader._wake.future;
        }
        if (reader._failed) throw const DiscReadException("scratch");
        if (reader._short) return;
        final to = reader._released.clamp(0, bytes.length);
        yield bytes.sublist(sent, to);
        sent = to;
      }
    } finally {
      if (sent < bytes.length && !reader._failed) reader.cancelled = true;
      reader
        .._failed = false
        .._short = false
        .._released = 0;
      if (!reader._done.isCompleted) reader._done.complete();
    }
  }
}

class FakeEncoder implements PcmEncoder {
  FakeEncoder([this.quality]);

  final Mp3Quality? quality;
  int frames = 0;
  bool closed = false;

  @override
  Future<Uint8List> encode(Int16List left, Int16List right) async {
    frames += left.length;
    return Uint8List.fromList([0xff, 0xfb]);
  }

  @override
  Future<Uint8List> flush() async => Uint8List.fromList([0x54, 0x41, 0x47]);

  @override
  Future<Uint8List> header() async => Uint8List(0);

  @override
  void close() => closed = true;
}

/// What MusicBrainz says for [twoTrackToc]'s disc.
String discAnswer(String discId) => jsonEncode({
  "id": discId,
  "releases": [
    {
      "id": "release-1",
      "title": "Kind of Blue",
      "date": "1959-08-17",
      "artist-credit": [
        {"name": "Miles Davis", "joinphrase": ""},
      ],
      "media": [
        {
          "discs": [
            {"id": discId},
          ],
          "tracks": [
            {
              "position": 1,
              "title": "So What",
              "artist-credit": [
                {"name": "Miles Davis", "joinphrase": ""},
              ],
            },
            {
              "position": 2,
              "title": "Freddie Freeloader",
              "artist-credit": [
                {"name": "Miles Davis & Co", "joinphrase": ""},
              ],
            },
          ],
        },
      ],
    },
  ],
});

/// A [DiscHttp] answering from [answers] by the end of the URL's path, and
/// noting what was asked for.
class FakeHttp {
  FakeHttp(this.answers);

  final Map<String, DiscHttpResponse> answers;
  final List<Uri> asked = [];

  Future<DiscHttpResponse> call(Uri uri) async {
    asked.add(uri);
    for (final entry in answers.entries) {
      if (uri.path.contains(entry.key)) return entry.value;
    }
    return DiscHttpResponse(404, Uint8List(0));
  }
}

DiscHttpResponse ok(String body) =>
    DiscHttpResponse(200, Uint8List.fromList(utf8.encode(body)));

Directory tempFolder(String name) => Directory.systemTemp.createTempSync(name);
