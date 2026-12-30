# Third-party material

Amped's [license](LICENSE) applies to Amped's own work. It does not replace or
limit the terms of third-party material, which stays under its owners' terms.

## Included in this repository

| Material | Where | Terms |
|---|---|---|
| ClassicPro, © Skin Consortium | `packages/feature/amped_skins/assets/plugins/ClassicPro.zip` | BSD, in [`ClassicPro-LICENSE.txt`](packages/feature/amped_skins/assets/plugins/ClassicPro-LICENSE.txt) |
| Parts of MilkDrop 2's engine, © Nullsoft, Inc. | `packages/core/amped_preset/assets/visualizers/milkdrop.ampvis` | BSD, in the [file's comments](packages/core/amped_preset/assets/visualizers/milkdrop.ampvis) |
| dart_cast, © AbdelazizMahdy | `packages/core/dart_cast` | MIT, in its [`LICENSE`](packages/core/dart_cast/LICENSE) |
| miniaudio | fetched into `packages/core/pcm_decoder/src/third_party/miniaudio.h` by its build hook, not committed | Public domain or MIT-0, in the file |
| stb_image | fetched into `native/skin_preview/stb_image.h` by its build hook, not committed | MIT or public domain, in the file |
| Jellyfin icon, © Jellyfin contributors, adapted | `packages/core/amped_library/assets/images/logos/jellyfin.svg` | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) |
| Inter, © The Inter Project Authors | `packages/core/amped_theme/fonts/Inter-*.ttf` | SIL OFL 1.1, in [`Inter-LICENSE.txt`](packages/core/amped_theme/fonts/Inter-LICENSE.txt) |
| JetBrains Mono, © The JetBrains Mono Project Authors | `packages/core/amped_theme/fonts/JetBrainsMonoNL-*.ttf` | SIL OFL 1.1, in [`JetBrainsMono-OFL.txt`](packages/core/amped_theme/fonts/JetBrainsMono-OFL.txt) |
| Noto Sans scripts (Arabic, Hebrew, Thai, Indic and others), © The Noto Project Authors | fetched into `packages/core/amped_fallback_fonts/lib/fonts/`, not committed | SIL OFL 1.1, in `NotoSans-OFL.txt` beside them |
| Noto Emoji, © Google Inc. | fetched into `packages/core/amped_fallback_fonts/lib/fonts/`, not committed | SIL OFL 1.1, in `NotoEmoji-OFL.txt` beside them |

## Services

Audio CDs are named by [MusicBrainz](https://musicbrainz.org), whose core data
is in the public domain (CC0), and their covers come from the
[Cover Art Archive](https://coverartarchive.org), whose images belong to the
people who uploaded them and are shown, and put in ripped files, for the disc's
owner only. Amped asks both with a User-Agent that names the app and nothing
about the user, and asks MusicBrainz for one request a second.

With "Use an online service to improve guest artist detection" on, Amped also searches
MusicBrainz for the artist names that collaborator parsing would split.

## Names and logos

The names and logos of Audiobookshelf, Jellyfin, Navidrome, Plex and SoundCloud
(`packages/core/amped_library/assets/images/logos`) belong to their owners, as does AltStore's badge
(`website/web/images/altstore-badge.png`). Amped's license grants no rights to
them.

## Dependencies

Ripping an audio CD to MP3 uses [LAME](https://lame.sourceforge.io), which is
under the [GNU LGPL 2.0 or later](https://www.gnu.org/licenses/old-licenses/lgpl-2.0.html).
Amped builds it from the pinned release, `lame-3.100.tar.gz` (see
`packages/core/amped_lame/hook/lame.json`), as a library of its own beside
the app, so the copy can be replaced with another build of LAME. Its source is
at <https://lame.sourceforge.io>. Only the builds that can rip a disc include
it.

The packages and native libraries Amped depends on, among them libmpv and
FFmpeg, are under their own licenses.
