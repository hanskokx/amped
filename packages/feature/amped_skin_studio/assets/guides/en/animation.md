# Animation by script

There are three ways to make something move.

## Moving toward a target

Every object on screen can glide to a new position, size or opacity. Set the
targets, set how many seconds it takes, and start.

```maki
#include <lib/std.mi>

Global GuiObject panel;
Global Button open;

System.onScriptLoaded() {
  panel = getScriptGroup().findObject("panel");
  open = getScriptGroup().findObject("open");
}

open.onLeftClick() {
  panel.setTargetX(panel.getLeft() + 100);
  panel.setTargetA(255);
  // Seconds, in steps of a quarter.
  panel.setTargetSpeed(0.5);
  panel.gotoTarget();
}

panel.onTargetReached() {
  System.debugString("arrived", 0);
}
```

Call only the `setTarget` functions you need; what you leave out stays as it is.
`cancelTarget` stops a move, and `isGoingToTarget` says whether one is under
way.

## A timer

A `Timer` calls `onTimer` again and again, every so many milliseconds. Make it
with `new`, and delete it when the script unloads.

```maki
#include <lib/std.mi>

Global Timer blink;
Global Layer light;

System.onScriptLoaded() {
  light = getScriptGroup().findObject("light");
  blink = new Timer;
  blink.setDelay(400);
  blink.start();
}

System.onScriptUnloading() {
  blink.stop();
  delete blink;
}

blink.onTimer() {
  if (light.isVisible()) light.hide();
  else light.show();
}
```

Stop a timer you do not need, such as one that only animates while a track
plays: start it in `onPlay` and stop it in `onPause` and `onStop`.

## An animated layer

An `animatedlayer` shows one frame of a strip of pictures at a time. The script
chooses which frames play, how fast, and whether they repeat.

```maki
#include <lib/std.mi>

Global AnimatedLayer reel;

System.onScriptLoaded() {
  reel = getScriptGroup().findObject("reel");
  reel.setStartFrame(0);
  reel.setEndFrame(reel.getLength() - 1);
  // Milliseconds for each frame.
  reel.setSpeed(60);
  reel.setAutoReplay(true);
}

System.onPlay() {
  reel.play();
}

System.onPause() {
  reel.pause();
}

System.onStop() {
  reel.stop();
}
```

`gotoFrame` shows one frame and stops there, which is how a picture can follow a
value: `reel.gotoFrame(System.getPosition() / 1000 % reel.getLength());`
