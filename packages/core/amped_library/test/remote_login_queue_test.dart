import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late List<String> calls;
  late bool anybody;
  late RemoteLoginQueue queue;

  setUp(() {
    calls = [];
    anybody = true;
    queue = RemoteLoginQueue(
      show: (request) {
        if (anybody) calls.add("show ${request.server}");
        return anybody;
      },
      close: () => calls.add("close"),
    );
  });

  test("a question waits for the open one", () async {
    final first = queue.ask(const RemoteLoginRequest("one"));
    final second = queue.ask(const RemoteLoginRequest("two"));
    expect(calls, ["show one"]);
    queue.answer(const RemoteLogin("ann", "pw"));
    // The window may still be closing.
    expect(calls, ["show one", "close"]);
    expect(await first, const RemoteLogin("ann", "pw"));
    await pumpEventQueue();
    expect(calls, ["show one", "close", "show two"]);
    queue.answer(null);
    expect(await second, isNull);
    // Answering twice is harmless.
    queue.answer(null);
  });

  test("one not wanted any more gives way, which is no Cancel", () async {
    var wanted = true;
    final first = queue.ask(RemoteLoginRequest("one", isWanted: () => wanted));
    wanted = false;
    final outcome = expectLater(first, throwsA(isA<RemoteLoginNotAsked>()));
    final second = queue.ask(const RemoteLoginRequest("two"));
    await outcome;
    expect(calls, ["show one", "close", "show two"]);
    queue.answer(null);
    expect(await second, isNull);
  });

  test("one not wanted when its turn comes is not asked", () async {
    var wanted = true;
    final first = queue.ask(const RemoteLoginRequest("one"));
    final second = queue.ask(RemoteLoginRequest("two", isWanted: () => wanted));
    final outcome = expectLater(second, throwsA(isA<RemoteLoginNotAsked>()));
    wanted = false;
    queue.answer(null);
    expect(await first, isNull);
    await outcome;
    expect(calls, ["show one", "close"]);
  });

  test("with nobody to ask, it says so", () async {
    anybody = false;
    await expectLater(
      queue.ask(const RemoteLoginRequest("one")),
      throwsA(isA<RemoteLoginNotAsked>()),
    );
  });

  test("a dialog that fails to open fails its question only", () async {
    final broken = RemoteLoginQueue(
      show: (request) {
        if (request.server == "two") throw StateError("no dialog");
        calls.add("show ${request.server}");
        return true;
      },
      close: () {},
    );
    final first = broken.ask(const RemoteLoginRequest("one"));
    final second = broken.ask(const RemoteLoginRequest("two"));
    final third = broken.ask(const RemoteLoginRequest("three"));
    final outcome = expectLater(second, throwsStateError);
    broken.answer(null);
    expect(await first, isNull);
    await outcome;
    expect(calls, ["show one", "show three"]);
    broken.answer(const RemoteLogin("ann", "pw"));
    expect(await third, const RemoteLogin("ann", "pw"));
    await expectLater(
      broken.ask(const RemoteLoginRequest("two")),
      throwsStateError,
    );
  });

  test("only WebDAV without HTTPS sends the login openly", () {
    bool openly(String server) => RemoteLoginRequest(server).sentOpenly;
    expect(openly("webdav://nas"), isTrue);
    expect(openly("dav://nas"), isTrue);
    expect(openly("webdavs://nas"), isFalse);
    expect(openly("smb://nas"), isFalse);
  });
}
