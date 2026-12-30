# Amped

Crank it up.

Amped is a desktop music player written in Flutter, for macOS, Windows and Linux. It plays from files, streams and network shares, and from Plex, Jellyfin, Subsonic/Navidrome, SoundCloud, Audiobookshelf and podcasts; and it wears skins: classic bitmap skins, Audacious and Bamp skins, and modern (Wasabi) skins.

## Building

Most of Amped's parts (the skin engines, the media sources, window docking, logging, ...) are packages in [`packages/`](packages).

```shell
flutter pub get
dart run build_runner build --workspace
flutter run -d macos   # or windows, linux
```

The packages' generated code (`*.mapper.dart`, for the events and states of the
features) is not committed. `dart run build_runner build --workspace` makes it, and has to run once
after a checkout and again after changing an event, a state or another
`@MappableClass`. CI runs it before it analyzes, tests or builds anything.

The skins that ship with the app are in the packages that load them:
[`amped_classic_skin`](packages/core/amped_classic_skin/assets/skins) and
[`amped_wasabi`](packages/core/amped_wasabi/assets/skins).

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
Back or the SEL button deselects. It shows classic and Bamp skins only.

ADD FILE and Eject pick audio and video files together. Audio is copied into the
app; a video is played where it is. A video opens the Video window: swipe up on the
picture (or use its full-screen button) to fill the screen, which a phone turns to the
picture's shape, and swipe down to return. The screen stays on while it plays.
ADD DIR adds music only. Folders of videos are added under **Add source** (Video
folder), as many as wanted, and listed in the Media Library's Videos section;
their videos are played where they are, without the permission to read all of
the phone's videos.

The Media Library holds the remote sources (Plex, Jellyfin, Subsonic/Navidrome,
SoundCloud, Audiobookshelf, podcasts, and Samba and WebDAV shares) and the music
on the device:

- iOS lists the Music library once allowed. A song is exported to the app's
  cache before it plays; protected songs and songs only in the cloud are left
  out.
- Android takes folders on the device's primary storage as sources, and watches
  them. A folder can hold music, audiobooks or podcasts.

Changes made while the app was closed are picked up when it next looks. iOS only
lends an app a folder picked in Files, so **Add folder** copies its music into
the app there, as the file picker does with single files. The app takes every
[audio format](#audio) below except Ogg Speex. Android's folders (**ADD DIR** and
sources) show only the files the system counts as audio, which leaves out some,
such as WavPack, TTA and Musepack; **ADD FILE** takes those. Music plays in the background,
with the system's media controls and the cover
([`audio_service`](https://pub.dev/packages/audio_service)).

Android has three home screen widgets: the album art, playback controls over the
blurred cover, and a player with both. The controls and the player sit over the blurred cover, with the
skin's accent or the system's, and the album art can have a window framed by
the skin, as General preferences says. With Amped closed they keep the last
track, and a button opens Amped.

File Info is read-only on iOS: tracks from Files and the Music library are
copies, so metadata edits there would not update the original songs.

## Supported formats

### Audio

| Format         | Extensions              | Played by | Tags (read and write)  |
| -------------- | ----------------------- | --------- | ---------------------- |
| MP3            | `.mp3`                  | SoLoud    | ID3v1, ID3v2, APEv2    |
| WAV            | `.wav`                  | SoLoud    | RIFF INFO              |
| FLAC           | `.flac`                 | SoLoud    | Vorbis comments, APEv2 |
| Ogg Vorbis     | `.ogg`, `.oga`          | SoLoud    | Vorbis comments        |
| Opus           | `.opus`, `.ogg`, `.oga` | SoLoud    | Vorbis comments        |
| AAC            | `.m4a`, `.m4b`, `.aac`  | see below | MP4 tags (read only), covers |
| Ogg Speex      | `.spx`, `.ogg`, `.oga`  | media_kit (Windows and Linux) | Vorbis comments        |
| Ogg FLAC       | `.oga`, `.ogg`          | media_kit | Vorbis comments        |
| Monkey's Audio | `.ape`, `.mac`          | media_kit | APEv2                  |
| Musepack       | `.mpc`, `.mp+`, `.mpp`  | media_kit | APEv2                  |
| WavPack        | `.wv`                   | media_kit | APEv2                  |
| TTA            | `.tta`                  | media_kit | APEv2                  |
| TAK            | `.tak`                  | media_kit | APEv2                  |

SoLoud plays its formats directly. The media_kit formats are decoded to a temporary file first and then played through SoLoud, so the equalizer, visualizations, volume, playback speed and seeking work the same for every format. Files that share `.ogg` or `.oga` (Vorbis, Opus, Speex, Ogg FLAC) are told apart by their content. Ogg Speex plays on Windows and Linux only: the media_kit builds for macOS, iOS and Android have no decoder for it. URLs of media_kit formats are not supported.

On a computer, media_kit also plays AAC. A song is decoded first, like the formats above. An audiobook (`.m4b`), or an `.m4a` or `.aac` file over 30 MB, plays straight from the file instead, without the equalizer, visualizations or crossfade, so that hours of sound are not written to disk. On a phone or tablet, SoLoud plays AAC itself.

### Video

Played through media_kit, sound and picture (the picture shows in the Video window), so the equalizer, visualizations and crossfade do not apply: `.avi`, `.mpg`, `.mpeg`, `.m2v`, `.mp4`, `.m4v`, `.mkv`, `.webm`, `.mov`, `.wmv`, `.asf`, `.flv`, `.nsv`, `.ogv`, `.3gp`, `.ts`.

### Playlists

`.m3u`, `.m3u8`, `.pls`, read and written. Live Shoutcast/Icecast stream URLs and HTTP files can be added too.

### Skins

- Classic skins: `.wsz`.
- Audacious and Bamp skins: `.zip` (plain zips), and the tarballs Audacious
  skins also come in: `.tar`, `.tar.gz`/`.tgz`, `.tar.bz2`/`.tbz2`.
- Modern (Wasabi) skins: `.wal`.

### Visualizer presets

`.ampvis` files in the [preset language](packages/core/amped_preset/doc/preset-language.md). The engine is [`amped_preset`](packages/core/amped_preset), pure Dart, which the [website](website)'s Visualizer Studio (`/studio`) compiles to JavaScript. On macOS, Windows and Linux `.ampvis` is a file type that opens in Amped; [`lib/src/platform/file_types.dart`](lib/src/platform/file_types.dart) lists the icon files to replace to give one a new icon.

## Linux build setup

Packages needed to build on Linux (GTK, X11 for the tray icon, libsecret for saved network share logins, libmpv for audio and video playback):

```shell
sudo apt-get install libgtk-3-dev libx11-dev libxi-dev libsecret-1-dev libmpv-dev mpv
```

## Network shares

Amped plays from SMB (`smb://`) and WebDAV (`webdav://`, `webdavs://`) shares. The names and passwords you enter are kept in the system's secure storage: the Keychain on macOS, the Credential Manager on Windows and the Secret Service on Linux.

A folder on a share can also be a source in the Media Library: pick **Samba share** or **WebDAV** under **Add source** in Media Sources. The setup takes four steps (server, sign-in, folder, finish) and tests each one before the next. On the last step you say what the folder holds, as for a local folder; a phone or tablet offers music and videos, music, audiobooks and podcasts.

- Samba speaks SMB 1 to 2.1, on port 445 only. A server that requires SMB 3 cannot be used.
- WebDAV uses HTTPS unless you turn it off, and then a password is sent unencrypted.
- Names come from the file and folder names: tags and cover art are not read while the share is scanned.
- Audio is copied to a temporary file to play; video is streamed, and so are `.m4b` audiobooks on a computer.
- Tracks from a share source cannot be downloaded or cast.
- When a share source's login is no longer accepted, for example after the password was changed on the server, playing one of its tracks asks for the name and password and saves them to that source. A source added as a guest is asked the same way.
- On a phone or tablet in the background, playback stops at that track and a notification asks you to sign in. The question comes up when you open Amped, and the track plays once you have signed in. Amped asks to send notifications when you add a share; if you say no, it still asks for the login the next time you open it.
- When the server can't be reached, for example from another network, the Media Library says so and keeps trying to reconnect: after 15 seconds, then every 30. **Retry** tries at once. This holds for every kind of server, not only shares.
- When editing a source, leave the password empty to keep the saved one. After a change of server, port or HTTPS it has to be typed again.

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

## License

Amped is source-available under the
[PolyForm Noncommercial License 1.0.0](LICENSE). You may use, change and share
it for any noncommercial purpose, including personal use. The license does not
permit commercial use, which includes selling Amped or a version of it. This is
a summary; the license text is what applies. Because it restricts commercial
use, it is not an open source license.

Third-party material keeps its own terms: see
[Third-party material](THIRD_PARTY_NOTICES.md).

Contributions are accepted under the
[contributor terms](CONTRIBUTING.md#contributor-terms).

Amped is an independent implementation of the FCast protocol. It is not
affiliated with FUTO. FCast is a registered trademark of FUTO.
