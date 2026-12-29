# How a modern skin is put together

A modern skin is a folder of XML files, pictures and, if you want them, Maki
scripts. The XML says which windows there are and what is in them. Export packs
the folder as a `.wal`, which is a zip archive.

A new modern skin in the studio is a copy of Amped Modern, so you can change
what is there. These pages build a very small skin of their own, one file at a
time, to show how the parts fit.

## skin.xml

The player starts reading at `skin.xml`, at the top of the folder. Everything
else is reached from it.

```xml
<!-- skin.xml -->
<WasabiXML version="1.35">
  <skininfo>
    <name>Little Player</name>
    <author>You</author>
    <version>1.0</version>
  </skininfo>
  <include file="xml/elements.xml"/>
  <include file="xml/controls.xml"/>
  <include file="xml/player.xml"/>
</WasabiXML>
```

## Includes

`include` reads another XML file in its place. Its `file` is looked for beside
the file that includes it, then from the top of the skin. An included file needs
no root element of its own.

Upper and lower case don't matter in file names, ids or element names.

## Elements and objects

A skin has two kinds of XML:

* **Elements** are things to use: pictures, colors, fonts and group
  definitions. Each has an `id`, and nothing shows until something names it.
* **Objects** are what is on screen: layers, buttons, sliders and text, placed
  in a window.

Define an element before the things that use it, so include the files that hold
elements first.

## Next

[Bitmaps, colors and themes](modern-bitmaps),
[Windows, layouts and groups](modern-windows), then
[Buttons, sliders and text](modern-controls).
