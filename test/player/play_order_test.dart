import "package:amped/src/player/play_order.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Playlist playlist;
  late PlayOrder order;
  late int notified;

  setUp(() async {
    playlist = Playlist();
    addTearDown(playlist.dispose);
    await playlist.add([
      for (final String name in ["a", "b", "c"]) "http://radio.test/$name.mp3",
    ]);
    playlist.setCurrent(0);
    notified = 0;
    order = PlayOrder(playlist: playlist)..addListener(() => notified++);
  });

  group("after a track", () {
    test("comes the next one, and none after the last", () {
      expect(order.afterTrack(), 1);
      playlist.setCurrent(2);
      expect(order.afterTrack(), -1);
    });

    test("comes the first one after the last with repeat", () {
      playlist.setCurrent(2);
      order.repeatValue = 1;
      expect(order.afterTrack(), 0);
    });

    test("comes the same one when repeating the track", () {
      playlist.setCurrent(1);
      order.repeatValue = -1;
      expect(order.afterTrack(), 1);
    });

    test("comes none with manual advance alone", () {
      order.manualAdvance = true;
      expect(order.afterTrack(), -1);
    });

    test("comes another one in shuffle", () {
      playlist.setCurrent(2);
      order.shuffle = true;
      expect(order.afterTrack(), isIn([0, 1]));
    });
  });

  group("choosing a track", () {
    test("next and previous go round, whatever repeat says", () {
      expect(order.previous(), 2);
      playlist.setCurrent(2);
      expect(order.next(), 0);
      order.repeatValue = -1;
      expect(order.next(), 0);
    });

    test("next and previous are random in shuffle", () {
      order.shuffle = true;
      playlist.setCurrent(1);
      expect(order.next(), isIn([0, 2]));
      expect(order.previous(), isIn([0, 2]));
    });

    test("a jump stays in the playlist", () {
      expect(order.jump(1), 1);
      expect(order.jump(10), 2);
      expect(order.jump(-10), 0);
    });

    test("there is none in an empty playlist", () {
      playlist.clear();
      expect((order.next(), order.previous(), order.jump(1)), (-1, -1, -1));
    });
  });

  test("each toggle switches its own option and notifies once", () {
    order.toggleShuffle();
    expect(
      (order.shuffle, order.repeat, order.stopAfterCurrent),
      (
        true,
        false,
        false,
      ),
    );
    order.toggleRepeat();
    expect(order.repeat, isTrue);
    order.toggleStopAfterCurrent();
    expect(order.stopAfterCurrent, isTrue);
    expect(notified, 3);
  });

  test("setting an option by itself does not notify", () {
    order
      ..shuffle = true
      ..manualAdvance = true
      ..stopAfterCurrent = true;
    expect(notified, 0);
  });

  test("repeat's value is off, the playlist or the track", () {
    expect(order.repeatValue, 0);
    order.repeatValue = 1;
    expect((order.repeat, order.manualAdvance), (true, false));
    order.repeatValue = -1;
    expect((order.repeat, order.manualAdvance), (true, true));
    expect(order.repeatValue, -1);
    expect(notified, 2);
    order.repeatValue = -1;
    expect(notified, 2);
    order.repeatValue = 0;
    expect((order.repeat, order.manualAdvance), (false, false));
  });
}
