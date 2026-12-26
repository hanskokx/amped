# A picture for tracks with no cover

A receiver shows nothing for a track with no cover. It gets an Amped picture
instead.

## Behavior

- Casting (Android and desktop): the cover, else a frame of the playing video,
  else the fallback picture.
- AirPlay (iPhone and iPad): the system takes the picture from Now Playing, so
  the fallback is set there, and shows on the lock screen too.
- Android's media controls and the desktop's stay as they are.

The picture is `assets/icons/fallback_cover.png`: the hand of the app icon,
filling a dark 1024 px square, with no text.

## Approaches

1. A still picture (chosen): small, and works for Chromecast, FCast and AirPlay.
2. A pre-made visualizer loop: looks alive, does not follow the music, and
   receivers may not animate it.
3. A live visualizer: the phone would draw and encode video with the sound. New
   native encoding per platform, seconds of delay, and nothing for AirPlay.
