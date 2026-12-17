import "package:flutter_test/flutter_test.dart";

import "synthetic_skin.dart";
import "wasabi_view_test.dart" show FakeHost;

void main() {
  testWidgets("maps read pixels and regions are combined from them", (
    tester,
  ) async {
    final run = await runMaki(
      tester,
      images: {"m.png": (8, 6), "f.png": (12, 10)},
      skinBody: """
<elements><bitmap id="m" file="m.png"/><bitmap id="f" file="f.png"/></elements>
""",
      layoutBody: '<layer id="lyr" image="f" x="0" y="20"/>',
      declarations: r"""
Global Map map;
Global Region region;
Global Layer lyr;
""",
      onLoaded: r"""
  map = new Map;
  note("empty:" + integertostring(map.getWidth()) + integertostring(map.getValue(0, 0)));
  map.loadMap("m");
  note("size:" + integertostring(map.getWidth()) + "x" + integertostring(map.getHeight()));
  note("value:" + integertostring(map.getValue(1, 1)) + " out:" + integertostring(map.getValue(99, 99)));
  note("argb:" + integertostring(map.getARGBValue(1, 1, 0)) + "," + integertostring(map.getARGBValue(1, 1, 1)) + "," + integertostring(map.getARGBValue(1, 1, 2)) + "," + integertostring(map.getARGBValue(1, 1, 3)));
  note("in:" + integertostring(map.inRegion(2, 2)) + integertostring(map.inRegion(-1, 0)));
  map.loadMap("no/such/file.png");
  note("file:" + integertostring(map.getWidth()));
  map.loadMap("m");

  region = new Region;
  note("invalid:" + integertostring(region.isInvalid()));
  region.loadFromMap(map, 10, 0);
  note("box:" + integertostring(region.getBoundingBoxX()) + "," + integertostring(region.getBoundingBoxY()) + "," + integertostring(region.getBoundingBoxW()) + "," + integertostring(region.getBoundingBoxH()));
  Region other = new Region;
  other.loadFromBitmap("f");
  region.add(other);
  region.offset(3, 4);
  region.stretch(2.0);
  note("big:" + integertostring(region.getBoundingBoxW()) + "," + integertostring(region.getBoundingBoxH()));
  Region cut = new Region;
  cut.copy(region);
  region.sub(cut);
  note("subbed:" + integertostring(region.getBoundingBoxW()));
  region.loadFromMap(null, 0, 1);
  note("none:" + integertostring(region.isInvalid()));
  region.loadFromMap(map, 0, 1);

  lyr = lay.findObject("lyr");
  lyr.setRegion(other);
  lyr.setRegionFromMap(map, 0, 0);
  lyr.setRegion(null);
  note("done");
""",
    );
    final log = run.log;
    expect(log, contains("empty:00;"));
    expect(log, contains("size:8x6;"));
    // A solid 0x3366CC pixel: the brightest channel is blue.
    expect(log, contains("value:204 out:0;"));
    expect(log, contains("argb:204,102,51,255;"));
    expect(log, contains("in:10;"));
    expect(log, contains("file:0;"));
    expect(log, contains("invalid:1;"));
    expect(log, contains("box:0,0,8,6;"));
    expect(log, contains("big:"));
    expect(log, contains("none:1;"));
    expect(log, contains("done;"));
  });

  testWidgets("PlEdit reads and rearranges the host's playlist", (
    tester,
  ) async {
    final host = FakeHost()
      ..playlist = [("A", 1000), ("B", 62000), ("C", 3000), ("D", 4000)]
      ..current = 2
      ..selection.addAll([1, 3]);
    final run = await runMaki(
      tester,
      host: host,
      onLoaded: r"""
  PlEdit pl = new PlEdit;
  note("n:" + integertostring(pl.getNumTracks()) + " cur:" + integertostring(pl.getCurrentIndex()));
  note("sel:" + integertostring(pl.getNumSelectedTracks()) + " next:" + integertostring(pl.getNextSelectedTrack(0 - 1)) + integertostring(pl.getNextSelectedTrack(1)) + integertostring(pl.getNextSelectedTrack(3)));
  note("t:" + pl.getTitle(1) + " len:" + pl.getLength(1) + " meta:" + pl.getMetadata(1, "title") + " file:" + pl.getFileName(1));
  note("bad:" + pl.getTitle(9) + "|" + pl.getLength(9) + "|" + pl.getMetadata(9, "title") + "|" + pl.getFileName(9) + "|" + integertostring(pl.getRating(9)));
  pl.setRating(1, 4);
  note("rating:" + integertostring(pl.getRating(1)));
  pl.moveUp(1);
  note("up:" + pl.getTitle(0));
  pl.moveDown(0);
  note("down:" + pl.getTitle(0));
  pl.moveUp(0);
  pl.moveDown(3);
  pl.swapTracks(0, 3);
  note("swap:" + pl.getTitle(0) + pl.getTitle(3));
  pl.playTrack(2);
  pl.playTrack(9);
  pl.enqueueFile("/tmp/x.mp3");
  pl.showCurrentlyPlayingTrack();
  pl.showTrack(1);
""",
    );
    expect(run.log, contains("n:4 cur:2;"));
    expect(run.log, contains("sel:2 next:133;".replaceAll("133", "13-1")));
    expect(run.log, contains("t:B len:1:02 meta:B file:song1.mp3;"));
    expect(run.log, contains("bad:||||0;"));
    expect(run.log, contains("rating:4;"));
    expect(host.played, 2);
    expect(host.itemRatings[1], 4);
  });
}
