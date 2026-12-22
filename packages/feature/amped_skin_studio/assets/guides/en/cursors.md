# Cursors

A skin can give the pointer its own look. A cursor is a `.cur` file, or an
`.ani` file when it moves. The point that does the clicking is the **hotspot**;
set it with the hotspot tool.

## Classic skins

A classic skin has a fixed set of cursor files, one for each part of a window.
Missing ones keep the system's pointer. The **Cursors** panel lists them, and
draws or imports each.

| File | Where |
| --- | --- |
| `normal.cur` | Main window, anywhere else |
| `titlebar.cur`, `mainmenu.cur`, `min.cur`, `winbut.cur`, `close.cur` | Title bar and its buttons |
| `posbar.cur`, `volbal.cur`, `songname.cur` | Seek bar, volume and balance, song title |
| `wsnormal.cur`, `mmenu.cur`, `wsposbar.cur` | Main window when shaded |
| `eqnormal.cur`, `eqtitle.cur`, `eqslid.cur`, `eqclose.cur` | Equalizer |
| `pnormal.cur`, `ptbar.cur`, `pvscroll.cur`, `psize.cur`, `pwinbut.cur`, `pclose.cur` | Playlist |
| `pwsnorm.cur`, `pwssize.cur` | Playlist when shaded |

If a skin has both `posbar.cur` and `posbar.ani`, the animated one is used.

## Modern skins

A modern skin names a cursor in its XML and gives it to an object:

```xml
<cursor id="hand" file="cursors/hand.cur"/>
<button id="play" image="controls.play" cursor="hand" x="0" y="0"/>
```

The **Cursors** panel writes both for you.
