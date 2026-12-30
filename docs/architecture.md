# Architecture

Amped is a set of small packages that connect in standard ways, so a piece can
be changed, replaced or left out without touching the rest. The design is the
Arcane architecture (features, services, dependency injection, `Result` APIs)
arranged in layers of packages, so the rules below are checked by a tool and
not by habit.

This document is the rulebook and the map. A change that breaks one of its
rules is wrong, however convenient; a change that needs a rule to bend changes
this document in the same pull request. The deep rules for one area live in
the document named for it; [Known gaps](#known-gaps) lists where the code does
not yet follow the rules.

| Before you | Read |
| --- | --- |
| add or change a feature, its preferences or its menus | [features.md](features.md) |
| touch the shells, windows, navigation or dialogs | [app-layer.md](app-layer.md) |
| write or change an API, an error or a log line | [errors-and-logging.md](errors-and-logging.md) |
| touch stored settings | [storage.md](storage.md) |
| write tests or run the checks | [testing.md](testing.md) |
| work on the skin studio | [skin-studio.md](skin-studio.md) |
| meet a word the code uses | [../GLOSSARY.md](../GLOSSARY.md) |

## Layers

| Layer | What lives here | May depend on |
| --- | --- | --- |
| core | The pieces everything builds on: logging, storage, theme, localization, media source contracts and adapters, the library and its services, skin formats, shared widgets, platform plugins | core |
| feature | One user flow per package | core |
| app | The application in `lib/`: the shells, window and dialog hosts, navigation, menus, `main()` | anything |

1. A feature never depends on another feature. Features meet only through core
   services and through contracts the app layer implements.
2. Nothing depends on the application package, and there are no dependency
   cycles.
3. Inside the application, the folders of `lib/src` import each other in one
   direction only, and the checker fails on a circle.
4. `dart run tool/ci/check_dependencies.dart` enforces this from the package
   pubspecs and the imports. Every new package is given a layer in that file.
   A dependency that breaks a rule is a failure, not an entry for the list of
   known violations; that list only shrinks.
5. Code that two features need moves to a core package. It is never imported
   across features, and it is never copied.
6. A dev dependency, used by a package's tests, does not count in the layer
   rules.
7. The app has one design: the theme in `amped_theme` and the widgets in
   `amped_shared_ui` (`design.dart`, which imports nothing a web build can't).
   Preferences, dialogs and the studios use the shared widgets (`StudioButton`,
   `ToolButton`, `StudioDocumentTab`, `StudioTabs`, `StudioSlider` and the
   rest) before writing their own. A color comes from the theme
   (`context.amped`, or the color scheme), never a literal or `AmpedColors`,
   so that it follows light, dark and the tint; a custom painter is handed the
   palette. A studio is built inside a `StudioTheme`, which styles dockable
   toolbars and panels. What is missing is added to the shared package.
8. Controls come from `amped_platform_ui` (`PlatformFilledButton`,
   `PlatformTextField`, `PlatformCard`, `PlatformGlyph` and the rest), which
   draws them in the platform's look. Outside that package, neither the app
   nor a package, the shared widgets and the studios included, builds a design
   library's widget or calls its `show...` functions; what the package lacks is added to
   it. `dart run tool/ci/check_platform_widgets.dart` enforces this. The uses
   still to move are counted in `tool/ci/platform_widgets_baseline.txt`, which
   only shrinks. A control that really has to be a design library's own has
   `// platform-widget: allowed (<reason>)` on the line above it.

Where a package sits is decided by what it is. A skin format
(`amped_classic_skin`, `amped_wasabi`) or a source adapter (`amped_plex`) is
something other code is built from, so it is core. A flow a user starts
(`amped_updates`, `amped_skins`) is a feature. The map is in
`tool/ci/check_dependencies.dart`.

## Code rules

Five rules say how code is written. They are the target for code as it is
converted, and code not yet converted does not follow all of them (see
[Known gaps](#known-gaps)). Three are here: passing dependencies in, small
units and performance. [errors-and-logging.md](errors-and-logging.md) has the
other two, [Results](errors-and-logging.md#results) and
[Logging](errors-and-logging.md#logging).

## No side effects: dependencies are passed in

A function works on its parameters and on what its class was constructed with.
It does not reach for a global, a singleton, the injector, a platform folder,
the operating system's identity, the environment, the clock or a random source.

- **Composition roots** may: `main()`, the mobile entry point, the background
  refresh isolate, `DesktopServices.register`, `MobileServices.register`,
  `AppInjector.init`, `PlayerAssembly`, which builds the player, and
  `AppLogging`, which puts the log together. They resolve values and hand them
  down.
- **Widgets** may read `BuildContext` (theme, localizations, services). A
  widget reads at its boundary and passes values to what it builds.
- **Logging** is the one global: `Arcane.log` is called directly.
- **The package that owns a platform** may ask about it
  (`amped_platform_ui` for the look, `window_dock` for windows).
- A value that changes is passed as a function (`DateTime Function() now`).
- Required constructor parameters replace `x ?? Singleton.shared` defaults.

A service keeps its static `I`, but only a composition root reaches for it.

Two types carry what would otherwise be looked up:

- `AppDirectories` (`amped_storage`): the support folder, resolved once per
  isolate at a composition root and registered by `AppInjector`.
  `amped_storage` depends on `path_provider` for it. Converted code takes the
  folder from here and does not ask the platform itself; code not yet converted
  still does in places.
- `HostPlatform` (`amped_core`): which system this is, handed to code that
  branches on it.

## Small units, each with an owner

- A hand-written file is at most **500 lines**. Generated code and pure data
  tables are exempt.
- A class has one job. A large widget becomes smaller widget classes with their
  inputs passed in (not methods returning widgets, which CI refuses).
- A large stateful class becomes separate classes with their own state, which it
  is constructed with. A base class is used when two implementations exist.
- **Nothing dangles.** Every variable, constant and function belongs to a class,
  mixin, enum or extension; none is declared at the top level of a file, private
  ones included. It goes on the class whose job it is: an instance member when
  it uses what that class was constructed with, `static` when it needs nothing.
  A catch-all holder (`Utils`, `Helpers`, `Constants`) does not count as a home.
  `main` is the one exception, because Dart requires it. Generated code, tests
  and the `tool/` scripts are outside the rule.
- **No unused code.** Nothing stays in the repository that the app, the website
  or a tool does not use: no declaration or file that nothing refers to, no
  dependency nothing imports, no commented-out code. Code that only a test uses
  is unused, and its test goes with it, unless it is marked
  `@visibleForTesting` to let a test reach behavior that is in use. Exempt:
  `main`, entry points the platform calls, overrides, generated code and the
  vendored `dart_cast`.
- **Dartdoc.** Every class, mixin, enum, extension and `typedef` has a `///`
  comment, private ones included, and so does every public member. A private
  member has one when its name and signature do not say enough. It says what
  the thing does now and what a caller needs to know (what `null` means, which
  failures come back), not the name over again. Overrides inherit theirs.
  Generated code, tests and the `tool/` scripts are exempt.

## Performance

- `build` and `paint` only build and paint. No input or output, parsing,
  decoding, sorting, filtering, regular expressions or other work that grows
  with the data. It is done where the data changes (a Bloc, a service,
  `initState`, `didUpdateWidget`) and the answer is passed in.
- `const` wherever possible. The shared lints ask for it
  (`prefer_const_constructors` and its relatives), and smaller widget classes
  make more of the tree eligible.
- A widget listens to the narrowest value it shows, so a change rebuilds only
  that part.
- Long lists build lazily. Objects that are costly to make (painters' paths,
  text layouts, controllers) are kept, not made again on each build.

## Services and dependency injection

A service is a singleton `ArcaneService` that holds information several
features care about. It keeps values, notifies listeners when they change, or
does something that belongs to no single feature. It holds no feature's logic.
A service is a `<name>_service.dart` file with a static `I` instance, which
only a composition root reaches for; widgets read the service with
`context.serviceOfType<T>()`.

There is exactly one `ArcaneApp`, at the top of the app and outside the window
views. Arcane keeps one process-wide registry, so a second `ArcaneApp` would
overwrite it and clear it when any window closed.

One project-wide `get_it` container, reached as `Injector.instance` from
`amped_core`.
`AppInjector.init()` runs at startup in the desktop and the phone entry points
and registers the settings store and the secret store. Core packages register
their services at startup; `DesktopServices.register`
(`lib/src/app/desktop_services.dart`) and `MobileServices.register`
(`lib/src/mobile/mobile_services.dart`) build the shared ones and register
them. A shell uses these services and never builds its own.
A service that renders or tracks something many times a second (`VisHost`, the
player's position) keeps that state in a `ValueListenable`, not in a Bloc.

Nothing builds its own dependencies when the injector can provide them: a
composition root takes them from it and passes them in. A piece that is handed
its dependencies is tested without the injector.

## Results

Anything that can fail returns a `Result<T, E>`, API calls included. Errors are
values, made at the boundary that meets the exception, so no caller catches
exceptions to learn what went wrong. The full rule, the error types, the
wording rules and the logging rules are
in [errors-and-logging.md](errors-and-logging.md).

## Assets

An asset lives in the package that loads it, declared under `flutter: assets:`,
and the loader uses the `packages/<name>/assets/...` key. The classic skin
archive is in `amped_classic_skin`, the modern one in `amped_wasabi`, the
ClassicPro plugin in `amped_skins`, the visualizer presets in `amped_preset`,
the tray icon in `amped_system_tray` and the source logos in `amped_library`.
A package's own tests do not see those keys, so loader tests serve fake
manifests, and tests that need the real archive read the file from the
package.

The tray icon is also the Linux window icon, read by
`linux/runner/my_application.cc` from
`flutter_assets/packages/amped_system_tray/assets/icons/`; moving the file
means moving that path. What stays in the application's `assets/icons` belongs
to the app and not to a feature: the file type icons the operating system and
the installers use, and the About window's icon.

## Where things are

| Package group | Layer |
| --- | --- |
| `amped_core`, `amped_backup`, `amped_platform_ui`, `amped_storage`, `amped_code_editor`, `amped_highlight`, `amped_device`, `amped_disc`, `amped_home_widget`, `amped_lame`, `amped_logging`, `amped_l10n`, `amped_theme`, `amped_shared_ui`, `amped_preferences`, `amped_media_source`, `amped_library`, `amped_tags`, `amped_tray`, `amped_skin`, `amped_skin_project`, `amped_cursor`, `amped_vis`, `amped_vis_api`, `amped_preset`, `amped_maki`, `amped_lsp`, `amped_downloads`, `amped_fallback_fonts`, `amped_font_builder`, `amped_native_fetch`, `dart_cast`, `file_drop`, `pcm_decoder`, `skin_preview`, `window_dock` | core |
| the source adapters `amped_plex`, `amped_jellyfin`, `amped_subsonic`, `amped_soundcloud`, `amped_podcast`, `amped_audiobookshelf`; the skin formats `amped_classic_skin`, `amped_bamp_skin`, `amped_audacious_skin`, `amped_wasabi` | core |
| `amped_file_info`, `amped_audio_cd`, `amped_updates`, `amped_notifications`, `amped_visualization`, `amped_vis_studio`, `amped_skins`, `amped_radio`, `amped_remote_sources`, `amped_library_browser`, `amped_playlist`, `amped_system_tray`, `amped_video_cast`, `amped_playback_preferences`, `amped_general_preferences` | feature |
| the `amped` application in `lib/` | app |

What each feature owns:

| Feature | Owns |
| --- | --- |
| `amped_file_info` | reading and editing a file's tags and pictures (`FileInfoFlow`) |
| `amped_audio_cd` | audio CDs as a Media Library source, their MusicBrainz lookup and playback from the disc, and the rip window (`RipBloc`); `AudioCdService` is a service |
| `amped_updates` | the release check, the downloader, the update dialog (`UpdatesBloc`) |
| `amped_notifications` | the notification settings and popup (`NotificationsBloc`) of the desktop; the one notification a phone posts (`PhoneNotificationsApi`, through `flutter_local_notifications`) |
| `amped_visualization` | `VisHost`, `PresetStore`, the visualization window and options; a service, not a Bloc |
| `amped_skins` | `SkinManager`, color themes, per-skin settings, the online skin browser (`SkinBrowserBloc`) |
| `amped_radio` | the radio explorer and the Media Library's Radio section: the Radio Browser directory, search, genres, favorites (`RadioBloc`, `RadioFlow`) |
| `amped_remote_sources` | the source form: saving, editing, removing, signing in (`RemoteSourceFormBloc`); the step-by-step setup of a Samba or WebDAV share (`ShareSetupBloc`, `ShareSetupPage`), whose tests and protocol code are `amped_library`'s (`ShareProbe`, `ShareSource`); the Add podcast dialog: searching and subscribing (`AddPodcastBloc`, `AddPodcastFlow`) |
| `amped_library_browser` | the Media Library window and how it was left (`LibraryBrowserBloc`); the podcast matches that stand in for it when a search finds nothing and the plus button beside the search field, which reach the app through `PodcastDiscovery`; the table and logo grid of the radio pages (`StationPage`) |
| `amped_playlist` | `Playlist`, playlist files (`PlaylistFile`), Jump to file (`PlaylistSearchBloc`) |
| `amped_system_tray` | the tray's mode, mini player and `TrayController` (`SystemTrayBloc`) |
| `amped_video_cast` | the Chromecast session and its button; a service |
| `amped_general_preferences` | the General page of Preferences (`generalPreferences`): the theme and the tint, saved by `AppearanceService`; and the Studio page (`studioPreferences`), saved by `StudioSettings` (both `amped_theme`) |
| `amped_playback_preferences` | the Audio and Video pages of Preferences (`audioPreferences`, `videoPreferences`) and the settings they read |

The Media Library window (`LibraryView`) is split by concern. What is picked
lives in `Picks`, the panels in `Panels`, the sort, column, layout and filter
settings in `ViewSettings`. Every body (`MusicBody`, `PodcastBody`,
`PlaylistBody`, `StatsBody`, the layouts) is a widget in a file of its own
that asks the window for what it needs through the `LayoutHost` interface.
Selection, scroll, focus and the search text stay widget state in
`LibraryViewState`.

## Known gaps

These are open and are the next work, in no particular order.

- The packages not yet in `converted` in `tool/ci/check_code_rules.dart` do not
  yet follow the [code rules](#code-rules).
- In `lib/src/player/`, the engines (`audio_engine.dart`, `video_engine.dart`,
  `network_stream.dart`), the presets (`eq_presets.dart`) and the cover art
  (`album_art.dart`, `cover_files.dart`, `online_art.dart`) are not converted.
- `AmpedShell` and `MobileShell` still take services from the injector. They
  are not composition roots: when `lib/` is converted, `main()` and the mobile
  entry point resolve those services and pass them in.
- `dart_cast`, the tag cache and the WebDAV and SMB error text from the system
  are English in exceptions that only reach the log (a cast failure is logged
  and the Cast button shows its own state); if one is ever shown, it needs a
  problem the way the sources have.
- `dart_cast` is a vendored copy of upstream with the patches listed in its
  pubspec. Its pure parts are tested; the proxy, sessions and discovery need
  sockets and devices and have no tests.