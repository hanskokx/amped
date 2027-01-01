# The application layer

The app is `lib/`: the shells, the window and dialog hosts, navigation, menus
and `main()`. It may depend on anything; nothing depends on it.

## The folders of lib/src

The folders import each other in one direction only, and the checker fails on
a circle. `app` is the top: it builds on everything and nothing imports it.
`dialogs` (the dialogs' own pages) and `features` (the Preferences list and
navigation) never import `app`; what ties a page to the shell
(`dialog_specs.dart`, `dialog_windows.dart`, `preferences_screen.dart`) lives
in `app`. Shared helpers live in `lib/src/common/`, which imports nothing from
its siblings.

## The shells wire the pieces

`AmpedShell` (desktop) and `MobileShell` (phone) construct and wire. They are
not deleted, and they are not where logic goes.

- **Construction.** Each piece is a `late final` field built from explicit
  dependencies, mostly closures over other pieces. A piece never reaches for
  the shell; the shell hands it what it needs. The shells take shared services
  from the injector today, which the
  [code rules](architecture.md#no-side-effects-dependencies-are-passed-in) do
  not allow in converted code (see
  [Known gaps](architecture.md#known-gaps)). A new piece is handed its
  services, and does not look them up.
- **Wiring.** `_init`, `load` and `dispose` start the pieces in order and
  listen to the few changes that touch several of them.
- **Host contracts.** The shell implements the narrow contracts below. A
  contract that needs what a piece does asks for the piece (`TrayController
  get tray`, `QuitSequence get quitSequence`, `ModernLayouts get modernLayouts`,
  `VideoWindow get videoWindow`, `CastPlayback get casting`, `SkinnedWindows
  get skinnedWindows`, `WindowOpenness get windowOpenness`) and does not copy
  its methods; the shell holds the piece as a field and has no delegate for
  it.

While the player is minimized, `WindowSync` hides the other windows and the
dialogs instead of minimizing them, so the Dock or taskbar holds one window;
they come back when it is restored. The notifier is left as it is.

Logic that needs more than a few lines is a piece with its own file and its
own test. A new feature adds a field.

The app's `Localizations` roots — `main()`, the dialog windows and the mobile
app — install only the shared catalog's delegates; each feature screen and
widget that shows its strings brings its own delegate with
`Localizations.override` (Strings in [features.md](features.md)).

Pieces of the desktop shell: windows (`WindowState`, `WindowGeometry`,
`DockManager`, `WindowOpenness`, `WindowSync`, `SkinnedWindows`, `VideoWindow`),
modern skins (`ModernScripts`, `ModernLayouts`, `ShellWasabiHost`), dialogs
and navigation (`DialogRegistry`, `DialogManager`, `DialogRequests`,
`DesktopNavigator`, `PreferencesNavigation`), the tray (`TrayController`,
`TrayPopup`), playback around the player (`CastPlayback`, `NowPlaying`,
`SongTitleNotices`), library and tags (`LibraryActions`, `TagActions`,
`FileActions`), skins and visualization (`SkinInstaller`, `VisController`,
`VisStudio`, `SkinStudio`) and the life cycle (`StartupRecovery`, `PlaylistRecovery`,
`QuitSequence`).

Pieces of the phone shell: `MobileWindowState`, `WindowStack`, `MobileMenus`,
`MobileSheets`, `MobilePresets`, `MobileVisualizer`, `MobileNavigator`,
`MobileFilePicker`, `MobileSavedPlaylists`, `MobileDeviceMusic` and
`MobilePlaybackSources`.

### Video on a phone

`MobileVideoWindow` is the classic Video window in the window stack, as tall as
the picture's shape asks at first and resizable from its corner, without the
1x and 2x buttons. A swipe up on it (`MobileVideoGestures`), a double tap, or
its full-screen button pushes `MobileFullscreenVideo`, which asks the screen to
turn to the picture's shape
(an iPad that allows multitasking ignores that) and leaves on a swipe down, on
Back, by the exit button in its controls, or when no video plays any more. In
full screen the subtitles button appears only when the video has subtitles,
and its list holds the subtitle choices alone; the windowed video lists the
audio and subtitle tracks, and full screen, on a long press.
`VideoKeepAwake` holds the screen on while one plays
(`DeviceBridge.setVideoAwake`). A video plays on when the app goes out of sight
or the phone locks. On an iPhone a video takes the audio session over, so
`MobileVideoRecovery` opens the music output again after it, once Amped plays
something: opening it earlier would stop another app's sound.

A file picker takes audio and video together (`DeviceBridge.pickMedia`): the
sounds are copied into the app. A picked video is not copied. On Android its
location is the file's `content:` address with the name after a `#`
(`playableAddress` drops it for the player), and the app keeps the permission to
read it; on an iPhone it is the file's path, reopened on each launch through a
saved bookmark. A video whose address is a `content:` one is described as a
local file with a movie's picture, and its info leaves the address out, since
no one can open it.

`VideoFolders` holds the folders of videos on iPhone and iPad, each picked with
the system's folder picker, which is all the access asked for. The system lists
a folder's videos (`videoFolderFiles`) on launch and when the app returns to the
front, and each folder is a source in the Media Library's Videos section. The
servers' videos are sources there beside them: the phone hands its
`LibrarySourceManager` an empty videos library, so the manager reads the
servers' movies and shows and lists them, as on the desktop. On an iPhone a
folder that could not be opened is tried again each time it is read. Android
adds folders of videos as watched folders instead, through the one folder flow:
Add folder asks what the folder holds, and a folder whose kind takes videos is a
source in the Videos section as well as, when its kind takes audio, in the
device's own section.

On Android, libass cannot see the phone's fonts and falls back to none, so it is
given a copy of Roboto; a track with a script Roboto lacks is drawn by the app
over the picture instead (`VideoEngine.drawnSubtitle`), without the track's own
styling. A file the hardware decoder fails to start on is opened again in
software (`DecoderFallback`).

### Playing elsewhere from a phone

The main menu sends what is playing to another device. On iOS it offers
AirPlay, which opens the system's list (`DeviceBridge.showRoutePicker`); the
system routes the sound, and the player knows nothing of it. A receiver takes
its picture from Now Playing, so there a track with no cover is given the
fallback cover (`readFallbackCover`), which the lock screen shows too.

On both it offers Cast while a cast is on or what is playing could start one.
`MobileShell` owns what the desktop shell uses, `VideoCastController` and
`CastPlayback`, and shows `CastSheet`, which lists the devices and, during a
cast, has the button that stops it; closing it leaves the cast on. A device is sent the cover, else a frame
of the video playing, else the fallback cover. Devices are found with the system's
service discovery (`nsdLookup`), and `CastKeepAwake` holds a wake lock and a
Wi-Fi lock during a cast (newer Android honors the latter only with the screen
on). A cast leaves calls, other apps' sound and
unplugged headphones alone (`MobileAudioFocus`), and one that ends without
being asked to leaves the phone paused.

iOS suspends a locked app, so on an iPhone or iPad `CastKeepAwake` keeps the screen
on instead, for up to 5 minutes of a paused cast. `CastDimmer` covers the app
after 30 seconds without a touch, showing the cover, title and artist at very
low brightness, and gives the
brightness back on a tap, when the cast ends and when Amped leaves the front.
Locking the phone or leaving Amped still suspends it. The cast devices it may
look for are listed in `NSBonjourServices`.

The cast list (`CastDeviceList`, the same on the desktop's video) starts with
this phone or computer, and choosing that row ends the cast. The row of the
device in use is its volume: a sideways drag or the arrow keys move it. While
casting, the player's volume is the device's, so the volume slider, mute and,
on Android, the system volume follow it; the earlier volume comes back when the
cast ends. Connecting takes the device's level and sends none.
A muted Chromecast counts as level 0, and setting a level unmutes it. Near an
end, the system volume is kept one step short of it, so that the buttons still
report a press toward the end.

## The parts of the player

`PlayerState` (`lib/src/player/`) is what the rest of the app sees of the
player. It holds no state: it forwards to its parts through the mixins in
`player_delegates.dart` and `player_layout_delegate.dart`, and notifies when one
of them changed. `PlayerAssembly` builds the parts and hands them over as
`PlayerParts`.

- **Transport.** `PlaybackTransport` plays, pauses, stops and moves between
  tracks. `PlayOrder` says which track is next, `CrossfadeRule` whether it may
  cross over, and `PlayRequests` whether a slow load is still wanted.
- **Starting a track.** `TrackOpener` finds what an entry is played from, asks
  for a missing login and picks the engine; `TrackStarter` settles the place and
  the preset and starts it. Each returns a `Result`, whose failure says whether
  playback moves on. `UnplayableTracks` settles what follows one that can't be
  played, and `SubtitleLoader` gives a video the subtitles beside it.
- **Sound.** `PlaybackOutputs` holds the two engines and the cast device,
  `VolumeControl` the volume of whichever plays, and `EqualizerControl` the
  equalizer.
- **What is shown.** `PlaybackClock` (the position, and seeking), `TrackTitles`
  and `LoadingNotice`.
- **What is kept.** `ProgressTracker` reports the place in a track and what
  counts as played. `PlaybackOptions` and `WindowLayout` save their settings
  ([storage.md](storage.md#the-players-settings)).

A part is handed the parts it works on and never reaches for `PlayerState`. New
behavior goes into the part whose job it is, or into a new one that
`PlayerAssembly` builds; a public member also needs its line in a delegate.

## Contracts between the shell and the rest of the app

No class takes `AmpedShell` or `MobileShell` as a parameter type for something
it only partly uses. It takes the part it uses.

- **Menus** (`lib/src/app/menu_host.dart`). The members a menu reads are
  grouped into role interfaces: `AppMenus` (windows, dialogs, navigation),
  `LibraryMenus`, `SkinMenus`, `VisMenus`, `TrayMenus` and `MediaMenus`. All
  extend `MenuBase` (the words and the player). A menu that mixes two kinds
  takes a named pair (`AppLibraryMenus`, `AppSkinMenus`, `MediaSkinMenus`,
  `DockMenus`). Only the menus that build the others (`AmpedMenus.main`,
  `skinMenu`) take `MenuHost`, which is all of them together.
- **Window adapters** (`lib/src/app/window_hosts.dart`). `ClassicShell`,
  `ModernShell`, `MenuBarShell` and `TrayShell` each hold what one adapter
  needs, and the shell implements all four.

A test fakes only the contract it runs against. No test fakes a whole shell.

## Navigation

Inside a feature, the flow widget owns the navigation between its screens.
Between flows, the app provides the `AppNavigator` (`amped_core`): `open`,
`close` and `isOpen` for an `AppDestination`. The destinations are
Preferences, About, Skins and Media Sources.

Each platform implements it once. `DesktopNavigator` opens a destination as a
dialog window through `DialogManager`; Skins and Media Sources are pages of
the Preferences window, and its `onOpen` hook selects the page before the
window opens. `MobileNavigator` pushes the destination as a page and
remembers it, so opening it twice shows one page.

A new flow that another flow must start becomes an `AppDestination`. Nothing
targets a screen inside another feature, only that feature's flow.

On the phone, a page that needs more than a destination says (the server to
edit, the visualizer to set up) goes through `MobileShell.pushPage`, and a
dialog over the page on top uses `MobileShell.dialogContext`. Only the shell
holds the navigator key.

## Dialogs

`DialogRegistry` holds what a dialog is: a `DialogSpec` with the size of its
window, whether it is skinned or resizable, its least size, its title and its
contents. `DialogManager` and `DialogWindowContent` ask the registry for all
of it, so neither knows any dialog by name. The dialogs are registered in one
place, `registerAmpedDialogs` (`lib/src/app/dialog_specs.dart`); the dialogs'
own pages live in `lib/src/dialogs/`.

A sparse dialog leads with a `DialogHero` (`amped_shared_ui`): an icon on a
soft round plate, tinted with what it says — the error colour for a
destructive question (Clear Library, Remove source), the primary colour for
an invitation (the Add podcast dialog before its first search).

A podcast has no Item information window: the Media Library's details panel
says what is known of it. An episode's "View episode information" opens that
panel too (on a phone, its sheet) through `LibraryViewController.showDetails`,
and the Item information window only where the view can't show the episode,
such as in a saved playlist. Unsubscribing a server from a podcast it holds
opens `AmpedDialog.unsubscribe` (`UnsubscribePage`), on a phone as a dialog
over the page; the page does the removal and stays open with the reason when
the server refuses.

The Add podcast dialog (`AmpedDialog.addPodcast`) mounts `AddPodcastFlow`
from the remote sources feature. The Media Library window never imports that
feature: the app hands it a `PodcastDiscovery` (a search, what reading a
result's feed gives, what subscribing to it does, and what the plus button
opens), and
`DialogRequests.showAddPodcast` opens the dialog, on a phone as a dialog
over the page, with the podcast to subscribe to at once when a result was
picked.

The Media Library's radio pages follow the same rule: `RadioLibraryPage`
(`lib/src/common/`) reads the radio feature's `RadioBloc` and hands the
library browser's `StationPage` plain stations and labels.

`AmpedDialog` is only the key: a name, and a const instance for each of the
app's dialogs. A feature adds a dialog by making a key
(`const AmpedDialog("sync")`) and registering a spec for it, and never by
editing a shared enum. A skinned dialog is a function that builds a
`SkinnedDialog` with its own title and contents.

## The phone's look

`AmpedMobileApp` puts a `PlatformLookPreview` above the navigator, so every
page, sheet and dialog is in the platform's look. The skinned windows are under
a `PlatformLookScope` of `PlatformLook.amped`, which keeps the app's theme. A
dialog or sheet opened from them still gets the platform's look
(`PlatformLookScope.ofRoute`). A page's own `PlatformLookPreview` adds nothing
below one that already draws the same look: a sheet or dialog copies the themes
between its opener and the navigator, and a copy doesn't change with light and
dark. Where a finger works the controls
(`platformTouch`), every look keeps them a finger's size.

## The Preferences sidebar's glass

Where `hasSidebarGlass` (macOS, and Windows from 11 22H2), `DialogManager` has
the Preferences window put the system's glass behind its left side
(`NativeWindow.setSidebarGlass`). The screen paints the window's background with
a hole there (`PlatformGlassBackdrop`), and nothing under the sidebar may paint
one of its own. Elsewhere the sidebar sits on the window's background.

## Native menus

The right-click menus and the tray's are the system's own. They are light or
dark as Preferences says (`followMenuBrightness`,
`lib/src/app/system_appearance.dart`), except a Linux tray menu, which the
desktop's panel draws. On macOS the setting is the whole app's appearance, so
title bars follow it too.

On macOS the skin studio's menus take over the menu bar while its window is in
front. `StudioMenuBar` (`lib/src/app/studio_menu_bar.dart`) sends them with
`setDocumentMenus`, and `macos/Runner/DocumentMenus.swift` adds File, Edit,
Document, Layer, Select and View, puts the studio's entries into Window and
Help, hides the player's Edit and View and takes back the keys the studio uses.
Sending nothing restores the player's menus. A pick comes back as
`documentMenu`.

## Known gaps in the look

- **Apple's transparency slider.** Glass that Amped draws itself (drawn glass,
  on macOS and iPhone) ignores the system's Liquid Glass transparency setting,
  as no public way to read it has been found. Check again when the
  `cupertino_ui` library matures, and flag it to the maintainer when changing
  the glass.

## Store copies

A copy from an app store has no Buy Me a Coffee button and no updater.
[stores.md](stores.md) has how that is told and what adding a store takes.

On a phone that updates itself, `MobileShell.startUpdates` shows the update
screen as a page. Android's installer is opened through `installApk` on
`amped/device`.
