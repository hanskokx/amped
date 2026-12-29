import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped_core/amped_core.dart" show AppDestination;
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_wasabi/amped_wasabi.dart"
    show wasabiSelectColorTheme, wasabiShareColorTheme, wasabiSharesColorTheme;
import "package:flutter/services.dart";

import "amped_menus.dart";
import "amped_shell.dart";
import "window_hosts.dart";

/// The native menu bar (macOS) and tray's side of the shell: what its items
/// ask the app to do, and what the shell tells it to show.
class ShellMenuBar {
  ShellMenuBar(this.shell);

  final MenuBarShell shell;

  Future<dynamic> handleCall(MethodCall call) async {
    switch (call.method) {
      case "toggleWindow":
        final key = call.arguments as String;
        for (final window in SkinWindow.values) {
          if (window.key == key) shell.windowOpenness.toggle(window);
        }
      case "showMainWindow":
        shell.tray.showFromTray();
        shell.windowOpenness.setOpen(SkinWindow.main, true);
        shell.dock.nativeWindowOf(SkinWindow.main)?.focus();
      case "toggleAlwaysOnTop":
        shell.player.toggleAlwaysOnTop();
      case "toggleWindowShade":
        shell.player.toggleAllShades();
      case "toggleUiScale":
        shell.player.toggleUiScale();
        await _send("setUiScale", {
          "scale": shell.player.uiScale,
        });
      case "setUiScale":
        final arguments = call.arguments as Map;
        shell.player.setUiScale((arguments["scale"] as num).toDouble());
      case "openFiles":
        await shell.files.openPaths(
          (call.arguments as List).cast<String>(),
          play: true,
        );
      case "notificationClicked":
        shell.notifications.add(
          NotificationsClicked((call.arguments as List).cast<String>()),
        );
      case "remoteCommand":
        final args = call.arguments as Map;
        shell.nowPlaying.handleCommand(
          args["command"] as String,
          position: (args["position"] as num?)?.toDouble(),
        );
      case "selectSkin":
        final name = call.arguments as String;
        for (final info in shell.skins.skins) {
          if (info.name != name) continue;
          if (!await shell.skins.apply(info)) shell.reportSkinLoadFailure(name);
        }
      case "skinBrowser":
        shell.openSkinBrowser();
      case "onlineSkinBrowser":
        shell.openOnlineSkinBrowser();
      case "documentMenu":
        shell.pickStudioMenu(call.arguments as String);
      case "openStudio":
        for (final (key, _, open) in AmpedMenus.studios(shell)) {
          if (key == call.arguments) open();
        }
      case "selectColorTheme":
        final skin = shell.skin.wasabi;
        if (skin != null) {
          await wasabiSelectColorTheme(
            skin,
            shell.wasabiHost,
            call.arguments as String,
          );
        }
      case "shareColorThemes":
        wasabiShareColorTheme(
          shell.wasabiHost,
          share: !wasabiSharesColorTheme(shell.wasabiHost),
        );
      case "preferences":
        shell.navigator.open(AppDestination.preferences);
      case "about":
        shell.navigator.open(AppDestination.about);
      case "licenses":
        shell.requests.showLicenses();
      case "reportBug":
        await shell.requests.reportBug(
          locale: shell.localizations.localeName,
        );
      case "quit":
        // Said at once: the runner quits by itself when nothing answers.
        if (shell.quitSequence.hold()) return false;
        await shell.quitSequence.quit();
    }
  }

  /// The windows listed under Window > Windows in the macOS menu bar, in the
  /// order of the classic player main menu, with their Cmd key equivalents.
  static const List<(SkinWindow, String?)> _menuBarWindows = [
    (SkinWindow.main, null),
    (SkinWindow.pl, "l"),
    (SkinWindow.library, null),
    (SkinWindow.eq, "e"),
    (SkinWindow.video, null),
    (SkinWindow.thinger, null),
    (SkinWindow.vis, null),
    (SkinWindow.albumArt, null),
  ];

  void syncSoon() => unawaited(sync());

  /// What each menu call last sent. The native side rebuilds its menus on
  /// every call, the list of installed skins included, and [sync] runs
  /// whenever anything about the player or the skin changes.
  final Map<String, String> _sent = {};

  Future<void> _send(String method, Object arguments) async {
    final encoded = jsonEncode(arguments);
    if (_sent[method] == encoded) return;
    _sent[method] = encoded;
    try {
      await ampedChannel.invokeMethod(method, arguments);
    } on Object {
      _sent.remove(method);
      rethrow;
    }
  }

  Future<void> sync() async {
    shell.tray.refresh();
    try {
      if (Platform.isMacOS) {
        await _send("setNativeMenuLabels", {
          "labels": {
            "appName": shell.localizations.appName,
            "windows": shell.localizations.windows,
            "equalizer": shell.localizations.equalizer,
            "playlistEditor": shell.localizations.playlistEditor,
            "video": shell.localizations.video,
            "library": shell.localizations.library,
            "visualization": shell.localizations.visualization,
            "albumArt": shell.localizations.albumArt,
            "skins": shell.localizations.skins,
            "studio": shell.localizations.studioMenu,
            "skinMenu": shell.localizations.skinMenu,
            "skinBrowser": shell.localizations.skinBrowser,
            "onlineSkinBrowser": shell.localizations.onlineSkinBrowser,
            "colorThemes": shell.localizations.colorThemes,
            "shareColorThemes": shell.localizations.shareColorThemes,
            "settings": shell.localizations.settings,
            "preferences": shell.localizations.preferences,
            "alwaysOnTop": shell.localizations.alwaysOnTop,
            "windowShade": shell.localizations.windowShade,
            "doubleSizeMode": shell.localizations.doubleSizeMode,
            "quit": shell.localizations.quit,
            "ampedTagline": shell.localizations.ampedTagline,
            "aboutReportBug": shell.localizations.aboutReportBug,
            "aboutLicenses": shell.localizations.aboutLicenses,
            "macAboutMenu": shell.localizations.macAboutMenu,
            "macHideMenu": shell.localizations.macHideMenu,
            "macQuitMenu": shell.localizations.macQuitMenu,
          },
        });
      }
      await _send("setAlwaysOnTop", {
        "isAlwaysOnTop": shell.player.alwaysOnTop,
      });
      await _send("setStudios", [
        for (final (key, title, _) in AmpedMenus.studios(shell))
          {"key": key, "title": title},
      ]);
      await _send("setWindowShade", {
        "on": shell.player.allShadesShaded,
      });
      await _send("setWindows", [
        for (final (window, container) in shell.skin.windows)
          {
            "key": window.key,
            "title": container.name,
            "open": shell.windowOpenness.isOpen(window),
          },
        for (final (window, shortcut) in _menuBarWindows)
          if (window != SkinWindow.thinger ||
              shell.skin.modern?.container(SkinWindow.thinger) != null)
            {
              "key": window.key,
              "title": AmpedMenus.windowLabel(window, shell.localizations),
              "open": shell.windowOpenness.isOpen(window),
              "shortcut": ?shortcut,
            },
      ]);
      await _send("setUiScale", {
        "scale": shell.player.uiScale,
      });
      await _send("setSkins", {
        "names": [for (final info in shell.skins.sortedSkins) info.name],
        "active": shell.skins.active.name,
        "colorThemes": ?switch (shell.skin.wasabi?.colorThemes) {
          final themes? when themes.sets.length >= 2 => {
            "names": themes.names.toList(),
            "current": themes.current?.name,
            "shared": wasabiSharesColorTheme(shell.wasabiHost),
          },
          _ => null,
        },
      });
    } on Object {
      // Menu sync is best-effort (no menu bar on Windows/Linux).
    }
  }
}
