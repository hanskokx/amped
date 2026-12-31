# Amped

A music player for desktop and phone, built as a pub workspace: the app in
`lib/` and its parts as packages in `packages/<layer>/`. This glossary names the
concepts the code and docs share; the rules around them live in
[docs/architecture.md](docs/architecture.md).

## Language

### Structure

**Layer**:
One of the three tiers — core, feature, app — that decide what may depend on
what. The rules are checked by `tool/ci/check_dependencies.dart`, not by habit.

**Core package**:
A package in `packages/core/` that everything else is built from: shared
machinery, contracts and adapters. It depends only on other core packages.

**Feature**:
A package in `packages/feature/` that owns one area of the app the user
reaches, such as skins, updates or the system tray. It depends only on core
packages, never on another feature.

**Application**:
The app itself in `lib/`: the shells, windows, dialogs, navigation and
`main()`. It builds on everything, and nothing depends on it.

**Idle picture**:
The television a video window or a skin's video area shows while there is no
picture to show: nothing plays, or what plays is only sound.

**Flow widget**:
The way into a feature that opens as a window or dialog: a widget with no UI
of its own that stands between the host and the feature's screens. Some wire
the feature together and own the navigation between its screens; some are
thin, handing what the host gives them to a single screen. A feature's barrel
exports its flow, the contracts the app implements, the APIs, blocs and
services the shell constructs, and the settings spec factories; screens and
widgets stay private to the package.

### Building blocks

**Service**:
A singleton that holds information several features care about: values,
changes to notify about, or work that belongs to no single feature. It holds
no feature's logic.

**Injector**:
The project-wide dependency container, reached as
`Injector.instance` from `amped_core`. Pieces are handed their dependencies rather than building them,
so tests swap implementations without touching the piece.

**Composition root**:
A place that may look up globals, the injector and the platform, to resolve
values and hand them down, such as `main()`. The
[rulebook](docs/architecture.md#no-side-effects-dependencies-are-passed-in)
lists them.

**Contract**:
A small interface a feature declares and the app layer implements, for what
only the app can do: open a window, start another flow, read the player. A
contract holds what that feature uses and no more.

**Host**:
The app-side or platform-side provider that implements a contract. The
feature names what it uses; the shell or a platform host does the rest.

**Feature strings**:
The words only one feature shows. They live in that feature's ARB
(`lib/l10n/`) and are generated with the package. What the app or a core
package shows too stays in `amped_l10n`; what two features share is written
into both.

### Errors

**Store copy**:
A copy of the app installed by Google Play, the App Store, the Mac App Store
or the Microsoft Store. It has no Buy Me a Coffee button and no updater, as its
store updates it. A phone that can't say where its copy came
from counts it as a store copy.

**Home widget**:
A small view of Amped on the system's home screen, apart from the app's windows:
album art, playback controls or a player, on Android (`amped_home_widget`). Not
a Flutter widget.

**Snapshot** (of the home widgets):
What the app last told its home widgets (`HomeWidgetSnapshot`): the track, the
pictures (and the skin's window frame in the Skin style) and the colors, saved where the system can read it while the app is
closed.

**Inserted disc**:
A disc the system has mounted in a drive (`InsertedDisc`, `amped_disc`): where
it is mounted, what the volume is called and, for an audio CD, its table of
contents. `DiscMonitor` lists them and tells when that changes. Every kind of
disc is found this way, so a feature for another kind (a video DVD) reads the
same list and takes the discs that are its own.

**Known artist name**:
A name MusicBrainz has an artist by, which splitting collaborators therefore
keeps whole, as in `Above & Beyond` (`ArtistCheck`).

**Disc ID**:
The MusicBrainz name of an audio CD, worked out from its table of contents
(`AudioToc.musicBrainzDiscId`). It finds the album, its tracks and its cover.

**Audio CD source**:
An inserted audio CD shown as a source in the Media Library's "Discs" section
(`AudioCdService`). Its tracks are `amped-source://disc-<id>/<track>`
locations, read from the disc into a WAV file the first time they play; they
start playing while the file is still being filled.

**Disc edits**:
The album, artist, year and track names the user typed for a disc
(`DiscEdits`). They are kept by disc ID with what a lookup found
(`DiscMetadataStore`), and win over it, so a disc is known again when it is
put back.

**Source work**:
What is being done to a library source or one of its tracks, with its label
and how far it is (`SourceWork`): a disc being ripped shows it on its row in
the sources tree and on each track.

**Rip**:
Copying an audio CD to tagged MP3, FLAC or WAV files in a folder the user picks (`RipApi`,
`RipBloc`), at the quality in `RipSettings`. For discs the user owns, for
their own use. The options of one rip (`RipOptions`) start as the settings and
can be changed for that rip from the Rip Disc button, and the name template in
the rip window.

**Name template**:
The text, such as `{artist}/{album}/{track} - {title}`, that names the folders
and files of a rip (`renderRipTemplate`). Each `{…}` in it is a token
(`RipToken`).

**Result**:
What anything that can fail returns — success or a typed failure, as a value.
Exceptions end at the boundary that meets them. That is the target for
converted code; API calls do so today.

**AppError**:
Why an API call failed, as a value: the server could not be reached, refused
the sign-in, or did not have what was asked for. An API that needs more
declares its own sealed error type.

**Recovery copy**:
The playlist's unsaved changes, which the desktop app keeps on disk while it
runs (`PlaylistRecovery`), so that they can be offered back after a run that
ended without saving, such as a crash.

**Server playlist**:
A playlist that a source's server keeps (`HasMusicPlaylists`), as opposed to
a saved playlist, which is the app's own. It is listed when the app starts, and
its tracks are read when it is opened. Tracks of the same server can be dragged
onto it, which adds them on the server; nothing else changes it. Saving a copy
makes a saved playlist of it. A smart playlist takes no tracks, and one that no
track matches is not listed.

**Source**:
A place the library gets music from: a remote server service (Plex, Jellyfin,
Subsonic/Navidrome, SoundCloud, Audiobookshelf, podcasts) or the files on a
device.
_Avoid_: remote, server — as a name for the thing itself.
A source in the Media Library's list has a menu — Refresh, Edit, Remove —
on a right click or a long press. On the desktop, a right click on a heading of
the list offers to add a source to it.

**Folder kind**:
What a watched folder or a share source is said to hold (`FolderKind`): music,
movies, TV shows, videos, audiobooks, podcasts, or mixed (music and videos, the
default). It decides
which files are taken from the folder and where the Media Library lists them.
For books, podcasts, movies and shows, what a file's tags don't say comes from
its name and folders. The deepest watched folder a file is in decides.

**Share source**:
A Source that is one folder on a Samba or WebDAV share (`ShareSource`), added
step by step, each step tested before the next (`ShareProbe`). Its tags are not
read: names come from its files and folders, and music takes its artist and
album from the two folders above a file. It is neither watched nor
downloadable.

**Postponed sign-in**:
The question for a share source's login, put off because a phone's app was in
the background when playback needed it (`PostponedSignIn`). A notification
says so, and it is asked when the app is next in front.

**Unavailable source**:
A Source that could not be read for any reason but its login, such as a server
on another network. The library shows a rainy cloud, the reason and a Retry
button in its place, and it is tried again by itself. A source whose login was
refused is not unavailable: it asks to be signed in again and is not retried.

**Audiobook** (in File Info):
A file that is shown as part of a book rather than as a song: an M4B, one whose
genre or media type says so, one with an Audiobookshelf `metadata.json` beside
it, or any file in a watched folder of audiobooks. The `metadata.json` is
believed before the file's tags.

**Video** (in File Info):
A file of a video type that has a picture (an MP4 with only sound is not one).
It is shown with what the `.nfo` beside it says, as Kodi and Jellyfin write
them, else with its MP4 tags.

**Video folder**:
On iPhone and iPad, a folder of videos the user picked with the system's folder
picker, listed in the Media Library's Videos section. Its videos are played
where they are. On Android, folders of videos are watched folders whose kind is
Videos, listed in the same section.

**Refresh scope**:
The sources a Refresh from the empty space of a Media Library view reads anew:
the source shown, or the sources of the episodes a combined source lists. A
view with none shows no menu. In a podcast view a server is first asked to check
its podcasts' feeds for new episodes.

**Podcast subscriber**:
A Source whose server can subscribe to a podcast on the user's behalf —
Audiobookshelf, for now. Adding a podcast with one connected asks whether
the subscription goes to this device or to the server.

**Podcast discovery**:
What the Media Library does to find and add podcasts: the matches of a
search the library itself has no answer to, listed in the library's place
with each show's cover and facts, a details pane beside them that reads the
show's feed, and the plus button beside the field that opens the Add podcast
dialog.
Discovery is only where podcasts are browsed: a music, video or radio
section has no plus button and no podcast search. A search leaves out a
podcast the device is already subscribed to. Subscribing from either asks
where it goes, as a Podcast subscriber asks.

**Subscription**:
A podcast kept on this device: a Source of its own, with one feed. Unsubscribe
removes it, with its downloaded episodes. A server's podcasts are not
subscriptions of this device: unsubscribing one removes it from the server for
everyone who uses it, and keeps its files and this device's downloads unless
the user says otherwise.

**Server message**:
The reason a server gave for refusing a request, shown to the user unchanged.
The client says what it knows only when there is none.

### Playback

**Part** (of the player):
A class that does one job of the player, such as the volume or the order of the
tracks. `PlayerState` is handed all of them (`PlayerParts`) and forwards to
them.

**Download**:
An offline copy of a track from a Source, stored on this machine. Playback uses
the copy when one exists, and falls back to it when the stream fails. A
download that is playing is not removed until it is no longer playing.

**Cast dimming**:
What an iPhone or iPad shows while a cast keeps its screen on and nobody
touches it: the cover, title and artist on black, at very low brightness,
until a tap.

**Fallback cover**:
The Amped picture sent to a cast device, or through Now Playing to an AirPlay
receiver, for what has no cover of its own.

**AirPlay**:
Apple's way of playing on other speakers and screens. An iPhone or iPad routes
the app's sound to one itself; Amped only opens the system's list of them.

**FCast**:
An open casting protocol by FUTO, an alternative to Chromecast: FlatBuffer
messages over a TLS 1.3 channel, devices found by mDNS. `dart_cast` implements
it; a cast device speaks either protocol.

**Cast device kind**:
What a cast device is, as far as it says, which picks its icon in the cast
list (`CastDeviceKind`): a TV, a speaker or a group of them for a Chromecast,
and a receiver for FCast, which does not say.

**Real time** (of a track):
The real (wall-clock) seconds the track has taken at the playback speed,
counted from the file position over the speed. The time displays count real
seconds instead of the track's own when the actual-time setting is on; at
normal speed the two are the same.

### Backups

**Backup**:
One `.ampcfg` file holding a setup: settings, the library's and playlists'
records, and the skins, presets and fonts the user added. It holds no passwords
and no media.

**Restore**:
Replacing the current setup with a backup's. It is staged, then applied at the
next start.

### Bookmarks

**Bookmark**:
Something the user keeps to get back to (`Bookmark`, `Bookmarks`). An _item
bookmark_ is of the whole item, one per location; a _position bookmark_ is of a
spot in it, one per second of it. It may carry a note, and it keeps no user name
or password in its location. The Media Library lists a section's bookmarks in
its Bookmarks row, and an item that has any lists them in its own menu.
Radio favorites, ratings, saved playlists and resume are not bookmarks.

**Bookmark folder**:
A named group of the bookmarks of one kind (music, videos, podcasts, audiobooks
or radio). A bookmark is in one folder of its kind or in none; deleting a folder
keeps its bookmarks. Folders do not nest.

**Bookmark file**:
The JSON file that bookmarks are exported to and imported from
(`BookmarkFile`): all of them, one section's or one folder's, without a user
name, password or token, but for a token in a URL's path, which cannot be
recognized. Importing adds what is not there yet and changes nothing that is.

**Bookmark origin**:
The type and server address of the source a bookmark is of, without a login
(`BookmarkSourceRef.origin`). A bookmark file carries it so that another device
finds its own source for the item. An imported bookmark keeps it while there is
no such source, and is rebound, moved to the source, once there is one. It
also waits while only a secret in their addresses tells several such sources
apart.

**Bookmark sync**:
Keeping the position bookmarks of a Source the same here and on its server, in
both directions and removals included (`BookmarkSync`, `reconcile`): books of
Audiobookshelf, songs of Subsonic. A _linked_ bookmark is one that both have,
known by the server's key for it (`Bookmark.remoteKey`) and only to the server
and user it was synced with (`Bookmark.remoteOwner`). A _held_ one stays on
this device: it is not sent, nor removed for want of it on the server.

**Bookmark removal**:
The record that a linked bookmark was removed here (`BookmarkRemoval`), kept
until it is removed on the server too.

### Skins

**Platform look** (`PlatformLook`):
The design library and font the controls are drawn with, chosen by the
platform. `amped_platform_ui` draws them; the colors stay the theme's. The
skinned windows keep the app's own look.

**Radio explorer**:
The window, in the `amped_radio` feature, that browses and searches an
internet radio directory and plays a station or keeps it as a favorite. It asks
the Radio Browser directory, which is open and needs no key.

**Radio section**:
The Media Library's section of internet radio, of two sources: Browse, which
shows the directory, and Favorites, which lists the stations the user kept. Both
are pages (`LibrarySource.page`) of the app's `RadioLibraryPage`, drawn by the
library's `StationPage`, and share the one `RadioBloc` with the radio explorer
window. A stream in the playlist, whichever way it was added, can be kept from
its menu.

**Skin**:
The app's look, worn from a file. Three families: classic bitmap skins
(`.wsz`), Audacious and Bamp skins (`.zip` and tarballs), and modern Wasabi
skins (`.wal`).

**Skin bundle**:
An archive holding several skin archives, such as one skin in several colors.
Adding one installs them all and shows a picker to choose which is worn. The app
calls it a skin pack on screen.

**Skin browser**:
The online skins: the Internet Archive's collections of classic and of modern
skins, and gnome-look.org's Audacious skins. On a computer all of them are
listed with the three kinds taking turns, and a filter narrows the list and its
search to one kind; phones and tablets list classic skins only. A source that
does not answer, or lists nothing, is left out of the list, the filter and the
credit until it answers again. A skin can be reported broken: a bug report with the page it came
from and the log.

**Station names**:
The name a radio stream in the playlist takes in place of its stream
address. The `amped_playlist` feature declares the `StationNames` contract;
the app implements it over the Radio Browser directory, and over a station
the app's radio already knows. A stream the directory knows nothing about
keeps showing its address.

**Wasabi**:
The modern skin format (`.wal`), with its own options and color themes.

**Share link**:
A link to the website's visualizer studio that carries a whole preset and its
settings (`ShareLink`), in the query of `/s`. The website's preview server
reads it to give the link its own card, with a picture it draws, and stores
nothing. A link too long for that carries the preset in its fragment instead,
which no server sees. It is handed to the app's studio where that answers.

**Skin studio**:
The desktop window, opened from Skins > Skin Studio..., Window > Studio or a
button on the Skins pages of Preferences, where a skin project is
edited: its files in tabs beside a code editor for Maki scripts, with problems
from the compiler, completion and a reference of the language
(`amped_skin_studio`; the app's `SkinStudio` opens and saves its projects).

**Window art** (skin studio):
What is drawn across a classic skin's main window, equalizer and playlist
stacked as one picture (Edit windows together), which a classic skin with no
file open starts on. It is cut into the bitmaps as
a layer on top of each, so their own pictures stay beneath. A window can be
switched off whole. One that is on gives its background the art; every other
**sprite** of it can be switched off, and one drawn in several places, such as
the equalizer's slider tracks, starts off.

**Code editor**:
What both studios edit code with (`CodeEditor` in `amped_code_editor`): line
numbers, folding, find and replace, completion, the colors of each language,
the keys of Visual Studio Code, several carets and block selection.

**Start page** (skin studio):
What the studio's window shows while no skin is open: the ways to start a skin
beside the recent ones.

**Command palette** (skin studio):
The floating field, opened with Ctrl or Cmd+P or Ctrl or Cmd+Shift+P, that
runs one of the studio's commands by name.

**Menu bar** (skin studio):
The studio's File to Help menus: in the system menu bar on macOS, in the window
elsewhere.

**Studio command**:
One thing the studio can do (`StudioCommandId`), with one name and key wherever
it is offered: the menu bar, the keyboard and the command palette.

**Export state**:
Whether a skin project has been exported as it is now: never, changed since, or
current (`ExportState`).

**Studio guide**:
The reference a studio shows while its user works (`StudioGuide`): topics to
search and pick from, and the article of the one picked.

**Guide** (skin studio):
One how-to of the studio guide: a Markdown file under the studio's
`assets/guides/<language>/`, listed by `guideIds`.

**Design widgets**:
The app's one design (`amped_shared_ui`, `design.dart`): `StudioTheme`,
buttons and tool buttons, menus, fields, panels, icons, the dialog box, the
split bar and pane, document tabs and the tab strip, the panel header, a
Markdown view, the studio guide and the Preferences widgets. They hold no text
of their own; whoever mounts one passes its labels in.

**Palette** (`AmpedPalette`):
The design's colors, carried by the Material theme. There is a dark and a light
one, each in the hue of the tint.

**Tint** (`AmpedTint`):
The hue of the theme's accent and surfaces. It comes from one of three places
(`TintSource`): **Match the skin**, the current skin's color; **Match the
system**, the accent color in the system's settings, not offered on iOS (on
KDE and COSMIC, Preferences also takes the desktop's own colors); or
**Choose my own**, a preset color or a custom one.

**Dock** (skin studio):
The one panel at the right of the window, picked by the icons at its edge:
reference, outline, debugger or cursors.

**Panel** (skin studio drawing editor):
A titled box docked beside the picture or floating over it: color, layers,
preview or window view. Panels can share one box as tabs.

**Foreground and background color** (skin studio):
The color the tools draw with, and the one behind it that erasing an opaque
picture leaves.

**Selection** (skin studio):
The pixels picked on a picture, of any shape, each as far as its **coverage**
says, which drawing is held to and Copy and Delete act on. A **feathered**
selection fades out at its edge.

**Layer group** (skin studio):
Layers next to each other that are hidden, faded and masked together. A group
can be inside another.

**Layer mask** (skin studio):
Grays on a layer or group that hide it where they are dark, without changing
its pixels.

**Layer style** (skin studio):
Effects, such as a drop shadow or a stroke, drawn from what a layer covers
without changing its pixels.

**Clipping mask** (skin studio):
A layer showing only where the one it is clipped to does.

**Path** (skin studio):
Lines and curves drawn with the pen, made of points and their **handles**, not
of pixels. The **work path** is the one that is no mask.

**Vector mask** (skin studio):
A path on a layer or group that hides what is outside it.

**Shape layer** (skin studio):
A layer drawn from a shape or gradient (its **art**) that can still be changed.

**Flyout** (skin studio):
The small menu of a tool group's other tools, opened by holding its button.

**Swatch** (skin studio):
A color kept to pick again. **My swatches** are the ones the person keeps,
beside the colors of the picture shown and those used lately.

**Console** (skin studio):
The tab of the bottom panel that lists what the studio reports as it works:
compile results and the preview starting and stopping, later the debugger's
output. It keeps the last 500 lines and has a Clear button
(`SkinStudioController.log`). It can also have a tab.

**Preview tab** (skin studio):
The one tab, in italics, that a file tapped in the tree opens in and the next
one takes over (`SkinStudioController.browse`).

**Preview pane** (skin studio):
The tab that draws the skin without playing it (`PreviewPanel`). It is not the
preview that puts the skin on in the player.

**Debug info**:
The line table and names a compiler run can write beside a `.maki` binary
(`MakiDebugInfo`, from `analyzeMaki(debugInfo: true)`): where each statement
is in the source, which function holds each code offset, and what the
variables are called. It is a separate file, so the binary other players read
does not change.

**Maki debugger**:
What stops a script in the VM (`MakiDebugger` and its UI-facing
`MakiDebugController` in `amped_wasabi`): breakpoints by file and line,
stepping, the call stack, variables and a watch of a variable name. A stop
suspends the handler instead of blocking, because the VM is synchronous.

**Skin project**:
A skin being made in the skin studio: its kind, its name and its files, held in
memory (`SkinProject` in `amped_skin_project`). It is opened from a `.wsz` or
`.wal` archive or from a folder, checked, and packed again; it is not the
installed skin.

**Starter skin**:
What New makes in the skin studio: for a modern skin a `skin.xml` with its
name, for a classic skin every bitmap the player draws, painted by the studio,
and the playlist and visualizer colors (`SkinProject.blank`).

**Skin issue**:
A problem the check before export finds in a skin project (`SkinIssue`, from
`SkinProject.validate()`): an error, which blocks export, or a warning, which
does not.

**Cursor frame**:
One picture of a cursor, in one or more sizes, each with a hotspot (`CursorFrame`
in `amped_cursor`). A `.cur` file is one frame; an animated `.ani` cursor is a
list of frames and the steps that play them, each step with its time in
jiffies.

**Jiffy**:
A sixtieth of a second, the unit of time in `.ani` cursor files.

**Skin kind**:
Whether a skin project is `classic` (a set of bitmaps) or `modern` (XML with
scripts). The studio edits one kind at a time; a conversion makes a new
project of the other kind (see **Classic eligibility**).

**Drawing editor**:
The **Skin studio**'s editor for a `.bmp` or `.png` (`BitmapEditor` over a
`BitmapDocument`): pixels drawn on at a whole-number zoom, with undo.

**Cursor editor**:
The **Skin studio**'s editor for a `.cur` or `.ani` (`CursorEditor` over a
`CursorDocument`): the picture, its **Hotspot**, and the frames of an animated
one.

**Window view** (skin studio):
A classic bitmap's windows as the player lays them out (`ClassicWindowView`),
shown in a panel; a click on a part opens its bitmap.

**Hotspot**:
The pixel of a cursor picture that is the pointer's position.

**Studio project**:
The `.ampskin` file the **Skin studio** saves (`SkinStudioFile`): the skin's
files, the **layers** of its pictures, and what was open. A skin is what is
exported from it.

**Layer**:
One of the pictures laid over each other to make a bitmap in a **Studio
project**, the bottom one first.

**Debug session**:
The **Skin studio**'s hold on the scripts of the skin being previewed
(`SkinDebugSession`): breakpoints, watches and the one stopped handler.

**Sprite**:
A named rectangle on a classic bitmap (`ClassicSprite` in `amped_skin_project`):
the picture of one button state, one digit or one frame piece. The tables are
plain data, shared by the converters and, later, the graphics editor.

**Part map** (skin studio):
The named boxes over a bitmap in the drawing editor: its sprites, and the
places the player draws over it.

**Guide line** (skin studio):
A line dragged out of a ruler of the drawing editor, to line up what is drawn.
Not a **Guide**, which is a how-to.

**Classic eligibility**:
Whether a modern skin is a pure re-skin of the classic windows
(`SkinProject.classicEligibility()`): the main window and optionally the
equalizer and the playlist frame, each at the classic size with one layout,
only the elements and sprites the classic window has, and no script. Only an
eligible skin converts to classic (`toClassic()`); any other is refused with a
list of blockers, each a code and a file, never approximated.

**Conversion report**:
What a conversion kept, dropped and generated (`ConversionReport`), as codes
and paths for the studio to word.

**makils**:
The Maki language server (`packages/core/amped_maki/bin/makils.dart`): the
language service, the compiler's diagnostics and the formatter behind the
Language Server Protocol on standard input and output, so any editor that
speaks it can edit `.m` scripts.

**Skin schema**:
`packages/core/amped_wasabi/schema/wasabi-skin.xsd`, an XML Schema for modern
skin files that `tool/gen_skin_schema.dart` generates from the skin loader's
source. It names the elements and attributes the loader understands, so an
editor can complete them and flag an element Amped does not know.

**Command bar**:
The strip of buttons at the bottom of the Media Library window — Add media,
Enqueue, Play. A modern skin's component holder can hide it by setting
`noshowcmdbar="1"`, the skin drawing its own; words that name a command bar
button then point at the menu instead.

### Settings

**Preference group**:
A titled section of settings: an ordered list of items under a heading, with
an optional hint. One definition serves the desktop dialog and the phone's
screen.

**Preference item**:
One option in a group: a toggle, a choice or an action, with its label and
its current value.

**Preference page**:
A named set of groups: one entry in the desktop Preferences sidebar, one
section of the phone's list.

**Setting**:
A value the app remembers between runs, kept in the settings store under a
key such as `amped.auto_resume`. The preferences UI reads and writes
settings; the word "setting" is for the stored value.

**Settings migration**:
A versioned step that upgrades saved settings between releases, owned by the
feature that owns the setting. A released step's version is never changed or
reused.

**Panel look**:
How one panel of the Media Library shows what it lists: a plain list, a list
with a cover before each row, or a grid of covers in place of the list. Each
panel (movies, shows, seasons, episodes, the music artists and albums, the
podcast list, and the audiobook authors, series and books) has its own, kept
in the library's settings and chosen in Preferences, so a show panel can be
covers while the season panel stays a list.

**Video thumbnail**:
A frame read from a video itself, shown as the video's cover when it has no
poster. A phone reads one from the video and keeps it on disk; the library's
`videoThumbnails` setting, in the View sheet, says whether videos without a
poster show them.

### The app

**Shell**:
The object that holds a platform's app together: `AmpedShell` on desktop,
`MobileShell` on phone. It constructs and wires the pieces, and implements the
contracts they need.

**Destination**:
A place the app can take the user to from any flow — the preferences, about,
skins, media sources — a native window on desktop, a page on phone.

### Framework

**Arcane**:
The framework Amped is built on (`arcane_framework`): the `ArcaneApp` and
`ArcaneService` types, `Result`, and `Arcane.log`.

### Debt

**Known violations**:
The dependency-rule breaks already in the code, listed in
`tool/ci/check_dependencies.dart`. The list only shrinks.

**Converted**:
Said of a package brought up to the
[code rules](docs/architecture.md#code-rules) and listed in `converted` in
`tool/ci/check_code_rules.dart`. The list only grows.
