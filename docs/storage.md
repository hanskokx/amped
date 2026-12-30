# Storage and settings

## The stores

Settings go through `KeyValueStore` and credentials through `SecureStore`
(`amped_storage`), both registered in the injector, so tests use the in-memory
fakes. `SecureStore` returns a `Result`: a store that is locked or missing is an
error, not a secret that was never saved, so what is there is not written over
with less. Neither its errors nor its log lines quote what the system said, which
can hold a secret. A source that can't read or save its login says
`SourceProblem.passwordStoreUnavailable`. Code reaches stored values only through
these two: the settings plugin and the secure storage plugin stay behind them.

On Linux `SystemSecureStore` keeps each secret as base64. The plugin puts them
all in one JSON text, and GNOME Keyring loses a secret with a backslash in it
when its keyring has no password.

## The playlist

`PlaylistPersistence` keeps the playlist in the app's folder, as `Amped.m3u8` on
the desktop and `Amped.pls` on a phone, with its current entry in
`amped.pl_position`. The desktop writes them when it quits and before a backup,
a phone a second after each change. The position is not written before the list
is restored, unless the playlist changed. A saved list that can't be read is
renamed to `Amped.unreadable.m3u8` (or `.pls`; `-2` and so on when there is one)
before another is written in its place. Once the list is written, a save of the
playlist to another file that is still under way gets 5 seconds to end, so that
one to a network share that is gone can't hold up a quit.

On the desktop `PlaylistRecovery` also keeps a copy of changes that are not
saved yet, `Amped.recovery.m3u8`, with its current entry in
`amped.pl_recovery_position`. It is written 5 seconds after the first change
that is not in it, and deleted once the list is saved. One that is there at a
start is from a run that ended without saving, such as a crash, and Amped asks
whether to recover it:

- **Recover** loads it in place of the playlist. It goes with the next save, or
  at once when there is nothing to save. One that can't be read is renamed to
  `Amped.recovery.unreadable.m3u8`, and the playlist stays as it is.
- **Discard** deletes it.
- Closing the window answers neither. The copy then outlives the next quit and
  is offered again, and that run's own changes are not copied.

## The player's settings

`EqualizerControl` and `PlaybackOptions` keep their own settings, and
`WindowLayoutStore` which windows are open, shaded and on top, the scale they
are drawn at and whether the time shown is what remains. They save as soon as a
setting changes, through `SettingSaver`: a setting that can't be saved is logged
and holds until the app ends. A phone reads the window layout with
`readHandheld`, which leaves out what only a desktop has, as the settings may be
a desktop's, restored from a backup.

Where the desktop's windows are, how large the resizable ones are and the main
window's own scale do not go through `SettingSaver`. `WindowState.save` writes
them, the sizes with `WindowLayoutStore.saveSize`, which returns a `Result`.

## Artist names asked about

The library database (the tag cache's) keeps what MusicBrainz said of each name
in `artist_names` (`ArtistNameStore`), and keeps it when the tag schema
changes. A name that was an artist's is kept for good; one that was not is
asked again after 180 days. A backup leaves it out.

## The studios' look

`StudioSettings` (`amped_theme`) keeps the studios' brightness, the code
editor's theme for each brightness and its font (`EditorFont`, as JSON in
`amped.studio.font`) under `amped.studio.*`. Loaded font files are copied into
`studio_fonts` in the app's support folder (`FontStore`), not into the
settings, and registered again at each start. An imported theme is
kept as the file's own text in `amped.studio.themes`, and read again from it.
The studios read them from `StudioSettings.shared`, which the app sets except
in a browser, where they keep Amped's own look.

## A phone's videos

`VideoFolders` keeps its folders in `amped.video_folders`, each as the system's
name for it and its own name. Android remembers the access to a picked folder or
video itself. iOS needs a bookmark for each, which the device plugin keeps in
the app's defaults (`amped.video_folder_bookmarks`, `amped.picked_videos`) and
opens again on each launch. `ios/Runner/PrivacyInfo.xcprivacy` declares that
use of the defaults, and the reading of file dates that clears old staged copies,
as the App Store asks.

## The log files

The logs are in `amped/logs` in the support folder, and on a phone in a `logs`
folder of their own. `LogFile` (`amped_logging`) deletes every file there that
is not one of its own, so nothing else is kept in it. A backup leaves the logs
out. [errors-and-logging.md](errors-and-logging.md#where-events-go) says what
is written there.

## Settings migrations

When a release changes how a setting is kept (a key renamed, a value reshaped,
a key dropped), the feature that owns the setting says so in a
`SettingsMigrations`:

- It has an `id` and a list of `SettingsMigration` steps, each with a
  `version` (1, 2, 3, without gaps), a `name` for the log and a
  `run(KeyValueStore)`. Versions belong to the feature; two features never
  share a numbering.
- Each entry point passes the features' migrations to
  `AppInjector.init(migrations: ...)`. The phone app lists its own in
  `mobileSettingsMigrations`. The list cannot live in `AppInjector`, because
  `app` would import `mobile`.
- The migrator saves the version a feature has reached after every step, in
  `amped.settings_version.<id>`. A step that throws stops that feature, is
  logged and is tried again at the next start; the app still starts.
- A first start runs no steps and saves the latest versions. Settings saved by
  a newer release are left alone.
- A step must be safe to run twice and on settings that never had the old
  shape.
- Never change or reuse the version of a released step. Add a new one.
- The system's background refresh opens its own store and does not run the
  migrator. A step that changes a key it reads (`amped.library_sources`,
  `amped.library_refreshed`) must be added there as well.

## Backup and restore

`amped_backup` saves the whole setup to one `.ampcfg` file, a zip of JSON
documents and the user's own files; `docs/schemas/` describes the documents of
each format. `backupParts` in `lib/src/app/backup_parts.dart` says what a backup
carries. Credentials never go in, nor do media, downloads or caches.

Skins go as the user chooses on the page: all of them, which a restore puts in
place of the ones there; only the one that is on, which is added to them; or
none. When the skin a backup has on won't be available where it is restored
(left out, or a modern one on a phone), the chosen skin there stays.

A restore is staged while Amped runs, with a safety backup of the setup beside
it, and applied at the next start by the one running copy, before anything
reads a setting or opens a database. A part that fails puts the previous setup
back.

- **A new setting** is listed in `setting_scopes.dart`: portable, same platform
  only, or never. A test fails until it is, and an unlisted key in a backup is
  ignored.
- **A new settings migration step** raises its feature's number in
  `knownSettingsVersions`. A backup with a later step than Amped knows is
  refused.
- **A change to the file's layout** raises `backupFormatVersion`, adds a step to
  `formatUpgrades` and a schema, and keeps a sample of the new format in
  `test/fixtures/backup/`. A released sample is never written again.
