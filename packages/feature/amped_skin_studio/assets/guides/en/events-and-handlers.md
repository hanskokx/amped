# Events and handlers

A script does not run from top to bottom and end. After `onScriptLoaded` it
sits still until something happens, and then the handler for that event runs.

## Writing a handler

A handler names a global object, a dot and the event:

```maki
#include <lib/std.mi>

Global Button play;
Global Layer glow;

System.onScriptLoaded() {
  Group group = getScriptGroup();
  play = group.findObject("play");
  glow = group.findObject("glow");
  glow.hide();
}

play.onEnterArea() {
  glow.show();
}

play.onLeaveArea() {
  glow.hide();
}

play.onLeftButtonUp(int x, int y) {
  System.debugString("play was clicked", 0);
}
```

The parameters must be the ones the event has. The **Classes** page of this
reference lists them, and the editor completes them.

## Events of the player

Events on `System` come from the player, not from an object of the skin:
`onPlay`, `onPause`, `onResume`, `onStop`, `onTitleChange`, `onVolumeChanged`,
`onEqBandChanged` and more.

```maki
#include <lib/std.mi>

System.onVolumeChanged(int newVolume) {
  // Volume goes from 0 to 255.
  int percent = newVolume * 100 / 255;
  System.debugString("volume " + System.integerToString(percent), 0);
}
```

## One object, one global

A handler is tied to the global it names. To treat several buttons alike, write
a function and call it from each handler.

```maki
#include <lib/std.mi>

Global Button one;
Global Button two;

Function void press(Button which);

System.onScriptLoaded() {
  one = getScriptGroup().findObject("one");
  two = getScriptGroup().findObject("two");
}

one.onLeftClick() {
  press(one);
}

two.onLeftClick() {
  press(two);
}

press(Button which) {
  System.debugString(which.getId(), 0);
}
```

## Finding out what runs

`System.debugString` writes to the console, and the debugger can stop a handler
at a breakpoint: click a line number in a script while the preview is on.
