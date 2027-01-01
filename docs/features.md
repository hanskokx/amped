# Features

A feature is a package under `packages/feature/` that owns one area of the
app the user reaches. It depends only on core packages, never on another feature; code
that two features need moves to a core package, and is never imported across
features or copied. The layer rules are in [architecture.md](architecture.md);
the words are in [../GLOSSARY.md](../GLOSSARY.md).

## The package

```
l10n.yaml                          gen-l10n settings for the feature's strings
lib/<name>.dart                    the barrel: the feature's public surface
lib/l10n/<name>_en.arb             the feature's own strings
lib/src/api/<name>_api.dart        talks to the outside world; every call returns a Result
lib/src/bloc/<name>_bloc.dart      with <name>_event.dart and <name>_state.dart
lib/src/classes/                   models and small value types
lib/src/contracts/                 what only the app can do, for the app to implement
lib/src/enums/
lib/src/extensions/
lib/src/flow/                      the flow widget, for a feature that opens as a window or dialog
lib/src/generated/                 the generated <Name>Localizations, committed
lib/src/menus/                     the feature's menu builder
lib/src/screens/                   the feature's screens and pages
lib/src/services/                  the feature's services
lib/src/widgets/
```

A feature has what it needs of these, and some add a folder of their own: the
system tray's `hosts/` (the platform providers) and the skins' `preview/`
(rendering the live preview). The app reaches a feature only through its
barrel: everything under `lib/src` is private to the package. There are no
`domain/` or `presentation/` folders, and no repository or use-case layer
between the Bloc and the API: the API is that layer.

**Strings.** A feature owns the strings only it shows: they live in
`lib/l10n/<name>_en.arb`, and `flutter gen-l10n`, run in the package directory,
writes the committed `lib/src/generated/<name>_localizations.dart` the barrel
exports. Strings the app or a core package shows too stay in `amped_l10n`'s
`app_en.arb`; a string two features both show is written into both ARBs. A new
language is an ARB per package — `amped_l10n`'s and every feature's — generated
the same way in each. Widgets below the app root read a feature's strings with
`<Name>Localizations.of(context)`; code without a context uses
`lookup<Name>Localizations(locale)`. Each widget that shows a feature's
strings wraps its subtree with `Localizations.override` and the feature's own
delegate, so its strings resolve wherever the feature is mounted; a sheet or
dialog brings its own override, because one does not reach into a route of
its own. The app's `Localizations` roots install only
`AppLocalizations.localizationsDelegates`.

`tool/ci/check_localizations.dart` keeps the catalogs honest: every key is read
somewhere in production code, and no `Text`, `tooltip:`, `semanticsLabel:` or
`hintText:` holds a literal with a letter in it. The language-neutral strings
(the app name, a website) and the two packages that have no catalog yet — the
wasabi skin and the visual studio — are listed in the tool, and both lists only
shrink.

## How a feature works

1. A user action in a screen adds an event to the feature's Bloc.
2. The Bloc emits a waiting state if the work takes time, then calls the API.
3. The API returns a `Result`. The Bloc emits a success or a failure state,
   and the screen rebuilds.

Bloc events and states use `dart_mappable` (`@MappableClass`), with only copy,
equality and `toString` generated. Short-lived UI state, such as scroll
position, focus and what is typed in a field, stays in the widget and is handed
to the Bloc when it matters. State that changes many times a second (the
playback position, the spectrum) never goes through a Bloc; see Services in
[architecture.md](architecture.md).

## Flow widgets

A feature that opens as a window or dialog has a flow widget
(`<name>_flow.dart`): the way into the feature, with no UI of its own. It
stands between the host and the feature's screens; some wire the feature
together and own the navigation between them, and some are thin, handing
what the host gives them to a single screen. The host owns the Bloc and
decides what closing the window means and how a web address in it opens.
`UpdatesFlow` (the update dialog), `FileInfoFlow`, `VisFlow` and
`StudioFlow` and `RadioFlow` are mounted by the specs registered in
`lib/src/app/dialog_specs.dart`; the search dialog's spec mounts
`SearchPlaylistDialog`, which mounts `PlaylistSearchFlow`.

A feature's barrel exports its flow, the contracts the app implements, the
APIs, blocs and services the shell constructs, the domain types the app
names, its menu builders and its settings spec factories. Screens and
widgets stay private to the package; the shells reach them only through the
barrel's wiring surface.

## Contracts

A feature that needs something only the app can do (open a window, start
another flow, read the player) declares a small contract in
`lib/src/contracts/` and the app layer implements it. Examples:
`NotificationsHost`, `VisSource`, `SkinsPreferencesHost`, `LibraryMenuActions`,
`TrayControllerHost`, `StationNames`. A contract holds what that feature uses
and no more.

A feature that would otherwise need two features joins them in the app layer,
never in either feature. The visualizer studio is an example: it joins
`amped_visualization` and `amped_vis_studio`, so it is `VisStudio` in the
application.

## Preferences

One setup serves the desktop dialog and the phone's Preferences screen. A
feature owns its preference **groups** (or, for a page with custom content,
its page), the app decides which pages each platform has and in what order,
and every option has one definition that both platforms render.

**The package.** `amped_preferences` is a core package: the features and the
app consume it, and it depends on no feature. It holds:

- the **contract**: a `PreferenceGroup` (id, title, icon, optional hint,
  ordered items) of `PreferenceItem`s, which are a `PreferenceToggle`, a
  `PreferenceChoice<T>`, a `PreferenceSegmented<T>` (buttons, or one pill with
  `pill: true`), a `PreferenceSlider` (a few labeled stops it snaps to) or a
  `PreferenceAction` or `PreferenceSwatches` (a row of colors); and
  `PreferencePlatform`
  (`desktop`, `mobile`) for a group that only means something on one of them.
  Items carry their labels as plain, already localized strings and the current
  value as a snapshot, together with its setter. They hold no listenables; a
  page stays live by rebuilding its groups inside a `ListenableBuilder` (or a
  `BlocBuilder`) on the settings it reads.
- the **page contract**: `PreferencesPage` (an open key, a name with a const
  instance per page) and `PreferencesPageSpec` (key, sidebar name, sidebar
  icon, builder).
- the **widgets**: `PreferencesPageHeader`, `PreferencesGroup` and
  `PrefsHeading`, which live in `amped_shared_ui` with the rest of the design
  and are exported from here; `PreferencesGroupsPage`, which renders a page from its
  groups; `PreferencesGroupView` for the desktop and
  `MobilePreferencesGroupView` for the phone.

`PreferenceChoice` keeps its label function and its setter private and offers
`nameOf`, `hintOf`, `iconFor` and `pick`, which take the value as `Object?`.
The renderers hold choices as `PreferenceChoice<Object?>`, and reading the
private members through that type would throw at runtime, because they are
contravariant in `T`.

**What a feature exposes.** A feature has a static builder that takes what it
shows as arguments plus its `AppLocalizations` — labels from the feature's own
catalog are looked up from that receiver by name — never the shell, and returns
the groups: `generalPreferences` (`amped_general_preferences`, reading
`AppearanceService`), `audioPreferences` and `videoPreferences`
(`amped_playback_preferences`, reading the narrow `PlaybackSettings` and
`VideoSettings` that `PlayerState` implements), `mediaLibraryPreferences`
(`amped_library_browser`, reading `LibraryViewSettings`) and
`trayPreferences` (`amped_system_tray`). It also exposes a top-level spec
factory — `generalPageSpec`, `audioPageSpec`, `videoPageSpec`, `mediaLibraryPageSpec`,
`notificationPreferencesPageSpec`, `studioPageSpec` (`amped_general_preferences`),
`libraryPreferencesPageSpec`,
`skinsOverviewPageSpec`, `skinsBrowserPageSpec` and `visPageSpec` — that
renders the page through `PreferencesGroupsPage` or its own content, so the
dialogs can register it. Pages with their own content (Skins and
its two children, Visualizers, Media Sources) keep a bespoke builder
but take the same header and styling. The Skins page shows the skin that is
on, not a list: a live preview with its author, version, comments and its
license and readme files, and for
a modern skin its options and color themes with an Apply button (the same
preview controller and `commitModernChanges` the Installed page uses). Picking
another skin stays on Installed.

**How the app composes it.**

- **Desktop.** `registerPreferencePages`
  (`lib/src/app/preferences_pages.dart`) registers each page's spec factory in
  the order of the tree, the most used first, and says which pages sit under
  which: General, Media Library with Media Sources and Downloads under it,
  Audio, Skins with Installed and Browser under it, Visualizers,
  Notifications, Video, Studio (not in a browser), and Optical Discs where
  discs can be read. General
  ends with the system tray's settings (`trayPreferences`) and the update
  settings from `amped_updates` (`updatePreferences`), which the app hands to
  `generalPageSpec`; a store's copy has no update settings. `PreferencesRegistry`
  holds them, `PreferencesSidebar` lists them and `PreferencesScreen` mounts
  the one chosen on its first visit. `PreferencesScreen` takes a
  `PreferencesNavigation` and a `PreferencesRegistry` and nothing else, so it
  does not know the shell.
- **Phone.** `lib/src/mobile/mobile_preferences_pages.dart` composes the
  phone's pages from the same builders: General, Media Library (a link to the
  Media Sources page first, and no videos group: a phone has no video library
  of its own), Audio, Downloads and Backup, in that order. There is no Video or
  Notifications page, and no tray settings: a phone has none of those
  subsystems. `MobilePreferencesPage` shows them as
  one flat list in a column no wider than `maxContentWidth`. Each page's
  section starts with its name in the list. One header, over the list, names
  the section at the top and is a button: tapping it opens a menu of the other
  pages to jump to. As the next section's name comes up, the header takes it
  in and pushes the old name out through the top (the header follows the
  headers' measured positions, moved by the scroll since). From 840 px wide
  the sidebar has Media Sources under Media Library, and that page holds the
  sources themselves (`MobileSourcesView`),
  and "Add source" picks the kind in a bottom sheet over the page; folding the
  device to the narrow layout while the sheet is open pushes the add-source
  page in its place, and unfolding while that page is open pops it and shows
  the sheet (`MobilePreferencesPage._folded`). The page keeps clear of the
  safe area at the sides, and the list scrolls under the bottom inset, ending
  clear of it. From 840 px wide it shows the desktop's `PreferencesScreen`
  with the phone's registry instead, in the same safe area.

**How it looks.** The system tray's groups are the reference, and
`PreferencesGroupView` renders every group that way. A page opens with a
`PreferencesPageHeader` whose icon and title are the page spec's own (icon
24, primary color, `titleMedium`). Each group is a section heading (icon 20,
`hintColor`, `titleSmall`) with its hint under it, then one card of flat rows,
with a divider between a choice and its neighbours. There is no box per
option. A choice is its label over its radios, each with a title and, where it
helps, a one-line explanation, the picked one tinted. A radio shows an icon
only when every one of its values has its own (the tray modes do; "Sort by"
does not), which `PreferenceChoice.hasOptionIcons` decides, so a choice never
shows a row of identical icons. A toggle is a compact checkbox row on the
desktop and a switch on the phone; a toggle that refines the one before it is
`indented`, and one that cannot be changed now has a null callback and shows
disabled. A page never uses a section-styled group in place of its header. A
page's contents are at most `maxPreferencesWidth` (800) wide and sit in the
middle of the space beside the sidebar, which `PreferencesLayout` enforces for
every page; the phone's list has its own narrower cap, `maxContentWidth`.

**Platform looks.** `PlatformLookPreview` wraps Preferences on both shells and
the About window, and sheets and messages ask `platformSheetLook`. Each picks a
`PlatformLook` from the platform: drawn glass on Apple systems, Material on
Android, Fluent on Windows and Yaru on Linux, each with its own font and icons
and the app's colors. A control with no `PlatformLookScope` above it is drawn
in Amped's own look, as in the studios and skinned windows. A debug build takes
another look from the `AMPED_LOOK` environment variable (`drawnGlass`,
`material`, `fluent`, `yaru`).

**Settings.** The keys are unchanged where a setting already existed.
`amped.auto_resume` (default on) is whether podcasts and audiobooks continue
where they were left without asking; `amped.video_auto_resume` (default on)
is the same for videos, so the shell's `_offerResume` picks by
`Playlist.isVideo`. A phone has no Video preferences page, so there videos
keep the video settings' defaults. When either is off, Amped asks before
continuing. The library's
sorting and filtering is one `LibraryViewSettings` object
(`amped.library_view`) shared by the Media Library window, the desktop page
and the phone's page, and each notifies the other through the shell's
`libraryPreferencesChanged`. Its `panelLooks` map keeps, per panel of the
library (`PanelKeys`: movies, shows, seasons, episodes, music artists and
albums, podcasts, and the audiobook authors, series and books), whether the
panel is a list, a list with a cover before each row or a grid of covers; a
panel not in the map is a list, and the podcast and audiobook panels follow
the older artwork switches (podcast artwork, book artwork) until chosen, the
music panels the music-artwork switch. Desktop only, since a phone has no
panels. `videoThumbnails` (default off) is a phone-only switch: a video
without a poster shows a frame read from the video itself, kept on disk so
each video is decoded once. Crossfade, the time-remaining display, keeping a
track's pitch when its speed changes and showing real (wall-clock) time
instead of the track's own seconds are `PlaybackSettings` on both platforms;
the real seconds are counted on the desktop's time displays alone. How
settings are stored and migrated is in [storage.md](storage.md).

**Adding a preference.** Add the setting to the narrow settings contract the
feature reads (and to `PlayerState` or the other implementer), add the item to
the feature's builder, and add its strings to the feature's ARB — or to
`amped_l10n`'s `app_en.arb` when the app or a core package shows them too (see
Strings above). Both platforms
pick it up, and no page is touched. Add a new page by minting a
`PreferencesPage` key, a `spec` and a registry entry in the app (desktop, and
the phone's list if it applies). The renderer tests in `amped_preferences`
check the shared look, and each feature tests its page's header against its
spec.

## Menus

A feature's menu is a static builder in its own package that takes what it
shows as arguments (`SkinsMenu`, `CastMenu`, `VisualizationMenu`,
`PlaylistMenu`, `LibraryMenu`). The application's `AmpedMenus` only wires them
together.

A feature cannot import the app or another feature, so entries it does not own
reach its menus through its contracts. The bookmark menus ask for
`BookmarkMenuActions`, which the app's `BookmarkActions` implements, and the
radio station menus take the app's bookmark entries as `NativeMenuItem`s.
`BookmarkActions` also exports and imports bookmark files, through the dialogs
each shell gives it, and binds imported bookmarks to their sources: both shells
call its `load()` once their sources are restored. `BookmarkSync`, registered
with the other services of both platforms, keeps position bookmarks the same on
the servers whose source `StoresBookmarks`. It runs when a source loads or is
refreshed (`LibrarySourceManager.onSourceLoaded`) and when one of its bookmarks
changes; what it does is decided by `reconcile`, which has no side effects.

In the Media Library, `SelectArea` (inside `SkinList` and `CoverGrid`) draws
the mouse's selection box and clears a panel's picks on a click on its empty
space; `Picks` applies both, found through `BoxPickerScope`. A track row is
itself dragged (to a playlist), so among tracks the box starts from empty
space.

The Media Library's item menu (`LibraryMenu.context`) offers Show or Hide
artwork. Raised in a panel with covers of its own (`LibraryView.onPanelMenu`
names it), the entry is about that panel alone, through
`LibraryMenuActions.setPanelArtwork`: hiding adds the panel to
`LibraryViewSettings.hiddenArtwork` and keeps its look in `panelLooks`, so
showing brings the same look back, or covers before the rows where it had
none. A grid of the covers layout turns into the list of names while hidden.
Raised in a track table of music, audiobooks or podcasts, the entry flips the
artwork switch of that kind, which the Media Library preferences also hold,
and the panels that followed the switch keep their look. The empty space of
each panel and table offers the same entry (`LibraryView.onPanelArtwork`), so
hidden artwork can be brought back where it was. The item menu offers Refresh to a track
of a server that is neither a podcast nor an audiobook (music, a movie, a
show), which reloads that source, as podcasts and books already had.

## Artist names

With Parse collaborators on, `ArtistNames` (`amped_library`) splits an artist
tag. `;`, `w/`, `feat`, `ft` and `featuring` always split. The other separators
may also be part of a name (`Above & Beyond`, `AC/DC`), so a run of parts that
is a known artist name stays whole.

`ArtistCheck` (`amped_library`) is what knows them. While the user has "Use an
online service to improve guest artist detection" on, the library view hands it the artist
tags it shows, and it asks MusicBrainz about each run that would split, one at
a time behind `MusicBrainzGate` (`amped_tags`), which CD and tag lookups go
through first. A name matches only when MusicBrainz has an artist with that
name or alias. `MediaLibrary.artistNames` consults `ArtistCheck.shared`, which
`DesktopServices` and `MobileServices` set; the phone's background refresh has
none. A failed request ends the run until new tags arrive or the app starts
again. No artist name is logged.

## Discs

`amped_disc` (core) knows which discs are in the drives: `DiscMonitor` lists
`InsertedDisc`s (macOS, Linux and Windows; `forPlatform()` is null on the
phones),
`AudioToc` is an audio CD's table of contents with its MusicBrainz disc ID,
and `DiscAudioReader` opens a track's samples. macOS reads the AIFF files the
system mounts. Linux and Windows talk to the drive through the `CdDrive`
interface (`LinuxCdDrive`: the cdrom `ioctl`s and one SCSI command;
`WindowsCdDrive`: `DeviceIoControl`), which `CdDriveMonitor` and
`CdDriveReader` use, so both are tested with fake drives. A drive that can give
CD-TEXT (`CdText`, parsed from its 18-byte packs) puts the album, artist and
track names on the `InsertedDisc`, and they name the disc when MusicBrainz does
not know it. It knows no feature, so the
feature for another kind of disc (a video DVD) reads the same list and takes
the discs that are its own.

Amped is registered as a handler for audio CDs. Linux: the desktop entry lists
`x-content/audio-cdda` (a desktop opens the disc with `%U`: `cdda://sr0/`, or a
`file:` address of the mount folder). Windows: the installer registers an
AutoPlay handler (`PlayCDAudioOnArrival`) that starts `amped.exe` with the
drive's root (`E:\`). macOS has no handler mechanism for a disc (the system's
disc setting only launches a program, with no path), so there the monitor's
polling is all. Whatever arrives goes through `FileActions.openPaths`, which asks
the shell (`openedDiscTracks`: a refresh of the monitor, then
`DiscMenus.tracksAt`) whether the path is a disc, which `InsertedDisc.isAt`
decides for a folder, a `file:` address, a drive letter or a device; an audio CD
then plays all its tracks.

`amped_audio_cd` turns an audio CD into a Media Library source without
touching the source manager: `AudioCdService` offers a
`LibrarySourceSection` (kind `discs`) with a `MediaLibrary` per disc, and the
shell adds it after the sections of `LibrarySourceManager`. Its tracks are
`amped-source://disc-<id>/<n>` locations, so the playlist, the tag cache and
the cover lookup treat them as any source track; the shell's
`SourceLocation.resolver` and `artworkResolver` ask the service first for the
ones it `owns`, and its `resolve` reads the track into a WAV file under the
temp folder (emptied when the disc leaves and at start). The file has the
track's full length from the first byte, and `resolve` returns once the first
half second is in it, so a track starts at once while the drive reads on (a
`.done` mark beside the file says it is whole; a track marked done plays from
its file without the disc). Where the disc is not read yet the file holds
silence, so a seek past the read part is silent until the read arrives; a read
error after the start ends the file there and is logged. A phone has no
monitor, so no service and no section. The rip window (`RipFlow`) starts with
the default folder of `RipSettings`, takes another from the app
(`chooseFolder`), and shows the personal-use notice, the quality in force, the
name template for this rip and where it puts each track (`RipApi.preview`).

Both places type the template in a `PreferenceTokenField` (`amped_preferences`),
which a `PreferenceText` item with a legend uses: a text field that marks the
tokens and treats each as one character, over a `PreferenceLegend` of chips
that add them. An empty field stands for the default template, which is filled
in as soon as the field is clicked, dragged over or given a chip.

`renderRipTemplate` turns a template into the folders and file name of one
track. The tokens are `RipToken`; `/` or `\` starts a folder; a token with no
value takes its brackets and separator with it; and every name is cleaned, so
nothing lands outside the destination. The format's extension is added when the
template does not end in it, and a number is added rather than overwriting a
file. When the rip goes into the Media Library, the folders the files went into
are added, or just the files when they sit in the destination itself.

`RipSettings` (kept in `KeyValueStore`) holds the file format (`RipFormat`: MP3,
FLAC or WAV), the MP3 quality (variable or constant bitrate, the quality or
the kbps; the page hides it for the lossless formats), the default folder, the
name template and whether the cover goes into the files; `opticalDiscsPageSpec` is the Optical Discs page of Preferences, with disc ripping as its one section (a pill for variable or constant, and a `PreferenceSlider` with labeled stops for the quality or the bitrate), which the app
registers only where there is a disc monitor. A rip reads the settings once,
when it starts. The encoder is LAME, built by `amped_lame`'s native-assets
hook from the pinned release (`hook/lame.json`) on macOS, Linux and Windows. FLAC and WAV are
written by `FlacEncoder` and `WavEncoder` in plain Dart (`lossless_encoders.dart`,
fixed predictors and Rice coding for FLAC; a test decodes the output with the
`flac` tool where it is installed); `encoderFor` picks the encoder; the
phones build nothing, and no CocoaPods plugin is involved.

While a disc is ripped the library shows it. `RipProgress` and `RipState`
carry the `RipStep` (ripping and encoding, or tagging); the shell follows the
`RipBloc` and hands each state to `AudioCdService.showRip`, which sets
`LibrarySource.work` on the disc (its row in the tree gets a label and a bar)
and fills `trackWork`, which `LibraryView.trackWork` passes to `RowWorkScope`
so each track's row shows its step and a bar (`SourceWork`). The marks go
`marksStay` after the rip ends, or at once when its window closes. When a rip
ends, `noticeFor` words a notification that the shell posts through
`NotificationsAnnounced` (done, stopped, or the folder failed).

`RipOptions` is how one rip is made. `RipSettings.options` gives them as the
preferences stand; the Rip Disc button (`RipButton`, which the library view
shows beside the search field through `LibraryView.searchTrailing`) opens its
arrow's menu seeded from them, and what is changed there is handed to
`AmpedShell.ripDisc(options:)` for that rip alone. The preferences are not
touched, and a change in them drops the one-off options.

What is known of a disc outlives the drive. `DiscMetadataStore`
(`SqliteDiscMetadataStore`, `discs.sqlite` beside `tags.sqlite`, opened late
by `LazyDiscMetadataStore`) keeps, by the disc ID, what a lookup found, its
cover, and `DiscEdits`, which the user typed. `AudioCdService` loads them
when a disc comes in and asks the network only if nothing was found yet;
`DiscEdits.applyTo` lays the edits over what was found, so a lookup never
undoes them. The menus are in `lib/src/app/disc_menus.dart`: on a disc, Rip,
Fetch metadata, Edit metadata and Discard my edits; on tracks of one disc
(`AudioCdService.selectionOf`), Rip and Edit for those tracks only
(`AudioDisc.limitedTo`). `DiscEditFlow` is the editor's window
(`AmpedDialog.editDisc`).

`LibraryMenu.sourceContext` is the menu of a server in the Media Library's
list of sources — a right click on the desktop, a long press on a phone: Refresh,
Edit and Remove, the same for every kind of server. The app answers its edit
and remove through `LibraryMenuActions`; the desktop confirms a removal in
the `removeSource` dialog, the phone in its own alert, both with the
question `removeConfirmation` gives. A server's Movies and TV shows have the
same menu, and its playlists have none. Only Plex, Jellyfin and the shares that
take video have videos (`RemoteSourceConfig.holdsVideos`).

`LibraryMenu.sectionContext` is the desktop's menu of a section's heading (a
right click): "Add source..." on Local, Videos, Remote, Podcasts and
Audiobooks. It opens Media Sources with only what feeds that section
(`sourceTypesFor`); for Local it asks what the folder holds.

**The empty space of a library view.** The Media Library's body wraps what it
lists in `EmptySpaceMenu`: a right-click (a long press by touch) where no row,
cover or heading takes it opens a menu with Refresh. A press on an item
reaches the item's own menu first. What Refresh reads anew is declared in
`refreshScope` (`amped_library_browser`): the source shown, or for a combined
source (All podcasts) the sources of the episodes listed, narrowed to the
podcasts picked. A saved playlist, a statistics list and a source the app's
`canRefresh` rejects (the desktop's local library) have no menu. A new kind of
view that has something to read again extends `refreshScope`.

**Checking for new episodes.** In a podcast view, Refresh from the empty space
(and pulling down, on a phone) goes to the shell's `onCheckEpisodes`, and Check
for new episodes in an episode's menu to the same
`LibrarySourceManager.checkForNewEpisodes`. A server that is
`ChecksForNewEpisodes` (Audiobookshelf) is asked to check its podcasts' feeds
and download the latest episodes, then the source is read anew. The empty space
of an episode list checks the podcasts picked, and that of the list of podcasts
checks all of them. A refused check, as for a user who is not an admin, is
passed over; an episode still downloading on the server shows at a later read.

**A source that can't be read.** `LibrarySourceManager` keeps an outage for
each thing it reads of a source: its tracks, a server's audiobooks and its
videos. A failure is retried after `retryAfter` (15 seconds), then every
`retryEvery` (30 seconds), until it is read, edited or removed; a login that is
missing or refused (`LibrarySource.needsLogin`) is not retried. These retries
are quiet: the library and the error change only once everything was read. The
user's own try, `retry` with the id of the source in the tree, shows tracks as
they come. The videos of a server are listed as unavailable only while its
music is; otherwise they are retried without a word. An app that lists no
videos (`localVideos` is null) never reads them; the phone hands the manager an
empty videos library, so it reads its servers' videos. A background refresh
that fails is only logged, and the tracks that were read stay; none is
started while the source is being read, and a quiet retry that fails after a
refresh got through changes nothing. `needsLogin` takes the id of a source in
the tree, as a server may refuse one of these and give another. A server that
goes quiet in the middle of an answer for `answerIdle` (`amped_media_source`)
counts as not answering, so clients read answers with `answerText`. `FailedSource`
(`amped_library_browser`) draws all of this for the desktop's skins and the
phone: `RainyCloud`, the reason, Retry (`LibraryView.onRetrySource`) and Fix
(`onFixSource`), or the sign-in button.

**A share's login at playback.** When a share refuses its saved login, the
player asks through `SourceLocation.shareSignIn`, which
`LibrarySourceManager.signInToShare` answers after a question in the app's one
sign-in dialog (`RemoteLoginQueue`). On a phone in the background the question
is put off (`RemoteLoginPostponed`, `ShareSignIn.later`): the player stops at
the entry, and `PostponedSignIn` (`lib/src/mobile`) keeps its location in the
settings and posts "Sign in to ... to keep playing" through
`PhoneNotificationsApi`. The notification carries nothing but that text. The
app's return to the front, by a tap on it or otherwise, or its next start,
takes the notification away and asks, with a message at the bottom while the
login is checked; signed in, the entry plays. Playing something else, or Stop
(`PlayerState.stopRequests`), gives the question up. So does a server that
can't be reached then: a message names the source, and Play asks again. Permission to notify is asked for when a
share is added; without it only the notification is missing. The plugin is also
registered on the desktops, which do not use it: on macOS `AppDelegate` takes
the notification center's delegate back from it.
