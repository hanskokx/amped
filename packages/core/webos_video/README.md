# webos_video

Decodes video for Amped on webOS, which has no player library: a native-assets
hook compiles [FFmpeg](https://ffmpeg.org) and `src/webos_video.c` into one
library for that build. Every other build gets nothing from it.

The hook downloads the FFmpeg source `hook/ffmpeg.json` pins and needs `tar` and
`make`. The first build takes a few minutes.

FFmpeg is used under the LGPL 2.1 or later, as a library of its own
(`libwebos_video.so`), built without the GPL or nonfree parts.
