import "package:amped/src/player/player_state.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("a track counts after half of it, at most four minutes", () {
    expect(
      PlayerState.playedEnough(
        const Duration(seconds: 59),
        const Duration(minutes: 2),
      ),
      isFalse,
    );
    expect(
      PlayerState.playedEnough(
        const Duration(minutes: 1),
        const Duration(minutes: 2),
      ),
      isTrue,
    );
    expect(
      PlayerState.playedEnough(
        const Duration(minutes: 4),
        const Duration(hours: 2),
      ),
      isTrue,
    );
  });
}
