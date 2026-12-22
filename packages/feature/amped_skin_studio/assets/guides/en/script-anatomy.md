# Anatomy of a script

A Maki script is one `.m` file. **Compile** turns it into a `.maki` file of the
same name, and that compiled file is what the skin runs. Keep both in the
project: the `.m` is what you edit.

A script has five parts, usually in this order.

```maki
// status.m: shows what the player is doing in a text object.

#include <lib/std.mi>

// Globals: they live as long as the script does.
Global Group group;
Global Text status;

// Runs once, when the group the script belongs to is ready.
System.onScriptLoaded() {
  group = getScriptGroup();
  status = group.findObject("status");
  status.setText("Ready");
}

// Runs when the skin is taken down.
System.onScriptUnloading() {
  status = null;
}

// Handlers: the rest of the script waits for events.
System.onPlay() {
  status.setText("Playing");
}

System.onStop() {
  status.setText("Stopped");
}
```

## Header comment

A comment at the top saying what the script is for. It is only for people.

## Includes

`#include <lib/std.mi>` declares the classes, such as `Button` and `Timer`,
and their functions and events. Nearly every script needs it. You can include
files of your own too: `#include "lib/shared.m"` is read from the folder of the
script.

## Globals

A `Global` keeps its value between events. Objects of the skin are usually
looked up once and kept in globals.

## Loading and unloading

`System.onScriptLoaded()` is where a script looks up its objects, sets their
first state and starts its timers. `System.onScriptUnloading()` is where it
stops timers, saves settings and deletes what it made with `new`.

## Handlers

Everything else is written as a handler: `object.onSomething() { ... }`. See
[Events and handlers](events-and-handlers).
