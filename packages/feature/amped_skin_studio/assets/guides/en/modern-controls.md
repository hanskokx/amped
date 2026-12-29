# Buttons, sliders and text

These are the controls of the small skin, in the group the player window uses.

```xml
<!-- xml/controls.xml -->
<groupdef id="player.controls">
  <songticker id="title" x="0" y="0" w="0" h="16" relatw="1" color="player.text" fontsize="14"/>
  <text id="time" x="0" y="18" w="60" h="16" display="time" color="player.text" fontsize="14"/>

  <slider id="seek" action="SEEK" x="0" y="40" w="0" h="10" relatw="1" thumb="seek.thumb"/>

  <button id="play" action="PLAY" x="0" y="56" image="button.play" downImage="button.play.down" tooltip="Play"/>
  <button id="stop" action="STOP" x="28" y="56" image="button.stop" downImage="button.stop.down" tooltip="Stop"/>
</groupdef>
```

## Buttons

A `button` shows `image`, `downImage` while it is pressed and `hoverImage` under
the pointer. `rectrgn="1"` makes its whole rectangle clickable; otherwise the
clear parts of the picture are not.

A `togglebutton` also shows `activeImage` while what it controls is on.

`action` says what a press does:

| Action | Does |
| --- | --- |
| `PLAY`, `PAUSE`, `STOP` | Controls playback |
| `PREV`, `NEXT` | Changes the track |
| `EJECT` | Opens files |
| `SHUFFLE`, `REPEAT` | Turns shuffle or repeat on and off |
| `EQ_TOGGLE`, `EQ_AUTO` | Turns the equalizer or its Auto on and off |
| `TOGGLE` | Opens or closes the window `param` names, such as `guid:pl` |
| `SWITCH` | Changes to the layout `param` names, such as `shade` |
| `MINIMIZE`, `CLOSE`, `EXIT` | Minimizes, closes the window or quits |
| `SYSMENU` | Opens the player's menu |

`dblClickAction` and `rightClickAction` run one on a double click or a right
click, such as `dblClickAction="SWITCH;shade"`.

## Sliders

A `slider` moves `thumb` along its length, with `downThumb` and `hoverThumb`
for the other states. It lies flat unless it says `orientation="vertical"`.

| Action | Sets |
| --- | --- |
| `SEEK` | The place in the track |
| `VOLUME` | The volume |
| `PAN` | The playback speed |
| `EQ_BAND` | One equalizer band, numbered by `param` from 1 to 10 |
| `EQ_PREAMP` | The preamp |

## Text

A `text` shows the words in its `default` attribute, or what `display` names:
`time`, `songtitle`, `songartist`, `songalbum` or `songlength`. A `songticker`
shows the title and length and scrolls when they don't fit.

`fontsize` sets the size, `color` the color, `align` is `left`, `center` or
`right`, and `forceupcase="1"` writes capitals.

For your own lettering, `font` names a font element:

* `truetypefont` with a `file` in the skin. A text that names no font of the
  skin is drawn in Arial.
* `bitmapfont` with a `file`, `charwidth` and `charheight`: a picture of
  characters laid out like the classic `text` bitmap, described in
  [The main window](classic-main).

## The visualizer

A `vis` draws the spectrum or oscilloscope in its box. `colorAllBands`,
`colorBandPeak` and `colorAllOsc` color it. An `eqvis` draws the equalizer's
curve, colored by `colorTop`, `colorMiddle`, `colorBottom` and `colorPreamp`.

## Scripts

XML places things and connects the standard actions. For anything more, such as
a drawer or an animation, attach a script: see
[Anatomy of a script](script-anatomy).
