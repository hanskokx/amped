# Fonts

A modern skin can carry TrueType (`.ttf`) and OpenType (`.otf`) fonts.

To add one, choose **Add font…** from the **+** button of the files panel, or
drag the file onto the studio's window. The studio copies it into `fonts/` (or
the folder you right-clicked) and declares it in `skin.xml`:

```xml
<elements>
  <truetypefont id="Pixel" file="fonts/Pixel.ttf"/>
</elements>
```

The id is the file's name. Change it to what suits the skin, such as
`player.lcd`; the `file` is relative to the XML file the element is in. Then
name it on a `text` or `songticker`:

```xml
<text id="time" x="0" y="0" w="60" h="16" display="time"
      font="Pixel" fontsize="14" color="player.text"/>
```

`bold="1"` and `italic="1"` change its style. A text that names a font the
skin doesn't declare is drawn in Arial, so if your lettering doesn't show,
check that `font` and `id` match.

Share only fonts whose license allows it, and name them in your readme. Keep a
font's license beside it, as `Pixel-license.txt`.

A `bitmapfont` is the other kind: a picture of characters laid out like the
classic `text` bitmap, described in [The main window](classic-main). It has a
`file`, `charwidth` and `charheight`.

## What an export packs

A font is packed only when something asks for it: a `font` attribute or a
script naming its id. A font added and never used stays in your project, with
its `skin.xml` line left out of the exported skin.

The same holds for the rest of the skin: unused pictures, old XML and `.m`
script sources are not packed, and the console lists them. A readme or license
(`readme.txt`, `license.txt`, `OFL.txt`) is always packed, and Amped shows it
beside the skin's preview. **New readme** and **New license** in the **+** menu
start one.
