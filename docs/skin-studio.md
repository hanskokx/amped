# Skin studio

**Status: design.** Nothing here is built yet. This document maps what the
repository already has, fixes the shape of the skin studio and splits the work
into pull requests. Each phase that lands updates the area documents it
touches ([architecture.md](architecture.md), [features.md](features.md),
[../GLOSSARY.md](../GLOSSARY.md)) and then trims this file to what is still
ahead.

The request: make classic and modern skins (modern ones with Maki scripts) and
custom cursors, including animated ones, in a studio that runs on the website
and, on the desktop only, inside the app. Writing, debugging and compiling Maki
is part of it, with the editor features people expect from a code editor and a
reference guide beside it. One studio holds both kinds, and a project can
be converted between them where that is safe.

## What exists

| Need | What is in the repository |
| --- | --- |
| Maki compiler | `amped_maki` (core): `compileMaki(path, includeDirectories, onWarning)` turns `.m` source into `.maki` bytes; `makic` is its command line. A full compiler, not only a runtime. The skin headers are embedded (`wasabi_headers.g.dart`), so a script needs no setup. |
| Maki language tables | `amped_maki`: `makiClasses` (class, GUID, parent, members with parameter types and return type), the members Amped's runtime implements (`runtime_members.g.dart`), and `MakiClassInfo` / `MakiMemberInfo`. |
| Maki runtime | `amped_wasabi/lib/src/maki`: `MakiVm` runs `.maki` binaries. It has a `log` sink, an instruction budget against runaway handlers and a `trace(script, ip, opcode, depth)` hook called before each instruction, and (phase 5) a `MakiDebugger` with breakpoints, stepping, the call stack and variables. |
| Modern skin loading | `amped_wasabi`: `WasabiArchive` (a `.wal` zip with `skin.xml`), a forgiving XML reader, `WasabiSkinData`, `WasabiView` (the renderer) and `WasabiPreview`. |
| Classic skin loading | `amped_classic_skin`: the loader, `ClassicSkinData`, `SkinFormats`/`SkinArchiveDecoder`/`SkinFileConverter` (Bamp and Audacious skins convert into the classic file set), and the renderer. |
| Cursors | Classic skins: the `SkinCursor` enum names the 29 slots and their file names (`normal.cur`, `posbar.cur`, ...); the loader decodes a skin's cursor files through the `custom_cursor` fork. Modern skins: `WasabiSkinData` reads `cursor` elements and `WasabiView` asks the skin for a named cursor. The macOS Quick Look extension (`macos/CursorPreview`) reads `.cur`, animated `.ani`, Xcursor and `.crs`, but in Objective-C, not in Dart. `amped_cursor` is the Dart reader and writer of `.cur` and `.ani`. |
| A studio to copy | `amped_vis_studio` (feature) is the visualizer studio: a Flutter UI that is the website's studio page (a Flutter web app, `website/studio_app`, built by `website/tool/build_studio.sh`, embedded in a Jaspr page) and a window of the app (`StudioFlow`, mounted by `dialog_specs.dart`). A `StudioBackend` carries what only one host can do; `StudioFeatures` switches the UI per host. It has a code editor (`PresetCodeController`: syntax colors, error mark), tabs, a reference drawer rendered from Markdown, a preview renderer and a controller/session/document model. |
| A website | `website/`: a Jaspr static site (home, privacy, terms, `/studio`) on App Engine static handlers, plus the studio Flutter web app. |

Gaps that matter for this work:

1. `compileMaki` reads files with `dart:io` and raises one `MakiCompileError`
   whose message is `path:line: text`. It has no in-memory source provider, no
   column, no severity, no error recovery (the first error stops it), and no
   token or symbol output. Warnings are strings.
2. `compiler.dart` and `wasabi_archive.dart` import `dart:io`, so neither
   compiles for the web as is. The runtime (`MakiVm`) is Flutter code and
   needs a check of its own imports.
3. The VM can trace instructions but cannot stop, step or show variables.
4. Nothing writes a skin: no classic or modern archive writer, no skin
   project model, no XML serializer. Skins are only read.
5. The `.cur`/`.ani` codec in Dart is `amped_cursor` (phase 6, formats).
6. Skin images are BMP, PNG and JPEG read by the loaders. The classic image
   layouts (which sprite sits where in `main.bmp`, `titlebar.bmp`, ...) were in
   widget code only; `amped_skin_project` now holds data tables of the main
   ones (`classicSprites`, `ClassicWindow.elements`), written from that code.
   They are not generated from it, so a change to a window's sprites there
   must change the table too.

## Decisions

### Packages

Per [architecture.md](architecture.md), shared pieces go to core and a feature
never depends on another feature.

| Package | Layer | Holds |
| --- | --- | --- |
| `amped_maki` (exists) | core | The language: compiler, tables. Gains structured diagnostics, an in-memory source provider and a language-service API (below). Stays pure Dart and web-safe. |
| `amped_skin_project` (new) | core | The project model and the archive writers: what a skin project is, how it is read from an existing skin, validated, converted between kinds where safe and exported to `.wsz` / `.wal`. Pure Dart, web-safe, no Flutter. |
| `amped_cursor` | core | Reading and writing `.cur` and `.ani`, the frame model with hotspots and timing, PNG conversion. Pure Dart, web-safe. |
| `amped_skin_studio` (new) | feature | The UI: project shell, code editor, asset and cursor editors, console, reference, preview. A `StudioFlow` for the app, the same widgets for the website. |
| `amped_wasabi`, `amped_classic_skin` (exist) | core | Renderers used for live preview. `amped_wasabi` gains the debugger hooks in the VM. |

`amped_skin_studio` must not depend on `amped_vis_studio`. What the two share
lives in the core package `amped_studio_ui` (architecture rule 5): the split
bar (`SplitBar`, which the visualizer studio draws with its own painter and the
skin studio's `SplitPane` draws as a line), the tab strip, and the panel
header. It holds no text: every label is a parameter. The visualizer studio's
panel chrome, fields, toasts and Markdown reference view stay in
`amped_vis_studio/lib/src/ui` and `reference` because they are drawn with its
own theme and tied to its controller; the skin studio does not use them. They
move into `amped_studio_ui` when the skin studio needs them.

Every new package gets a layer in `tool/ci/check_dependencies.dart` and adopts
`arcane_analysis` in the same pull request. `amped_skin_studio` is a Flutter
package with its own ARB catalog from the start (the visual studio is on the
localization gate's exempt list; the new package is not added to it).

### Project model

A **project** is a folder of files plus a manifest, not an archive.
Editing happens on a virtual file system (`SkinFiles`: a map of path to bytes
with change notifications), loaded from a folder, an installed skin or a
dropped archive, so the same model runs on the desktop and in the browser.
On the desktop the folder is the source of truth and edits are written back; on
the web it is held in memory and saved as a draft in the browser's storage and
as a downloaded archive.

```
SkinProject
  kind: classic | modern          // which editor and which export
  files: SkinFiles                // all paths relative, normalized
  manifest: name, author, version, comment
  modern only: entry skin.xml, scripts/*.m, compiled scripts/*.maki
  classic only: the fixed bitmap set, optional text files, cursors/*.cur|ani
```

Classic projects are the bitmap set a classic skin has (main, titlebar,
buttons, volume, balance, position bar, mono/stereo, play/pause, numbers,
text, equalizer, playlist, mini browser, video, general-purpose window) plus
the text files that style the playlist and visualization colors and the
optional region file, plus cursor files. A classic skin has no scripting; the
studio edits sprites in context (the sheet beside the window it builds).

Modern projects are `skin.xml` and the XML it includes (containers, layouts,
groups, layers, buttons, sliders, animated layers, drawers, snap points,
relative positions, color themes), images, `.m` sources and their `.maki`
binaries. A script is attached to a group through a `script` element that
names a compiled file, so the project keeps source and binary in step: the
compile step writes `scripts/<name>.maki` beside `<name>.m`.

**Switching kind.** The studio has one project open at a time, and a
conversion always makes a *new* project from the old one; it never edits in
place. The studio shows what will be kept and dropped, or why the conversion
is refused, before anything happens; the new project replaces the old one only
after the question about unsaved changes, and is itself unsaved.

**Drawing.** A `.bmp` or `.png` opens in a drawing editor (`BitmapDocument`
holds the pixels, apart from the widgets): pencil, eraser, fill, color picker,
rectangle selection with copy and paste, undo and redo, whole-number zoom, a
pixel grid, and on a classic skin's bitmaps the sprites' outlines and a list
to jump to one. A `.bmp` is written back as a 24-bit `.bmp` without
transparency; a `.png` keeps its alpha. Ctrl or Cmd+Shift+G switches between
an image and the code. A preview that is on is put on again after each change.

Classic to modern always works (`SkinProject.toModern()`): the classic
files are kept as they are in a folder `classic/`, every sprite of a present
bitmap is defined as a modern bitmap (`classic.<sprite id>`), and each classic
window (main, equalizer when `eqmain` exists, playlist frame when `pledit`
exists) becomes a container with one `normal` layout of layers, buttons,
toggle buttons and sliders at the classic positions. The result has no script
and loads in the modern loader (tested). It does not draw what the classic
player draws in code: the time digits, the song title, the visualizer, the
playlist list and the equalizer sliders are not elements yet. The returned
`ConversionReport` lists what was kept, generated and dropped (nothing).

Modern to classic is allowed only when a strict check passes, because a
modern skin can be any shape and most have no classic equivalent.
`SkinProject.classicEligibility()` returns `ClassicEligible` or
`ClassicIneligible` with a list of **blockers**, each a code
(`ConversionBlockerCode`), the file and the element or bitmap at fault; the
core has no English, the studio words them. The check reads `skin.xml` and its
includes and passes a skin only if all of these hold:

- There is no script: no `script` element, no `.m` or `.maki` file. (Earlier
  text called scripts a warning; the decision is that an eligible skin has
  none, so the studio offers to remove them as a separate step.)
- The windows are the classic set: a `main` container, optionally `eq` and `pl`,
  each with exactly one layout `normal` at the classic size (275x116, the
  playlist frame 275x232). No other container, no shade or other layout.
- Every `bitmap` is a classic sprite at its classic rectangle on a classic
  bitmap file, and one file per bitmap.
- Every element is one the classic window has, with the same tag, position,
  size, sprites and action as the table (`ClassicWindow.elements`), no more,
  no fewer (an element whose sprites are not defined may be left out), and no
  attribute besides those. A text field, group, vis, extra button, relative
  position, region or alpha is a blocker.

In practice only skins made by `toModern()` and left alone, or hand-written
to the same table, pass. `SkinProject.toClassic()` runs the check first and
returns `ConversionRefused(blockers)` when any exists, so no screen can skip
it; otherwise `ConversionDone` with the new project and a report (bitmaps and
files from `classic/` kept; the XML dropped). A classic to modern to classic
trip returns the same files byte for byte. A skin that fails is never
converted approximately; the studio offers to start a blank classic project
instead.

Not in the tables: `genex`, `mb` and `avs`. The player draws nothing from them,
so they are carried over as they are. The band sliders' tracks show one picture
in a converted skin: a modern slider cannot change its track with its value. Also not in the
tables or checks yet: the shaded layouts, the playlist's resize pieces, and a
bitmap file's pixel size in the eligibility check.

Classic skins from Bamp and Audacious already convert into the classic file
set on import (`SkinFileConverter`); the studio opens them as classic
projects, converted, and says so.

### Workspace layout

The studio's main area is a tabbed workspace, and each tab is one open file
of the project, whatever its kind: a Maki or XML file in the code editor, an
image in the graphics editor, a cursor in the cursor editor, the reference in
its own tab.

- **Tabs.** Any number of files stay open at once. Tabs are dragged to reorder
  them, closed with a middle click or a close button, and show a dot for
  unsaved changes and an error mark for a file with errors
  (`SkinStudioController.hasError`). A file tapped in the tree opens in the
  preview tab (italic title), which the next file tapped takes over; tapping it
  again, changing the file or splitting it keeps the tab. Open tabs and their
  positions are restored with the project.
- **Quick switching.** Each file that has both a graphic and a code side
  (a modern skin's XML and the images it names, a classic sprite sheet and
  its text file) offers a one-key switch between its graphics view and its
  code view, plus a command palette and `Ctrl/Cmd+P` to jump to any file or
  symbol. Switching keeps scroll position and selection on each side.
- **Side by side.** Two tabs can be shown at once: Shift, Ctrl or Cmd click a
  second tab, then split vertically (left and right) or horizontally (top and
  bottom). The split belongs to those two tabs: another tab is shown on its
  own, and going back to either one shows the pair again, each in its pane.
  Working in a pane makes its file the active one. The divider is dragged to
  resize and double-click resets it to half. The common case is the graphics
  editor beside the code editor. Still to do: dragging a tab to split, and
  remembering sizes.
- **Panels in tabs.** The preview, the console and the reference
  (`StudioPanel`) can each have a tab, and so be split with a file or with each
  other. The preview pane draws the skin without playing it: a classic skin's
  windows from its bitmaps (`ClassicWindowView`), a modern skin loaded by the
  host from a folder of its own and shown by `WasabiSkinPreview`, loaded again
  a moment after a file changes.
- **Linked panes.** A graphics pane and a code pane act on the same project.
  The parts of a modern picture are the `bitmap` elements that cut them
  (`skinBitmaps`): clicking a part with the select tool picks it, Show in XML
  goes to its element, and the caret in that element, or in one whose `image`
  or `thumb` names it, picks it in the picture. A classic bitmap can be shown
  beside the windows it builds (`ClassicWindowView`), where clicking a part
  opens its bitmap with that part picked. The windows are drawn from the
  layout tables of the conversion, with only what a slider or toggle shows at
  rest.

The split pane and the tab bar live in `amped_studio_ui`, where the visualizer
studio can also use them. A narrow window should collapse a split to tabs,
since the website can be small.

### Editor

The editor is one new widget for Maki, built on the visual studio's
`TextEditingController` approach (spans produced in `buildTextSpan`), because
no Flutter code-editor package is in the workspace and adding one for a
language it does not know saves little. It is a custom editor with:

- **Syntax highlighting** from a Maki tokenizer in `amped_maki`: keywords,
  types, class names from the tables, constants, strings, numbers,
  preprocessor lines (`#include`, `#define`), comments, handler names.
- **Diagnostics** from the compiler as the user types (debounced), underlines
  and a Problems list. Needs the compiler change below.
- **Completion**: classes, members of the class of the expression before the
  dot, event handler signatures for `object.onEvent(...)`, locals and globals,
  include paths, and the ids of objects in the project's XML for
  `getObject("...")` / `findObject("...")` string arguments.
- **Hover and signature help**: a member's signature, return type and, when
  the reference has one, its description.
- **Go to definition and find references** for functions, globals and
  included symbols; **outline** of globals, functions and handlers.
- **Formatting**: a formatter in `amped_maki` over the token stream (indent,
  brace and spacing rules, `// comments` kept in place).
- **Editing**: line numbers, bracket matching, auto-indent and auto-close,
  comment toggle, multiple documents in tabs, find and replace, undo/redo (the
  text field's own).

All of the above is built. Signature help shows under the editor while the
caret is in a call (Ctrl+Shift+Space asks for it). Find references (Shift+F12)
looks through every script that sees the declaration and lists the uses beside
the console. The outline (Ctrl or Cmd+Shift+O) lists what the open script
declares, Ctrl or Cmd+T goes to a declaration of any script, and Ctrl or
Cmd+Shift+P opens the command palette.

- **XML** of a modern skin is colored and completed (`completeSkinXml` in
  `amped_skin_project`): element names, the closing tag, attribute names, and
  inside quotes the ids of bitmaps, cursors, fonts and groups and the files of
  the skin. A `file` that names nothing is underlined and listed with the
  problems. The element and attribute names are generated from the skin loader
  with the schema (`skin_xml_elements.g.dart`).

The language service is a pure API in `amped_maki`, so it is tested without a
widget and can later move to a worker isolate (web: a web worker) without
changing callers:

```
class MakiSource { Map<String,String> files; String entry; }   // in memory
class MakiDiagnostic { path, line, column, length, severity, message, code }
class MakiAnalysis { tokens, symbols, diagnostics, binary? }
MakiAnalysis analyzeMaki(MakiSource source, {HeaderOverrides? headers});
List<MakiCompletion> completeMaki(MakiAnalysis, MakiPosition);
MakiHover? hoverMaki(MakiAnalysis, MakiPosition);
MakiDefinition? definitionOf(MakiAnalysis, MakiPosition);
String formatMaki(String source);
```

**Compiler changes** (phase 1, in `amped_maki`, behind the existing
`compileMaki`, which keeps its signature and tests):

1. A `MakiSourceProvider` interface (`read(path)`, `resolveInclude(from,
   name)`) with a file-system implementation (what exists) and an in-memory
   one. `dart:io` moves to the file-system implementation, which is imported
   conditionally, so the package compiles for the web.
2. `MakiCompileError` gains `path`, `line`, `column`, `length`; its `message`
   and `toString` stay as they are so `makic` output does not change.
3. Collect more than one diagnostic: after an error in a statement, skip to
   the next `;` or `}` and carry on. Warnings become structured too.
4. Keep the token stream and a symbol table (declarations with positions) as
   by-products, instead of throwing them away.

### Compile, run and debug

- **Compile** is `analyzeMaki`; a successful run writes the `.maki` into the
  project beside its source. Export refuses to package a project with a
  source newer than its binary or an error in it.
- **Console**: a panel that receives the VM's `log`, script `messageBox` and
  trace output, compiler messages (clickable to the line), and runtime errors
  with the handler and script name. This is the first debugging aid and ships
  with the first runnable preview (phase 3).
- **Run in preview**: the studio loads the project into the same renderer the
  app uses (`WasabiView` for modern, the classic renderer for classic) with a
  scripted fake player (play/pause/seek, a track with title and length, a
  synthetic spectrum), so events fire. Editing a script and compiling reloads
  the script in the running preview without restarting it.
- **Stepping debugger** (phase 5): the VM gets a debugger interface (pause
  before an instruction, resume, step into/over/out, breakpoints keyed by
  script, line) and compiled output carries a line table (`ip → line`), written
  as a separate sidecar so `.maki` files stay byte-compatible with other
  players. The UI shows the call stack, globals and locals by name, and a
  watch list. Until the panel exists the trace hook is available as a "log
  every handler call" toggle in the console.

  The core is built (no studio UI yet):
  - `analyzeMaki(..., debugInfo: true)` returns a `MakiDebugInfo` beside the
    binary: the source files, an entry for the start of each statement (file,
    line, column per code offset), the functions and handlers with their code
    ranges, and the names of globals, arguments and locals. It has `toJson`
    and `fromJson` for saving it next to the `.maki`. The binary is the same
    with or without it (a test compares them).
  - `MakiDebugger` (`amped_wasabi`) attaches to a `MakiVm`: breakpoints by
    file and line (a line without code moves to the next one with code),
    pause, resume, step over, step into, step out, the call stack with
    function names and source positions, the globals and the locals and
    arguments of any frame with their values as text, and a watch of a
    variable name (no expressions). `MakiDebugController` wraps it for a UI:
    a state (`MakiDebugRunning`, `MakiDebugPaused` with the position,
    `MakiDebugFinished`), a stream of events, a watch list and the commands.
    Pure Dart.
  - Without a debugger the VM does no extra work: the loop reads one flag it
    already read for the trace hook.
  - The VM is synchronous, so a stop suspends the handler instead of blocking:
    the call that ran it returns, and a command continues it. Limits: only the
    outermost handler of an event can stop (a handler that a script's native
    call runs inside another runs through), a stopped handler's answer to its
    event is lost, and locals are static in MAKI, so a function open twice
    shows one set of values.

### Reference guide

Built. The reference panel has two halves. **Guides** are how-tos written for
this repository, Markdown under `amped_skin_studio/assets/guides/<language>/`,
shown by `MarkdownView` (`amped_studio_ui`); a test compiles every `maki`
example in them. **Classes** is made from `makiClasses`, with what each member
is for from `assets/reference/<language>/members.json`, keyed `Class.member`;
a member without a description shows its signature alone. Only English is
written so far.

It sits beside the editor or in a tab of its own. Still to do: linking a
member from the editor's hover to its entry.

### Cursors

`amped_cursor` (built) models a cursor as `CursorImage` (RGBA pixels, size,
hotspot), `CursorFrame` (one picture in one or more sizes) and
`AnimatedCursor` (frames plus steps; a step is a frame index and a time in
jiffies, 1/60 s, so a frame can repeat with different times). It reads and
writes:

- `.cur`: an icon directory of images (DIB with AND mask at 1, 4, 8, 24 and 32
  bits, or PNG payloads), each with a hotspot. Both are read. Writing defaults
  to a 32-bit DIB with an AND mask, which every reader takes, old ones
  included; PNG payloads are an option.
- `.ani`: a RIFF `ACON` container with an `anih` header, a `rate` chunk (per
  step display time in jiffies), an optional `seq ` chunk (frame order, left
  out when the steps are the frames in order) and a `LIST fram` of `icon`
  chunks that are `.cur` data, plus `LIST INFO` for the name and author.
- Reading returns a sealed `CursorRead` and never throws; failures carry a
  `CursorProblem` and no text. `CursorLimits` bounds sizes (256 pixels),
  frames, steps and total pixels before memory is spent.
- PNG: `cursorImageFromPng`, `cursorImageToPng` and
  `animatedCursorFromPngs` convert single images and frame sets. Sprite strips
  and GIF import are left to the editor.

A frame's picture can have layers like any other picture's. The project file
keeps them under the cursor's path and the frame's number (`path#3`); the
cursor file holds the layers laid over each other.

Authoring is the drawing editor with a hotspot tool (`CursorDocument` holds
the frames, `CursorEditor` shows them), a strip of frames for an animated
cursor (duplicate, remove, reorder, time each, show the one before faintly,
undo), import from PNG files, a GIF (with its frame times) or a strip of
square frames, and a moving preview at real size on
a light and a dark ground. Only the largest size in a file is drawn on; the
others are kept, their hotspot moving with it. A still cursor is made animated
by adding an `.ani` beside it, which the classic player takes first, so no
reference to the `.cur` breaks.

A classic project lists the cursor files a classic skin can carry
(`classicCursorFiles`), with a way to draw each one that is missing or bring
one in from outside the skin. A modern project lists its cursor files and can
add or import one under `cursors/`; each gets a `cursor` element in
`skin.xml` (`skinXmlWithCursor`), and making it animated points that element
at the `.ani`. A list of the skin's elements with an id sets and clears the
`cursor` attribute that uses it (`skinCursorTargets`, `withSkinCursor`),
leaving the rest of the XML as it was. The
preview draws the frames itself, so it looks the same in a browser, where
there is no native cursor from bytes.

The classic player takes `<slot>.ani` files as well as `.cur` (see open
points below).

### Export and packaging

- Classic: a zip with the `.wsz` suffix, files at the archive root, names as
  the loaders expect (case preserved, lower-cased on read).
- Modern: a zip with the `.wal` suffix, `skin.xml` at the root or in one top
  folder, the compiled scripts included, sources optionally included
  (default: yes, so the next author can read them).
- Validation before export (`SkinProject.validate()`, listed in the studio's
  Problems list, each with a jump to its file): errors block Export, warnings
  do not. Save writes the project as it is.
  - Every file `skin.xml` and its includes name exists (comments aside). A
    missing file of an `include`, `bitmap`, `script`, `cursor` or color theme
    is an error; any other (a font the system may have) is a warning.
  - Every script compiles. A script is a `.m` that has a `.maki` beside it or
    that no other script includes (`SkinProject.scripts`).
  - No script, and no file of the project it includes, is newer than its
    `.maki`. `SkinFiles` keeps each file's time, from the folder or archive it
    was opened from; a stale `.maki` is packed with an earlier time, so it is
    still known to be stale when the archive is opened again.
  - Every classic bitmap the loader reads is large enough (`classicSheets`):
    smaller than the player can draw from is an error, smaller than usual (a
    volume strip without its thumb) is a warning. A bitmap whose size cannot be
    read is an error.
  - The skin has a name; a modern skin's is in `skin.xml`.

  The bundled modern skin fails the script check: its `init_Playlist.m`
  includes a `gen_pageguids.m` it does not carry.
- **Install**: in the app, "Use this skin" hands the exported bytes to
  `SkinManager` through a studio contract the app implements (a feature never
  depends on `amped_skins`), then the skin is active. On the web, the archive
  downloads.
- **Studio projects.** Save writes a `.ampskin` file (`SkinStudioFile`): a
  zip with the skin's files under `skin/`, the layers of the pictures that
  have them under `layers/`, and `studio.json` with the kind, name, file
  times, open tabs and breakpoints. A picture among the skin's files is always
  its layers laid over each other, so Export and Preview read nothing else.
  Opening a skin archive or folder leaves it as it is: the first Save asks
  for a project file. A conversion to the other kind starts without layers.
- Open from: a folder (desktop), an installed skin, a dropped archive, or a
  blank starter. New asks for the kind. A new modern skin is a `skin.xml` with
  its name. A new classic skin has every bitmap the player draws, at its full
  size, painted by the studio's own code (`classicStarterFiles`), with
  `pledit.txt` and `viscolor.txt`; it has no `nums_ex.bmp`, `region.txt` or
  cursors. The bundled base skins can be offered as editable templates
  (decided).

### Hosts

The studio follows `amped_vis_studio`'s split:

- `StudioBackend` equivalent (`SkinStudioBackend`) carries what differs:
  storage (a folder on the desktop; browser storage and downloads on the web),
  install (app only), the compiler worker (isolate on the desktop, web worker
  on the web), and file pickers.
- **Desktop-only in the app.** The studio opens as a window from a menu item
  that exists only on desktop; on the phone the shell never builds it. The
  contract and the menu entry are gated by `PreferencePlatform`-style desktop
  checks, as other desktop-only windows are.
- **Website.** The repository has a website (`website/`, Jaspr) and already
  embeds a Flutter web build of a studio. The skin studio is a second Flutter
  web app, `website/skin_studio_app`, built by a sibling of `build_studio.sh`
  and embedded in a new `/skin-studio` page, with the handler lines added in
  `website/app.yaml`. It shares code with the app by being the same package
  (`amped_skin_studio`), not a port. Limits on the web: no folder access
  beyond what the browser's file APIs give (drop and download), no install
  button, compile in a web worker. Web safety is the reason `amped_maki`,
  `amped_skin_project` and `amped_cursor` must stay pure Dart without
  `dart:io`.

A web build of the preview needs `amped_wasabi` and the classic renderer to be
web-safe. `wasabi_archive.dart` imports `dart:io`; phase 3 checks and removes
that (and any other `dart:io` use in those packages) or the website's first
version previews with a simplified renderer and says so.

### Other code editors

People who prefer their own editor get the same language service as the
studio.

**Maki: `makils`.** A language server in `amped_maki` (`bin/makils.dart`, the
protocol in `lib/src/lsp/`; none of it is part of the web-safe
`amped_maki_core` library). It speaks the Language Server Protocol over
standard input and output, with full-text synchronization, and offers:

- diagnostics from `analyzeMaki`, every problem of a script at once, for the
  open scripts and for the includes they read;
- completion (also after `.`), hover, go to definition (an `#include` opens
  the file), references and the document outline;
- formatting with `formatMaki`.

Includes are read from disk next to the script, and from the folders of the
`MAKI_INCLUDE` environment variable (separated like `PATH`); the skin headers
are built in. An open editor buffer is used instead of the file on disk, so an
unsaved include is seen at once. Run it from a checkout of the repository:

```sh
cd packages/core/amped_maki
dart run bin/makils.dart
```

or compile it once and point the editor at the executable
(`dart compile exe bin/makils.dart -o makils`).

- **VS Code.** `editors/vscode-maki` is an extension: highlighting for `*.m`
  and `*.mi`, and a client that starts `makils`. It is not published; build and
  install it from the repository:

  ```sh
  cd editors/vscode-maki
  npm install
  npx vsce package
  code --install-extension maki-0.1.0.vsix
  ```

  CI builds it too (the `vscode_extension` job) and keeps the `.vsix` as the
  `maki-vscode-extension` artifact of the run, so a pull request's build can be
  installed without building.

  Setting `maki.server.path` names the `makils` executable (default `makils`
  on the `PATH`); with `dart` there, set `maki.server.args` to
  `["run", "amped_maki:makils"]` and open the checkout as the workspace.
  `maki.includePaths` becomes `MAKI_INCLUDE`. "Maki: Restart Language Server"
  restarts it. [editors/vscode-maki/README.md](../editors/vscode-maki/README.md)
  has the full manual build and install steps and troubleshooting. Its class colors are a fixed list in the grammar; the server's
  semantic information does not color text.
- **Neovim** (0.11 or later):

  ```lua
  vim.filetype.add({ extension = { m = "maki", mi = "maki" } })
  vim.lsp.config("makils", {
    cmd = { "makils" },
    filetypes = { "maki" },
    root_markers = { "skin.xml", ".git" },
  })
  vim.lsp.enable("makils")
  ```

  (`.m` is also Objective-C and MATLAB; set the filetype per project if you
  edit those.)
- **Helix**, in `languages.toml`:

  ```toml
  [language-server.makils]
  command = "makils"

  [[language]]
  name = "maki"
  scope = "source.maki"
  file-types = ["m", "mi"]
  roots = ["skin.xml"]
  comment-token = "//"
  language-servers = ["makils"]
  ```
- **Any other editor with an LSP client**: run `makils` with no arguments, as a
  server on stdio, for the files `*.m` and `*.mi`.

**Modern skin XML: the skin schema.** `amped_wasabi/schema/wasabi-skin.xsd` is
an XML Schema for `skin.xml` and the files it includes. It is generated by
`dart run tool/gen_skin_schema.dart` (in `packages/core/amped_wasabi`) from
the source of the skin loader: the elements it switches on and the attributes
it reads. `test/skin_schema_test.dart` fails when the committed file is not
what the tool makes, so a change to the loader has to bring the schema along.

What it says is what Amped understands, and the loader is forgiving, so the
schema is too: every known element may hold any known element, every known
attribute is a string, and an attribute the loader does not read is allowed
(`skininfo` holds free fields). An element the loader does not know is an
error. It is written for lower-case names and one root element, `WasabiXML`;
the original player is not case sensitive, so a skin that writes `<Button>`
shows errors an editor can be told to ignore. Elements with a prefix
(`<wasabi:titlebar>`) are accepted when the file declares the prefix as an
XML namespace. Included files are fragments with several top-level elements,
which XML does not allow; wrap them in `<WasabiXML> ... </WasabiXML>`, which
the loader reads the same way. The test checks the bundled Amped Modern skin
against the schema (with `xmllint`, when installed) apart from a short list of
elements that skin uses and Amped does not understand.

To use it, associate a file with the schema:

- **VS Code** with the XML extension by Red Hat, in `settings.json`:
  `"xml.fileAssociations": [{"pattern": "**/*.xml", "systemId": "/path/to/amped/packages/core/amped_wasabi/schema/wasabi-skin.xsd"}]`
  (narrow the pattern to the skin's folder), or per file add
  `xsi:noNamespaceSchemaLocation="/path/to/wasabi-skin.xsd"` with
  `xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"` to the root element.
- **Neovim** with the `lemminx` language server: the same `xml.fileAssociations`
  setting, passed as its `settings`.
- **Helix** with `lemminx` configured as an XML language server: the same.
- **Command line**: `xmllint --noout --schema wasabi-skin.xsd skin.xml`.

### Risks and open questions

- **Preview fidelity** on the web depends on the renderer packages being
  web-safe; the check is cheap and happens first in phase 3.
- **The compiler's error recovery** is the largest change in `amped_maki`;
  without it the editor still works but shows one diagnostic at a time.
- **Header coverage**: the embedded headers lack some script libraries (see
  `amped_maki/headers/README.md`). Completion and diagnostics are only as good
  as the headers; includes from the project's own `lib/` folder are supported
  through the source provider.
- **Licenses**: example scripts and starter skins are original; third-party
  documentation is not redistributed. The base skins in `assets/skins` may be
  offered as editable templates (decided).
- **Animated cursors in classic skins**: the player should animate them
  (decided), and the code now does: the `custom_cursor` fork decodes
  `.ani` and plays its frames, choosing the decoder by the bytes. The classic
  loader (`skin_loader.dart`) looks for each slot's `<slot>.ani` before its
  `.cur` (`SkinCursor.animatedFileName`), so an animated cursor in a skin is
  shown. Not yet run by hand on every desktop platform. Modern skins have not
  been checked: `WasabiSkinData` reads `cursor` elements.
- **Debugger line table** is an extension of compiler output; it must not
  change the `.maki` binary that other players read.

## Roadmap

Each phase is a pull request that is green and shippable on its own.

| Phase | Delivers | Where |
| --- | --- | --- |
| 0. This document | Design | `docs/` |
| 1a. Language service, foundation | Source provider and a web-safe `amped_maki_core` library, structured multi-error diagnostics with line, column and length, a tokenizer for highlighting; `makic` output unchanged | `amped_maki` |
| 1b. Language service, editing | `MakiLanguageService` (symbols, completion, hover, go to definition, references, outline) and `formatMaki`; heuristic on tokens, no compile | `amped_maki` |
| 2. Project model | `SkinFiles`, `SkinProject` (open from an archive or a folder), validation, `.wsz`/`.wal` export; round trips of the bundled skins. Conversion between kinds needs the classic sprite tables and comes with the graphics editor (phase 4) | `amped_skin_project` |
| 3. Studio, first slice (desktop) | `amped_skin_studio` behind the `skinStudio` flag: project open, new, save and export; tabs; a split of two files, vertical or horizontal, resizable; Maki editor (colors, problems underlined, completion, format); file tree; reference panel; compile; preview in the player without choosing the skin; a prompt for unsaved changes. The tabs, split pane and panel header are in `amped_studio_ui`, shared with the visualizer studio; the console (compile results, preview start and stop, later the debugger's output) sits beside Problems. Left for later: the web build | `amped_skin_studio`, `amped_studio_ui`, app |
| 4. Classic editing and kind switching (the conversions land here) | Done in `amped_skin_project`: sprite tables, `toModern`, `ClassicEligibility`, `toClassic`, `ConversionReport`, tested on the bundled skins and with the modern loader. Done in the studio: the drawing editor for sprite sheets, the switch between image and code (side by side with the split), and kind conversion with its report, the sheet beside the window it builds, linked selection and the XML editor service (`completeSkinXml`) | studio |
| 5. Debugger | Done: line-table sidecar (`MakiDebugInfo`), `MakiDebugger` and `MakiDebugController` on `MakiVm`, and the studio's debugger (`SkinDebugSession`: breakpoints on line numbers, current line, step, call stack, variables, watches) on the skin being previewed | `amped_wasabi`, `amped_maki`, studio |
| 6. Cursors | Done: `amped_cursor` (`.cur`, `.ani` read and write, PNG conversion), `.ani` support in the classic loader, and the studio's cursor editor with the classic cursor list. | `amped_cursor`, studio, `amped_classic_skin` |
| 7. Website | Flutter web app and page, web worker for compile, draft storage, download | `website/` |
| 8. Other editors | `makils`, a Maki language server over stdio (diagnostics, completion, hover, definition, references, outline, formatting), and an XML Schema for modern skin files generated from the loader; setup for VS Code, Neovim, Helix and other editors (below) | `amped_maki`, `amped_wasabi`, `editors/vscode-maki` |

The first deliverable that a user can try is phase 3. Phases 1 and 2 land
first because the editor, the preview and the converter all depend on them.
Phase 7 follows phase 3 closely if the renderer packages are web-safe, and
may move ahead of phases 4 to 6.

## Sources used in this review

The review read the repository (the packages named above) and the skinning
tutorial the owner supplied: it describes the classic bitmap set, the
modern skin directory layout, the XML elements and the shape of a Maki
script (header comment, includes, globals, load and unload handlers, event
handlers, `script` elements in groups). Those documents are not part of the
repository and are not redistributed; the guides in the studio are written
fresh.

**The debugger on a preview.** `SkinDebugSession` is the
`WasabiScriptRuntime.observer` while a preview is on. It takes only the
runtimes of the preview's folder, gives each loaded `.maki` the line table the
studio's own compile made (nothing extra is written into the skin), and
attaches a `MakiDebugController`. Breakpoints and watches stay between
previews. The limits of the engine apply: one handler stops at a time and the
others run through.
