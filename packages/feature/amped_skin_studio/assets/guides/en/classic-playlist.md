# The playlist

The playlist window can be any size, so `pledit` holds pieces of its frame and
the player repeats some of them to fill the space.

| Piece | How it is used |
| --- | --- |
| Top left and top right corners | Drawn once |
| Title | Drawn once, in the middle of the top |
| Top tile | Repeated between the corners and the title |
| Left and right sides | Repeated downward |
| Bottom left and bottom right | Drawn once; they hold the buttons and time |
| Scroll thumb | At rest and pressed |

The top has an active row and an inactive row. A tile is repeated, so paint it
with no seam at its edges. The list itself is colored by
[`pledit.txt`](classic-text-files), not by the bitmap. The pictures of the
menus that open from the bottom buttons are further down the sheet.

{sheet:pledit}
