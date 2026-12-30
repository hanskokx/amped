# Skin studio

The studio where classic skins (bitmaps), modern skins (XML with Maki scripts)
and cursors are made. It is a desktop window of the app, behind the
`skinStudio` flag. This file says how it works and what is still ahead; words
it uses are defined in [../GLOSSARY.md](../GLOSSARY.md).

## Packages

| Package | Layer | Holds |
| --- | --- | --- |
| `amped_skin_studio` | feature | The UI: tabs and panes, code, drawing and cursor editors, preview, console, reference. It asks the app for files and the preview through `SkinStudioHost`; the app's `SkinStudio` answers. |
| `amped_skin_project` | core | `SkinProject` and `SkinFiles` (all paths relative), the `.ampskin` file, validation, `.wsz` / `.wal` export, the classic sprite and layout tables, conversion between kinds, and the XML editing service. Pure Dart. |
| `amped_cursor` | core | Reading and writing `.cur` and `.ani`. Pure Dart. |
| `amped_maki` | core | The compiler, the language tables, the language service and `makils`. The `amped_maki_core` library is web-safe. |
| `amped_wasabi` | core | Loads and draws modern skins; its VM has the debugger. |
| `amped_shared_ui` | core | The app's design widgets: buttons, menus, fields, panels, icons, split pane, tabs, dialog box, Markdown view and `StudioTheme`, which the skin studio is built inside. They hold no text. |

The classic sprite and layout tables (`classicSprites`,
`ClassicWindow.elements`) are written from the window code of
`amped_classic_skin`, not generated from it: a change to what a window draws
changes the table too.

## Projects and files

A project is one skin of one kind. New makes a modern skin with a `skin.xml`
and its name, or a classic skin with every bitmap the player draws, painted by
`classicStarterFiles`, with `pledit.txt` and `viscolor.txt`. Open takes a
`.ampskin`, a `.wsz`, a `.wal`, a `.zip` or a folder, also dropped on the
window.

The files panel makes new files, readmes and licenses (with starter text), and
in a modern skin adds `.ttf` and `.otf` fonts, picked or dropped on the window
(`addSkinFonts`): each is copied into `fonts/` or the chosen folder and
declared with a `truetypefont` element in `skin.xml`.

- **Studio projects.** Save writes a `.ampskin` file (`SkinStudioFile`): a
  zip with the skin's files under `skin/`, the layers of the pictures that
  have them and their masks under `layers/`, and `studio.json` with the kind,
  name, file times, open tabs and breakpoints, each layer's groups, art, masks,
  styles and paths, and each picture's guides and part map switch. The file says
  version 2 only when it holds what version 1 cannot (groups inside groups,
  clipping, mask settings, group or vector masks, a work path, layer styles),
  so that an
  older studio refuses it rather than losing that; both are read. A picture
  among the skin's files is always its layers laid over each other, so Export
  and Preview read nothing else.
  A new skin asks for its project's name and place first, and is written there
  at once. A new modern skin is a copy of Amped Modern under that name
  (`SkinProject.startingFrom`), scripts and sources included; a classic one is
  drawn by the starter. Opening a skin archive or folder leaves it as it is, and a
  conversion to the other kind starts without layers: the first Save of either
  asks for a project file.
- **Saving.** Save (File > Save, or Ctrl or Cmd+S) writes the file shown, with a
  script's binary, and keeps every other file as last saved; deleted and renamed
  files are written as such with it. "Save all" writes everything. Closing a changed tab asks to save, to put the file back as
  saved (one never saved is removed), or to stay. Leaving the project, closing
  the window and quitting the app (`QuitSequence`) ask about all of them, in a
  dialog over the dimmed window.

## Export and validation

Saving keeps the project; only Export makes a skin Amped can use, and the studio
says which is still to be done. The project file keeps the `fingerprint` of
what was last exported (`SkinProject.fingerprint`), so `ExportState` is
`never`, `changed` or `current`. Until it is current the slim row says so
beside a highlighted "Export as skin" button, and the first save of a skin
never exported explains it once in a bar with its own export button.

- Classic: a zip with the `.wsz` suffix, files at the archive root, names as
  the loaders expect (case preserved, lower-cased on read).
- Modern: a zip with the `.wal` suffix, `skin.xml` at the root or in one top
  folder, the compiled scripts included.
- The studio's export packs only what the skin uses (`exportArchive(onlyUsed:
  true)`, `skin_usage.dart`) and lists the rest in the console. The project
  keeps every file.
  - A classic skin: the pictures, cursors and text files the player reads by
    name.
  - A modern skin: what is reached from `skin.xml` through the file names in
    its XML and compiled scripts, wildcards included. A declared TrueType font
    also needs something to ask for its id, and goes with its declaration
    otherwise. Script sources are not loaded, so they stay out.
  - Where names cannot be known, more is kept: every file of a kind whose
    suffix a script or the XML holds alone (a name built while running), and
    the whole skin where it includes a plugin's XML (`@WINAMPPATH@Plugins`).
  - A readme or license (`isSkinNotes`) is always kept.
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

## Switching kind

The studio has one project open at a time. A conversion makes a new project,
after showing what is kept and dropped or why it is refused; the new one
replaces the old one only after the question about unsaved changes.

Classic to modern always works (`SkinProject.toModern()`): the classic
files are kept as they are in a folder `classic/`, every sprite of a present
bitmap is defined as a modern bitmap (`classic.<sprite id>`), and each classic
window (main, equalizer when `eqmain` exists, playlist frame when `pledit`
exists) becomes a container with one `normal` layout of layers, buttons,
toggle buttons and sliders at the classic positions. The result has no script
and loads in the modern loader (tested). It does not draw what the classic
player draws in code: the time digits, the song title, the visualizer, the
playlist list and the equalizer's graph line are not elements. The returned
`ConversionReport` lists what was kept, generated and dropped (nothing).

Modern to classic is allowed only when a strict check passes, because a
modern skin can be any shape and most have no classic equivalent.
`SkinProject.classicEligibility()` returns `ClassicEligible` or
`ClassicIneligible` with a list of **blockers**, each a code
(`ConversionBlockerCode`), the file and the element or bitmap at fault; the
core has no English, the studio words them. The check reads `skin.xml` and its
includes and passes a skin only if all of these hold:

- There is no script: no `script` element, no `.m` or `.maki` file.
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
converted approximately.

Not in the tables: `genex`, `mb` and `avs`. The player draws nothing from them,
so they are carried over as they are. The band sliders' tracks show one picture
in a converted skin: a modern slider cannot change its track with its value.

## Start page

With no skin open the window shows `SkinStudioStartPage`: the ways to start one
(a classic skin, recommended, a modern skin, marked advanced, or opening a file
or folder) beside the recent ones. File > Close skin returns to it, after asking
about unsaved changes.

`RecentSkins` keeps the last ten skins opened or saved, with their kind, in the
settings (`amped.skin_studio.recent`). A skin whose file is gone is marked Not
found; opening one that cannot be read says so on the page, and each entry can
be removed.

## Workspace

The window has, from the edges in:

- The menu bar (see Menus and keys), and under it a slim row with the skin's
  name and kind, the export note, Preview and Export as skin.
- The file tree at the left, which its header hides. Its + button and right-click menu make a file (a
  script or XML file starts with what makes it one), and duplicate, rename,
  copy, paste and delete one, asking before a delete. F2 renames and Delete
  deletes the focused file. Renaming does not rewrite the XML that names the
  file; the problems list shows what is then missing. In a classic skin, + offers only the
  files a classic player reads, those already there greyed out, and is off once
  all are. An empty pane shows a paintbrush; until the reference has been opened
  once, it also points at the reference's button with a small bobbing arrow.
- In the middle the tabs, a line of what can be done with the shown file
  (Compile for a script, Format for a script or XML) with what was last said about it, and the
  editor. A tab dragged near a side of the editor shows its file in that half
  and leaves the tab bar; the pane's header, dragged back to the bar or closed,
  ends the split. Shift, Ctrl or Cmd click marks a second tab, which the
  command palette splits with the shown one.
- Under the editor one panel with a tab each for Problems, the console and,
  when names are looked up, the references. It is resized by its top edge and
  collapses to its tabs. While every pane shows a drawing, the panel is put
  away (`Reveal` slides it and the file tree).
- At the right one dock, its panel picked by the icons at the window's edge:
  the reference, the outline, the debugger or the cursors. Only those that
  apply to the shown file and the kind of skin are offered.

Each tab is one file or panel. The split pane, tab strip and buttons are in
`amped_shared_ui`.

- **Tabs.** Any number of files stay open at once. Tabs are dragged to reorder
  them, closed with a middle click or a close button, and show a dot for
  unsaved changes and an error mark for a file with errors
  (`SkinStudioController.hasError`). A file tapped in the tree opens in the
  preview tab (italic title), which the next file tapped takes over; tapping it
  again, changing the file or splitting it keeps the tab. Open tabs and their
  positions are restored with the project.
- **Quick switching.** Ctrl or Cmd+Shift+G goes between a picture and code,
  and the command palette, which floats over the studio until Escape or a press
  beside it, to any command. Ctrl or Cmd+P opens it with the files listed too,
  Ctrl or Cmd+Shift+P with the commands alone.
- **Side by side.** Two tabs can be shown at once: Shift, Ctrl or Cmd click a
  second tab, then split vertically (left and right) or horizontally (top and
  bottom). The split belongs to those two tabs: another tab is shown on its
  own, and going back to either one shows the pair again, each in its pane.
  Working in a pane makes its file the active one. The divider is dragged to
  resize and double-click resets it to half. The common case is the graphics
  editor beside the code editor.
- **Panels in tabs.** The preview, the console and the reference
  (`StudioPanel`) can each have a tab, and so be split with a file or with each
  other. The preview pane draws the skin without playing it: a classic skin's
  windows from its bitmaps (`ClassicWindowView`) with a song loaded and
  stopped at 0:00 (`windowParts`), a modern skin loaded by the
  host from a folder of its own and shown by `WasabiSkinPreview`, loaded again
  a moment after a file changes.
- **Linked panes.** A graphics pane and a code pane act on the same project.
  The parts of a modern picture are the `bitmap` elements that cut them
  (`skinBitmaps`): clicking a part with the select tool picks it, Show in XML
  goes to its element, and the caret in that element, or in one whose `image`
  or `thumb` names it, picks it in the picture. For a classic bitmap, the
  Preview panel can show the windows it builds (`ClassicWindowView`), with
  every layer, where clicking a part opens its bitmap with that part picked.

A picture opens in the drawing editor (`BitmapDocument` holds the pixels): a
centered canvas (brush, pencil, eraser, line, rectangle, fill, color picker, pen, selection
with copy and paste, undo and redo, whole-number zoom with Fit, a pixel grid,
and the part map). A
`.bmp` is read by the player's decoder (skins often compress theirs) and
written as plain 24-bit without transparency; a `.png` keeps its alpha.

Around the canvas are three toolbars (tools, editing, zoom) and the panels:
Color, docked at the left, and Layers and Preview at the right. Each is dragged
by its grip or title, docks to an edge or floats, and a panel is resized,
collapsed or closed. A panel dropped on another's title bar becomes a tab of
it, and a tab is dragged away to stand alone; the divider between two docked
panels resizes them. A panel too short for its content scrolls
(`EditorPanel.contentHeight`). The View menu shows the grid, the part map, the
rulers and the guides, the Window menu opens a closed panel, and the zoom
controls sit at the far end of their bar (`BarEnd`). A docked toolbar fills its edge, and is gripped by dots
(`DotGridHandle`) that show while the pointer is over it. This is the
[`dockable_toolbar`](https://pub.dev/packages/dockable_toolbar) package
(`DrawingSurface`); panels docked to one side share its height. Where each was
left is kept in the settings under `amped.skin_studio.layout` (`StudioLayout`).
A mouse's wheel zooms the picture about the pointer, as a pinch on a trackpad
does; Shift with the wheel, and two fingers on a trackpad, scroll it. Until a
zoom is chosen, a picture is shown whole, at up to 4× (a cursor as large as it
fits), and follows the room it has; Fit shows it as large as it goes. Over the
picture the pointer is a crosshair, with the pixel under it outlined for the
pencil and eraser and the tool's picture beside it (`ToolPointer`). In the
window view, the part under the pointer is lit and named, and the pointer is
the cursor the skin has for that area (`cursorAt`).

In a split, the panels are in the last pane that shows a picture. A pane
too small for the toolbars scrolls (`DrawingSurface.minSize`).

- **Part map.** A named box for each part of a bitmap: the sprites of a classic
  bitmap or the pieces a modern skin's XML cuts, and in another color, on
  `main`, `eqmain` and `pledit`, the places where the player draws over them
  (`classicSpots`). It is read from the tables, not the pixels, so it stays when
  everything is erased. A box too small for its name is named beside the zoom
  while the pointer is over it. The boxes are never drawn over a mask shown
  alone.
- **Rulers and guides.** Rulers in picture pixels run along the top and left
  (Ctrl or Cmd+R). Dragging from one makes a guide on a pixel edge; the move
  tool moves it, and dropping it off the picture removes it (Ctrl or Cmd+;
  hides them, View clears them). With Ctrl or Cmd held, or "Snap to guides"
  on in the View menu, drawing, shapes, gradients, selecting and moving snap to
  guides (`guides.dart`).
- **Canvas size.** A picture's width and height are changed with the picture
  pinned to one of nine places; guides move with it, and it is one step to
  undo. What a `.bmp` gains on its bottom layer is the background color. The
  rectangles a modern skin's XML cuts are not rewritten. Cursors have no canvas
  size. A new `.bmp` or `.png` asks for its size and starts blank.
- **Straight lines.** Shift and a click with the pencil, eraser or line draws
  from where the brush was last.
- **Kept per file.** A picture's guides and whether its part map is shown
  (`SkinMarks`) are in the project file and in no export. Changing them makes
  the file unsaved.

- **Tool groups.** A long press or right click on the selection or shape tool
  opens a flyout (`showFlyout`); the button can be held, dragged over an item
  and released to pick it. The shapes show as pictures alone. The options of
  the tool in hand (`ToolOptions`) are a toolbar of their own.
- **Brush and pencil** (B, Shift B for the other). The brush is in
  hand to start with. The brush is round and
  grades its edge; the pencil keeps to whole pixels. They, the eraser, line and
  shape outlines have a size of 1 to 32 pixels (`[` and `]`), and all but the
  brush are square or round. The brush, pencil, eraser and line
  also have a hardness (Shift with `[` and `]`): below 100% the brush fades from
  that far out to its edge, and overlapping dabs of one stroke take the
  strongest, so they do not build up. A brush of one pixel and shape outlines
  stay hard. The pointer outlines the brush and its full-strength part. A soft
  edge is saved as blended colors in a `.bmp` and as transparency in a `.png`;
  over a color a skin treats as see-through, the blend is no longer that color.
- **Fill.** The fill tool floods the pixels of the active layer within a
  tolerance of the one clicked, in any channel; with joined pixels off it takes
  them all over the picture.
- **Selection** (`PixelSelection`, how much each pixel is picked). A
  rectangle, an ellipse, a lasso drawn by hand, or a magic wand that takes what
  the fill tool would. Shift adds to the selection, Alt takes away and both
  keep what the two share; its edge is marching ants (`SelectionPainter`),
  still where animations are turned off. The marquees, lasso and wand have a
  feather in pixels, and Select > Feather softens what is picked already.
  Drawing, filling, clearing, copying and moving go only as far as a pixel is
  picked. Delete clears, Escape drops the selection, and Copy takes the picked
  pixels alone. Ctrl or Cmd with A picks everything, D nothing, Shift I the
  rest, and X cuts. The move tool drags picked pixels, or with nothing picked
  the whole layer, and Ctrl or Cmd with T stretches and turns them
  (`PixelTransform`); Enter keeps that and Escape puts them back. See-through
  pixels leave what they are moved over. A whole layer moved past the edge
  comes back when moved again, until something else changes the picture. A drag
  with Space held moves the view.
- **Copy and paste.** With pixels selected, Copy takes them from the active
  layer and Paste puts them on a new layer (on the mask, while one is drawn
  on). With nothing selected, Copy and Cut take the layers picked, or the group
  picked, whole, with their masks, styles and groups; they paste above the
  active layer, in this picture or another, from its top left corner.
- **Placing images.** Document > Place image puts a `.png`, `.gif`, `.bmp` or
  JPEG file on a layer of its own, in the middle and made smaller if it does
  not fit, with the transform box out to move and size it; Escape takes it back
  out, also after other layers were changed from the panel meanwhile. A file
  that cannot be read is reported.
- **Shapes.** A rectangle, rounded rectangle, ellipse, triangle or hexagon,
  outlined in the foreground color and, filled, with the background color
  inside. Shift keeps it as wide as it is tall and Alt draws it from its
  middle.
- **Shape and gradient layers** (`LayerArt`). Each shape or gradient drawn is a
  layer of its own that stays editable. The move tool picks the one under the
  pointer, moves it and stretches it by the corners of its box; direct select
  drags one corner. A rectangle's corners are rounded together, or one at a
  time with direct select. A color or setting changed while one is picked is
  given to it, and Delete removes it. The gradient tool runs the foreground
  color into the background color, straight or radial, over the selection if
  there is one, and its two ends can be dragged. The pencil and line draw on a
  new layer above art; erasing, filling and pasting turn art into plain pixels.
  A studio project keeps art; the skin's files have only the pixels.
- **Colors.** A foreground and a background color (`ColorWells`), under the
  tools and in the Color panel: X swaps them and D goes back to black and
  white. Erasing on the bottom layer of a picture without transparency leaves
  the background color. The picker (`ColorPicker`) changes the chosen one on a
  wheel, from swatches or by RGB, HSL or HSV sliders, each with a number to
  type, under a swatch of the color they make beside the one before, with the
  color before and those used lately. Its value field reads
  hex, `rgb()`, `hsl()` or `transparent` (`parseColor`), with buttons to copy
  and paste, and a checked swatch picks transparent, which is black on the
  bottom layer of a bitmap. The person's own swatches are added with the `+`
  or a color's menu, removed from the menu or by Alt-click, and kept in the
  settings under `amped.skin_studio.swatches`. The tool, colors, shape and
  picker mode (`PaintState`) are shared by every drawing editor.
- **Layers.** The panel is laid out as Photoshop's: the blend and the opacity,
  slid or typed, at the top; the list; and along the bottom a button each for a
  style, a mask, a group, a new layer and the bin, which takes the mask being
  edited, the group picked or else the layer. Rows and folders are dragged to
  reorder or into a folder, several picked rows together; dropped on the bin
  they are deleted, on New layer copied and on the folder button grouped, and
  a mask or an effect dropped on the bin is removed. Rows are hidden with their
  eye. With several layers picked, the bin, duplicate, delete, lock, hide,
  opacity, blend and the move tool act on all of them; free transform takes one. A hidden layer is left out of the file the skin is exported
  with; opacity is applied to it. With the move tool out and nothing selected,
  a box is drawn around what is on the layer or group picked.
- **Layer groups.** Group puts the layer in a new group to itself, inside the
  one it is already in, and picked layers are grouped with the whole groups
  among them. Ungroup takes a layer out one level. A layer moved between two of
  a group, or dropped just under an open folder's heading, joins it, and one
  moved away leaves it. A group is hidden, faded and masked as one. It shows
  as a folder with its layers set in under it, which can be folded, and picking
  its heading picks the group, putting down any mask
  being drawn on. With its heading picked and nothing selected, the move
  tool moves all of it, with its linked masks; a locked layer holds it.
- **Adjustments.** Hue, saturation and lightness (Ctrl or Cmd+U), or one color
  replaced with another within a tolerance, on the picked pixels of the active
  layer or all of them, previewed as the sliders move.
- **Blending, mirroring and text.** A layer lies over those under it, or
  multiplies, screens, overlays, darkens or lightens them (`LayerBlend`). The
  brush tools can repeat a stroke mirrored left to right or top to bottom. The
  text tool (T) puts typed words on a layer of their own, as crisp pixels that
  are not edited as text afterwards.
- **Joining layers.** A layer is duplicated, merged into the one below, or all
  are flattened into one (Ctrl or Cmd with J, E and Shift E, or the layer
  menu). Merging takes two layers that are seen, unlocked and in the same group.
- **Layer masks** (`LayerMask`) work as in Photoshop. A mask hides its layer
  or group where it is black and shows it where white, and can be turned off,
  unlinked, weakened (density) and softened (feather) without changing its
  grays. It is made from nothing, the selection or the layer's transparency,
  to reveal or hide. A layer's row has its pixels' thumbnail, a chain and the
  mask's: a click picks which is drawn on, Alt-click shows the mask alone,
  Shift-click turns it off, Ctrl or Cmd-click takes it as a selection (with
  Shift added, with Alt taken away), and dragging it moves it to another
  layer or group, with Alt a copy. `\` tints what it hides red. While it is drawn on,
  the drawing tools paint grays, the eraser paints the background color and
  Invert mask swaps black and white, and a notice over the canvas says so and
  shows the mask alone. Right-clicking a mask's thumbnail shows it alone or
  over the picture, turns it off, applies or deletes it. Its density and feather
  are in Properties. A linked mask moves and transforms with
  the pixels or the shape. It
  can be removed, or applied to the pixels.
- **Clipping masks.** A clipped layer shows only where the layer under it that
  is not clipped does, mixed with that layer's colors, which then lie on the
  picture with its masks, opacity and blend. Both are in one group, and a layer
  added among clipped ones is clipped too. Alt-click the line between two
  layers to clip the upper one or let it go. A layer put among clipped ones
  joins them, and those whose base is deleted or moved away are let go. A base
  never becomes clipped, and a copy of one goes above what is clipped to it. A
  base dropped into another clipped run lets go the layers above it there.
- **Layer styles** (`LayerStyle`) draw effects from what a layer covers,
  through its masks, without changing its pixels: bevel and emboss, stroke,
  inner shadow, inner glow, satin, color and gradient overlay, outer glow and
  drop shadow. The dialog (double-click a layer's thumbnail, the style button,
  or Layer > Layer style) previews them and keeps them as one step. A styled
  layer lists them under it, each with an eye. A style is copied to other
  layers. Merging or flattening turns effects into pixels, and Export sees
  them. Groups have no styles, and there is no pattern overlay. Each number is
  slid or typed, and Preview shows the picture without the change. Only what
  the effects reach is drawn again, but a style on a layer that covers a large
  picture still slows painting it.
- **Paths** (`VectorPath`) are drawn with the pen (P): a click makes a corner,
  a drag a curve, and a click on the first point closes the run; Enter or
  Escape ends one left open, a click on an end of it takes it up again and
  Backspace takes back its last point. Shift keeps a point or handle to steps
  of 45 degrees. With Ctrl or Cmd a point or handle is
  dragged, with Alt a handle moves alone and a
  click on a point turns a corner into a curve or back. A click on a finished
  path's line adds a point, and on one of its points removes it. A picture has
  one work path, which is saved with it and undone like drawing. The pen's
  options make a selection of it (with the pen's feather), fill it, stroke it
  with the foreground color at the brush size, or make it a vector mask.
- **Vector masks** (`VectorMask`) hide what is outside a path, on a layer or a
  group, with the same enabled, density and feather as a layer mask, and on a
  layer a link to it; the two masks multiply. A click on its thumbnail gives
  its path to the pen, Shift-click turns it off and dragging it moves it, with
  Alt a copy; Layer > Vector mask has the rest. One made to reveal or hide all
  does so until the pen encloses something in it. Rasterizing turns it into a
  layer mask, keeping what either mask hides. A linked one moves and transforms
  with the layer when all of the layer is moved.
- **Preview.** The whole picture, as large as fits (a cursor as it moves).
  While the canvas shows only a part, the rest is shaded, and a tap or drag
  moves the canvas there.

## Menus and keys

Every command is one `StudioCommandId`. The screen and each editor say what can
run now as `CommandStates` (the drawing editor publishes its own through
`EditorCommands`), and the menus (`studioMenus`), the keys (`StudioKeys`) and
the command palette all read that map, so they cannot disagree. A command that
does not apply is dimmed, not hidden; only the Document menu's entries follow
what the active pane shows: a picture, a cursor or code.

- The menus are File, Edit, Document, Layer, Select, View, Window and Help.
  Help > Studio guide opens the reference panel.
- On macOS they are in the system menu bar while the studio's window is in
  front ([app-layer.md](app-layer.md)). Elsewhere they are a bar in the window
  (`PlatformMenuStrip`), opened with F10 or Alt alone; a narrow window folds
  the last menus into one.
- Ctrl and Cmd are both accepted.
- While a text field is typed in, Edit and Select all act on its text
  (`EditTarget`), and keys meant for the picture leave it alone. While a dialog
  is open, nothing but that is left.

## Editor

The Maki editor colors the script, underlines problems as you type, completes
classes, members, event handlers, names, include paths and the ids of the
skin's XML, pairs brackets, comments and indents, finds and replaces, and
formats (`formatMaki`). Hover shows what a name is, and signature help shows
under the editor while the caret is in a call (Ctrl+Shift+Space asks for it).
F12 goes to a definition and Shift+F12 lists every use beside the console. The
outline (Ctrl or Cmd+Shift+O) lists what the open script declares, and Ctrl or
Cmd+T goes to a declaration of any script. Ctrl+G goes to a line. Indented blocks fold from the arrows beside the line
numbers or with Ctrl or Cmd+Alt and a bracket (Ctrl or Cmd+K then 0 folds them
all, then J opens them), and faint guides mark each step of indentation.

Run compiles every script and runs the skin's scripts without putting it on
(`SkinStudioHost.runScripts`), on a copy whose `skin.xml` loads the open script
where no XML file does (`SkinProject.loading`). What scripts say, as with
`debugString`, goes to the console, here and during a preview, and breakpoints
stop as they do there.

An XML file's markup is checked too (`checkXml`): a misplaced `<?xml …?>`, a tag
never closed, a closing tag with nothing open and unfinished markup are errors,
as is a second outermost element in `skin.xml`. What the player reads past, such
as an unquoted value or a bare `&`, is not reported.

Both studios use one editor, `CodeEditor` of `amped_code_editor`: each gives it
its text, its words and what its language knows (`CodeAssist`). Its keys are
Visual Studio Code's. Tab indents, and after Escape it moves the focus on. With Ctrl or Cmd: D picks the word and then each next
occurrence, Shift+L all of them, L the line; C and X with nothing selected copy
and cut the line; Enter opens a line below and Shift+Enter above; the brackets
indent and outdent; `/` comments; Shift+K deletes the lines. Alt with an arrow
moves lines, with Shift+Alt copies them, and with Ctrl or Cmd+Alt adds a caret
above or below. Shift+Alt+I puts a caret on each selected line's end and
Shift+Alt+A makes a block comment. An Alt (Option) click adds a caret, an Alt
drag selects a block, typing and pasting go to every caret, and Escape goes
back to one. A pasted block with a line for each caret gives each its own.

The Maki editor also finds with Ctrl or Cmd+F (Cmd+G, F3 and Shift+F3 step
through the matches, Ctrl+H and Cmd+Alt+F open the same bar to replace), goes
between problems with F8 and Shift+F8, formats with Shift+Alt+F and compiles
with Ctrl or Cmd+Shift+B or B. In the studio, Ctrl or Cmd+W closes a tab,
Ctrl+Tab and Ctrl+Shift+Tab go between tabs, and Ctrl or Cmd+Shift+F searches
every file.

The Search tab (Ctrl or Cmd+Shift+H) finds text in every text file of the skin
and replaces it in all of them, asking first; it can match case and take a
regular expression, whose groups the replacement writes as `$1`. F2, the right
click's menu or Ctrl or Cmd+. renames the name at the caret. A script's name is
renamed wherever scripts use it, by the same lookup as go to definition. An id
(`skinIdUses`) is renamed where the XML declares and refers to it, and an
object's also in the scripts' strings; a word nothing declares is not renamed.
The code has a faint line at column 80, and "Wrap lines" above it (also in the
command palette) takes long lines on to the next row, which is remembered.
A script longer than its pane has a minimap where
there is room: the code in its colors, a frame round the part on screen that can
be dragged, and errors and warnings marked along its edge. "Compare with saved" in the command palette marks the lines
added and removed since the last save.

"Format" sets out a skin's XML (`formatXml`): it indents each line by the
elements around it and tidies blank lines and trailing space, changing nothing
else and moving nothing to another line.

A modern skin's XML is colored and completed (`completeSkinXml`): element
names, the closing tag, attribute names, and inside quotes the ids of bitmaps,
cursors, fonts and groups and the files of the skin. A `file` that names
nothing is underlined and listed with the problems. The element and attribute
names are generated from the skin loader with the schema
(`skin_xml_elements.g.dart`).

A `file` that names a file of the skin, and an id that the XML declares, are
links (`skinXmlLinkAt`): Ctrl or Cmd click, F12 or "Go to definition" opens
the file, or puts the caret on the declaring line. While Ctrl or Cmd is held, a
link under the pointer is underlined and the pointer is a hand, in XML and in
scripts.

Hovering over a name in a script shows a card: the declaration or signature in
color, the comments written above it or beside it, what the reference says of
the member or the class (`members.json`, `classes.json`), and the file it is
declared in. A function of `System` called without naming it has its card too.
Go to definition on what the scripts don't declare, a member or a class of the
language, opens that class in the Reference. Hovering over a link in XML shows the declaring tag and the comment
above it, or the comment the linked file opens with.

The editor tells a script's names apart (`CodeLanguage.maki`): calls of the
language's own functions, the script's functions, parameters, constants,
properties and variables, and `///` comments. `EditorThemeScope` colors the
code area with the theme chosen for the studio's brightness
(`StudioSettings`, `EditorTheme`); `parseEditorTheme` reads a VS Code color
theme by its TextMate scopes, and what a theme leaves out stays Amped's.

The editor's font comes from the same scope (`EditorFontScope`). The installed
families are read from the computer's font folders (`scanFonts`), which groups
each by what its own tables say of it. A chosen family's style takes nothing
from the text around it: merged into Amped's, its name would be read as one of
a package's fonts.

A classic skin's `pledit.txt` and `viscolor.txt` are colored too
(`CodeLanguage.ini`, `CodeLanguage.visColors`). A line that sets a color has a
swatch beside it: `skinColorsIn` reads the two files by the player's rules, and
`withSkinColor` writes a color back in the spelling the file had. A swatch
opens the color picker beside it, with a paint state of its own, so the color
drawn with stays. A drag in the picker is one step to undo. A file of the two
with a bare carriage return for a line end is given `\r\n` when opened
(`withSkinLineEnds`), as a change to save. Hovering over a `[Text]` or `[misc]` header, or a color of
`viscolor.txt`, says what it is used for (`skinSectionAt`).

## Compile, preview and debug

Compile writes the script's `.maki` beside it. Preview puts the skin on in the
player without choosing it, from a temporary folder, and again after each
drawn change. The console lists compile results and the preview starting and
stopping. The preview pane (a tab) draws the skin without running the player.

The debugger stops the previewed skin's scripts at breakpoints on line numbers,
steps, and shows the call stack, variables and watches.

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

`SkinDebugSession` is the studio's side: it is the
`WasabiScriptRuntime.observer` while a preview is on, takes only the runtimes
of the preview's folder, gives each loaded `.maki` the line table the studio's
own compile made (nothing extra is written into the skin) and attaches a
`MakiDebugController`. Breakpoints and watches stay between previews.

### What a skin may reach

Skins are downloaded, so a modern skin and its scripts are not trusted, in the
preview as in the player. `amped_wasabi` holds them to this:

- A file a skin names, in XML or a script, is found only in the skin's folder or
  the plugins' (`@WINAMPPATH@`). Of any other file at an absolute path a script
  learns only whether it exists and how large it is, and can list the names
  in a folder.
- A script opens a link, plays an address or writes the clipboard only just
  after the user presses something or types, never by itself.
- A skin run only to be looked at (`WasabiScriptRuntime.preview`, as in the
  preview in Preferences) does none of that, sees no file outside its own and the plugins', and stops after a fixed
  number of instructions.
- One event and all the events its handler fires share one instruction budget,
  and nest only so deep.
- A skin's size is bounded: what its archive unpacks to, its pictures' pixels
  and the objects its groups expand to. A file is included once, however it is
  named. The C renderer (`native/skin_preview`) has a budget of its own.
- `ClassicProFile.openFile` opens music, pictures, text and web links. The list
  says what is allowed, not what isn't, as every system has more kinds of file
  that run something than a list could name. A folder with a suffix, such as an
  `.app`, is shown in the file manager and not opened.
- On Windows a script reaches another computer (`\\server\share`) only where
  the playing item is on it: looking at such a path is enough to sign the user
  in there.

## Reference guide

Both studios show their reference in `StudioGuide` (`amped_shared_ui`): topics
under one or more tabs, a search over what they say, and the article of the
topic picked, with all its text selectable. A link in an article opens the
topic with that id or heading, on whichever tab it is. The visualizer studio's
topics are the `##` sections of the preset language's document
(`ReferenceView`).

What the reference shows follows the kind of skin being made. **Guides** are
how-tos written for this repository, Markdown under
`amped_skin_studio/assets/guides/<language>/`, one topic each;
`classicGuideIds` and `modernGuideIds` list each kind's. A guide line
`{sheet:name}` shows that bitmap of the starter skin with its pieces outlined
and listed (`SheetFigure`, from `classicSprites`), so the pictures and places
cannot drift from what the player draws. A test compiles every `maki` example. The modern skin's XML guides
build one small skin, each `xml` block that starts with a comment naming a file
being part of it, and a test loads that skin with `WasabiSkinData`.

A modern skin also has **Classes**, made from `makiClasses`, with what each
member is for from `assets/reference/<language>/members.json`, keyed
`Class.member`; a member without a description shows its signature alone. Only
English is written.

The website's skin guide (`website/lib/guide`) is written from the same guides,
descriptions and starter skin while the site is built, after
`tool/skin_sheets.dart` has drawn the pictures: `/skin-guide` to get started,
and a page each for classic and modern skins. A new guide is listed there too,
in `SkinReference`. Both color code with `amped_highlight`, as the editor does.

## Cursors

`amped_cursor` models a cursor as `CursorImage` (RGBA pixels, size,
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
cursor (play, step with comma and period, duplicate, remove, drag to reorder,
reverse, run forward and back, time each or all, undo), an onion skin of up to
three frames before and after, import from PNG files, a GIF (with its frame times) or a strip of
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

The classic player takes `<slot>.ani` files as well as `.cur`.

## Still ahead

- **Use this skin**: hand the exported bytes to `SkinManager` through
  `SkinStudioHost`, so the skin is chosen in the app.
- **Opening an installed skin**, and offering the bundled base skins as
  editable templates.
- **Website**: the studio as a second Flutter web app
  (`website/skin_studio_app`, built beside `website/tool/build_studio.sh`, on a
  `/skin-studio` page with its handler lines in `website/app.yaml`): drafts in
  the browser's storage, download instead of install, compile in a web worker.
  `amped_maki`, `amped_skin_project` and `amped_cursor` stay free of `dart:io`
  for it, and `amped_wasabi` and the classic renderer need checking for it.
- **Run in preview**: a made-up player in the preview pane (play, pause, seek,
  a track, a spectrum), so scripts' events fire there, and reloading a compiled
  script without loading the skin again.
- **Console**: the VM's `log`, script `messageBox` and trace output, and
  runtime errors with the handler and script.
- **Workspace**: dragging a tab to split, remembering pane sizes, and
  collapsing a split in a narrow window.
- **Reference**: linking a member from the editor's hover to its entry, and
  other languages.
- **Conversion**: elements for what the classic player draws in code, the
  shaded layouts and the playlist's resize pieces, and comparing a bitmap
  file's pixel size in the eligibility check.

## Open points

- An animated cursor of a classic skin (`<slot>.ani`, which the loader takes
  before `<slot>.cur`) has not been run by hand on every desktop platform.
  Modern skins' animated cursors have not been checked.
- The embedded Maki headers lack some script libraries
  (`amped_maki/headers/README.md`), so completion and diagnostics are only as
  good as they are.
- The debugger's line table must not change the `.maki` binary that other
  players read.
- Example scripts, guides and starter skins are original; third-party
  documentation is not redistributed.

## Other code editors

People who prefer their own editor get the same language service as the
studio.

**Maki: `makils`.** A language server in `amped_maki` (`bin/makils.dart`, the
messages in `lib/src/lsp/`; none of it is part of the web-safe
`amped_maki_core` library). The protocol itself, its framing and session, is
`amped_lsp`, which `presetls` below uses too. It speaks the Language Server Protocol over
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

**Visualizer presets: `presetls`.** A language server in `amped_preset`
(`bin/presetls.dart`, `lib/src/lsp_server.dart`) for `.ampvis`
files. It offers why a preset doesn't load (with what to do about it),
completion, hover, signature help, go to definition, references, the outline
and formatting. What it knows is `PresetLanguageService`, which the Visualizer
Studio's editor uses for its own completion, hover and signature help. Run it
with `dart run bin/presetls.dart` in `packages/core/amped_preset`, or compile
it (`dart compile exe bin/presetls.dart -o presetls`). The VS Code extension
starts it for preset files (settings `ampedPreset.server.path` and
`ampedPreset.server.args`); another editor runs it as a server on stdio.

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
