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

## Services and dependency injection

A service is a singleton `ArcaneService` that holds information several
features care about. It keeps values, notifies listeners when they change, or
does something that belongs to no single feature. It holds no feature's logic.
A service is a `<name>_service.dart` file with a static `I` instance; widgets
read it with `context.serviceOfType<T>()`.

There is exactly one `ArcaneApp`, at the top of the app and outside the window
views. Arcane keeps one process-wide registry, so a second `ArcaneApp` would
overwrite it and clear it when any window closed.

One project-wide `get_it` container, reached as `injector` from `amped_core`.
`AppInjector.init()` runs at startup in the desktop and the phone entry points
and registers the settings store and the secret store. Core packages register
their services at startup; `DesktopServices.register`
(`lib/src/app/desktop_services.dart`) and `MobileServices.register`
(`lib/src/mobile/mobile_services.dart`) build the shared ones and register
them. A shell takes its services from the injector and never builds its own.
A service that renders or tracks something many times a second (`VisHost`, the
player's position) keeps that state in a `ValueListenable`, not in a Bloc.

Nothing builds its own dependencies when the injector can provide them. A
piece that is handed its dependencies is tested without the injector.

## Results

Every API call returns a `Result<T, E>` and never throws. Errors are values,
mapped at the API boundary; nothing above the API catches exceptions to learn
what went wrong. The error types, the wording rules and the logging rules are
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
| `amped_core`, `amped_backup`, `amped_platform_ui`, `amped_storage`, `amped_code_editor`, `amped_highlight`, `amped_device`, `amped_disc`, `amped_home_widget`, `amped_lame`, `amped_logging`, `amped_l10n`, `amped_theme`, `amped_shared_ui`, `amped_preferences`, `amped_media_source`, `amped_library`, `amped_tags`, `amped_tray`, `amped_skin`, `amped_skin_project`, `amped_cursor`, `amped_vis`, `amped_vis_api`, `amped_preset`, `amped_maki`, `amped_lsp`, `amped_downloads`, `amped_fallback_fonts`, `amped_font_builder`, `amped_native_fetch`, `dart_cast`, `file_drop`, `pcm_decoder`, `skin_preview`, `webos_video`, `window_dock` | core |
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
| `amped_playlist` | `Playlist`, Jump to file (`PlaylistSearchBloc`) |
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

- `dart_cast`, the tag cache and the WebDAV and SMB error text from the system
  are English in exceptions that only reach the log (a cast failure is logged
  and the Cast button shows its own state); if one is ever shown, it needs a
  problem the way the sources have.
- `dart_cast` is a vendored copy of upstream with two patches (listed in its
  pubspec). Its pure parts are tested; the proxy, sessions and discovery need
  sockets and devices and have no tests.