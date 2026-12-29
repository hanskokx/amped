# Bitmaps, colors and themes

## Bitmaps

A `bitmap` element gives a name to a picture, or to a rectangle cut from one.
The objects of the skin refer to the name, not the file.

```xml
<!-- xml/elements.xml -->
<elements>
  <bitmap id="player.background" file="images/background.png"/>

  <bitmap id="button.play" file="images/buttons.png" x="0" y="0" w="24" h="18"/>
  <bitmap id="button.play.down" file="images/buttons.png" x="0" y="18" w="24" h="18"/>
  <bitmap id="button.stop" file="images/buttons.png" x="24" y="0" w="24" h="18"/>
  <bitmap id="button.stop.down" file="images/buttons.png" x="24" y="18" w="24" h="18"/>

  <bitmap id="seek.thumb" file="images/thumb.png"/>

  <color id="player.text" value="0,255,160" gammagroup="Display"/>
</elements>
```

`x`, `y`, `w` and `h` cut a piece from the file. Without them the whole picture
is used. The `file` is looked for from the top of the skin, then beside the XML
file. PNG keeps transparency.

Keep the states of a button on one sheet, as here: the plain buttons on the top
row and the pressed ones under them.

## Colors

A `color` element names a color. Its `value` is `r,g,b`, `#RRGGBB`, `white`,
`black` or the id of another color. An object's `color` attribute takes an id or
any of those.

## Color themes

A `gammaset` is one color theme. It shifts the colors of every bitmap and color
that carries the same `gammagroup` name, so one set of pictures can be shown in
many colors.

```xml
<!-- xml/elements.xml -->
<gammaset id="Default">
  <gammagroup id="Display" value="0,0,0"/>
</gammaset>
<gammaset id="Amber">
  <gammagroup id="Display" value="2048,0,-4096"/>
</gammaset>
```

The three numbers move red, green and blue, from -4096 to 4096, and 0 leaves a
color as it is. `gray="1"` removes the color before shifting it, and `boost="1"`
brightens. The player lists the themes by their ids.

## Next

[Windows, layouts and groups](modern-windows).
