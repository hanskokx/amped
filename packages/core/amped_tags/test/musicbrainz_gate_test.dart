import "dart:async";

import "package:amped_tags/amped_tags.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late DateTime clock;
  late MusicBrainzGate gate;

  setUp(() {
    clock = DateTime.utc(2026);
    gate = MusicBrainzGate(
      now: () => clock,
      wait: (duration) async => clock = clock.add(duration),
    );
  });

  test("requests start 1100 ms apart", () async {
    final starts = <DateTime>[];
    Future<void> request() async => starts.add(clock);
    await Future.wait([gate.run(request), gate.run(request)]);
    expect(starts[1].difference(starts[0]).inMilliseconds, 1100);
  });

  test("a request the user asked for goes before background ones", () async {
    final order = <String>[];
    final first = Completer<void>();
    final running = [
      gate.run(() => first.future, background: true),
      gate.run(() async => order.add("background"), background: true),
      gate.run(() async => order.add("foreground")),
    ];
    first.complete();
    await Future.wait(running);
    expect(order, ["foreground", "background"]);
  });

  test("a failed request does not stall the queue", () async {
    final failed = gate.run<void>(() async => throw const FormatException("x"));
    final next = gate.run(() async => 1);
    await expectLater(failed, throwsFormatException);
    expect(await next, 1);
  });
}
