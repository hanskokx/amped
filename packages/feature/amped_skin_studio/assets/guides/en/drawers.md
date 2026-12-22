# Drawers

A drawer is a part of the window that slides out from behind the rest, to show
an equalizer or a list of options, and slides back. It is a group that a script
moves, so you can give it any shape.

## The XML

Put the drawer before the part that covers it, so it is drawn underneath, and
make the layout large enough for the drawer when it is out.

```xml
<layout id="normal" w="300" h="220">
  <group id="player.drawer" x="0" y="20"/>
  <group id="player.body" x="0" y="0"/>
</layout>
```

## The script

The script belongs to the body and reaches the drawer through the layout.

```maki
#include <lib/std.mi>

Global Group drawer;
Global Button handle;
Global int isOpen;

Function void move(int seconds);

System.onScriptLoaded() {
  Group body = getScriptGroup();
  handle = body.findObject("drawer.handle");
  drawer = body.getParentLayout().findObject("player.drawer");
  // Remembered from the last time the skin was on.
  isOpen = getPrivateInt("Drawers", "options", 0);
  move(0);
}

System.onScriptUnloading() {
  setPrivateInt("Drawers", "options", isOpen);
}

handle.onLeftClick() {
  isOpen = 1 - isOpen;
  move(1);
}

move(int seconds) {
  int y = 20;
  if (isOpen) y = 120;
  drawer.setTargetY(y);
  drawer.setTargetSpeed(seconds * 0.5);
  drawer.gotoTarget();
}
```

## Settings

`getPrivateInt` and `setPrivateInt` keep a number under a section and a name of
your choosing, separately for each skin. `getPrivateString` and
`setPrivateString` do the same for text.
