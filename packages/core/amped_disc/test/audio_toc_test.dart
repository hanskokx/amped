import "package:amped_disc/amped_disc.dart";
import "package:flutter_test/flutter_test.dart";

/// The table of contents of a pressing of Nevermind, as MusicBrainz lists it
/// for the disc ID below: every start with the lead-in's 150 sectors, and the
/// lead-out.
const _starts = [
  150,
  22767,
  41887,
  58317,
  72102,
  91375,
  104652,
  115380,
  132165,
  143932,
  159870,
  174597,
];
const _leadOut = 267257;
const _discId = "I5l9cCSFccLKFEKS.7wqSZAorPU-";

AudioToc _nevermind() => AudioToc(
  tracks: [
    for (var i = 0; i < _starts.length; i++)
      AudioTocTrack(number: i + 1, startFrame: _starts[i] - leadInFrames),
  ],
  leadOutFrame: _leadOut - leadInFrames,
);

void main() {
  test("the disc ID is the one MusicBrainz knows the disc by", () {
    expect(_nevermind().musicBrainzDiscId, _discId);
  });

  test("a lookup by table of contents lists the offsets", () {
    expect(
      _nevermind().musicBrainzToc,
      "1+12+267257+${_starts.join("+")}",
    );
  });

  test("a track is as long as the sectors before the next one", () {
    final toc = _nevermind();
    expect(toc.framesOf(1), 22617);
    expect(toc.framesOf(12), _leadOut - _starts.last);
    expect(toc.framesOf(13), isNull);
    expect(toc.lengthOf(1), const Duration(microseconds: 301560000));
  });
}
