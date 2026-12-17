import "dart:typed_data";

import "package:amped_core/amped_core.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_notifications/src/api/notifications_api.dart";
import "package:amped_notifications/src/enums/episode_click_action.dart";
import "package:amped_notifications/src/enums/skin_notifier_mode.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _FakeApi implements NotificationsApi {
  final List<String> shown = [];
  int permissions = 0;
  void Function(List<String>)? clicks;

  @override
  void listenForClicks(void Function(List<String> locations) callback) =>
      clicks = callback;

  @override
  Future<Result<void, AppError>> requestPermission() async {
    permissions++;
    return const Result.ok(null);
  }

  @override
  Future<Result<void, AppError>> show({
    required String title,
    required String body,
    Uint8List? artwork,
    List<String> locations = const [],
  }) async {
    shown.add("$title|$body|${locations.join(",")}");
    return const Result.ok(null);
  }

  @override
  Future<void> dispose() async {}
}

class _FakeSkin implements SkinNotifierControl {
  _FakeSkin([Map<String, String>? options])
    : options =
          options ??
          {
            for (final m in SkinNotifierMode.values)
              m.option: m == SkinNotifierMode.never ? "1" : "0",
          };

  final Map<String, String> options;

  @override
  bool hasOption(String name) => options.containsKey(name);

  @override
  String? option(String name) => options[name];

  @override
  void setOption(String name, String value) {
    if (SkinNotifierMode.values.any((m) => m.option == name) && value == "1") {
      for (final mode in SkinNotifierMode.values) {
        options[mode.option] = "0";
      }
    }
    options[name] = value;
  }
}

class _FakeHost implements NotificationsHost {
  _FakeHost({this.skin, this.ownsNotifier = true});

  final SkinNotifierControl? skin;
  final List<(List<String>, bool)> opened = [];

  @override
  final bool ownsNotifier;

  @override
  SkinNotifierControl? get skinNotifier => skin;

  @override
  Future<SystemNotice> noticeFor(Object item) async =>
      SystemNotice(title: "$item", body: "body");

  @override
  Future<void> openItems(List<String> locations, {required bool play}) async =>
      opened.add((locations, play));
}

void main() {
  late _FakeApi api;
  late MemoryKeyValueStore store;

  NotificationsBloc make({_FakeHost? host, Map<String, Object>? saved}) {
    api = _FakeApi();
    store = MemoryKeyValueStore(saved ?? {});
    final bloc = NotificationsBloc(
      host: host ?? _FakeHost(),
      api: api,
      store: store,
      // Long enough that a slow machine, where settling takes a while, has
      // not seen the popup go before the test looks.
      popupDuration: const Duration(milliseconds: 600),
      slide: const Duration(milliseconds: 200),
    );
    addTearDown(bloc.close);
    return bloc;
  }

  Future<void> settle() => pumpEventQueue(times: 50);

  test("starts from what was saved", () {
    final bloc = make(
      saved: {
        "amped.notifications_enabled": false,
        "amped.native_notifications": true,
        "amped.notification_position": "topLeft",
        "amped.episode_click_action": "play",
        "amped.new_episode_notifications_enabled": false,
      },
    );
    expect(bloc.enabled, isFalse);
    expect(bloc.state.native, isTrue);
    expect(bloc.state.position, NotificationPosition.topLeft);
    expect(bloc.state.episodeClick, EpisodeClickAction.play);
    expect(bloc.state.newEpisodeNotificationsEnabled, isFalse);
  });

  test(
    "a new item pops the popup up, then slides it away and hides it",
    () async {
      final bloc = make()
        ..add(const NotificationsPlaybackChanged(item: "a", playing: true));
      await settle();
      expect(bloc.state.shown, isTrue);
      expect(bloc.state.revealed, isTrue);

      await bloc.stream.firstWhere((s) => !s.revealed);
      expect(bloc.state.shown, isTrue);
      await bloc.stream.firstWhere((s) => !s.shown);
    },
  );

  test(
    "the same item does not pop up again, a paused one does not at all",
    () async {
      final bloc = make()
        ..add(const NotificationsPlaybackChanged(item: "a", playing: false));
      await settle();
      expect(bloc.state.shown, isFalse);

      bloc.add(const NotificationsPlaybackChanged(item: "a", playing: true));
      await settle();
      expect(bloc.state.shown, isTrue);
      bloc.add(const NotificationsHidden());
      await settle();
      expect(bloc.state.shown, isFalse);

      bloc.add(const NotificationsPlaybackChanged(item: "a", playing: true));
      await settle();
      expect(bloc.state.shown, isFalse);
    },
  );

  test("with system notifications on, the item goes to the system", () async {
    final bloc = make(saved: {"amped.native_notifications": true})
      ..add(const NotificationsPlaybackChanged(item: "song", playing: true));
    await settle();
    expect(api.shown, ["song|body|"]);
    expect(bloc.state.shown, isFalse);
  });

  test("turning notifications off hides the popup and is remembered", () async {
    final bloc = make()
      ..add(const NotificationsPlaybackChanged(item: "a", playing: true));
    await settle();

    bloc.add(const NotificationsEnabledChanged(false));
    await settle();

    expect(bloc.enabled, isFalse);
    expect(bloc.state.shown, isFalse);
    expect(store.getBool("amped.notifications_enabled"), isFalse);
  });

  test("the menu item flips what shows", () async {
    final bloc = make();
    bloc.add(const NotificationsEnabledChanged());
    await settle();
    expect(bloc.enabled, isFalse);
    bloc.add(const NotificationsEnabledChanged());
    await settle();
    expect(bloc.enabled, isTrue);
  });

  test("the system's notification asks permission when it is chosen", () async {
    final bloc = make()..add(const NotificationsNativeChanged(true));
    await settle();
    expect(bloc.state.native, isTrue);
    expect(api.permissions, 1);
    expect(store.getBool("amped.native_notifications"), isTrue);
  });

  test("a click on new episodes does what was chosen", () async {
    final host = _FakeHost();
    final bloc = make(host: host);
    bloc.add(const NotificationsClicked(["a.mp3"]));
    await settle();
    expect(host.opened, isEmpty);

    bloc.add(const NotificationsEpisodeClickChanged(EpisodeClickAction.play));
    await settle();
    api.clicks!(["a.mp3", "b.mp3"]);
    await settle();
    expect(host.opened, hasLength(1));
    expect(host.opened.single.$1, ["a.mp3", "b.mp3"]);
    expect(host.opened.single.$2, isTrue);
  });

  test("announcing is silent when notifications are off", () async {
    final bloc = make(saved: {"amped.notifications_enabled": false})
      ..add(const NotificationsAnnounced(title: "New", body: "Episode"));
    await settle();
    expect(api.shown, isEmpty);

    bloc.add(const NotificationsEnabledChanged(true));
    await settle();
    bloc.add(
      const NotificationsAnnounced(
        title: "New",
        body: "Episode",
        episodes: ["e.mp3"],
      ),
    );
    await settle();
    expect(api.shown, ["New|Episode|e.mp3"]);
  });

  test("new podcast episode announcements can be disabled", () async {
    final bloc = make();
    expect(bloc.state.newEpisodeNotificationsEnabled, isTrue);

    bloc.add(const NotificationsNewEpisodesChanged(false));
    await settle();
    expect(bloc.state.newEpisodeNotificationsEnabled, isFalse);
    expect(store.getBool("amped.new_episode_notifications_enabled"), isFalse);

    bloc.add(
      const NotificationsAnnounced(
        title: "New",
        body: "Episode",
        episodes: ["e.mp3"],
      ),
    );
    await settle();
    expect(api.shown, isEmpty);

    bloc.add(const NotificationsAnnounced(title: "Other", body: "Background"));
    await settle();
    expect(api.shown, ["Other|Background|"]);

    bloc.add(const NotificationsNewEpisodesChanged(true));
    await settle();
    bloc.add(
      const NotificationsAnnounced(
        title: "New",
        body: "Episode",
        episodes: ["e.mp3"],
      ),
    );
    await settle();
    expect(api.shown, ["Other|Background|", "New|Episode|e.mp3"]);
  });

  group("with a modern skin's own notifier", () {
    // On a fresh install the setting is on, while the skin's notifier is on
    // "Never show".
    test("turning notifications on goes over the skin's Never show", () async {
      final skin = _FakeSkin();
      final bloc = make(host: _FakeHost(skin: skin, ownsNotifier: false));
      expect(bloc.skinHasNotifier, isTrue);
      expect(bloc.enabled, isFalse);

      bloc.add(const NotificationsEnabledChanged(true));
      await settle();

      expect(bloc.enabled, isTrue);
      expect(bloc.skinNotifierMode, SkinNotifierMode.always);
    });

    test("turning them off remembers the mode the skin was on", () async {
      final skin = _FakeSkin()
        ..setOption(SkinNotifierMode.minimized.option, "1");
      final bloc = make(host: _FakeHost(skin: skin, ownsNotifier: false));
      expect(bloc.enabled, isTrue);

      bloc.add(const NotificationsEnabledChanged(false));
      await settle();
      expect(bloc.skinNotifierMode, SkinNotifierMode.never);

      bloc.add(const NotificationsEnabledChanged(true));
      await settle();
      expect(bloc.skinNotifierMode, SkinNotifierMode.minimized);
    });

    test(
      "picking a mode in the skin's own options turns notifications on",
      () async {
        final skin = _FakeSkin();
        final bloc = make(
          host: _FakeHost(skin: skin, ownsNotifier: false),
          saved: {"amped.notifications_enabled": false},
        );
        skin.setOption(SkinNotifierMode.windowshade.option, "1");

        bloc.add(const NotificationsSkinModePicked());
        await settle();

        expect(bloc.state.enabledSetting, isTrue);
        expect(bloc.state.modeBeforeOff, SkinNotifierMode.windowshade);
        expect(bloc.enabled, isTrue);
      },
    );
  });
}
