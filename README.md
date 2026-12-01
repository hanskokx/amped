# Amped

Crank it up.

Amped is a desktop music player written in Flutter, for macOS, Windows and Linux. It plays from files, streams and network shares, and from Plex, Jellyfin, Subsonic/Navidrome, SoundCloud, Audiobookshelf and podcasts; and it wears skins: classic bitmap skins, Audacious and Bamp skins, and modern (Wasabi) skins.

## Building

Most of Amped's parts (the skin engines, the media sources, window docking, logging, ...) are packages in [`packages/`](packages).

```shell
flutter pub get
flutter run -d macos   # or windows, linux
```

`assets/skins` holds the skins that ship with the app.

## Phones and tablets

`flutter run` on an iOS or Android device starts a smaller app
([`lib/src/mobile`](lib/src/mobile)): the main window, equalizer and playlist
editor on one screen, with the main window's menu button leading to the rest.
They are stacked on an upright screen; a wide one has the playlist beside the
other two. The windows can be shaded, and all but the main window (which has no
minimize or close button) closed, but not moved. The playlist takes the free
height. The visualizer opens only from the menu: it takes what a shaded or
closed window leaves, or else half of the playlist's height. On a screen at
least 600 points on its shorter side, the windows stop at double size over the
icon's gradient. A long press on a playlist track starts selecting; Android's
Back or the SEL button deselects. It shows classic and Bamp skins only, and has
no video.

The Media Library holds the remote sources (Plex, Jellyfin, Subsonic/Navidrome,
SoundCloud, Audiobookshelf and podcasts) and the music on the device:

- iOS lists the Music library once allowed. A song is exported to the app's
  cache before it plays; protected songs and songs only in the cloud are left
  out.
- Android takes folders on the device's primary storage as sources, and watches
  them.

Changes made while the app was closed are picked up when it next looks. iOS only
lends an app a folder picked in Files, so **Add folder** copies its music into
the app there, as the file picker does with single files. The app takes MP3,
WAV, FLAC, Ogg Vorbis, Opus and AAC (M4A, M4B). Music plays in the background,
with the system's media controls and the cover
([`audio_service`](https://pub.dev/packages/audio_service)).

### Releasing the mobile builds

The Release workflow attaches an APK and an unsigned IPA to each release. The
IPA has to be signed by whoever installs it, with a sideloading tool such as
[AltStore](https://altstore.io/) or [Sideloadly](https://sideloadly.io/).

Android only installs an update that is signed with the same key as the app it
replaces, so make the key once, keep a copy somewhere safe, and never replace
it:

```shell
keytool -genkeypair -v -keystore amped.keystore -alias amped -keyalg RSA -keysize 4096 -validity 10000
```

The workflow reads it from these repository secrets:

- `ANDROID_KEYSTORE_BASE64`: the output of `base64 -i amped.keystore`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`: `amped` with the command above
- `ANDROID_KEY_PASSWORD`

A local release build signs with the same key when `ANDROID_KEYSTORE` names the
file and the other three are set, and with the debug key otherwise.

## Supported formats

### Audio

| Format         | Extensions              | Played by | Tags (read and write)  |
| -------------- | ----------------------- | --------- | ---------------------- |
| MP3            | `.mp3`                  | SoLoud    | ID3v1, ID3v2, APEv2    |
| WAV            | `.wav`                  | SoLoud    | RIFF INFO              |
| FLAC           | `.flac`                 | SoLoud    | Vorbis comments, APEv2 |
| Ogg Vorbis     | `.ogg`, `.oga`          | SoLoud    | Vorbis comments        |
| Opus           | `.opus`, `.ogg`, `.oga` | SoLoud    | Vorbis comments        |
| Ogg Speex      | `.spx`, `.ogg`, `.oga`  | media_kit | Vorbis comments        |
| Ogg FLAC       | `.oga`, `.ogg`          | media_kit | Vorbis comments        |
| Monkey's Audio | `.ape`, `.mac`          | media_kit | APEv2                  |
| Musepack       | `.mpc`, `.mp+`, `.mpp`  | media_kit | APEv2                  |
| WavPack        | `.wv`                   | media_kit | APEv2                  |
| TTA            | `.tta`                  | media_kit | APEv2                  |
| TAK            | `.tak`                  | media_kit | APEv2                  |
| OptimFROG      | `.ofr`                  | media_kit | APEv2                  |

SoLoud plays its formats directly. The media_kit formats are decoded to a temporary file first and then played through SoLoud, so the equalizer, visualizations, volume, balance and seeking work the same for every format. Files that share `.ogg` or `.oga` (Vorbis, Opus, Speex, Ogg FLAC) are told apart by their content. URLs of media_kit formats are not supported.

### Video

Played through media_kit (the sound goes through SoLoud, the picture shows in the Video window): `.avi`, `.mpg`, `.mpeg`, `.m2v`, `.mp4`, `.m4v`, `.mkv`, `.webm`, `.mov`, `.wmv`, `.asf`, `.flv`, `.nsv`, `.ogv`, `.3gp`, `.ts`.

### Playlists

`.m3u`, `.m3u8`, `.pls`, read and written. Live Shoutcast/Icecast stream URLs and HTTP files can be added too.

### Skins

- Classic skins: `.wsz`.
- Audacious and Bamp skins: `.zip` (plain zips), and the tarballs Audacious
  skins also come in: `.tar`, `.tar.gz`/`.tgz`, `.tar.bz2`/`.tbz2`.
- Modern (Wasabi) skins: `.wal`.

### Visualizer presets

`.ampvis`, `.avz` and `.aviz`: the same [preset language](packages/amped_preset/doc/preset-language.md) under three names. The engine is [`amped_preset`](packages/amped_preset), pure Dart, which the [website](website)'s Visualizer Studio (`/studio`) compiles to JavaScript. Export saves `.ampvis` unless asked for another. On macOS, Windows and Linux each extension is a file type of its own; [`lib/src/platform/file_types.dart`](lib/src/platform/file_types.dart) lists the icon files to replace to give one a new icon.

## Linux build setup

Packages needed to build on Linux (GTK, X11 for the tray icon, libsecret for saved network share logins, libmpv for audio and video playback):

```shell
sudo apt-get install libgtk-3-dev libx11-dev libxi-dev libsecret-1-dev libmpv-dev mpv
```

## Network shares

Amped plays from SMB (`smb://`) and WebDAV (`webdav://`, `webdavs://`) shares. The names and passwords you enter are kept in the system's secure storage: the Keychain on macOS, the Credential Manager on Windows and the Secret Service on Linux.

On Linux, saving logins needs a Secret Service provider such as GNOME Keyring or KeePassXC (libsecret, installed with the packages under [Linux build setup](#linux-build-setup)).

## Tag lookup API key

Tag lookup identifies songs with AcoustID, which needs an application API key (free at <https://acoustid.org/new-application>), built in at compile time:

```shell
flutter build macos --dart-define=ACOUSTID_API_KEY=your-key
```

Without a key, tag lookup says it isn't available in that build. Anything compiled into an app can be extracted from it, which is fine for AcoustID's per-application keys.

## Git commit in the About dialog

On macOS the build stamps the short git commit into the app automatically. On Linux and Windows, pass it at build time:

```shell
flutter build linux --dart-define=AMPED_GIT_COMMIT=$(git rev-parse --short HEAD)
```
