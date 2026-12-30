import "dart:convert";

import "package:amped/src/app/album_art_picture.dart";
import "package:amped/src/app/album_art_view.dart";
import "package:amped/src/app/library_content.dart";
import "package:amped/src/app/notification_view.dart";
import "package:amped/src/app/skinned_window.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/common/radio_library_page.dart";
import "package:amped_classic_skin/amped_classic_skin.dart" show SkinCursor;
import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_playlist/amped_playlist.dart" show PlaylistEntry;
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "fake_windows.dart";
import "shell_fakes.dart";
import "shell_harness.dart";

void main() {
  late ShellHarness h;

  setUpAll(enableFlutterWindowing);

  Future<void> start(WidgetTester tester) async {
    h = (await tester.runAsync(ShellHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
  }

  testWidgets("the notification shows the playing track", (tester) async {
    await start(tester);
    await tester.pumpWidget(localized(NotificationView(shell: h.shell)));
    await tester.pump();
    expect(find.byType(NotificationDetails), findsOneWidget);
  });

  testWidgets("the library content draws in the skin", (tester) async {
    await start(tester);
    await tester.pumpWidget(localized(LibraryContent(shell: h.shell)));
    await tester.pump();
    expect(find.byType(LibraryContent), findsOneWidget);
  });

  testWidgets("a source that can't be reached can be tried again or fixed", (
    tester,
  ) async {
    await start(tester);
    final text = lookupLibraryBrowserLocalizations(const Locale("en"));
    // A feed needs no login. No test reaches a network.
    await tester.runAsync(() async {
      await Injector.instance<KeyValueStore>().setString(
        "amped.library_sources",
        jsonEncode([
          RemoteSourceConfig(
            id: "feed",
            type: RemoteSourceType.podcast,
            name: "Night Talk",
            server: "http://127.0.0.1:1/feed",
            user: "",
          ).toJson(),
        ]),
      );
      await h.shell.sources.restore();
      await h.shell.sources.open("feed");
    });
    final said = h.shell.sources.errorOf("feed");
    expect(said, isNotNull);
    await tester.pumpWidget(localized(LibraryContent(shell: h.shell)));
    await tester.pump();
    await tester.tap(find.text("Night Talk"));
    await tester.pump();
    expect(find.text(text.mlSourceOffline("Night Talk")), findsOneWidget);

    var changes = 0;
    h.shell.sources.addListener(() => changes++);
    await tester.tap(find.text(text.skinBrowserRetry));
    await tester.pump();
    // The list changes while the try is still on, so wait for its end: the
    // button reads Retry again.
    for (
      var i = 0;
      i < 500 && find.text(text.skinBrowserRetry).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(changes, greaterThan(0));
    expect(h.shell.sources.errorOf("feed"), said);
    expect(find.text(text.skinBrowserRetry), findsOneWidget);

    await tester.tap(find.text(text.mlSourceFix));
    await tester.pump();
    expect(
      h.shell.dialogManager.windows,
      contains(AmpedDialog.preferences),
    );
  });

  testWidgets("the library has a Radio section with the directory to browse "
      "and the stations kept", (tester) async {
    await start(tester);
    await tester.pumpWidget(localized(LibraryContent(shell: h.shell)));
    await tester.pump();
    expect(find.text("Radio"), findsOneWidget);
    expect(find.text("Favorites"), findsOneWidget);
    await tester.tap(find.text("Browse"));
    await tester.pump();
    expect(find.byType(RadioLibraryPage), findsOneWidget);
    await tester.tap(find.text("Favorites"));
    await tester.pump();
    expect(
      tester.widget<RadioLibraryPage>(find.byType(RadioLibraryPage)).favorites,
      isTrue,
    );
  });

  testWidgets("Edit bookmarks opens the library at the bookmarks, which a "
      "double click plays", (tester) async {
    await start(tester);
    addTearDown(() => LibraryView.sourceRequest.value = null);
    // Nothing to show: the library stays as it is.
    h.shell.windowOpenness.setOpen(SkinWindow.library, false);
    h.shell.editBookmarks();
    expect(h.shell.windowOpenness.isOpen(SkinWindow.library), isFalse);
    expect(LibraryView.sourceRequest.value, isNull);

    final location = "${h.dir.path}/Song.mp3";
    await tester.runAsync(() => h.shell.bookmarkActions.addItems([location]));
    h.shell.editBookmarks();
    expect(h.shell.windowOpenness.isOpen(SkinWindow.library), isTrue);
    await tester.pumpWidget(localized(LibraryContent(shell: h.shell)));
    await tester.pump();
    expect(find.text("Bookmarks"), findsOneWidget);
    await tester.tap(find.text("Song"));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.text("Song"));
    await tester.runAsync(pumpEventQueue);
    await tester.pump(const Duration(seconds: 1));
    expect(h.player.playlist.entries.single.location, location);
  });

  testWidgets("a bookmark row has its own menu", (tester) async {
    await start(tester);
    addTearDown(() => LibraryView.sourceRequest.value = null);
    await tester.runAsync(
      () => h.shell.bookmarkActions.addItems(["${h.dir.path}/Song.mp3"]),
    );
    h.shell.editBookmarks();
    await tester.pumpWidget(localized(LibraryContent(shell: h.shell)));
    await tester.pump();
    await tester.tap(find.text("Song"), buttons: kSecondaryButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(h.host.menus.last.map((i) => i.label), contains("Edit note..."));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets("a stream added to the playlist is kept from its menu and shows "
      "among the radio favorites", (tester) async {
    await start(tester);
    await tester.pumpWidget(localized(LibraryContent(shell: h.shell)));
    await tester.pump();
    final entry = PlaylistEntry("http://radio.test/jazz")..title = "Jazz FM";
    final keep = h.shell.radioFavoriteItems([entry]).single;
    expect(keep.label, "Keep as a favorite");
    keep.onSelected!();
    await tester.pump();
    expect(
      h.shell.radioFavoriteItems([entry]).single.label,
      "Remove from favorites",
    );
    await tester.tap(find.text("Favorites"));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("Jazz FM"), findsOneWidget);
    // A file is no station.
    expect(
      h.shell.radioFavoriteItems([PlaylistEntry("/music/a.mp3")]),
      isEmpty,
    );
  });

  testWidgets("a right-click on the album art opens its menu", (tester) async {
    await start(tester);
    await tester.pumpWidget(
      localized(
        SizedBox(width: 200, height: 200, child: AlbumArtView(shell: h.shell)),
      ),
    );
    await tester.pump();
    // Nothing is loaded, and the skin has no picture for that.
    expect(find.byType(AlbumArtPicture), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    final menus = h.host.menus.length;
    // A primary press opens nothing.
    await tester.tapAt(const Offset(100, 100));
    await tester.pump();
    expect(h.host.menus.length, menus);
    // A release of some other pointer opens nothing either.
    final secondary = await tester.startGesture(
      const Offset(100, 100),
      buttons: kSecondaryButton,
    );
    await secondary.up();
    await tester.pump(const Duration(milliseconds: 10));
    expect(h.host.menus.length, menus + 1);
    // Double-clicking asks for the folder; nothing plays, so none opens.
    await tester.tapAt(const Offset(100, 100));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(const Offset(100, 100));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets("a skinned window wraps its content", (tester) async {
    await start(tester);
    await tester.pumpWidget(
      localized(
        SkinnedWindow(
          shell: h.shell,
          window: SkinWindow.main,
          cursor: SkinCursor.titleBar,
          child: const SizedBox(width: 275, height: 116),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(SkinnedWindow), findsOneWidget);
  });

  testWidgets("a double-click on the title bar shades the window", (
    tester,
  ) async {
    await start(tester);
    await tester.pumpWidget(
      localized(
        SkinnedWindow(
          shell: h.shell,
          window: SkinWindow.main,
          cursor: SkinCursor.titleBar,
          child: const SizedBox(width: 275, height: 116),
        ),
      ),
    );
    await tester.pump();
    final top =
        tester.getTopLeft(find.byType(SkinnedWindow)) + const Offset(40, 4);
    await tester.tapAt(top);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(top);
    await tester.pump(const Duration(milliseconds: 500));
    // The drag area reads the pointer natively, which a headless Linux run
    // cannot; the double-click is handled before that read.
    tester.takeException();
    expect(h.player.windowShade, isTrue);
  });

  testWidgets("a click on the notification brings the player forward", (
    tester,
  ) async {
    await start(tester);
    await tester.pumpWidget(localized(NotificationView(shell: h.shell)));
    await tester.pump();
    expect(find.byType(NotificationDetails), findsOneWidget);
    // A track starting pops the notification up. The shell was made in the
    // harness's real-async run, so its bloc reads the event off the real
    // event loop.
    await tester.runAsync(() async {
      h.shell.notifications.add(
        const NotificationsPlaybackChanged(item: "a track", playing: true),
      );
      await pumpEventQueue();
    });
    // The slide starts and it finishes.
    await tester.pump();
    await tester.pump(h.shell.notifications.slide);
    // The popup's own content ignores pointers; the opaque detector around
    // it takes the click and brings the player's window forward.
    final main =
        h.shell.windowState.controllers[SkinWindow.main]! as FakeWindow;
    final before = main.activations;
    await tester.tapAt(
      tester.getRect(find.byType(NotificationDetails)).center,
    );
    await tester.pump();
    expect(main.activations, before + 1);
  });
}
