# dart_cast (vendored)

[dart_cast](https://pub.dev/packages/core/dart_cast) 0.7.4 by AbdelazizMahdy (MIT,
see `LICENSE`), copied here, formatted to this repo's style, with two changes:

- `CastMedia.contentType` (optional) is the MIME type a Chromecast is told the
  media has. The package hard-codes `video/mp4` for MP4, which makes the
  default receiver show its video layout for a music track, with no cover art.
- `SubtitleConverter.injectTimestampMap` replaced the WEBVTT header with a
  `$1` reference, which `replaceFirst` does not expand, so the output held a
  literal `$1`; it maps the match instead.

Only the Chromecast side is used by Amped. Remove this copy and go back to
`dart_cast: ^x` once upstream has both.