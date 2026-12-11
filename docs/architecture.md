# Architecture

Amped is a set of small packages that connect in standard ways, so a piece can be changed, replaced or left out without touching the rest. The design is the Arcane architecture (features, services, dependency injection, `Result` APIs) arranged in layers of packages, so the rules below are checked by a tool and not by habit.

This document is the rulebook. A change that breaks one of its rules is wrong, however convenient; a change that needs a rule to bend changes this document in the same pull request. "Known gaps" at the end lists the places where the code does not yet follow the rules.

## Layers

| Layer | What lives here | May depend on |
| --- | --- | --- |
| core | The pieces everything builds on: logging, storage, theme, localization, media source contracts and adapters, the library and its services, skin formats, shared widgets, platform plugins | core |
| feature | One user flow per package | core |
| app | The application in `lib/`: the shells, window and dialog hosts, navigation, menus, `main()` | anything |

1. A feature never depends on another feature. Features meet only through core services and through contracts the app layer implements.
2. Nothing depends on the application package, and there are no dependency cycles.
3. Inside the application, the folders of `lib/src` import each other in one direction only, and the checker fails on a circle. `app` is the top: it builds on everything and nothing imports it. `dialogs` (the dialogs' own pages) and `features` (the Preferences list and navigation) never import `app`; what ties a page to the shell (`dialog_specs.dart`, `dialog_windows.dart`, `preferences_screen.dart`) lives in `app`. Shared helpers live in `lib/src/common/`, which imports nothing from its siblings.
4. `dart run tool/check_dependencies.dart` enforces this from the package pubspecs and the imports. Every new package is given a layer in that file. A dependency that breaks a rule is a failure, not an entry for the list of known violations; that list only shrinks.
5. Code that two features need moves to a core package. It is never imported across features, and it is never copied.
6. A dev dependency, used by a package's tests, does not count in the layer rules.

Where a package sits is decided by what it is. A skin format (`amped_classic_skin`, `amped_wasabi`) or a source adapter (`amped_plex`) is something other code is built from, so it is core. A flow a user starts (`amped_updates`, `amped_skins`) is a feature. The map is in `tool/check_dependencies.dart`.

## Features

A feature is a package under `packages/` with one public entry point.

```
lib/<name>.dart                    exports the flow widget and its contracts, nothing else
lib/src/api/<name>_api.dart        talks to the outside world; every call returns a Result
lib/src/bloc/<name>_bloc.dart      with <name>_event.dart and <name>_state.dart
lib/src/classes/                   models and small value types
lib/src/enums/
lib/src/extensions/
lib/src/screens/                   <name>_screen.dart and <name>_flow.dart
lib/src/widgets/
```

Everything under `lib/src` is private to the package. There are no `domain/` or `presentation/` folders, and no repository or use-case layer between the Bloc and the API: the API is that layer.

A feature works the same way every time:

1. A user action in a screen adds an event to the feature's Bloc.
2. The Bloc emits a waiting state if the work takes time, then calls the API.
3. The API returns a `Result`. The Bloc emits a success or a failure state, and the screen rebuilds.

The **flow widget** (`<name>_flow.dart`) is the only way into a feature. It has no UI of its own. It registers the feature's objects with the injector the first time it is built, adds the feature's localization delegate if it has one, and switches between the feature's screens. Nobody outside the package knows how many screens it has.

A screen creates its Bloc from the injector, and the Bloc gets its API from the injector, so tests and demos swap implementations without touching the feature.

Bloc events and states use `dart_mappable` (`@MappableClass`), with only copy, equality and `toString` generated. Short-lived UI state, such as scroll position, focus and what is typed in a field, stays in the widget and is handed to the Bloc when it matters. State that changes many times a second (the playback position, the spectrum) never goes through a Bloc; see Services.

A feature that needs something only the app can do (open a window, start another flow, read the player) declares a small contract in its barrel and the app layer implements it. Examples: `NotificationsHost`, `VisSource`, `SkinsPreferencesHost`, `LibraryMenuActions`, `TrayControllerHost`. A contract holds what that feature uses and no more.

A feature that would otherwise need two features joins them in the app layer, never in either feature. The visualizer studio is an example: it joins `amped_visualization` and `amped_vis_studio`, so it is `VisStudio` in the application.

### Preferences pages

Each feature owns its Preferences page, and a page never takes the shell. It takes what it needs as arguments or as a small contract.

A feature contributes a page by declaring a `PreferencesPageSpec` (`amped_shared_ui`): its key, its name in the sidebar and a builder. The key is an open `PreferencesPage`, a name with a const instance per page (`skinsPreferences`, `systemTrayPreferences`), so a feature adds a page without touching a shared enum. The page class has a static `spec(...)` that takes what the page shows. The app registers each in `registerPreferencePages` (`lib/src/app/preferences_pages.dart`), in the order of the tree, and says which pages sit under which: `PreferencesRegistry` holds them, `PreferencesSidebar` lists them and `PreferencesScreen` mounts the one chosen on its first visit. The Video and Playback pages live in `amped_playback_preferences` and read the narrow `VideoSettings` and `PlaybackSettings`; `PlayerState` implements them, so the page never names the player. Shared widgets (`PrefsHeading`, `PrefsToggle`, `PrefsRadio`, `PrefsOptionBox`) live in `amped_shared_ui`.

### Menus

A feature's menu is a static builder in its own package that takes what it shows as arguments (`SkinsMenu`, `CastMenu`, `VisualizationMenu`, `PlaylistMenu`, `LibraryMenu`). The application's `AmpedMenus` only wires them together.

## Services

A service is a singleton `ArcaneService` that holds information several features care about. It keeps values, notifies listeners when they change, or does something that belongs to no single feature. It holds no feature's logic. A service is a `<name>_service.dart` file with a static `I` instance; widgets read it with `context.serviceOfType<T>()`.

There is exactly one `ArcaneApp`, at the top of the app and outside the window views. Arcane keeps one process-wide registry, so a second `ArcaneApp` would overwrite it and clear it when any window closed.

Playback, the library, skins and storage are services. `DesktopServices.register` (`lib/src/app/desktop_services.dart`) and `MobileServices.register` (`lib/src/mobile/mobile_services.dart`) build the shared ones once and register them with the injector. A shell takes its services from the injector and never builds its own. A service that renders or tracks something many times a second (`VisHost`, the player's position) keeps that state in a `ValueListenable`, not in a Bloc.

## Dependency injection

One project-wide `get_it` container, reached as `injector` from `amped_core`. `AppInjector.init()` runs at startup in the desktop and the phone entry points and registers the settings store and the secret store. Core packages register their services at startup. A feature registers its own objects lazily from its flow widget, so an unused feature costs nothing.

Nothing builds its own dependencies when the injector can provide them. A piece that is handed its dependencies is tested without the injector.

## Results and errors

Every API call returns a `Result<T, E>` and never throws. Errors are values: each API has a sealed error type, and exceptions from the network or the platform are mapped to it at the API boundary. Nothing above the API catches exceptions to learn what went wrong.

When a server says why it refused, the user sees that, unchanged. `serverMessage` and `readServerMessage` (`amped_media_source`) read a message from a JSON body or short plain text; when there is none, the client says what it knows. Do not wrap a server's message in a localized sentence.

What our own code has to say about a source is never English text in an exception. A source type throws a `SourceException` (every type's own exception extends it, as do `RemoteAuthException` and `BrowserSignInException`): `SourceException(message)` for words that were someone else's, `SourceException.problem(SourceProblem.notAServer, subject: "Plex")` for what the app found out. Its `failure` is a `SourceFailure`, which the library keeps as a source's error and the form keeps in its state. A screen words it with `failure.describe(localizations)` (`amped_shared_ui`), so every problem has one wording, in the user's language, in `app_en.arb`. `message` is the English for the log. A new problem is a new `SourceProblem` and a new pair of strings, not a sentence in a client. The network-share file systems (`RemoteFileException`) follow the same rule. Tags follow it with `TagFailure`: `TagWriteException.problem(TagProblem.flacPictureTooLarge)`, `FileTags.error` and `FilePictures.error` are `TagFailure`s, and `failure.describe(localizations)` words them.

## Logging

All logging goes through `Arcane.log`. Log what the user did, what the Bloc started and what the API returned, at an honest severity. The message is a constant: values go in `metadata:`, never into the string (`test/log_messages_test.dart` fails otherwise). Tokens and secrets are masked by the redacting interceptor before any interface sees them.

## Storage and secrets

Settings go through `KeyValueStore` and credentials through `SecureStore` (`amped_storage`), both registered in the injector. Code never calls `SharedPreferences.getInstance()` or the secure storage plugin directly, so tests use the in-memory fakes.

When a release changes how a setting is kept (a key renamed, a value reshaped, a key dropped), the feature that owns the setting says so in a `SettingsMigrations`:

- It has an `id` and a list of `SettingsMigration` steps, each with a `version` (1, 2, 3, without gaps), a `name` for the log and a `run(KeyValueStore)`. Versions belong to the feature; two features never share a numbering.
- Each entry point passes the features' migrations to `AppInjector.init(migrations: ...)`. The phone app lists its own in `mobileSettingsMigrations`. The list cannot live in `AppInjector`, because `app` would import `mobile`.
- The migrator saves the version a feature has reached after every step, in `amped.settings_version.<id>`. A step that throws stops that feature, is logged and is tried again at the next start; the app still starts.
- A first start runs no steps and saves the latest versions. Settings saved by a newer release are left alone.
- A step must be safe to run twice and on settings that never had the old shape.
- Never change or reuse the version of a released step. Add a new one.
- The system's background refresh opens its own store and does not run the migrator. A step that changes a key it reads (`amped.library_sources`, `amped.library_refreshed`) must be added there as well.

## Navigation

Inside a feature, the flow widget switches screens. Between flows, the app provides the `AppNavigator` (`amped_core`): `open`, `close` and `isOpen` for an `AppDestination`. The destinations are Preferences, About, Skins and Media Sources.

Each platform implements it once. `DesktopNavigator` opens a destination as a dialog window through `DialogManager`; Skins and Media Sources are pages of the Preferences window, and its `onOpen` hook selects the page before the window opens. `MobileNavigator` pushes the destination as a page and remembers it, so opening it twice shows one page.

A new flow that another flow must start becomes an `AppDestination`. Nothing targets a screen inside another feature, only that feature's flow.

On the phone, a page that needs more than a destination says (the server to edit, the visualizer to set up) goes through `MobileShell.pushPage`, and a dialog over the page on top uses `MobileShell.dialogContext`. Only the shell holds the navigator key.

### Dialogs

`DialogRegistry` holds what a dialog is: a `DialogSpec` with the size of its window, whether it is skinned or resizable, its least size, its title and its contents. `DialogManager` and `DialogWindowContent` ask the registry for all of it, so neither knows any dialog by name. The dialogs are registered in one place, `registerAmpedDialogs` (`lib/src/dialogs/dialog_specs.dart`).

`AmpedDialog` is only the key: a name, and a const instance for each of the app's dialogs. A feature adds a dialog by making a key (`const AmpedDialog("sync")`) and registering a spec for it, and never by editing a shared enum. A skinned dialog is a function that builds a `SkinnedDialog` with its own title and contents.

## The application layer

### The shells are composition roots

`AmpedShell` (desktop) and `MobileShell` (phone) construct and wire. They are not deleted, and they are not where logic goes.

- **Construction.** Each piece is a `late final` field built from explicit dependencies, mostly closures over other pieces. A piece never reaches for the shell; the shell hands it what it needs. Shared state comes from the injector.
- **Wiring.** `_init`, `load` and `dispose` start the pieces in order and listen to the few changes that touch several of them.
- **Host contracts.** The shell implements the narrow contracts below. A contract that needs what a piece does asks for the piece (`TrayController get tray`, `QuitSequence get quitSequence`, `ModernLayouts get modernLayouts`, `VideoWindow get videoWindow`, `CastPlayback get casting`, `SkinnedWindows get skinnedWindows`, `WindowOpenness get windowOpenness`) and does not copy its methods; the shell holds the piece as a field and has no delegate for it.

Logic that needs more than a few lines is a piece with its own file and its own test. A new feature adds a field.

Pieces of the desktop shell: windows (`WindowState`, `WindowGeometry`, `DockManager`, `WindowOpenness`, `WindowSync`, `SkinnedWindows`, `VideoWindow`), modern skins (`ModernScripts`, `ModernLayouts`, `ShellWasabiHost`), dialogs and navigation (`DialogRegistry`, `DialogManager`, `DialogRequests`, `DesktopNavigator`, `PreferencesNavigation`), the tray (`TrayController`, `TrayPopup`), playback around the player (`CastPlayback`, `NowPlaying`, `SongTitleNotices`), library and tags (`LibraryActions`, `TagActions`, `FileActions`), skins and visualization (`SkinInstaller`, `VisController`, `VisStudio`) and the life cycle (`StartupRecovery`, `QuitSequence`).

Pieces of the phone shell: `MobileWindowState`, `WindowStack`, `MobileMenus`, `MobileSheets`, `MobilePresets`, `MobileVisualizer`, `MobileNavigator`, `MobileFilePicker`, `MobileSavedPlaylists`, `MobileDeviceMusic` and `MobilePlaybackSources`.

### Contracts between the shell and the rest of the app

No class takes `AmpedShell` or `MobileShell` as a parameter type for something it only partly uses. It takes the part it uses.

- **Menus** (`lib/src/app/menu_host.dart`). The members a menu reads are grouped into role interfaces: `AppMenus` (windows, dialogs, navigation), `LibraryMenus`, `SkinMenus`, `VisMenus`, `TrayMenus` and `MediaMenus`. All extend `MenuBase` (the words and the player). A menu that mixes two kinds takes a named pair (`AppLibraryMenus`, `AppSkinMenus`, `MediaSkinMenus`, `DockMenus`). Only the menus that build the others (`AmpedMenus.main`, `skinMenu`) take `MenuHost`, which is all of them together.
- **Window adapters** (`lib/src/app/window_hosts.dart`). `ClassicShell`, `ModernShell`, `MenuBarShell` and `TrayShell` each hold what one adapter needs, and the shell implements all four.

A test fakes only the contract it runs against. No test fakes a whole shell.

## Testing

Tests describe the requirements of a package's public entry point and use the real classes inside it. Only what lies outside the package is replaced: other packages, the network, the platform.

- A test lives in the package whose code it exercises, so that package's own `flutter test` covers it. The application's `test/` keeps what needs the app: the shells and their pieces, the menus, windows and dialogs, the bundled platform files.
- Core packages: unit tests of their public classes.
- Features: widget tests that run the flow widget with the real screens, Bloc and API. HTTP responses are fed in as JSON strings, so parsing is tested too.
- Clients are tested against a loopback `HttpServer` that the test owns.
- The test folder mirrors `lib/src`: `test/api/`, `test/bloc/`, `test/screens/`.
- Fakes are written by hand. There is no mocking library.
- A fix to a bug comes with a test that fails without the fix.

Run everything the way CI does:

```bash
dart run tool/generate.dart
dart run tool/check_dependencies.dart
flutter analyze
flutter test
```

Then, in each `packages/<name>/` that has a `test/` folder, `flutter pub get && flutter analyze && flutter test`. Every package and the application use the `arcane_analysis` lints.

### Generated code

Generated code (`*.mapper.dart`) is never committed; `.gitignore` lists it. `dart run tool/generate.dart` makes it for every package that lists `build_runner`, after a checkout and after changing an event or state. CI and the release workflow run it before anything is analyzed, tested or built.

## Assets

An asset lives in the package that loads it, declared under `flutter: assets:`, and the loader uses the `packages/<name>/assets/...` key. The classic skin archive is in `amped_classic_skin`, the modern one in `amped_wasabi`, the ClassicPro plugin in `amped_skins`, the visualizer presets in `amped_preset`, the tray icon in `amped_system_tray` and the source logos in `amped_library`. A package's own tests do not see those keys, so loader tests serve fake manifests, and tests that need the real archive read the file from the package.

The tray icon is also the Linux window icon, read by `linux/runner/my_application.cc` from `flutter_assets/packages/amped_system_tray/assets/icons/`; moving the file means moving that path. What stays in the application's `assets/icons` belongs to the app and not to a feature: the file type icons the operating system and the installers use, and the About window's icon.

## Where things are

| Package group | Layer |
| --- | --- |
| `amped_core`, `amped_storage`, `amped_logging`, `amped_l10n`, `amped_theme`, `amped_shared_ui`, `amped_media_source`, `amped_library`, `amped_tags`, `amped_tray`, `amped_skin`, `amped_vis`, `amped_vis_api`, `amped_preset`, `amped_maki`, `dart_cast`, `file_drop`, `pcm_decoder`, `skin_preview`, `window_dock` | core |
| the source adapters `amped_plex`, `amped_jellyfin`, `amped_subsonic`, `amped_soundcloud`, `amped_podcast`, `amped_audiobookshelf`; the skin formats `amped_classic_skin`, `amped_bamp_skin`, `amped_audacious_skin`, `amped_wasabi` | core |
| `amped_file_info`, `amped_updates`, `amped_notifications`, `amped_visualization`, `amped_vis_studio`, `amped_skins`, `amped_remote_sources`, `amped_library_browser`, `amped_playlist`, `amped_system_tray`, `amped_video_cast`, `amped_playback_preferences` | feature |
| the `amped` application in `lib/` | app |

What each feature owns:

| Feature | Owns |
| --- | --- |
| `amped_file_info` | reading and editing a file's tags and pictures (`FileInfoFlow`) |
| `amped_updates` | the release check, the downloader, the update dialog (`UpdatesBloc`) |
| `amped_notifications` | the notification settings and popup (`NotificationsBloc`) |
| `amped_visualization` | `VisHost`, `PresetStore`, the visualization window and options; a service, not a Bloc |
| `amped_skins` | `SkinManager`, color themes, per-skin settings, the online skin browser (`SkinBrowserBloc`) |
| `amped_remote_sources` | the source form: saving, editing, removing, signing in (`RemoteSourceFormBloc`) |
| `amped_library_browser` | the Media Library window and how it was left (`LibraryBrowserBloc`) |
| `amped_playlist` | `Playlist`, Jump to file (`PlaylistSearchBloc`) |
| `amped_system_tray` | the tray's mode, mini player and `TrayController` (`SystemTrayBloc`) |
| `amped_video_cast` | the Chromecast session and its button; a service |
| `amped_playback_preferences` | the Video and Playback pages of Preferences and the settings they read |

The Media Library window (`LibraryView`) is split by concern. What is picked lives in `Picks`, the panels in `Panels`, the sort, column, layout and filter settings in `ViewSettings`. Every body (`MusicBody`, `PodcastBody`, `PlaylistBody`, `StatsBody`, the layouts) is a widget in a file of its own that asks the window for what it needs through the `LayoutHost` interface. Selection, scroll, focus and the search text stay widget state in `LibraryViewState`.

## Known gaps

These are open and are the next work, in no particular order.

- `dart_cast`, the tag cache and the WebDAV and SMB error text from the system are English in exceptions that only reach the log (a cast failure is logged and the Cast button shows its own state); if one is ever shown, it needs a problem the way the sources have.
- `dart_cast` is a vendored copy of upstream with two patches (listed in its pubspec). Its pure parts are tested; the proxy, sessions and discovery need sockets and devices and have no tests.
- The Linux window icon path and the tray icon path have not been checked since the icons moved.
