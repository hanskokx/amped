# How a classic skin is put together

A classic skin is a set of bitmaps and a few text files. It has no XML and no
scripts: the player knows where every button and light is on every bitmap, and
cuts its pictures from those places. To change the look, repaint a piece where
it is and keep its size.

## The files, by window

| Window | Bitmaps |
| --- | --- |
| Main | `main`, `titlebar`, `cbuttons`, `shufrep`, `volume`, `balance`, `posbar`, `numbers` or `nums_ex`, `playpaus`, `monoster`, `text` |
| Equalizer | `eqmain`, `eq_ex` |
| Playlist | `pledit` |
| Video and other windows | `video`, `gen` |
| Album Art, with no cover (optional) | `notfound` |
| Kept, not drawn by Amped | `genex`, `mb`, `avs` |

| Text file | What it sets |
| --- | --- |
| `viscolor.txt` | The colors of the visualizer |
| `pledit.txt` | The colors and font of the playlist |
| `region.txt` | The shape of the main and equalizer windows |

Cursors are `.cur` or `.ani` files. See [Cursors](cursors).

## Rules that hold everywhere

- A bitmap is a `.bmp`. Amped also takes a `.png` or `.jpg` of the same name.
- Names do not depend on upper and lower case.
- A file a skin leaves out is drawn from the player's base skin, so start with
  any one bitmap. Two exceptions help: without `balance` the balance slider is
  drawn from `volume`, and without `gen` a frame is made from the colors of
  `pledit`. `notfound` is the one bitmap the base skin does not have: see
  [Other windows](classic-other-windows).
- A `.bmp` has no transparency. What should seem see-through is painted to
  match what lies under it, usually that part of `main`.
- A pressed, lit or inactive state is a second picture somewhere on the sheet.
  Repaint every state, or a button changes style when clicked.

The drawing editor outlines and names the pieces of a bitmap, and on the main,
equalizer and playlist bitmaps the places where the player draws something over
them, so an erased bitmap still shows where everything goes (View, Part map).
Drag a guide out of a ruler to line things up, and hold Ctrl or Cmd while
drawing to snap to it. The pictures in these pages
are of the starter skin that a new classic project begins with.

## One picture across the windows

A classic skin opens with its main window, equalizer and playlist as one
picture, to run a photo across them; View, Edit windows together brings it back.
The bitmaps are in the file list as before. In this view place the photo as a layer,
and the studio cuts it into the bitmaps for you. The Sprites panel picks which
windows and which of their sprites take it: a window switched off keeps all of
its own pictures. One switched off keeps its own picture, as a rectangle cut
out of the photo, since a `.bmp` has no transparency. A pressed state is made
a little darker and a lit one lighter where the photo would hide the
difference.

Some pieces are one picture used in several places, such as the equalizer's
slider tracks, the clock's digits and the playlist's side tiles. They start
switched off. The playlist's list is a color from `pledit.txt`, so no picture
reaches it.

## Packaging

Export writes the skin as a `.wsz`: a zip archive, renamed, with the files at
its top level rather than inside a folder. Amped opens a `.wsz` or a `.zip`.

## Next

[Main window](classic-main), [Equalizer](classic-equalizer),
[Playlist](classic-playlist), [Other windows](classic-other-windows) and
[Text files](classic-text-files).
