import "package:amped/src/player/progress_tracker.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("a track counts after half of it, at most four minutes", () {
    expect(
      ProgressTracker.playedEnough(
        const Duration(seconds: 59),
        const Duration(minutes: 2),
      ),
      isFalse,
    );
    expect(
      ProgressTracker.playedEnough(
        const Duration(minutes: 1),
        const Duration(minutes: 2),
      ),
      isTrue,
    );
    expect(
      ProgressTracker.playedEnough(
        const Duration(minutes: 4),
        const Duration(hours: 2),
      ),
      isTrue,
    );
  });
}
