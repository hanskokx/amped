import "dart:async";
import "dart:io" show Platform;
import "dart:math";
import "dart:ui" show Locale, VoidCallback;

import "package:amped_core/amped_core.dart" show AppDestination;
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_radio/amped_radio.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:amped_wasabi/amped_wasabi.dart"
    show WasabiScriptRuntime, WasabiSkinOption;
import "package:window_dock/window_dock.dart";

import "../common/amped_dialog.dart";
import "../main_window/presets_window.dart";
import "../player/player_state.dart";
import "../player/video_engine.dart" show TrackOption;
import "bookmark_menu.dart";
import "menu_host.dart";

/// The popup menus of the classic player (`IDR_MAINMENU` and friends), built from
/// the current shell state. Entries without a feature behind them yet are
/// shown disabled.
abstract final class AmpedMenus {
  /// The main menu: right-click on a window, or the main window's menu button.
  static List<NativeMenuItem> main(MenuHost shell) {
    return [
      about(shell),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: shell.localizations.play,
        children: openMedia(shell),
      ),
      bookmarksMenu(shell),
      const NativeMenuItem.separator(),
      ...windows(shell),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: shell.localizations.skins,
        children: skins(shell),
      ),
      ...skinLayouts(shell),
      NativeMenuItem(
        label: shell.localizations.options,
        children: options(shell),
      ),
      NativeMenuItem(
        label: shell.localizations.playback,
        children: playback(shell),
      ),
      const NativeMenuItem.separator(),
      exit(shell),
    ];
  }

  /// The layouts the main window of a modern skin can take, to pick one from
  /// a menu: a skin's own mode button may be out of reach in a layout (a
  /// strip too small for it), and there would be no way back.
  static List<NativeMenuItem> skinLayouts(SkinMenus shell) {
    final modern = shell.skin.modern;
    final container = modern?.container(SkinWindow.main);
    if (modern == null || container == null || container.layouts.length < 2) {
      return const [];
    }
    final current = modern.layout(SkinWindow.main);
    return [
      NativeMenuItem(
        label: shell.localizations.skinLayouts,
        children: [
          for (final layout in container.layouts)
            NativeMenuItem(
              label: layout.id,
              checked: identical(layout, current),
              checkable: true,
              onSelected: () =>
                  shell.modernLayouts.switchLayout(SkinWindow.main, layout.id),
            ),
        ],
      ),
    ];
  }

  /// The main menu's "Bookmarks" submenu.
  static NativeMenuItem bookmarksMenu(LibraryMenus shell) => bookmarksMenuItem(
    shell.localizations,
    shell.bookmarkActions,
    onEdit: shell.editBookmarks,
  );

  /// The menus a modern skin's menu bars open (Wasabi 5's
  /// `WA5_MENUBAR`: `WA5:File`, `WA5:PE_Sort`, ...), made of the
  /// entries of the menus above; null for a menu amped does not have.
  static List<NativeMenuItem>? skinMenu(MenuHost shell, String name) {
    final playlist = shell.player.playlist;
    final localizations = shell.localizations;
    return switch (name.trim().toLowerCase()) {
      "wa5:file" => [
        ...openMedia(shell),
        const NativeMenuItem.separator(),
        ...playlistList(shell),
        const NativeMenuItem.separator(),
        exit(shell),
      ],
      "wa5:play" => playback(shell),
      "wa5:options" => [
        NativeMenuItem(label: localizations.skins, children: skins(shell)),
        NativeMenuItem(
          label: localizations.visualization,
          children: visualization(shell),
        ),
        NativeMenuItem(
          label: localizations.equalizer,
          children: eqPresets(shell),
        ),
        const NativeMenuItem.separator(),
        ...options(shell),
      ],
      "wa5:windows" => windows(shell),
      "wa5:help" || "wa5:pe_help" || "wa5:ml_help" => [
        about(shell),
        reportBug(shell),
      ],
      "wa5:pe_file" => [
        ...playlistList(shell),
        const NativeMenuItem.separator(),
        ...playlistAdd(shell),
        const NativeMenuItem.separator(),
        windowToggle(shell, SkinWindow.pl),
      ],
      "wa5:pe_playlist" => [
        ...PlaylistMenu.select(playlist, localizations),
        const NativeMenuItem.separator(),
        ...PlaylistMenu.remove(playlist, localizations),
      ],
      "wa5:pe_sort" => PlaylistMenu.sort(playlist, localizations),
      "wa5:ml_file" => mediaLibraryFile(shell),
      "wa5:ml_view" => mediaLibraryView(shell),
      _ => null,
    };
  }

  /// The Media Library's File menu (`ML_File` in the classic player's menus). The
  /// playlist entries work on the current playlist, the others fill the
  /// library.
  static List<NativeMenuItem> mediaLibraryFile(AppLibraryMenus shell) =>
      LibraryMenu.fileItems(
        localizations: shell.localizations,
        libraryOpen: shell.windowOpenness.isOpen(SkinWindow.library),
        onNew: shell.player.playlist.clear,
        onImport: () => unawaited(shell.files.loadList()),
        onExport: () => unawaited(shell.files.saveList()),
        onAddMedia: () => unawaited(shell.libraryActions.addToLibrary()),
        onAddPlaylist: () =>
            unawaited(shell.libraryActions.addPlaylistToLibrary()),
        onToggleLibrary: () => shell.windowOpenness.toggle(SkinWindow.library),
      );

  /// The Media Library's View menu (`ML_View`): clearing the library, which
  /// asks first, and its preferences.
  static List<NativeMenuItem> mediaLibraryView(AppLibraryMenus shell) => [
    NativeMenuItem(
      label: shell.localizations.mlClearLibrary,
      enabled: !shell.library.isEmpty,
      onSelected: () => unawaited(shell.libraryActions.clearLibrary()),
    ),
    const NativeMenuItem.separator(),
    NativeMenuItem(
      label: shell.localizations.mlPreferences,
      onSelected: () => shell.showPreferences(mediaLibraryPage),
    ),
  ];

  /// The About entry.
  static NativeMenuItem about(AppMenus shell) => NativeMenuItem(
    label: shell.localizations.menuAmped,
    onSelected: () => shell.navigator.open(AppDestination.about),
  );

  /// The Report a bug entry: opens a new issue with the log filled in.
  static NativeMenuItem reportBug(AppMenus shell) => NativeMenuItem(
    label: shell.localizations.aboutReportBug,
    onSelected: () => unawaited(
      shell.requests.reportBug(locale: shell.localizations.localeName),
    ),
  );

  /// The Exit entry.
  static NativeMenuItem exit(AppMenus shell) => NativeMenuItem(
    label: shell.localizations.exit,
    onSelected: () => unawaited(shell.quitSequence.quit()),
  );

  /// The "Play" submenu of the main menu: open a file, URL or folder.
  static List<NativeMenuItem> openMedia(LibraryMenus shell) => [
    NativeMenuItem(
      label: shell.localizations.file,
      shortcut: "L",
      onSelected: () => unawaited(shell.files.openFiles()),
    ),
    NativeMenuItem(
      label: shell.localizations.url,
      shortcut: "Ctrl+L",
      onSelected: () => unawaited(shell.files.openUrl()),
    ),
    NativeMenuItem(
      label: shell.localizations.folder,
      shortcut: "Shift+L",
      onSelected: () => unawaited(shell.files.openFolder()),
    ),
    NativeMenuItem(
      label: lookupRadioLocalizations(
        Locale(shell.localizations.localeName.split("_").first),
      ).radioTitle,
      onSelected: shell.showRadio,
    ),
  ];

  /// The windows the main menu opens and closes, with their shortcuts.
  static const List<(SkinWindow, String)> _menuWindows = [
    (SkinWindow.pl, "Alt+E"),
    (SkinWindow.library, "Alt+L"),
    (SkinWindow.eq, "Alt+G"),
    (SkinWindow.video, "Alt+V"),
    // gen_classicart puts it after the windows (IDS_ALBUM_ART_MENU).
    (SkinWindow.albumArt, "Alt+A"),
  ];

  /// The studios, by the key the macOS menu bar names each with.
  static List<(String, String, void Function())> studios(SkinMenus shell) => [
    (
      "skin",
      shell.localizations.skinStudioWindowTitle,
      shell.openSkinStudio,
    ),
    ("vis", shell.localizations.visStudioTitle, shell.openVisStudio),
  ];

  /// The main menu's window entries.
  static List<NativeMenuItem> windows(AppSkinMenus shell) => [
    for (final (window, _) in _menuWindows) windowToggle(shell, window),
    // The panels the active modern skin brings of its own.
    for (final (window, container) in shell.skin.windows)
      NativeMenuItem(
        label: container.name.trim().isEmpty ? container.id : container.name,
        checked: shell.windowOpenness.isOpen(window),
        onSelected: () => shell.windowOpenness.toggle(window),
      ),
    NativeMenuItem(
      label: shell.localizations.studioMenu,
      children: [
        for (final (_, label, open) in studios(shell))
          NativeMenuItem(label: label, onSelected: open),
      ],
    ),
  ];

  /// The entry that opens or closes [window].
  static NativeMenuItem windowToggle(AppMenus shell, SkinWindow window) {
    String? shortcut;
    for (final (w, s) in _menuWindows) {
      if (w == window) shortcut = s;
    }
    return NativeMenuItem(
      label: windowLabel(window, shell.localizations),
      shortcut: shortcut,
      checked: shell.windowOpenness.isOpen(window),
      onSelected: () => shell.windowOpenness.toggle(window),
    );
  }

  /// The Playback submenu.
  static List<NativeMenuItem> playback(MediaMenus shell) {
    final player = shell.player;
    return [
      NativeMenuItem(
        label: shell.localizations.previous,
        shortcut: "Z",
        onSelected: player.prev,
      ),
      NativeMenuItem(
        label: shell.localizations.play,
        shortcut: "X",
        onSelected: player.togglePlay,
      ),
      NativeMenuItem(
        label: shell.localizations.pause,
        shortcut: "C",
        onSelected: player.pause,
      ),
      NativeMenuItem(
        label: shell.localizations.stop,
        shortcut: "V",
        onSelected: player.stop,
      ),
      NativeMenuItem(
        label: shell.localizations.next,
        shortcut: "B",
        onSelected: player.next,
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: shell.localizations.repeat,
        shortcut: "R",
        checked: player.repeat,
        onSelected: player.toggleRepeat,
      ),
      NativeMenuItem(
        label: shell.localizations.shuffle,
        shortcut: "S",
        checked: player.shuffle,
        onSelected: player.toggleShuffle,
      ),
      const NativeMenuItem.separator(),
      cast(shell),
    ];
  }

  /// The Cast submenu: the devices to play what is playing on, or the way
  /// back while it plays on one.
  static NativeMenuItem cast(MediaMenus shell) {
    final player = shell.player;
    return CastMenu.item(
      localizations: shell.localizations,
      device: shell.chromecast,
      // Only what a device plays as it is can be sent to one.
      canStart:
          (player.playing || player.paused) &&
          VideoCastController.canCast(
            player.playlist.currentEntry?.location ?? "",
          ),
      onCast: shell.casting.castTo,
    );
  }

  /// The Options menu (also the clutterbar "O" button).
  static List<NativeMenuItem> options(AppSkinMenus shell) {
    final player = shell.player;
    return [
      NativeMenuItem(
        label: shell.localizations.preferences,
        shortcut: "Ctrl+P",
        onSelected: () => shell.navigator.open(AppDestination.preferences),
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: shell.localizations.timeElapsed,
        shortcut: "Ctrl+T toggles",
        checked: !player.timeRemaining,
        onSelected: player.timeRemaining ? player.toggleTimeRemaining : () {},
      ),
      NativeMenuItem(
        label: shell.localizations.timeRemaining,
        checked: player.timeRemaining,
        onSelected: player.timeRemaining ? () {} : player.toggleTimeRemaining,
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: shell.localizations.alwaysOnTop,
        shortcut: "Ctrl+A",
        checked: player.alwaysOnTop,
        mixed: player.videoAlwaysOnTop,
        onSelected: player.toggleAlwaysOnTop,
      ),
      NativeMenuItem(
        label: shell.localizations.doubleSizeMode,
        shortcut: "Ctrl+D",
        checked: player.uiScale == 2,
        onSelected: () => player.setUiScale(player.uiScale == 2 ? 1 : 2),
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: shell.localizations.playbackNotifications,
        checked: shell.notifications.enabled,
        checkable: true,
        onSelected: () =>
            shell.notifications.add(const NotificationsEnabledChanged()),
      ),
      NativeMenuItem(
        label: shell.localizations.nativeNotifications,
        checked: shell.notifications.state.native,
        checkable: true,
        onSelected: () =>
            shell.notifications.add(const NotificationsNativeChanged()),
      ),
      NativeMenuItem(
        label: shell.localizations.mainWindowShade,
        shortcut: "Ctrl+W",
        checked: player.windowShade,
        onSelected: player.toggleWindowShade,
      ),
      ...skinOptions(shell),
    ];
  }

  /// The options the active modern skin's scripts add to the Options menu,
  /// below a separator (`MenuActions::installSkinOptions`), such as the classic player
  /// Modern's "Animate Config Drawer"; empty for other skins.
  static List<NativeMenuItem> skinOptions(SkinMenus shell) {
    final scripts = shell.wasabiScripts;
    if (scripts == null) return const [];
    final options = scripts.skinOptions;
    if (options.isEmpty) return const [];
    return [
      const NativeMenuItem.separator(),
      ..._skinOptionItems(scripts, options),
    ];
  }

  /// [label] of a skin option as amped shows it: the name of the classic player a skin
  /// uses reads "Amped".
  static String skinOptionLabel(String label) =>
      label.replaceAll(RegExp(r"\bWinamp\b"), "Amped");

  static List<NativeMenuItem> _skinOptionItems(
    WasabiScriptRuntime scripts,
    List<WasabiSkinOption> options,
  ) => [
    for (final option in options)
      if (option.separator)
        const NativeMenuItem.separator()
      else
        _skinOptionItem(scripts, option),
  ];

  static NativeMenuItem _skinOptionItem(
    WasabiScriptRuntime scripts,
    WasabiSkinOption option,
  ) {
    // The classic player shows what follows a tab as the shortcut. Skins name their
    // pages after the player ("Amped Modern"); this one is amped (as
    // gen_ff's localizeSkinWindowName swaps in its own names).
    final text = skinOptionLabel(option.label);
    final tab = text.indexOf("\t");
    final label = tab < 0 ? text : text.substring(0, tab);
    final shortcut = tab < 0 ? null : text.substring(tab + 1);
    final children = option.children;
    if (children != null) {
      return NativeMenuItem(
        label: label,
        shortcut: shortcut,
        enabled: children.isNotEmpty,
        children: _skinOptionItems(scripts, children),
      );
    }
    return NativeMenuItem(
      label: label,
      shortcut: shortcut,
      checkable: true,
      checked: option.checked,
      onSelected: () => scripts.toggleSkinOption(option),
    );
  }

  /// The Skins submenu.
  static List<NativeMenuItem> skins(SkinMenus shell) => SkinsMenu.items(
    localizations: shell.localizations,
    skins: shell.skins,
    skin: shell.skin,
    wasabi: shell.wasabiHost,
    onOpenBrowser: shell.openSkinBrowser,
    onOpenOnlineBrowser: shell.openOnlineSkinBrowser,
    onLoadFailed: shell.reportSkinLoadFailure,
    onOpenStudio: shell.openSkinStudio,
  );

  static List<NativeMenuItem> colorThemes(SkinMenus shell) =>
      SkinsMenu.colorThemes(
        localizations: shell.localizations,
        skin: shell.skin,
        wasabi: shell.wasabiHost,
      );

  /// The mini-player at the top of the tray menu: a card on macOS, where a
  /// menu can hold a view; the popup that opens on a click shows it
  /// elsewhere, and text rows stand in where there is none.
  static List<NativeMenuItem> miniPlayer(TrayMenus shell) {
    if (!Platform.isMacOS && shell.trayPopup.reachable) return const [];
    return _miniPlayerItems(shell, asCard: Platform.isMacOS);
  }

  /// Whether the menu's own mini-player can show the track's progress: a
  /// panel that exports the menu to the desktop (Linux) is told of a new menu,
  /// not of a label that changes every second.
  static bool get _menuShowsProgress => !Platform.isLinux;

  /// What the tray popup shows, or null with the mini-player turned off.
  static NativePlayerCard? miniPlayerCard(TrayMenus shell) =>
      _miniPlayerItems(shell, asCard: true).firstOrNull?.card;

  static List<NativeMenuItem> _miniPlayerItems(
    TrayMenus shell, {
    required bool asCard,
  }) {
    final options = shell.tray.miniPlayer;
    if (!options.enabled) return const [];
    final player = shell.player;
    final entry = player.playlist.currentEntry;
    final streaming = entry?.streamTitle != null;
    final trackTitle = entry?.trackTitle;
    final String? title = entry == null
        ? null
        : streaming
        ? entry.streamTitle
        : (trackTitle != null && trackTitle.isNotEmpty)
        ? trackTitle
        : entry.title;
    final subtitle = streaming
        ? null
        : [
            entry?.artist,
            entry?.album,
          ].whereType<String>().where((part) => part.isNotEmpty).join(" · ");
    return trayMiniPlayerItems(
      localizations: shell.localizations,
      title: title,
      subtitle: subtitle,
      artwork: options.artwork ? shell.trayArtwork.of(entry?.location) : null,
      playing: player.playing,
      paused: player.paused,
      hasTracks: !player.playlist.isEmpty,
      shuffle: player.shuffle,
      repeatMode: player.repeatValue,
      elapsedSec: player.shownElapsedSec,
      durationSec: player.shownDurationSec,
      showProgress: options.progress && (asCard || _menuShowsProgress),
      showArtwork: options.artwork,
      asCard: asCard,
      accent: shell.skinAccent,
      onTogglePlay: () => player.playing || player.paused
          ? player.pause()
          : player.togglePlay(),
      onPrevious: player.prev,
      onNext: player.next,
      onShuffle: player.toggleShuffle,
      // Off, then everything, then the track, then off again.
      onRepeat: () => player.repeatValue = switch (player.repeatValue) {
        0 => 1,
        > 0 => -1,
        _ => 0,
      },
    );
  }

  /// The tray menu (taskbar, launcher, dock).
  static List<NativeMenuItem> dock(DockMenus shell) {
    final player = shell.player;
    return [
      ...miniPlayer(shell),
      if (shell.tray.active) ...[
        NativeMenuItem(
          label: shell.tray.hidden
              ? shell.localizations.trayShowAmped
              : shell.localizations.trayHideAmped,
          symbol: shell.tray.hidden ? "eye" : "eye.slash",
          onSelected: shell.tray.toggleWindows,
        ),
        const NativeMenuItem.separator(),
      ],
      NativeMenuItem(
        label: shell.localizations.windows,
        symbol: "macwindow.on.rectangle",
        children: [
          NativeMenuItem(
            label: shell.localizations.equalizer,
            checked: shell.windowOpenness.isOpen(SkinWindow.eq),
            checkable: true,
            onSelected: () => shell.windowOpenness.setOpen(
              SkinWindow.eq,
              !shell.windowOpenness.isOpen(SkinWindow.eq),
            ),
          ),
          NativeMenuItem(
            label: shell.localizations.playlistEditor,
            checked: shell.windowOpenness.isOpen(SkinWindow.pl),
            checkable: true,
            onSelected: () => shell.windowOpenness.setOpen(
              SkinWindow.pl,
              !shell.windowOpenness.isOpen(SkinWindow.pl),
            ),
          ),
          NativeMenuItem(
            label: shell.localizations.video,
            checked: shell.windowOpenness.isOpen(SkinWindow.video),
            checkable: true,
            onSelected: () => shell.windowOpenness.setOpen(
              SkinWindow.video,
              !shell.windowOpenness.isOpen(SkinWindow.video),
            ),
          ),
          NativeMenuItem(
            label: shell.localizations.library,
            checked: shell.windowOpenness.isOpen(SkinWindow.library),
            checkable: true,
            onSelected: () => shell.windowOpenness.setOpen(
              SkinWindow.library,
              !shell.windowOpenness.isOpen(SkinWindow.library),
            ),
          ),
          NativeMenuItem(
            label: shell.localizations.visualization,
            checked: shell.windowOpenness.isOpen(SkinWindow.vis),
            checkable: true,
            onSelected: () => shell.windowOpenness.setOpen(
              SkinWindow.vis,
              !shell.windowOpenness.isOpen(SkinWindow.vis),
            ),
          ),
          NativeMenuItem(
            label: shell.localizations.albumArt,
            checked: shell.windowOpenness.isOpen(SkinWindow.albumArt),
            checkable: true,
            onSelected: () => shell.windowOpenness.setOpen(
              SkinWindow.albumArt,
              !shell.windowOpenness.isOpen(SkinWindow.albumArt),
            ),
          ),
          // The panels the active modern skin brings of its own.
          for (final (window, container) in shell.skin.windows)
            NativeMenuItem(
              label: container.name.trim().isEmpty
                  ? container.id
                  : container.name,
              checked: shell.windowOpenness.isOpen(window),
              checkable: true,
              onSelected: () => shell.windowOpenness.toggle(window),
            ),
        ],
      ),
      NativeMenuItem(
        label: shell.localizations.skins,
        symbol: "paintpalette",
        children: skins(shell),
      ),
      NativeMenuItem(
        label: shell.localizations.settings,
        symbol: "gearshape",
        children: [
          NativeMenuItem(
            label: shell.localizations.preferences,
            symbol: "gearshape",
            onSelected: () => shell.navigator.open(AppDestination.preferences),
          ),
          NativeMenuItem(
            label: shell.localizations.alwaysOnTop,
            symbol: "pin",
            checked: player.alwaysOnTop,
            mixed: player.videoAlwaysOnTop,
            checkable: true,
            onSelected: player.toggleAlwaysOnTop,
          ),
          NativeMenuItem(
            label: shell.localizations.playbackNotifications,
            symbol: "bell",
            checked: shell.notifications.enabled,
            checkable: true,
            onSelected: () =>
                shell.notifications.add(const NotificationsEnabledChanged()),
          ),
          NativeMenuItem(
            label: shell.localizations.nativeNotifications,
            symbol: "bell.badge",
            checked: shell.notifications.state.native,
            checkable: true,
            onSelected: () =>
                shell.notifications.add(const NotificationsNativeChanged()),
          ),
        ],
      ),
      NativeMenuItem(
        label: shell.localizations.windowShade,
        symbol: "rectangle.compress.vertical",
        checked: player.allShadesShaded,
        checkable: true,
        onSelected: player.toggleAllShades,
      ),
      NativeMenuItem(
        label: shell.localizations.doubleSizeMode,
        symbol: "text:2×",
        checked: player.uiScale == 2,
        checkable: true,
        onSelected: () => player.setUiScale(player.uiScale == 2 ? 1 : 2),
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: shell.localizations.aboutAmpedTitle,
        symbol: "info.circle",
        onSelected: () => shell.navigator.open(AppDestination.about),
      ),
      NativeMenuItem(
        label: shell.localizations.quit,
        symbol: "power",
        onSelected: () => unawaited(shell.quitSequence.quit()),
      ),
    ];
  }

  /// The Equalizer presets button menu (`Eq.cpp`).
  static List<NativeMenuItem> eqPresets(AppLibraryMenus shell) {
    return [
      NativeMenuItem(
        label: shell.localizations.load,
        children: [
          NativeMenuItem(
            label: shell.localizations.preset,
            onSelected: () => shell.openPresets(PresetsMode.load),
          ),
          NativeMenuItem(
            label: shell.localizations.autoLoadPreset,
            onSelected: () =>
                shell.openPresets(PresetsMode.load, autoLoad: true),
          ),
          NativeMenuItem(
            label: shell.localizations.fromEqf,
            onSelected: () => unawaited(shell.files.loadEqf()),
          ),
        ],
      ),
      NativeMenuItem(
        label: shell.localizations.save,
        children: [
          NativeMenuItem(
            label: shell.localizations.preset,
            onSelected: () => shell.openPresets(PresetsMode.save),
          ),
          NativeMenuItem(
            label: shell.localizations.autoLoadPreset,
            onSelected: () =>
                shell.openPresets(PresetsMode.save, autoLoad: true),
          ),
          NativeMenuItem(
            label: shell.localizations.toEqf,
            onSelected: () => unawaited(shell.files.saveEqf()),
          ),
        ],
      ),
      NativeMenuItem(
        label: shell.localizations.delete,
        children: [
          NativeMenuItem(
            label: shell.localizations.preset,
            onSelected: () => shell.openPresets(PresetsMode.delete),
          ),
          NativeMenuItem(
            label: shell.localizations.autoLoadPreset,
            onSelected: () =>
                shell.openPresets(PresetsMode.delete, autoLoad: true),
          ),
        ],
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: shell.localizations.reset,
        onSelected: () => shell.player.applyEq(31, List.filled(10, 31)),
      ),
    ];
  }

  /// The playlist's per-track menu (right-click in the list; the original's
  /// "Context" menu).
  static List<NativeMenuItem> playlistContext(AppLibraryMenus shell) {
    final playlist = shell.player.playlist;
    final selected = playlist.selected;
    final hasSelection = selected.isNotEmpty;
    return [
      NativeMenuItem(
        label: shell.localizations.playItems,
        shortcut: "Enter",
        onSelected: hasSelection
            ? () => unawaited(shell.player.playIndex(selected.reduce(min)))
            : null,
      ),
      ...shell.generateItems([
        for (final index in selected.toList()..sort()) playlist.entries[index],
      ]),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: shell.localizations.removeItems,
        shortcut: "Delete",
        onSelected: hasSelection ? playlist.removeSelected : null,
      ),
      NativeMenuItem(
        label: shell.localizations.cropFiles,
        shortcut: "Ctrl+Delete",
        onSelected: hasSelection ? playlist.crop : null,
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: shell.localizations.editMetadata,
        shortcut: "Shift+E",
        onSelected: hasSelection ? shell.requests.showEditMetadata : null,
      ),
      NativeMenuItem(
        label: shell.localizations.viewFileInfo,
        shortcut: "Alt+3",
        onSelected: hasSelection ? shell.requests.showSelectedFileInfo : null,
      ),
      NativeMenuItem(
        label: shell.localizations.playlistEntry,
        shortcut: "Ctrl+E",
      ),
      NativeMenuItem(
        label: shell.localizations.bookmarkItems,
        shortcut: "Ctrl+Alt+B",
        onSelected: hasSelection
            ? () => unawaited(shell.bookmarkActions.addSelectedOrCurrent())
            : null,
      ),
      ...itemBookmarkItems(shell.localizations, shell.bookmarkActions, [
        for (final index in selected) playlist.entries[index].location,
      ]),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: shell.localizations.rateItems,
        children: LibraryMenu.ratingItems(shell.ratings, shell.localizations, [
          for (final index in selected) playlist.entries[index].location,
        ]),
      ),
      ...shell.radioFavoriteItems([
        for (final index in selected) playlist.entries[index],
      ]),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: shell.localizations.exploreItemsFolder,
        shortcut: "Ctrl+F",
        onSelected: hasSelection ? shell.files.exploreSelection : null,
      ),
    ];
  }

  /// The playlist ADD button's menu (right-click).
  static List<NativeMenuItem> playlistAdd(LibraryMenus shell) => [
    NativeMenuItem(
      label: shell.localizations.addFiles,
      shortcut: "L",
      onSelected: () => unawaited(shell.files.addFiles()),
    ),
    NativeMenuItem(
      label: shell.localizations.addFolder,
      shortcut: "Shift+L",
      onSelected: () => unawaited(shell.files.addFolder()),
    ),
    NativeMenuItem(
      label: shell.localizations.addUrl,
      shortcut: "Ctrl+L",
      onSelected: () => unawaited(shell.files.addUrl()),
    ),
  ];

  /// The playlist LIST button's menu (right-click).
  static List<NativeMenuItem> playlistList(LibraryMenus shell) => [
    NativeMenuItem(
      label: shell.localizations.openPlaylist,
      shortcut: "Ctrl+O",
      onSelected: () => unawaited(shell.files.loadList()),
    ),
    NativeMenuItem(
      label: shell.localizations.savePlaylist,
      shortcut: "Ctrl+S",
      onSelected: () => unawaited(shell.files.saveList()),
    ),
    NativeMenuItem(
      label: shell.localizations.newPlaylist,
      shortcut: "Ctrl+N",
      onSelected: shell.player.playlist.clear,
    ),
    // PE_ListOfLists: the saved playlists, to load one into the player.
    if (shell.savedPlaylists.playlists.isNotEmpty)
      const NativeMenuItem.separator(),
    for (final playlist in shell.savedPlaylists.playlists)
      NativeMenuItem(
        label: playlist.name,
        onSelected: () => unawaited(
          shell.libraryActions.openSavedPlaylist(playlist.id, play: true),
        ),
      ),
  ];

  /// The Album Art window's right-click menu (gen_classicart
  /// `IDR_MENU1`): with [lockAspect] for the classic window, whose shape
  /// setting it toggles; a modern skin's `<AlbumArt>` decides that itself.
  /// The video's menu (right-click on the picture, the Video window's misc
  /// button): the audio and subtitle tracks, fullscreen, the classic
  /// window's zoom and always on top.
  static List<NativeMenuItem> video(MediaSkinMenus shell) {
    final l = shell.localizations;
    final playing = shell.player.videoPlaying;
    // The zoom buttons are the classic skin's; a modern skin has its own.
    final windowed =
        shell.dialogManager.windows[AmpedDialog.video] == null &&
        !shell.skin.hasModernLook(SkinWindow.video);
    return [
      ...videoTracks(
        shell.player,
        shell.localizations,
        onFullscreen: shell.videoWindow.toggleFullscreen,
      ),
      if (windowed) ...[
        NativeMenuItem(
          label: "1x",
          enabled: playing,
          onSelected: () => shell.videoWindow.zoom(1),
        ),
        NativeMenuItem(
          label: "2x",
          enabled: playing,
          onSelected: () => shell.videoWindow.zoom(2),
        ),
      ],
      const NativeMenuItem.separator(),
      cast(shell),
      NativeMenuItem(
        // With every window on top the entry is the plain one, and turns
        // it off; otherwise it is for this window alone.
        label: shell.player.alwaysOnTop
            ? l.alwaysOnTop
            : l.alwaysOnTopVideoOnly,
        checkable: true,
        checked: shell.player.alwaysOnTop || shell.player.videoAlwaysOnTop,
        onSelected: shell.player.toggleVideoAlwaysOnTop,
      ),
    ];
  }

  /// The audio and subtitle tracks of the playing video, and fullscreen.
  static List<NativeMenuItem> videoTracks(
    PlayerState player,
    AppLocalizations l, {
    required VoidCallback onFullscreen,
  }) {
    final video = player.video;
    final audio = video?.audioTracks ?? const <TrackOption>[];
    final subtitles = video?.subtitles ?? const <TrackOption>[];
    String name(TrackOption track, int index) =>
        track.label(l.videoSubtitleTrack(index + 1));
    return [
      NativeMenuItem(
        label: l.videoAudio,
        enabled: audio.length > 1,
        children: [
          for (var i = 0; i < audio.length; i++)
            NativeMenuItem(
              label: name(audio[i], i),
              checkable: true,
              checked: video?.audioId == audio[i].id,
              onSelected: () => video?.selectAudio(audio[i].id),
            ),
        ],
      ),
      NativeMenuItem(
        label: l.videoSubtitles,
        enabled: subtitles.isNotEmpty,
        children: [
          NativeMenuItem(
            label: l.videoSubtitlesOff,
            checkable: true,
            checked: video?.subtitleId == null,
            onSelected: () => video?.selectSubtitle(null),
          ),
          for (var i = 0; i < subtitles.length; i++)
            NativeMenuItem(
              label: subtitles[i].supported
                  ? name(subtitles[i], i)
                  : "${name(subtitles[i], i)} (${l.videoTrackUnsupported})",
              enabled: subtitles[i].supported,
              checkable: true,
              checked: video?.subtitleId == subtitles[i].id,
              onSelected: () => video?.selectSubtitle(subtitles[i].id),
            ),
        ],
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: l.fullscreen,
        enabled: player.videoPlaying,
        onSelected: onFullscreen,
      ),
    ];
  }

  /// The subtitle choices of the playing video: off, and its subtitle
  /// tracks. The phone's full-screen controls show this from their
  /// subtitles button; [videoTracks] adds the audio tracks and full screen
  /// for the windowed video.
  static List<NativeMenuItem> videoSubtitles(
    PlayerState player,
    AppLocalizations l,
  ) {
    final video = player.video;
    final subtitles = video?.subtitles ?? const <TrackOption>[];
    String name(TrackOption track, int index) {
      final label = track.label(l.videoSubtitleTrack(index + 1));
      return track.supported ? label : "$label (${l.videoTrackUnsupported})";
    }

    return [
      NativeMenuItem(
        label: l.videoSubtitlesOff,
        checkable: true,
        checked: video?.subtitleId == null,
        onSelected: () => video?.selectSubtitle(null),
      ),
      for (var i = 0; i < subtitles.length; i++)
        NativeMenuItem(
          label: name(subtitles[i], i),
          enabled: subtitles[i].supported,
          checkable: true,
          checked: video?.subtitleId == subtitles[i].id,
          onSelected: () => video?.selectSubtitle(subtitles[i].id),
        ),
    ];
  }

  static List<NativeMenuItem> albumArt(
    MediaMenus shell, {
    required bool lockAspect,
  }) {
    final localizations = shell.localizations;
    final entry = shell.player.playlist.currentEntry;
    return [
      NativeMenuItem(
        label: localizations.refreshAlbumArt,
        onSelected: shell.albumArt.refresh,
      ),
      NativeMenuItem(
        label: localizations.getAlbumArt,
        enabled: shell.covers.canGetAlbumArt,
        onSelected: shell.covers.getAlbumArt,
      ),
      NativeMenuItem(
        label: localizations.openAlbumArtFolder,
        enabled: entry != null && !entry.isUrl,
        onSelected: shell.covers.openAlbumArtFolder,
      ),
      if (lockAspect) ...[
        const NativeMenuItem.separator(),
        NativeMenuItem(
          label: localizations.lockAspectRatio,
          checkable: true,
          checked: shell.albumArtLockAspect,
          onSelected: shell.toggleAlbumArtLockAspect,
        ),
      ],
    ];
  }

  /// The menu label of [window].
  static String windowLabel(
    SkinWindow window,
    AppLocalizations localizations,
  ) => switch (window) {
    SkinWindow.main => localizations.mainWindow,
    SkinWindow.eq => localizations.equalizer,
    SkinWindow.pl => localizations.playlistEditor,
    SkinWindow.video => localizations.video,
    SkinWindow.library => localizations.mediaLibrary,
    SkinWindow.vis => localizations.visualization,
    SkinWindow.thinger => localizations.thinger,
    SkinWindow.albumArt => localizations.albumArt,
    SkinWindow.notifier => "Notifier",
    _ => localizations.skinWindow,
  };

  static String windowTitle(
    SkinWindow window,
    AppLocalizations localizations,
  ) => switch (window) {
    SkinWindow.main => localizations.appName,
    SkinWindow.eq => localizations.ampedEqualizerWindow,
    SkinWindow.pl => localizations.ampedPlaylistWindow,
    SkinWindow.video => localizations.ampedVideoWindow,
    SkinWindow.library => localizations.ampedLibraryWindow,
    SkinWindow.vis => localizations.ampedVisualizationWindow,
    SkinWindow.thinger => localizations.ampedThingerWindow,
    SkinWindow.albumArt => localizations.ampedAlbumArtWindow,
    SkinWindow.notifier => "Amped Notifier",
    _ => localizations.skinWindow,
  };

  /// The visualization menu (clutterbar \"V\" button). The analyzer is
  /// simulated, so its modes are placeholders.
  static List<NativeMenuItem> visualization(VisMenus shell) =>
      VisualizationMenu.items(
        localizations: shell.localizations,
        onToggle: shell.toggleVisPlugin,
        onSelect: shell.selectVisPlugin,
      );

  /// The options menu of a classic skin's visualization window: the
  /// Visualization menu with the module navigation of the classic player's base skin.
  static List<NativeMenuItem> visualizerOptions(VisMenus shell) =>
      VisualizationMenu.options(
        localizations: shell.localizations,
        vis: shell.vis,
        onToggle: shell.toggleVisPlugin,
        onSelect: shell.selectVisPlugin,
      );
}
