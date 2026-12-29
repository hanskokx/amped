# The text files

## Writing colors

A color is three amounts of red, green and blue from 0 to 255. `viscolor.txt`
writes them in that order with commas, such as `255,128,0`. `pledit.txt` writes
the same as two hexadecimal digits each, after a `#`: `#FF8000`.

## viscolor.txt

24 lines of `r,g,b`, numbered from 1 as the editor numbers them. Anything after the three numbers is a
comment. A shorter file changes only the first colors.

| Line | Color of |
| --- | --- |
| 1 | Background of the visualizer |
| 2 | The dots behind it |
| 3 to 18 | The spectrum analyzer, from the top of a full bar (3) to its foot (18) |
| 19 to 23 | The oscilloscope, from the middle line (19) outward (23) |
| 24 | The falling peak marks |

## pledit.txt

```ini
[Text]
Normal=#00FF00
Current=#FFFFFF
NormalBG=#000000
SelectedBG=#0000C6
Font=Arial
MbFG=#00FF00
MbBG=#000000
```

| Key | Sets |
| --- | --- |
| `Normal` | Text of songs in the list |
| `Current` | Text of the song playing |
| `NormalBG` | Background of the list |
| `SelectedBG` | Background of selected songs |
| `Font` | The font of the list, by name |
| `MbFG`, `MbBG` | Text and background of the other windows' status line |

The values above are what Amped uses for a key that is missing, and Arial when
no font is named.

## region.txt

Cuts a window to a shape: what is outside it is not drawn. It has one section
for each window it shapes: `[Normal]` (the main window), `[WindowShade]` (the
main window shaded), `[Equalizer]` and `[EqualizerWS]` (shaded).

```ini
[Normal]
NumPoints=4, 4
PointList=0,1, 275,1, 275,14, 0,14,  3,15, 272,15, 272,116, 3,116
```

`PointList` is x,y pairs, measured from the window's top left corner.
`NumPoints` says how many of them make each shape, in order: above, two shapes
of four points. What is inside any of the shapes is shown. A section without
both lines changes nothing.
