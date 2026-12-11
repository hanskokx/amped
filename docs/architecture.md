# Architecture

Amped is built from small packages that connect in standard ways, so a piece can be changed, replaced or left out without touching the rest. It follows the Arcane architecture (features, services, dependency injection, `Result` APIs) and organizes the code into layers of packages, so the rules below are checked by a tool instead of by habit.

This document describes where the code is heading and the rules a change has to follow. The migration is in progress: the packages in `packages/` are already placed on a layer, and the application code in `lib/src` is being moved into them. `tool/check_dependencies.dart` lists the places that still break a rule.

## Layers

| Layer | What lives here | May depend on |
| --- | --- | --- |
| core | Utilities and the pieces everything builds on: logging, storage, theme, localization, media source contracts, playback and library services, shared widgets, platform plugins | core |
| feature | One user flow per package: file info, updates, notifications, visualization, skins, library browser, and so on | core |
| app | The application: window and dialog hosts, navigation, configuration, menus, `main()` | anything |

Rules:

- A feature never depends on another feature. Features talk to each other only through services in core and through the abstract contracts the app layer implements.
- Nothing depends on the application package, and there are no dependency cycles.
- Inside the application, the folders of `lib/src` must not import each other in a circle. Shared helpers live in `lib/src/common/`, which imports nothing from its siblings. One cycle remains (`app`, `dialogs` and `features`, all through `AmpedShell`, `AmpedMenus` and the dialog manager) and goes away when the shell is taken apart.
- `dart run tool/check_dependencies.dart` enforces this from the package pubspecs and the imports. A new package has to be given a layer in that file. Dependencies that already break a rule are listed there as known violations; the list only ever shrinks.

## Features

A feature is a package under `packages/` with a single public entry point.

```
lib/<name>.dart                    exports the flow widget and abstract contracts only
lib/src/api/<name>_api.dart        talks to the outside world; every call returns a Result
lib/src/bloc/<name>_bloc.dart      <name>_event.dart, <name>_state.dart
lib/src/classes/                   models and small value types
lib/src/enums/
lib/src/extensions/
lib/src/screens/<name>_screen.dart, <name>_flow.dart
lib/src/widgets/
```

Everything under `lib/src` is private to the package. Code that two features need goes to a core package instead of being imported across features.

How a feature works:

1. A user action in a screen adds an event to the feature's Bloc.
2. The Bloc may emit a waiting state, then calls the feature's API.
3. The API returns a `Result`. The Bloc emits a success or failure state, and the screen rebuilds.

The **flow widget** (`<name>_flow.dart`) is the only way into a feature. It has no UI of its own. It registers the feature's own objects with the dependency injector the first time it is built, adds the feature's localization delegate if it has one, and switches between the feature's screens. Nobody outside the package knows how many screens it has. Starting another feature's flow goes through an abstract navigator (see Contracts).

Each screen creates its Bloc from the injector, and the Bloc gets its API from the injector too, so tests and demo modes can swap implementations.

## Services

A service is a singleton, an `ArcaneService`, that holds information several features care about. It does not contain a feature's logic: it keeps values, notifies listeners when they change, or performs an action that is not specific to one feature. A service is a `<name>_service.dart` file with a static `I` instance, and widgets read it with `context.serviceOfType<T>()`, which rebuilds them when it changes.

There is exactly one `ArcaneApp`, at the top of the app and outside the window views. Arcane keeps a single process-wide service registry that an `ArcaneApp` sets when it is created and clears when it is disposed, so one per window would overwrite the registry and clear it when any window closed. Playback, the library, skins and storage are services. State that changes many times a second, such as the playback position and the spectrum, stays a `ValueListenable` inside its service rather than going through a Bloc.

## Contracts

Features depend on abstractions that the app layer implements:

- `AppNavigator`: starts another flow (for example, from playback into the file info flow).
- `AppConfigurator`: answers which variation of a feature to use. Which features exist on desktop or on a phone, and which flags are on, is decided in the app layer and never inside a feature.

A feature supports every value it can receive from its configurator. The app layer chooses.

## Dependency injection

One project-wide `get_it` container, reached as `injector` from `amped_core`. `AppInjector.init()` runs at startup in both the desktop and the phone entry points and registers the settings store and the secret store. Core packages register their services when the app starts. A feature registers its own objects lazily, from its flow widget, so unused features cost nothing at startup.

## Results and errors

Every API call returns a `Result<T, E>` instead of throwing. Errors are values: each API has a sealed error type, and exceptions from the network or the platform are mapped to it at the API boundary. Nothing above the API catches exceptions to find out what went wrong.

## Logging

All logging goes through `Arcane.log` with the logging interfaces registered in `amped_logging`. Log what the user did, what the Bloc started and what the API returned, at an honest severity. Tokens and secrets are masked by the redacting interceptor before any interface sees them.

## Storage and secrets

Settings go through the `KeyValueStore` interface and credentials through `SecureStore`, both registered in the injector. Code does not call `SharedPreferences.getInstance()` or the secure storage plugin directly, so tests can use in-memory fakes.

## Navigation

Inside a feature, the flow widget switches screens declaratively. Between features, the app layer provides the `AppNavigator`: on desktop, a host for native windows and dialogs, and on phones, the window stack. Navigation never targets a screen inside another feature, only that feature's flow widget.

## Testing

Tests describe requirements for a package's public entry point and use the real classes inside the package. Only what lies outside the package is replaced: other packages, the network, the platform.

- Core packages: unit tests of their public classes.
- Features: widget tests that run the flow widget with the real screens, Bloc and API. HTTP responses are fed in as JSON strings, so parsing is tested too.
- The test folder mirrors `lib/src`: `test/api/`, `test/bloc/`, `test/screens/`.
- Hand-written fakes are used instead of a mocking library.

Run everything the way CI does:

```bash
dart run tool/check_dependencies.dart
flutter analyze
flutter test
```

Then, in each `packages/<name>/` that has a `test/` folder, `flutter pub get && flutter analyze && flutter test`.

## Where things are today

| Package | Layer |
| --- | --- |
| `amped_core`, `amped_l10n`, `amped_logging`, `amped_maki`, `amped_media_source`, `amped_preset`, `amped_skin`, `amped_storage`, `amped_theme`, `amped_vis_api`, `dart_cast`, `file_drop`, `pcm_decoder`, `skin_preview`, `window_dock` | core |
| `amped_audacious_skin`, `amped_audiobookshelf`, `amped_bamp_skin`, `amped_classic_skin`, `amped_jellyfin`, `amped_plex`, `amped_podcast`, `amped_soundcloud`, `amped_subsonic`, `amped_tray`, `amped_updates`, `amped_vis`, `amped_vis_studio`, `amped_wasabi` | feature |
| the `amped` application in `lib/` | app (in the middle of being split up) |

## Registered services (desktop)

`DesktopServices.register` (`lib/src/app/desktop_services.dart`) builds the player, skins, media libraries, watch folders, saved playlists, source manager, play stats, ratings, playlist persistence and the visualization host once and registers them with the injector. They extend `ArcaneService`, are handed to `ArcaneApp`, and `AmpedShell` resolves them instead of building them. The handheld shell still builds its own; it moves over when its tests stop constructing it directly.

## First feature: file_info

`packages/amped_file_info` is the first feature package. Its barrel exports only `FileInfoFlow` and the typedefs a host passes. `FileInfoFlow` is the single entry point; the desktop dialog window and the handheld page both host it and supply what only they can do (saving and refreshing, picking and exporting images, keeping a cover in the database). `FileInfoApi` wraps every file, web and picker call and returns `Result<T, AppError>`, so the screen catches nothing. The tag reading and writing it builds on lives in the core package `amped_tags`. `FileInfoBloc` (`bloc/file_info_bloc.dart`, `_event`, `_state`, laid out as in homevolt, but with `dart_mappable` instead of freezed: `@MappableClass` with only copy, equality and `toString` generated, because the state holds tag types that have no mappers) owns what was read from the file, the pictures as edited and the progress of downloads and saving. The text in the fields stays in the screen's controllers and is handed to the Bloc when OK is pressed. `FileInfoFlow` creates the Bloc with a `BlocProvider`.

Generated code (`*.mapper.dart`) is not committed: `.gitignore` lists it. `dart run tool/generate.dart` makes it for every package that lists `build_runner` (it runs `flutter pub get` and `build_runner` in each), after a checkout and after changing an event or state. CI and the release workflow run it right after `flutter pub get`, before anything is analyzed, tested or built.

## Second feature: updates

`packages/amped_updates` (formerly `amped_update_checker`) holds the release check and downloader, the update dialog with its release notes, and `UpdatesBloc`. The Bloc replaces the old `AppUpdates` notifier and lives as long as the app: the shell creates it, the dialog (`UpdatesFlow`) and Preferences read it. `UpdatesApi` does the machine-facing work (the install type, the Downloads folder, downloading and opening files) and returns `Result`s; settings go through `KeyValueStore` from `amped_storage`, so tests use the in-memory store. The Preferences > Updates page still lives in the app and moves into this feature when Preferences is split.

## Third feature: notifications

`packages/amped_notifications` holds the notification settings and the
popup's lifecycle in a `NotificationsBloc` (dart_mappable events and state).
`NotificationsApi` (`SystemNotificationsApi` in the app) posts the operating
system's notification and returns `Result`s.

Notifications touch the player, the sources and the modern skin's scripts,
none of which are packages yet. The package therefore declares a
`NotificationsHost` contract, the same idea as Anna's Configurator, and the
app implements it in `lib/src/app/shell_notifications_host.dart`. The popup
itself (`notification_view.dart`) is skin-bound and stays in the app until
the skins are split out.

## Fourth feature: visualization

`packages/amped_visualization` holds `VisHost` (runs the selected preset and
draws its frames), `PresetStore`, the visualization window, the options
widgets and the preview. It stays an `ArcaneService` rather than a Bloc:
it renders frames many times a second, and the plan keeps high-frequency
state out of Bloc.

What it needs from the player is the `VisSource` contract (song, title,
position, samples, start/stop capture); the app implements it over
`PlayerState` in `lib/src/player/player_vis_source.dart`. Settings go through
`KeyValueStore`. `amped_vis` (the preset engine) is now a core package,
which removes two of the known dependency violations; `compareLogical`
moved to `amped_core` for the preset list's order.

Still in the app: the preference pages, the mobile pages, the studio
backend and `VisController`, which place the visualization in skin windows.

## Fifth feature: skins

`packages/amped_skins` holds `SkinManager` (installed skins and the active
one, an `ArcaneService`), the color themes and per-skin settings (through
`KeyValueStore`, as `StoreSkinStorage` for the skins themselves), the preview
renderer and store, and the online skin browser.

The browser is the feature proper: `SkinBrowserBloc` (dart_mappable events
and state) over `SkinArchiveApi`, which returns `Result`s for the Internet
Archive's listing and downloads. `SkinBrowserPage` is its screen. Installing
a skin is the app's business, so the page takes an install function.

The skin format packages (`amped_classic_skin`, `amped_bamp_skin`,
`amped_audacious_skin`, `amped_wasabi`) are now core: they are what a skin is
made of, not user-facing flows, which removes three more known violations.
The preferences pages for skins and the mobile skins page stay in the app
until Preferences is split.

## Sixth feature: remote sources

Two pieces landed together. The first is a core package, `amped_library`,
that holds what every source and screen builds on: `LibrarySourceManager`,
`MediaLibrary`, `PlayStats`, `Ratings`, `SavedPlaylists`, `WatchFolders`,
`TagCache`, the remote file systems and credential store, and
`SourceTypeIcon`. File-type knowledge (`MediaFiles`), playlist-file reading
(`ListFiles`) and background tag reading moved out of `Playlist` into it;
`Playlist` keeps thin forwarders for now. The source adapters
(`amped_plex`, `amped_jellyfin`, `amped_subsonic`, `amped_soundcloud`,
`amped_podcast`, `amped_audiobookshelf`) are core too, which removes the last
known dependency violation. `amped_shared_ui` is the first home for widgets
that several features share (`ContentWidth`).

The second is the feature, `packages/amped_remote_sources`:
`RemoteSourceFormBloc` (dart_mappable events and state) over
`RemoteSourcesApi`, which returns a `Result` for saving, editing and removing
a source, signing in to Plex, switching Plex Home users and searching for
podcasts. The source types' own exceptions become `AppError`s whose messages
the form shows. `SourceForm` is the screen; the preferences page and the
mobile sources page use it. `LibrarySourceManager` still reads
`SharedPreferences` directly; moving it to `KeyValueStore` is next.

## Seventh feature: library browser

`packages/amped_library_browser` holds the Media Library window: `LibraryView`
and its compact and touch layouts, the cover grid, description text, track
drag-out, and `LibraryViewSettings`, which is how the library was left
(source, picks, sort, column order and widths, layouts).

`LibraryBrowserBloc` (dart_mappable events and state) over
`LibraryBrowserApi` keeps those settings and saves them through
`KeyValueStore`, as `Result`s. It replaces the two copies of load-and-save
code in `AmpedShell` and `MobileShell`, which now hold the Bloc and forward
to it. `LibraryView` was already host-agnostic (everything it does goes out
through callbacks), so it needed no contract of its own.

The 9.2k-line `library_view.dart` is split into `part` files by concern
(toolbar, split panels, controls, source browser, podcast details, track
table, chrome, columns and layouts). What the user is doing in the window
(selection, scroll, focus, search text) is still widget state in
`LibraryViewState` (about 0.75k lines), not Bloc state: it is short-lived and
tied to the widget tree. What is picked lives in `Picks`, the panels and their
scrolling in `Panels`, and the sort, column, layout and filter settings in
`ViewSettings`, which also changes them. Every body is a widget in a file of
its own that asks the window for what it needs through the `LayoutHost`
interface, which `StateHost` implements: `MusicBody` (with its compact view,
search row, panes, track table and status row), `PodcastBody`, `PlaylistBody`,
`StatsBody` and the drill-down, browser, split and cover layouts. They are
libraries of the package, imported by each other, and the barrel exports only
`LibraryView` and the column, layout and sort types. What stays in the state
class is the window's frame (the sources, the search request, the keys), with
covers, sorting, key handling and selection as extensions in parts of its
file.

## Eighth to tenth features: video cast, system tray, playlist

**`amped_video_cast`** holds `VideoCastController` (the Chromecast session and
device discovery, behind the `VideoCast` interface the player uses) and the
`CastButton` with its device list. It is a service rather than a Bloc: the
session belongs to the player and outlives any screen, like `VisHost`. The
button takes the controller and an `onCast` function instead of the shell;
what to cast (resolving a source's address, picking a cover) stays in
`AmpedShell.castTo` until the shell is dissolved. `VideoButton` and
`TrackChoice` moved to `amped_shared_ui` so the cast list and the video
controls share them.

**`amped_system_tray`** holds `TrayMode`, `TrayMiniPlayerPrefs` (both through
`KeyValueStore`), the mini-player's card and artwork, and the tray hosts
(`SystemTrayMenu`, the tray_manager and Linux D-Bus hosts).
`SystemTrayBloc` over `SystemTrayApi` keeps the mode, the mini-player choices
and whether the desktop has a tray at all, and saves them. Starting and
stopping the icon, and hiding the windows to it, stay in `AmpedShell`
because they are bound up with window management; `TrayPopup` stays in the
app because it draws the shell's menu card. Both go in Phase 5.
`amped_tray` (the native host abstraction) is now core.

**`amped_playlist`** holds `Playlist`, `PlaylistEntry` and `PlaylistSort`
(it depends on core only, so moving it was a rename), `PlaylistSearch`, and
Jump to file. `PlaylistSearchBloc` keeps the query, the matches and the
highlight, and searches again when the playlist changes. Typing, scrolling
and focus stay in the page's widget state. `PlaylistPersistence` stays in the
app because it is written against `PlayerState`.

## Preferences, split per feature

Each feature now owns its Preferences page, and none of them takes the shell:

| Page | Package | What it takes |
| --- | --- | --- |
| Notifications | `amped_notifications` | `NotificationsBloc`, the source manager |
| Media Library | `amped_library_browser` | the settings and an edit function |
| Media Sources | `amped_remote_sources` | the source manager, `WatchFolders`, an add-folder callback |
| System Tray | `amped_system_tray` | `SystemTrayBloc`, mode and mini-player callbacks |
| Skins (overview, installed, windows) | `amped_skins` | a `SkinsPreferencesHost` |
| Visualizers | `amped_visualization` | `VisHost`, a `VisSource`, studio and file callbacks |
| Updates | `amped_updates` | `UpdatesBloc` |

The pages take what they need as arguments, or as a small contract where that
is a lot (`SkinsPreferencesHost`, implemented by `ShellSkinsHost`). The shared
preference widgets (`PrefsHeading`, `PrefsToggle`, `PrefsRadio`,
`PrefsOptionBox`) and `InkClip` live in `amped_shared_ui`.

What stays in `lib/src/features/preferences` is the app's composition: the
`PreferencesPage` list and its labels, `PreferencesNavigation`, the sidebar and
layout, and `PreferencesScreen`, which builds each page from the shell's
services. The Video and Playback pages stay too: they are written against
`PlayerState`, which is not a feature yet. A registration API (each feature
contributing a page and its place in the tree) is deferred to Phase 5, with
the menus, so that both are done the same way.

## Phase 5, first slice: menus come from the features

`AmpedMenus` (about 1.5k lines of static builders over `AmpedShell`) is being
taken apart by feature. A feature's menu is now a static builder in its own
package that takes what it shows as arguments, and `AmpedMenus` only wires it
to the shell:

- `SkinsMenu` (`amped_skins`): the skin browsers, the installed skins and the
  color themes.
- `CastMenu` (`amped_video_cast`): the devices to cast to.
- `VisualizationMenu` (`amped_visualization`): start, stop and select, and the
  visualization window's options.

The Skins menu test no longer needs a fake shell. Still in `AmpedMenus`: the
playlist and library context menus, the Options and Playback menus, the dock
and tray menus, and the video and album-art menus. Each moves the same way as
its feature's other shell dependencies are replaced by arguments.

### Playlist and Media Library menus

The playlist window's button menus (Remove, Select, Misc, Sort, File Info)
take no shell, so they moved as they were into `PlaylistMenu`
(`amped_playlist`). The Media Library's menus (a track's context menu, a
saved playlist's, the File menu and the rating choices) moved into
`LibraryMenu` (`amped_library_browser`). They need a lot from the app, so they
take a small contract, `LibraryMenuActions`, which the shell answers through
`ShellLibraryMenuActions`; the same pattern as `SkinsPreferencesHost`.
`AmpedMenus` keeps the menus that still read the player and the windows: Main,
Options, Playback, the dock and tray menus, Video and album art.

### The menu contract

The menus that stay in the app (`AmpedMenus`: Main, Options, Playback, dock,
tray, Video, album art) compose the player, the windows, the tray and the
dialogs, so they cannot live in one feature. They no longer take `AmpedShell`.
They take the part of the app they use, not the whole of it
(`lib/src/app/menu_host.dart`). The members they read or start are grouped by
what they are, each group an interface: `AppMenus` (the windows, dialogs and
navigation), `LibraryMenus` (files, the library, ratings, lists), `SkinMenus`,
`VisMenus`, `TrayMenus` and `MediaMenus` (video, casting, album art). All of
them extend `MenuBase`, the words and the player. A menu that mixes two kinds
takes a small named pair (`AppLibraryMenus`, `AppSkinMenus`, `MediaSkinMenus`,
`DockMenus`), and only the menus that build the others (`AmpedMenus.main` and
`skinMenu`) take `MenuHost`, which is all of them together. A test of one menu
fakes only its group. The shell implements them all for now; as it is taken
apart, the services it is made of implement the parts.

The window adapters take their own contract each, in `window_hosts.dart`, on top
of the menus they open: `ClassicShell` for `ShellClassicHost`, `ModernShell` for
`ShellWasabiHost`, `MenuBarShell` for `ShellMenuBar` and `TrayShell` for
`ShellTrayHost`. They add the dock and window state, the minimize, resize and
shade actions, the main menu, and the tray's show action, each only to the
adapter that uses it. `AmpedShell` implements the four. No class in `lib` names
`AmpedShell` as a parameter type for these, and the tests' fakes implement just
the contract they run against, so no test fakes the whole shell.

### The tray leaves the shell

The tray's runtime was about 200 lines of `AmpedShell`: whether the icon is
there, whether the windows are hidden to it, the menu kept in step with
playback, and the Dock icon. It is now `TrayController` in `amped_system_tray`,
a `ChangeNotifier` over the `SystemTrayBloc` (what the user wants) that owns
the icon and the hidden state. It asks the app for the little it cannot do
itself through `TrayControllerHost`: build the menus, open the popup, hide and
show the windows. `ShellTrayHost` answers that from the shell. The shell keeps
one-line delegates (`trayActive`, `showFromTray`, ...) for the contracts of the
menus and window adapters; they will point at `tray` directly as those
contracts shrink.

### The windows leave the shell, one cohesive piece at a time

The shell's windows code is entangled with the modern skins' scripts and with
playback, so it comes out in pieces that stand on their own, not as one
`WindowsController`. The first is `WindowGeometry` (`lib/src/app/
window_geometry.dart`): where the notifier sits, how much of it is on the
screen, each window's native shape and the transparent margin that shape
leaves, and the limits the layouts are held to at the display's size. It takes
what it reads (the dock, `WindowState`, the skin, the scripts, the chosen
notification position) as arguments, and the shell calls it; the margin
arithmetic is a static function with tests. Still in the shell: opening,
closing and shading windows, the video window's fit, and the modern skin's
layout switching.

`VideoWindow` (`lib/src/app/video_window.dart`) is the second piece: the
classic and modern Video windows' 1x and 2x buttons, their fit to the playing
picture, the fullscreen picture over everything, and whether the Video window
shows. The shell hands it the player, the dialogs, the dock and window state,
and the few shell actions it needs (open, create, resize); the fit to the
picture's shape is a static function with tests.

`SkinnedWindows` (`lib/src/app/skinned_windows.dart`) is the third: making the
native window of each skin window and registering it with the dock, the
layout flags a modern skin sets (`nodock`, `noactivation`, `ontop`), which
windows stay on top, Ctrl+Tab focus, and the player's own window (minimize,
bring forward). The close request goes back to the shell through one callback,
because closing the main window means hiding to the tray or quitting, which
the shell still decides. The skinned window delegate went with it.

`VisStudio` (`lib/src/app/vis_studio.dart`) is the fourth: the
visualization studio's window and its tabs, an `amped://studio` link, a preset
dropped on it, whether its window may close while it asks about unsaved
changes, and adding, importing, exporting and removing presets. It stays in
the app, not in `amped_visualization`, because it joins two features: the
visualization host and the studio package (`amped_vis_studio`), and features
may not depend on each other. The shell keeps one-line delegates.

### MobileShell, one piece at a time

`MobileShell` (about 1,480 lines) is taken apart the same way. The first
piece is `MobileFilePicker` (`lib/src/mobile/mobile_file_picker.dart`): picking
and keeping tracks, picking folders (Android's, and iOS's copy-in), typing a
URL, and adding a watched music folder. It takes the player, the device bridge
and a few callbacks (where to show a message, the navigator's context, how to
play tracks); the shell keeps one-line delegates for the host methods.
Still in `MobileShell`: saved playlists, device music and rating, the classic
host's window state, and the menus.

The second `MobileShell` piece is `MobileSavedPlaylists`
(`lib/src/mobile/mobile_saved_playlists.dart`): saving the playlist under a
name, loading a saved one back through a list file, renaming, importing a list
file, and the name prompt. It takes the player and the store, and callbacks for
messages, the navigator's context, going back to the player and opening the
saved playlists page. The existing shell-level tests for these still pass
through the shell's delegates.

The third `MobileShell` piece is `MobileDeviceMusic`
(`lib/src/mobile/mobile_device_music.dart`): the music on the phone itself
(the Music library on iOS, the watched folders on Android), the address and
cover of a song of it or of a remote source, and asking for the permission to
read a track Android will not open. The shell builds it with the bridge, the
player and the sources, and keeps `music`, `resolveLocation` and `artworkOf`
as delegates.

The fourth `MobileShell` piece is `MobileWindowState`
(`lib/src/mobile/mobile_window_state.dart`): which of the player's windows are
open (and which of the app's own were left open), which are shaded, the sizes
the screen sets, and the shape a skin cuts each to. It has no UI and is tested
without a device. The shell implements the classic host's window methods by
asking it.

The fifth `MobileShell` piece is `MobileMenus`
(`lib/src/mobile/mobile_menus.dart`): what each of the classic player's menus
holds on a phone, and the icons of the main and sort menus. It reuses
`PlaylistMenu` and the shell's rating choices, and asks for what it starts
(adding files, saving a list, the skins and Preferences pages) through the
pieces above and a few callbacks. Showing the items as sheets stays in the
shell, which has the screen.

## The dialog registry

`DialogRegistry` (`lib/src/app/dialog_registry.dart`) holds what a dialog is: a
`DialogSpec` with the size of its window, whether it is skinned or resizable, its
least size, its title and its contents. `DialogManager` asks it for all of that,
and `DialogWindowContent` asks it for contents, so neither knows any dialog by
name. The dialogs are registered in one place, `registerAmpedDialogs`
(`lib/src/dialogs/dialog_specs.dart`), which the shell calls once. A test checks
that every registered dialog has a title.

`AmpedDialog` is only the key: a name, and a const instance for each of the app's
own dialogs. Keys are open, so a feature makes its own (`const AmpedDialog("sync")`)
and registers a spec for it, without touching a shared enum. The skinned dialogs
(Presets, Jump to file, Artwork) are each a function that builds a
`SkinnedDialog` with its own title and contents.

## `AppNavigator`

`AppNavigator` (`packages/amped_core`) is how the app moves between flows
without one flow knowing another's screens. It has `open`, `close` and
`isOpen` for an `AppDestination` (today Preferences, About, Skins and Media
Sources). The app layer
implements it once per platform: `DesktopNavigator` opens a destination as a
dialog window through `DialogManager`, and `MobileNavigator` pushes it as a page
on the phone's navigator and remembers it, so opening it twice shows one page.
`AmpedShell` and `MobileShell` each expose `navigator`, and the menus,
shortcuts and hosts that used to open the dialogs by name ask it instead.
On the desktop, Skins and Media Sources are pages of the Preferences window:
`DesktopNavigator` tells the shell which page to show (`onOpen`) before it opens
the window. On the phone each is a page of its own. A page that needs more than
a destination says (the server to edit, the visualizer to set up, the full
screen visualizer) goes through `MobileShell.pushPage`, and a dialog over the
page on top through `MobileShell.dialogContext`, so only the shell holds the
navigator key. More destinations are added as flows need to be started from
another flow.

## `StartupRecovery` and `QuitSequence`

Two more pieces left `AmpedShell`, both about how the app starts and ends.
`StartupRecovery` (`lib/src/app/startup_recovery.dart`) asks what to do after a
start that didn't finish (keep what runs, try the skin again, or reset its
settings first) and carries out the answer. `QuitSequence`
(`lib/src/app/quit_sequence.dart`) holds the quit while the visualizer studio
has unsaved work, then saves and exits; the save and the exit are passed in, so
the sequence is tested without ending the test process. The shell keeps
`quit`, `holdQuit`, `offerStartupRecovery` and `answerStartupRecovery` as
delegates, and what the quit saves stays in the shell for now.

## `ModernScripts`

`ModernScripts` (`lib/src/app/modern_scripts.dart`) owns the running scripts of
the active modern skin (`runtime`): it starts them when such a skin comes up,
stops the previous skin's (which save their settings as they unload), and
moves the video and the visualization to where the new skin shows them, in
their windows for a classic skin and in the drawer for a modern one. What the
scripts changed in the windows (`_onScriptsChanged`), and the equalizer the
skin follows, stay in the shell and are passed in as callbacks. The shell reads
`modernScripts.runtime` wherever it used its own `_scripts` field.

The layout code of the modern skins (`resizeModern`, `switchModernLayout` and
the snapping and fitting they use) is the next piece to take out of the shell.

## `ModernLayouts`

`ModernLayouts` (`lib/src/app/modern_layouts.dart`) is how the windows of a
modern skin follow their layouts: a drag on a resize handle (snapped to the
screen and the windows beside it, kept within the layout's limits and to the
shape of a cover or a video, and never larger than the display), switching to
another layout, windowshade, and the scale of the main window. What it can't
know, such as the cover's shape or the player's shade flag, it is given as
callbacks. The shell keeps `resizeModern`, `switchModernLayout`,
`toggleShade`, `scaleMainTo` and `setMainScale` as one-line delegates for
the menus and the windows.

## `SongTitleNotices`

`SongTitleNotices` (`lib/src/app/song_title_notices.dart`) is what the song
title says besides the song: that the playlist is being sorted (after a short
delay, with the progress of reading tags), how the copy of a track on a network
share is coming along, and why a track won't open in a folder macOS keeps Amped
out of. A notice takes the title only when no control is showing text of its
own, and gives it back when it ends. Dragging tracks out of the Media Library
was already its own class, `TrackDragOut`.

## `CastPlayback`, `WindowOpenness` and `WindowSync`

Three more pieces left `AmpedShell`.

- `CastPlayback` (`lib/src/app/cast_playback.dart`) hands what is playing to a
  cast device: it finds an address the device can fetch (a media server's
  track by its signed address), the picture that goes with it, and plays it
  from where it is. A track with no address ends the cast, and plays here.
- `WindowOpenness` (`lib/src/app/window_openness.dart`) says which of the
  player's windows are open and opens or closes them. It depends on the skin:
  a modern skin may build the equalizer, playlist, library, video or
  visualization into its own main window, or draw the main window over
  another; the player then opens no window of that kind, and the skin's
  scripts show or hide what it has instead.
- `WindowSync` (`lib/src/app/window_sync.dart`) brings the windows up to date
  when the player or the skin changes: it creates the ones that should be
  open, shows and hides the rest, sizes them, follows a new UI scale and sets
  every window's flags.

The shell builds each and keeps one-line delegates for the menu and window
contracts.

The sixth `MobileShell` piece is `MobileSheets`
(`lib/src/mobile/mobile_sheets.dart`): the file info of the picked tracks, one
page after another, and the equalizer's presets sheet (with the built-in
presets apart from the user's, a preview of each, and Reset). They need the
screen, so the shell gives it its navigator and the function that shows a menu
as a sheet.

The seventh `MobileShell` piece is `MobilePlaybackSources`
(`lib/src/mobile/mobile_playback_sources.dart`): what the player and the
playlist ask of the sources on a phone. It has the ratings (the "Rate" choices,
rating items, and fetching what a menu or the playing track needs), where an
episode was left off and the offer to go on from there (taken without asking
when the app is in the background or "auto resume" is on), and the count of
plays. `attachSources` hands it to the player at start.

## The shells are composition roots

`AmpedShell` (about 1,500 lines, from 2,469) and `MobileShell` (about 730, from
1,480) are not going to be deleted, and they are not going to be empty. What is
left in them is what a composition root is for:

- **Construction.** Each piece is a `late final` field built from explicit
  dependencies, mostly closures over the other pieces. A piece never reaches
  for the shell; the shell hands it what it needs. Pieces that are shared
  state come from the injector (`DesktopServices`) instead of being built here.
- **Wiring.** `_init`, `load` and `dispose` start the pieces in order and
  listen to the few changes that touch several of them (`_onPlayerChanged`,
  `_onScriptsChanged`).
- **Host contracts.** The menu and window contracts are narrow now (see "The
  menu contract"), but the shell still implements each member as a one-line
  `@override` delegate to the piece that owns the work. Pointing the contracts
  at the pieces themselves is a later slice; it changes callers, not behavior.

A new feature adds a field and, at most, a delegate. Logic does not go in the
shell: if it needs more than a few lines it is a piece with its own test.

### The desktop pieces

| Group | Pieces |
| --- | --- |
| Windows | `WindowState`, `WindowGeometry`, `DockManager`, `WindowOpenness`, `WindowSync`, `SkinnedWindows`, `VideoWindow`, `ModernVideo` |
| Modern skins | `ModernScripts`, `ModernLayouts`, `ShellWasabiHost` |
| Dialogs and navigation | `DialogRegistry`, `DialogManager`, `DialogRequests`, `DesktopNavigator`, `PreferencesNavigation` |
| Menus | `ShellMenuBar`, `ShellLibraryMenuActions`, `ShellSkinsHost`, `ShellClassicHost` |
| Tray | `TrayController`, `TrayPopup`, `TrayArtwork`, `TrackDragOut` |
| Playback around the player | `CastPlayback`, `VideoCastController`, `NowPlaying`, `NowPlayingArt`, `SongTitleNotices` |
| Library and tags | `LibraryActions`, `TagActions`, `FileActions`, `CoverArt`, `OnlineArt` |
| Skins and visualization | `SkinInstaller`, `VisController`, `VisStudio` |
| Feature Blocs | `NotificationsBloc`, `UpdatesBloc` |
| Life cycle | `StartupRecovery`, `QuitSequence` |
| From the injector | `MediaLibrary` (music and video), `WatchFolders`, `SavedPlaylists`, `PlayStats`, `Ratings`, `LibrarySourceManager`, `PlaylistPersistence`, `VisHost` |

### The handheld pieces

| Group | Pieces |
| --- | --- |
| Windows | `MobileWindowState`, `WindowStack` |
| Menus and sheets | `MobileMenus`, `MobileSheets`, `MobilePresets`, `MobileVisualizer` |
| Navigation | `MobileNavigator`, the navigator and messenger keys |
| Files and playlists | `MobileFilePicker`, `MobileSavedPlaylists`, `MobileDeviceMusic` |
| Sources | `MobilePlaybackSources`, `LibrarySourceManager`, `Ratings`, `PlayStats` |
| Feature Blocs | `LibraryBrowserBloc` |

The handheld shell still builds its own sources, ratings and play counts. It
moves to the injector when its tests stop constructing it directly.

### What running both apps showed

Phase 5 was checked by launching both apps. On iOS the player, equalizer
presets sheet, classic menu, Preferences (with a toggle and Back) and About all
worked. On the desktop the windows, playback, Options menu and Preferences
worked. That run also found two problems that `main` already had, both fixed:
opening Preferences held a core at 100% (the skin preview renderer queued its
step as an idle task, which the scheduler holds back for as long as anything
animates), and the modern skins' playlist info copied the whole playlist once
per entry. Not run: skin switching, file info, the tray and quit on the
desktop, and file info and the playback sources on iOS. Those are covered by
unit tests only.

### Still open

- `LibraryViewState` is about 750 lines; every body is a widget of its own reaching it through `LayoutHost`. `Picks`, `ViewSettings`, `StatsBody`, `PlaylistBody` and all six layouts have tests of their own (`test/screens/`), against a `FakeHost` that has real picks, panels and settings and records what the window was asked to draw. What the music view works out (`MusicRows.of`: the filtering, sorting, pruning of the picks and the target of the buttons) is tested too. `PodcastRows.of` does the same for podcasts and audiobooks (completion, author and series narrowing, book order, the panels to move between) and is tested the same way.
- The Audiobookshelf client and the RSS and iTunes clients have their own tests
  in `amped_audiobookshelf` and `amped_podcast`, against a loopback fake server.
  The Plex, Jellyfin and Subsonic clients do the same in their packages. The tests
  of the source manager that use them stay in `amped_library`.
- `dart_cast` is a vendored copy of upstream with two patches (listed in its
  pubspec). Its pure parts have tests (TLV8, subtitle conversion, the HLS
  parser, `CastMedia`); the proxy, the sessions and discovery, which need
  sockets and devices, have none.

## Phase 6: tests move to the package they test

A test lives in the package whose code it exercises, so the package's own
`flutter test` (the CI loop over `packages/*/`) covers it. The app's `test/`
keeps what needs the app: the shells and their pieces, the menus, and anything
that reads rendered pixels of the bundled assets.

First slice: nine `amped_library` tests moved into `packages/amped_library/test`
(library tags, the media library, the playlist generator, the video library,
watch folders, sign-in to a browser source, and the tag cache, refresh and
source tags). The package gained `amped_playlist` and `crypto` as dev
dependencies; a dev dependency does not count in the layer rules.

Second slice: the source adapter tests (`jellyfin`, `plex`, `subsonic`,
`podcast`, `soundcloud`) moved into `packages/amped_library/test`, since the
library is what builds on the adapters, and `ratings_test` into
`amped_library_browser`, which it also exercises. That package gained
`amped_plex` and `shared_preferences` as dev dependencies.

Third slice: five skins tests (`skin_bundle`, `skin_comments`,
`skin_preview_index`, `skin_preview_store`, `skin_previewer_formats`) into
`amped_skins`, and four tag tests (`tags`, `mp3_info`, `pictures`,
`path_hints`) into `amped_tags`, which gained `amped_playlist` as a dev
dependency. Three tests were tried and stay in the app because they read its
files: `skin_gate_test` (the bundled skins in `assets/`), `preset_store_test`
(the bundled visualizer presets) and `preset_file_types_test` (the `macos/` and
`ios/` `Info.plist`). `skin_preview_test` builds `native/skin_preview` and stays
too.

Fourth slice: `playlist_test` into `amped_playlist` (dev dependency on
`amped_tags`), and eight library browser tests (`library_view`, `video_view`,
`podcast_view`, `saved_playlists`, `media_library_menu`,
`media_library_preferences`, `audiobook_progress_fill`, `description_text`)
into `amped_library_browser` (dev dependency on `amped_remote_sources`).
`playlist_search_page_test` stayed in the app at first, because it needs the
bundled skin archive; see "Assets" below.

What is left in the app's `test/` is what needs the app: its player, shells,
menus, windows and dialogs, its bundled assets and platform files. The next
slice is the shell fakes in `modern_host_test`, `preferences_menu_items_test`
and `modern_scripts_test`.

Fifth slice: tests for three packages that had none.

- `amped_shared_ui` (19): content width and its list margins, the Preferences
  heading, toggle, radio and option box, the video buttons and track choices,
  and the ink clip.
- `file_drop` (5): which dropped paths are delivered (by extension, case,
  folders). The filter is now `FileDrop.accepts`, visible for testing; the
  native side of a drop is not tested.
- `amped_video_cast` (21): what a device plays (`mediaType`, `canCast`,
  `audioType`), finding devices through a fake discovery provider (the search
  ends on its timeout, so the tests use `fakeAsync`), the artwork server
  (types, HEAD, not found, only the latest few, closing) and the Cast menu.

Sixth slice: what the app's `test/` still held of `amped_library`. Each of
`audiobook`, `play_stats`, `remote_files` and `remote_stream_server` mixed tests
of the library with tests that play through `PlayerState`; they were split, so the
library part (38 tests, with `source_type_icon_test` in whole) is in
`packages/amped_library/test` and the player part (the books that play in the
video engine, a track counted as played, and the three that play from a share)
stays in the app. `background_refresh_test` stays too: `BackgroundRefresh` is the
phone app's.

Opening the Cast menu with no device found starts a new search, so its "No
Chromecast found" item (`videoCastNone`) is never what shows in that state.

## Saved settings and their migrations

Settings live behind `KeyValueStore` (`amped_storage`). When a release changes
how a setting is kept (a key renamed, a value reshaped, an old key dropped),
the feature that owns it says so in a `SettingsMigrations`, and old settings
are brought up to date at startup. Breaking changes to saved settings are
fine, as long as there is a step for them.

- A feature implements `SettingsMigrations`: an `id` and a list of
  `SettingsMigration` steps, each with a `version` (1, 2, 3, without gaps),
  a `name` for the log and a `run(KeyValueStore)`. Versions are the feature's
  own, so features never share a numbering.
- Each entry point passes the `SettingsMigrations` of the features that run
  in it to `AppInjector.init(migrations: ...)`: the phone app lists them in
  `mobileSettingsMigrations`. `init` opens the store and has a
  `SettingsMigrator` run what is due, before anything reads a setting. (The
  list can't live in `AppInjector` itself: `app` would import `mobile`, and
  `mobile` already imports `app`.)
- The migrator keeps the version each feature has reached in
  `amped.settings_version.<id>`, and saves it after every step. A step that
  throws stops that feature there, is logged and is tried again at the next
  start; the other features go on and the app starts.
- A first start (nothing saved) runs no steps: it saves the latest versions.
  Settings saved by a newer release than this one are left alone.
- A step has to be safe to run twice and on settings that never had the old
  shape, because a crash between a step and its saved version runs it again
  and a feature added later runs its steps on settings that already exist.
- Never change or reuse the version of a released step; add a new one.

The steps so far: the menu guide carries the first guide's two keys over to
its seen steps (`MobileMenuGuideMigrations`), and the EQ presets bring the
saved built-ins up to date and take over the seed version
(`EqPresetMigrations`, in both apps). The classic skin's old name stays in
`SkinManager.load` until the saved name can be checked against the skin
registry, which a step on the store alone can't do.
The system's background refresh opens its own store and doesn't run the
migrator, so a step that changes a key it reads (`amped.library_sources`,
`amped.library_refreshed`) has to be added there as well.

## Phase 7: cleanup

- **Shims.** None are left. No file in `lib/` only re-exports another, and
  every file in `lib/` and in the packages is imported by something.
- **Dependencies.** The root listed the source adapters, the Audacious and Bamp
  skins, the tray feature and a few libraries (`audio_metadata_reader`,
  `crypto`, `flutter_bloc`, `markdown`, `smb_connect`, `svg_flutter`, `xml`)
  that nothing in the app imports; the packages that use them list them, so
  they stay in the build. They are gone from the root, as are `material_ui` in
  `amped_playlist` and `amped_storage` in `amped_library`. The plugins and
  native packages the root lists without importing (`flutter_secure_storage`,
  `tray_manager`, `media_kit_libs_video`, `sqlite3`, `pcm_decoder`,
  `skin_preview`, `chromaprint_dart`, `custom_cursor`) stay: they register
  themselves with the platform.
- **Docs.** CONTRIBUTING gained a "Working on the code" section with the
  commands CI runs; the README says to generate the code after a checkout.

## Assets

An asset lives in the package that loads it. The classic skin archive
(`Amped-Classic.wsz`) is in `amped_classic_skin`, the modern one
(`Amped-Modern.wal`) in `amped_wasabi`, and the ClassicPro plugin and its
license in `amped_skins`. Each package declares them under `flutter: assets:`,
and the loaders look for the `packages/<name>/assets/...` keys an app's asset
bundle has. Because a package's own tests don't see those keys, the loader
tests serve fake manifests, while tests that need the real archive read the
file from the package (or, across packages, from `../<package>/assets/...`).

Moved: the skin archives, the ClassicPro plugin, the visualizer presets, the
tray icon and the source logos. That let `skin_gate_test` move into `amped_skins`,
`playlist_search_page_test` into `amped_playlist` and `preset_store_test` into
`amped_visualization`, and removed the duplicated base skin fixtures.

The presets are in `amped_preset` (`assets/visualizers`, next to the
`bundledPresets` list that names them). Everything that reads them goes
through that package: the app's `PresetStore`, the preset tests in
`amped_preset` and `amped_vis`, and the website's studio, which gets them
through its dependency on `amped_preset` instead of copying files in
`tool/build_studio.sh`. The website and CI path filters already watch
`packages/amped_preset/**`.

The tray icon is in `amped_system_tray` and the source logos (Plex, Jellyfin,
Navidrome, Audiobookshelf, SoundCloud) in `amped_library`, which loads them
with `SvgPicture.asset(..., package: "amped_library")`. The tray icon is also
the Linux window icon, which `linux/runner/my_application.cc` reads from
`flutter_assets/packages/amped_system_tray/assets/icons/`, so that path has to
move with the file.

Still in the app's `assets/icons`: the file type icons (`document_*`,
`guitar_*`, `skull_*`, `preset_*`), which the operating system's file
registration and the installers use, and the About window's icon. They belong
to the app, not to a feature.
