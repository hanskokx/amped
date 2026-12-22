# The bitmaps of a classic skin

A classic skin has no XML and no scripts. It is a fixed set of bitmaps, and the
player knows where each piece is on each of them. To change the look, repaint
the pieces where they are. The drawing editor outlines the pieces of a bitmap
and lists them, so you can jump to one.

## The main window

| Bitmap | What is on it |
| --- | --- |
| `main` | The whole window, 275 by 116, under everything else. |
| `titlebar` | The title bar, active and inactive, the shaded bar, the menu, minimize, shade and close buttons, and the strip of small toggles. |
| `cbuttons` | Previous, play, pause, stop, next and eject; each normal above pressed. |
| `shufrep` | Shuffle and repeat, off and on, and the buttons that show the equalizer and the playlist. |
| `volume` | 28 pictures of the volume track, one for each level, and the thumb. |
| `balance` | The same for the balance track. |
| `posbar` | The seek track and its thumb. |
| `numbers` | The digits of the time display. `nums_ex` is the same with its own minus sign. |
| `playpaus` | The small play, pause and stop signs. |
| `monoster` | The mono and stereo lights, on and off. |
| `text` | The small font: the song title and other writing is made of it. |

## Other windows

| Bitmap | What is on it |
| --- | --- |
| `eqmain` | The equalizer window: background, title bar, the on, auto and presets buttons, 28 pictures of a band slider's track, the slider thumb and the graph. |
| `eq_ex` | The equalizer in its shaded size, with its buttons and the little volume and speed thumbs. |
| `pledit` | The pieces of the playlist window's frame, which the player repeats to make it any size, and its scroll bar. |
| `gen` | The frame of the other windows, and the letters of their titles. |
| `video` | The frame of the video window and its buttons. |

## Text files

`viscolor.txt` sets the colors of the visualizer, and `pledit.txt` the colors and
font of the playlist. `region.txt` cuts the corners off a window.

A bitmap a skin does not have is drawn from the player's base skin.
