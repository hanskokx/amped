# Video and other windows

## video

The video window's frame: title corners, title and tile in active and inactive
rows, the sides, the bottom corners and tile, and its five buttons (full
screen, single size, double size, TV and the menu) at rest and pressed.

{sheet:video}

## gen

The frame of the other windows. The top is made of a left corner, the two ends
of the title and the tile under its letters, a tile for the rest, and the right
corner with the close button, each active and inactive. Below are the sides,
the bottom and the letters A to Z of the titles, lit and dim. The letters have
different widths: each is separated from the next by the color of the pixel
before it.

{sheet:gen}

## genex, mb and avs

Amped draws nothing from these, and keeps them in the skin as they are. They
are for windows of other players: `mb` is a browser frame, `avs` the frame of a
visualizer window, and `genex` holds the buttons, scroll bars and colors of
dialog windows. In `genex` a row of single pixels at y = 0 gives the colors:

| x | Color of |
| --- | --- |
| 48 | Background of lists and fields |
| 50 | Text of lists and fields |
| 52 | Background of the window |
| 54 | Text of buttons |
| 56 | Text of the window |
| 58 | Dividers and sunken borders |
| 60 | The selection |
| 62 | Background of list headers |
| 64 | Text of list headers |
| 66 | Top and left edge of a header |
| 68 | Bottom and right edge of a header |
| 70 | Edge of a pressed header |
| 72 | Empty part of the header row |
| 74 | Scroll bar, first color |
| 76 | Scroll bar, second color |
| 78 | Pressed scroll bar, first color |
| 80 | Pressed scroll bar, second color |
| 82 | Empty part of a scroll bar |
