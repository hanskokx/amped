# The main window

275 by 116 pixels. `main` is painted first and every control over it.

## main

The whole window behind everything: the frame, the wells the time, visualizer
and song title sit in, and any labels that never change.

{sheet:main}

## titlebar

The title bar while the window has the focus and while it does not, and the two
bars of the shaded (one line) window. Left of them are the menu, minimize,
shade and close buttons, each normal and pressed, and the buttons that leave
the shaded size. To the right is the strip of five small toggles (options,
always on top, file info, double size, visualizer) and a picture of the strip
for each one while it is held.

{sheet:titlebar}

## cbuttons

Previous, play, pause, stop, next and eject. The top row is at rest, the row
under it pressed. Next is one pixel narrower than the others, and eject is
two pixels shorter.

{sheet:cbuttons}

## shufrep

Repeat and shuffle, each in four states down the sheet: off, off and pressed,
on, on and pressed. Under them are the small buttons that show the equalizer
and the playlist, off in one row and on in the next, with their pressed forms
to the right.

{sheet:shufrep}

## volume

28 pictures of the volume track, 15 pixels apart from top to bottom, quietest
first; the player shows the one for the level. The two thumbs are under them,
pressed on the left and at rest on the right. The pictures outlined are the
first and the last.

{sheet:volume}

## balance

The same 28 steps for balance, from centered to fully to one side. Only the 38
pixels from x = 9 are shown. Without this file the skin's `volume` is used.

{sheet:balance}

## posbar

The seek track, 248 wide, and to its right the thumb at rest and pressed.

{sheet:posbar}

## numbers and nums_ex

The digits of the time, 9 by 13 each, 0 to 9 from the left. In `numbers` the
minus sign of remaining time is a 5 by 1 strip cut at (20, 6). `nums_ex` is the
same digits with a whole 9 by 13 minus sign after them, at x = 99. Amped uses
`nums_ex` only in a skin that has no `numbers`.

{sheet:numbers}

## playpaus

The 9 by 9 play, pause and stop signs, and two slivers 3 pixels wide shown
beside the sign while the player is idle or working.

{sheet:playpaus}

## monoster

The stereo and mono lights: lit in the top row, dim in the bottom one. A song
with two channels lights stereo, one with one channel lights mono.

{sheet:monoster}

## text

The small font of the song title, bit rate and sample rate, in cells 5 wide and
6 tall. Upper and lower case share a letter.

| Row | From the left |
| --- | --- |
| 1 (y = 0) | A to Z, then `"` and `@` |
| 2 (y = 6) | 0 to 9, a blank, then `. : ( ) - ' ! _ + \ / [ ] ^ & % , = $ #` |
| 3 (y = 12) | `?` at x = 15 and `*` at x = 20 |

The cell at x = 150 of the first row gives the background color of text that
has no cell here, and the letters give its ink. Letters outside this set are
drawn by Amped in those colors.

{sheet:text}
