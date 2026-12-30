import "dart:async";

import "package:amped/src/mobile/postponed_sign_in.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _Engine extends AudioEngine {
  final List<String> played = [];

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
    Duration? crossfade,
  }) async {
    played.add(location);
    return const Duration(minutes: 3);
  }

  @override
  Future<void> stop() async {}
}

class _Sources extends ChangeNotifier implements LibrarySourceManager {
  @override
  List<RemoteSourceConfig> remotes = [];

  void add(String id, RemoteSourceType type) {
    remotes = [
      ...remotes,
      RemoteSourceConfig(
        id: id,
        type: type,
        name: "Living room",
        server: "smb://nas/Music",
        user: "ann",
      ),
    ];
    notifyListeners();
  }

  final List<String> asked = [];
  late bool Function() wanted;
  Future<ShareSignIn> Function() answer = () async => ShareSignIn.signedIn;
  void Function({required bool checking})? checking;

  @override
  bool isShareItem(String location) =>
      remotes.any((r) => r.id == SourceLocation.parse(location)?.sourceId);

  @override
  Future<ShareSignIn> signInToShare(
    String location,
    Object error, {
    bool Function()? isWanted,
    void Function({required bool checking})? onChecking,
  }) {
    asked.add(location);
    wanted = isWanted!;
    checking = onChecking;
    return answer();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Notices implements PhoneNotificationsApi {
  /// What is on show.
  String? shown;
  final List<String> calls = [];

  @override
  Future<Result<void, AppError>> requestPermission() async {
    calls.add("permission");
    return Guard.run(
      () async {},
      module: "_Notices",
      method: "requestPermission",
    );
  }

  @override
  Future<Result<void, AppError>> show(String title) async {
    shown = title;
    calls.add("show");
    return Guard.run(
      () async {},
      module: "_Notices",
      method: "show",
    );
  }

  @override
  Future<Result<void, AppError>> withdraw() async {
    shown = null;
    return Guard.run(
      () async {},
      module: "_Notices",
      method: "withdraw",
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final song = SourceLocation.build("nas", "a.mp3");
  final next = SourceLocation.build("nas", "b.mp3");
  late _Engine engine;
  late PlayerState player;
  late _Sources sources;
  late _Notices notices;
  late MemoryKeyValueStore store;
  late bool inFront;
  late PostponedSignIn signIn;
  late List<String> messages;
  late String? progress;

  PostponedSignIn build() => PostponedSignIn(
    player: player,
    sources: sources,
    localizations: lookupAppLocalizations(const Locale("en")),
    store: store,
    notices: notices,
    canAsk: () => inFront,
    showMessage: messages.add,
    showProgress: (message) => progress = message,
  );

  setUp(() async {
    store = MemoryKeyValueStore();
    engine = _Engine();
    player = PlayerAssembly.create(store: store, engine: engine);
    sources = _Sources()..add("nas", RemoteSourceType.smb);
    notices = _Notices();
    inFront = false;
    messages = [];
    progress = null;
    signIn = build();
    addTearDown(() => signIn.dispose());
    await player.playlist.add([song, next]);
    player.playlist.setCurrent(0);
  });

  String? kept() => store.getString(PostponedSignIn.storeKey);

  test("a notification names the source, and nothing of its login", () async {
    signIn.postpone(song);
    await pumpEventQueue();
    expect(notices.shown, "Sign in to Living room to keep playing");
    expect(kept(), song);
    expect(sources.asked, isEmpty);
  });

  test("back in front, the user is asked and the same entry plays", () async {
    signIn.postpone(song);
    await signIn.ask();
    expect(sources.asked, isEmpty);

    inFront = true;
    await signIn.ask();

    expect(sources.asked, [song]);
    expect(engine.played, [song]);
    expect(player.playlist.current, 0);
    expect((notices.shown, kept()), (null, null));

    await signIn.ask();
    expect(sources.asked, hasLength(1));
  });

  test("after a Cancel it stays stopped, and is not asked again", () async {
    sources.answer = () async => ShareSignIn.cancelled;
    signIn.postpone(song);
    inFront = true;
    await signIn.ask();
    await signIn.ask();
    expect(sources.asked, hasLength(1));
    expect(engine.played, isEmpty);
    expect(kept(), isNull);
  });

  test("a server out of reach is said so, and the question given up", () async {
    sources.answer = () async => ShareSignIn.unavailable;
    signIn.postpone(song);
    inFront = true;
    await signIn.ask();
    expect(messages, ["Can't reach Living room. Press Play to try again."]);
    expect((notices.shown, kept()), (null, null));
    expect(sources.wanted(), isFalse);

    sources.answer = () async => ShareSignIn.signedIn;
    await signIn.ask();
    expect(sources.asked, hasLength(1));
    expect(engine.played, isEmpty);
  });

  test("progress shows while the login is checked", () async {
    final gate = Completer<ShareSignIn>();
    sources.answer = () => gate.future;
    signIn.postpone(song);
    inFront = true;
    final asking = signIn.ask();
    sources.checking!(checking: true);
    expect(progress, "Checking the sign-in to Living room…");
    sources.checking!(checking: false);
    expect(progress, isNull);
    sources.checking!(checking: true);
    player.stop();
    expect(progress, isNull);
    sources.checking!(checking: true);
    expect(progress, isNull);
    gate.complete(ShareSignIn.signedIn);
    await asking;
  });

  test("Stop before the app is opened gives it up", () async {
    signIn.postpone(song);
    player.stop();
    await pumpEventQueue();
    expect((notices.shown, kept()), (null, null));
    inFront = true;
    await signIn.ask();
    expect(sources.asked, isEmpty);
    expect(engine.played, isEmpty);
  });

  test("Stop while the question is open gives it up", () async {
    final gate = Completer<ShareSignIn>();
    sources.answer = () => gate.future;
    signIn.postpone(song);
    inFront = true;
    final asking = signIn.ask();
    player.stop();
    expect(sources.wanted(), isFalse);
    gate.complete(ShareSignIn.signedIn);
    await asking;
    expect(engine.played, isEmpty);
    expect(messages, isEmpty);
  });

  test("left again before the question, it is put off again", () async {
    sources.answer = () async => ShareSignIn.later;
    signIn.postpone(song);
    inFront = true;
    await signIn.ask();
    expect(notices.shown, isNotNull);
    expect(kept(), song);
  });

  test("it is asked once, however often the app is resumed", () async {
    final gate = Completer<ShareSignIn>();
    sources.answer = () => gate.future;
    signIn.postpone(song);
    inFront = true;
    final first = signIn.ask();
    await signIn.ask();
    expect(sources.asked, hasLength(1));
    gate.complete(ShareSignIn.signedIn);
    await first;
    expect(engine.played, [song]);
  });

  test("another entry made current gives it up", () async {
    signIn.postpone(song);
    player.playlist.setCurrent(1);
    player.stop();
    await pumpEventQueue();
    expect((notices.shown, kept()), (null, null));
    inFront = true;
    await signIn.ask();
    expect(sources.asked, isEmpty);
  });

  test("something played while the question is open is kept", () async {
    final gate = Completer<ShareSignIn>();
    sources.answer = () => gate.future;
    signIn.postpone(song);
    inFront = true;
    final asking = signIn.ask();
    expect(sources.wanted(), isTrue);
    await player.playIndex(1);
    expect(sources.wanted(), isFalse);
    gate.complete(ShareSignIn.signedIn);
    await asking;
    expect(engine.played, [next]);
  });

  test("a source that was removed is not asked for", () async {
    signIn.postpone(song);
    sources.remotes = [];
    inFront = true;
    await signIn.ask();
    expect(sources.asked, isEmpty);
    expect(kept(), isNull);
  });

  group("when the system ended the app", () {
    setUp(() async {
      signIn
        ..postpone(song)
        ..dispose();
      await pumpEventQueue();
      signIn = build();
      inFront = true;
    });

    test("the next start asks", () async {
      await signIn.restore();
      expect(sources.asked, [song]);
      expect(engine.played, [song]);
    });

    test("another current entry gives it up", () async {
      player.playlist.setCurrent(1);
      await signIn.restore();
      expect(sources.asked, isEmpty);
      expect(kept(), isNull);
    });
  });

  test("permission is asked for when a share is added", () async {
    signIn.watchShares();
    sources.add("plex", RemoteSourceType.plex);
    expect(notices.calls, isEmpty);
    sources.add("dav", RemoteSourceType.webdav);
    sources.notifyListeners();
    expect(notices.calls, ["permission"]);
  });
}
