import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_notifications/src/api/notifications_api.dart";
import "package:amped_notifications/src/enums/episode_click_action.dart";
import "package:amped_notifications/src/enums/skin_notifier_mode.dart";
import "package:amped_notifications/src/generated/notifications_localizations.dart";
import "package:amped_notifications/src/screens/notification_preferences_page.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:path_provider_platform_interface/path_provider_platform_interface.dart";
import "package:plugin_platform_interface/plugin_platform_interface.dart";

class _Api implements NotificationsApi {
  @override
  void listenForClicks(void Function(List<String> locations) callback) {}

  @override
  Future<Result<void, AppError>> requestPermission() async =>
      const Result.ok(null);

  @override
  Future<Result<void, AppError>> show({
    required String title,
    required String body,
    Uint8List? artwork,
    List<String> locations = const [],
  }) async => const Result.ok(null);

  @override
  Future<void> dispose() async {}
}

class _Skin implements SkinNotifierControl {
  final Map<String, String> options = {
    "Show always": "1",
    "Show with windowshade and when minimized": "0",
    "Show only when minimized": "0",
    "Never show": "0",
    "Disable in fullscreen": "0",
    "Show Now Playing Artwork": "1",
    "Notifications fade in time": "500",
    "Notifications display time": "99999",
    "Notifications fade out time": "x",
  };

  @override
  bool hasOption(String name) => options.containsKey(name);

  @override
  String? option(String name) => options[name];

  @override
  void setOption(String name, String value) {
    if (value == "1" && SkinNotifierMode.values.any((m) => m.option == name)) {
      for (final mode in SkinNotifierMode.values) {
        options[mode.option] = "0";
      }
    }
    options[name] = value;
  }
}

class _Host implements NotificationsHost {
  _Host(this.skin);

  final _Skin? skin;

  @override
  bool get ownsNotifier => skin == null;

  @override
  SkinNotifierControl? get skinNotifier => skin;

  @override
  Future<SystemNotice> noticeFor(Object item) async =>
      SystemNotice(title: "$item", body: "b");

  @override
  Future<void> openItems(List<String> locations, {required bool play}) async {}
}

class _Events extends BlocObserver {
  final List<Object?> seen = [];

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    seen.add(event);
  }
}

void main() {
  late NotificationsBloc bloc;
  late LibrarySourceManager sources;
  HttpServer? feed;

  NotificationsBloc make({_Skin? skin}) => NotificationsBloc(
    host: _Host(skin),
    api: _Api(),
    store: MemoryKeyValueStore(),
  );

  setUp(() {
    HttpOverrides.global = null;
    sources = LibrarySourceManager(
      store: MemoryKeyValueStore(),
      local: MediaLibrary(readTags: (files) async => const []),
      credentials: SecureCredentialStore(storage: _NoSecrets()),
    );
  });

  tearDown(() async {
    await bloc.close();
    sources.dispose();
    await feed?.close(force: true);
    feed = null;
  });

  Future<void> show(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          NotificationsLocalizations.delegate,
        ],
        supportedLocales: NotificationsLocalizations.supportedLocales,
        home: Scaffold(
          body: NotificationPreferencesPage(
            notifications: bloc,
            sources: sources,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets("the position is picked from the miniature screen", (
    tester,
  ) async {
    bloc = make();
    await show(tester);
    expect(bloc.state.position, NotificationPosition.bottomRight);
    await tester.tap(find.byKey(const ValueKey(NotificationPosition.topLeft)));
    await tester.pumpAndSettle();
    expect(bloc.state.position, NotificationPosition.topLeft);
    final l = lookupNotificationsLocalizations(const Locale("en"));
    expect(
      find.text(
        l.notificationPositionDisplayed(
          positionLabel(l, NotificationPosition.topLeft),
        ),
      ),
      findsOneWidget,
    );
    for (final position in NotificationPosition.values) {
      expect(positionLabel(l, position), isNotEmpty);
    }
  });

  testWidgets("the switches turn notifications and native ones on and off", (
    tester,
  ) async {
    bloc = make();
    await show(tester);
    final switches = find.byType(Checkbox);
    expect(switches, findsNWidgets(2));
    await tester.tap(switches.last);
    await tester.pumpAndSettle();
    expect(bloc.state.native, isTrue);
    await tester.tap(switches.first);
    await tester.pumpAndSettle();
    expect(bloc.enabled, isFalse);
    // Native ones can't be changed while all are off.
    await tester.tap(find.byType(Checkbox).last);
    await tester.pumpAndSettle();
    expect(bloc.state.native, isTrue);
  });

  testWidgets("a podcast source brings the new episode settings", (
    tester,
  ) async {
    await tester.runAsync(() async {
      feed = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      feed!.listen((request) async {
        request.response
          ..headers.contentType = ContentType("application", "rss+xml")
          ..write(
            '<?xml version="1.0"?><rss version="2.0"><channel> '
            "<title>Show</title><description>d</description></channel></rss>",
          );
        await request.response.close();
      });
      await sources.addPodcast(
        name: "Show",
        feed: "http://127.0.0.1:${feed!.port}/feed.xml",
      );
    });
    bloc = make();
    await show(tester);
    expect(find.byType(Checkbox), findsNWidgets(3));
    await tester.tap(find.byType(Checkbox).last);
    await tester.pumpAndSettle();
    expect(bloc.state.newEpisodeNotificationsEnabled, isFalse);
    await tester.tap(find.byType(Checkbox).last);
    await tester.pumpAndSettle();
    expect(bloc.state.newEpisodeNotificationsEnabled, isTrue);
    final l = lookupNotificationsLocalizations(const Locale("en"));
    await tester.tap(find.text(l.newEpisodeClickNothing).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.newEpisodeClickPlay).last);
    await tester.pumpAndSettle();
    expect(bloc.state.episodeClick, EpisodeClickAction.play);
  });

  testWidgets("a skin's own notifier options are shown and changed", (
    tester,
  ) async {
    final skin = _Skin();
    final events = _Events();
    final observer = Bloc.observer;
    Bloc.observer = events;
    addTearDown(() => Bloc.observer = observer);
    bloc = make(skin: skin);
    await tester.binding.setSurfaceSize(const Size(900, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          NotificationsLocalizations.delegate,
        ],
        supportedLocales: NotificationsLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: SkinNotifierOptions(notifications: bloc),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final l = lookupNotificationsLocalizations(const Locale("en"));
    await tester.tap(find.text(l.notificationShowMinimized));
    await tester.pumpAndSettle();
    expect(skin.options["Show only when minimized"], "1");
    await tester.tap(find.text(l.notificationDisableFullscreen));
    await tester.pumpAndSettle();
    expect(skin.options["Disable in fullscreen"], "1");
    await tester.tap(find.text(l.notificationShowArtwork));
    await tester.pumpAndSettle();
    expect(skin.options["Show Now Playing Artwork"], "0");
    final slider = find.byType(Slider).first;
    events.seen.clear();
    final drag = await tester.startGesture(tester.getCenter(slider));
    await drag.moveBy(const Offset(60, 0));
    await drag.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(skin.options["Notifications fade in time"], isNot("500"));
    expect(events.seen, isNotEmpty);
    expect(events.seen, everyElement(isA<ContinuousEvent>()));
    await drag.up();
    await tester.pumpAndSettle();
    expect(events.seen.last, isA<NotificationsSkinOptionChosen>());
    expect(events.seen.last, isNot(isA<ContinuousEvent>()));
    expect(skin.options["Notifications fade in time"], isNot("500"));
    expect(find.byType(Slider), findsNWidgets(3));
  });

  group("SystemNotificationsApi", () {
    final calls = <MethodCall>[];

    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel("test/notify"), (
            call,
          ) async {
            calls.add(call);
            if (call.method == "showNotification" &&
                (call.arguments as Map)["title"] == "fail") {
              throw PlatformException(code: "no");
            }
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel("test/notify"), null);
    });

    test("asks for permission and shows a notification", () async {
      final api = SystemNotificationsApi(const MethodChannel("test/notify"));
      List<String>? clicked;
      api.listenForClicks((locations) => clicked = locations);
      expect(clicked, isNull);
      expect((await api.requestPermission()).isFailure, isFalse);
      final shown = await api.show(
        title: "Song",
        body: "Artist",
        locations: const ["/a.mp3"],
      );
      // Linux hands it to a notification daemon, which a runner has none of.
      if (!Platform.isLinux) expect(shown.isFailure, isFalse);
      if (Platform.isMacOS) {
        expect(calls.map((c) => c.method), [
          "requestNotificationPermission",
          "showNotification",
        ]);
        expect((calls.last.arguments as Map)["locations"], ["/a.mp3"]);
      }
      await api.dispose();
    });

    test("a cover is saved for the system to read, one at a time", () async {
      if (!Platform.isMacOS) return;
      final folder = Directory.systemTemp.createTempSync("amped_notify");
      addTearDown(() => folder.deleteSync(recursive: true));
      PathProviderPlatform.instance = _TempFolder(folder);
      final api = SystemNotificationsApi(const MethodChannel("test/notify"));
      await api.show(
        title: "A",
        body: "b",
        artwork: Uint8List.fromList([0x89, 0x50, 4, 5]),
      );
      final first = (calls.last.arguments as Map)["image"] as String;
      expect(first, endsWith(".png"));
      expect(File(first).readAsBytesSync(), [0x89, 0x50, 4, 5]);
      await api.show(
        title: "B",
        body: "b",
        artwork: Uint8List.fromList([1, 2, 3, 4]),
      );
      final second = (calls.last.arguments as Map)["image"] as String;
      expect(second, endsWith(".jpg"));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(File(first).existsSync(), isFalse);
      await api.show(title: "C", body: "b", artwork: Uint8List(0));
      expect((calls.last.arguments as Map).containsKey("image"), isFalse);
      await api.dispose();
    });

    test("a system that refuses is a failure, not an exception", () async {
      final api = SystemNotificationsApi(const MethodChannel("test/notify"));
      final result = await api.show(title: "fail", body: "b");
      // Linux needs a notification daemon, which a runner may not have.
      if (!Platform.isLinux) {
        expect(result.isFailure, Platform.isMacOS || Platform.isWindows);
      }
      await api.dispose();
    });
  });
}

class _TempFolder extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _TempFolder(this.folder);

  final Directory folder;

  @override
  Future<String?> getTemporaryPath() async => folder.path;
}

class _NoSecrets implements SecureStore {
  final Map<String, String> _values = {};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;

  @override
  Future<void> delete(String key) async => _values.remove(key);
}
