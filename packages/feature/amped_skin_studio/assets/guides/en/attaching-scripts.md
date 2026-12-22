# Attaching a script to the skin

A compiled script does nothing until the skin's XML loads it with a `script`
element. The element goes inside a `groupdef`, and the script then belongs to
every group made from that definition.

```xml
<groupdef id="player.controls">
  <button id="play" action="PLAY" image="controls.play" x="0" y="0"/>
  <text id="status" x="0" y="24" w="120" h="14" default=""/>
  <script id="controls" file="scripts/status.maki" param="blue"/>
</groupdef>
```

Put the group on a layout where you want it:

```xml
<layout id="normal" w="300" h="120">
  <group id="player.controls" x="10" y="10"/>
</layout>
```

## What the script sees

* `System.getScriptGroup()` is the group the script was loaded into. Look up
  objects from it with `findObject("id")`, so the script works however many
  times the group is used.
* `System.getParam()` is the text of the `param` attribute. Use it to tell two
  uses of one script apart, or to name the objects it should work on.

```maki
#include <lib/std.mi>

Global GuiObject target;

System.onScriptLoaded() {
  // param="play" makes this script work on the object named play.
  target = getScriptGroup().findObject(getParam());
}
```

## The file

`file` is the compiled `.maki`, relative to the folder of `skin.xml`. The studio
writes it beside the `.m` when you compile. A script that does not compile is
left as it was, and Export refuses a project whose source is newer than its
compiled file.
