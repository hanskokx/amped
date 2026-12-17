import "package:amped_visualization/src/classes/vis_song_clock.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late VisSongClock clock;
  setUp(() => clock = VisSongClock());

  const first = "first", second = "second";

  double at(
    int millis, {
    Object? song = first,
    String title = "One",
    int? position,
    bool playing = true,
    bool paused = false,
  }) => clock.update(
    song: song,
    title: title,
    position: position ?? millis ~/ 1000,
    playing: playing,
    paused: paused,
    now: Duration(milliseconds: millis),
  );

  /// Ages through [to] milliseconds, a quarter of a second apart.
  double run(int to, {int from = 0}) {
    var age = 0.0;
    for (var t = from; t <= to; t += 250) {
      age = at(t);
    }
    return age;
  }

  test("counts in parts of a second as a song plays", () {
    expect(run(2750), closeTo(2.75, 1e-9));
  });

  test("the next song starts anew", () {
    run(8000);
    expect(at(8250, song: second, title: "Two", position: 0), 0);
  });

  test("so does the same song again", () {
    run(8000);
    expect(at(8250, position: 0), 0);
  });

  test("seeking within a song doesn't", () {
    run(3000);
    expect(at(3250, position: 90), 90);
    expect(at(3500, position: 40), 40);
  });

  test("a stream's next title is a new song", () {
    run(8000);
    expect(at(8250, title: "Two", position: 8), 0);
    expect(at(8750, title: "Two", position: 8), closeTo(0.5, 1e-9));
  });

  test("a song first seen part way through is old", () {
    expect(at(0, position: 75), 75);
  });

  test("so is a title that changed while nothing was watching", () {
    run(3000);
    expect(at(60000, title: "Two", position: 60), 60);
  });

  test("pausing holds the age", () {
    run(1000);
    expect(at(1250, position: 1, playing: false, paused: true), 1);
    expect(at(2500, position: 1, playing: false, paused: true), 1);
    expect(at(2750, position: 1), closeTo(1.25, 1e-9));
  });

  test("there is none while stopped, and play starts anew", () {
    run(8000);
    expect(at(8250, playing: false, position: 0), double.infinity);
    expect(at(8500, position: 0), 0);
    expect(at(8750, song: null), double.infinity);
  });
}
