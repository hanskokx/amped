# Windows, layouts and groups

## Containers and layouts

A `container` is a window. A `layout` is one look of that window, such as its
full size or a one line shade. The player shows the layout called `normal`, and
the one called `shade` when the window is shaded.

The container with the id `main` is the player. `eq` is the equalizer and `pl`
the playlist. A skin only needs `main`.

```xml
<!-- xml/player.xml -->
<container id="main" name="Player">
  <layout id="normal" w="240" h="90">
    <layer id="background" image="player.background" x="0" y="0" w="0" h="0" relatw="1" relath="1"/>
    <group id="player.controls" x="8" y="8" w="-16" h="-16" relatw="1" relath="1"/>
  </layout>
</container>
```

A layout takes its size from `w` and `h`, else from the size of its
`background` bitmap. `minimum_w`, `minimum_h`, `maximum_w` and `maximum_h` set
how far a window can be resized. An object with `resize="bottomright"` (or
`right`, `bottom`) is the handle that resizes it.

## Placing objects

`x`, `y`, `w` and `h` are pixels from the top left corner of the group or layout
the object is in. An object with a picture and no `w` or `h` takes the picture's
size.

To follow the size of its parent, an object says how each number is read:

| Attribute | With `1` |
| --- | --- |
| `relatx` | `x` is counted from the right edge, so use a negative number |
| `relaty` | `y` is counted from the bottom edge |
| `relatw` | `w` is added to the parent's width |
| `relath` | `h` is added to the parent's height |

A value of `2` reads the number as a percentage of the parent instead.
`fitparent="1"` fills the parent.

Objects are drawn in the order they are written, so the background comes first.
Dragging the window by an object can be turned off with `move="0"`.
`ghost="1"` lets the mouse pass through to what is underneath, and
`visible="0"` hides an object until a script shows it.

## Groups

A `groupdef` is a set of objects with a name. A `group` with the same id puts
them into a layout, or into another group. Use one for anything that appears
twice, such as the same buttons in the normal and shade layouts.

The controls of this skin are a `groupdef` in the next guide,
[Buttons, sliders and text](modern-controls).

## Window frames

Amped Modern draws the frames of its windows with its own group definitions,
used by tags such as `Wasabi:MainFrame:NoStatus` with the `content` attribute
naming the group to put inside. A skin that starts from Amped Modern can keep
using them.
