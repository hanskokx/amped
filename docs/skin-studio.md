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
| Maki runtime | `amped_wasabi/lib/src/maki`: `MakiVm` runs `.maki` binaries. It has a `log` sink, an instruction budget against runaway handlers and a `trace(script, ip, opcode, depth)` hook called before each instruction. No breakpoints, stepping or variable inspection. |
| Modern skin loading | `amped_wasabi`: `WasabiArchive` (a `.wal` zip with `skin.xml`), a forgiving XML reader, `WasabiSkinData`, `WasabiView` (the renderer) and `WasabiPreview`. |
| Classic skin loading | `amped_classic_skin`: the loader, `ClassicSkinData`, `SkinFormats`/`SkinArchiveDecoder`/`SkinFileConverter` (Bamp and Audacious skins convert into the classic file set), and the renderer. |
| Cursors | Classic skins: the `SkinCursor` enum names the 29 slots and their file names (`normal.cur`, `posbar.cur`, ...); the loader decodes a skin's cursor files through the `custom_cursor` fork. Modern skins: `WasabiSkinData` reads `cursor` elements and `WasabiView` asks the skin for a named cursor. The macOS Quick Look extension (`macos/CursorPreview`) reads `.cur`, animated `.ani`, Xcursor and `.crs`, but in Objective-C, not in Dart. There is no Dart reader or writer of `.cur` or `.ani`. |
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
5. No `.cur`/`.ani` codec in Dart.
6. Skin images are BMP, PNG and JPEG read by the loaders. The classic image
   layouts (which sprite sits where in `main.bmp`, `titlebar.bmp`, ...) are in
   code; there is no machine-readable table of them to drive an editor.

## Decisions

### Packages

Per [architecture.md](architecture.md), shared pieces go to core and a feature
never depends on another feature.

| Package | Layer | Holds |
| --- | --- | --- |
| `amped_maki` (exists) | core | The language: compiler, tables. Gains structured diagnostics, an in-memory source provider and a language-service API (below). Stays pure Dart and web-safe. |
| `amped_skin_project` (new) | core | The project model and the archive writers: what a skin project is, how it is read from an existing skin, validated, converted between kinds where safe and exported to `.wsz` / `.wal`. Pure Dart, web-safe, no Flutter. |
| `amped_cursor` (new) | core | Reading and writing `.cur` and `.ani`, frame model and hotspots, PNG import. Pure Dart, web-safe. |
| `amped_skin_studio` (new) | feature | The UI: project shell, code editor, asset and cursor editors, console, reference, preview. A `StudioFlow` for the app, the same widgets for the website. |
| `amped_wasabi`, `amped_classic_skin` (exist) | core | Renderers used for live preview. `amped_wasabi` gains the debugger hooks in the VM. |

`amped_skin_studio` must not depend on `amped_vis_studio`. What the two share
(panel chrome, tab bar, fields, toasts, the Markdown reference view, the
`StudioBackend` idea) is a copy today inside `amped_vis_studio/lib/src/ui`.
Phase 0 extracts it into a core package, `amped_studio_ui`, and both studios
use it; the visualizer studio's behavior does not change. Copying it a second
time is the other option and is rejected: architecture rule 5.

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
place and the original stays open in its own tab.

Classic to modern always works: every classic bitmap becomes an image, and the
classic windows become a starting `skin.xml` that uses the same sprites. Nothing
is lost; the new project starts with no script.

Modern to classic is allowed only when a strict check passes, because a
modern skin can be any shape and most have no classic equivalent. The check
(`ClassicEligibility`, a pure function over the project) returns a list of
**blockers** and a list of **warnings**. Any blocker disables the conversion,
and the dialog lists each one with the file or element at fault. A skin passes
only if all of these hold:

- The windows are the classic set: a main window, optionally an equalizer, a
  playlist window and a mini browser, and nothing else. No extra containers or
  extra layouts of the same window (the windowshade layout is the one
  exception).
- Each window is rectangular at the classic size (the playlist and mini
  browser may be resizable, as in classic skins) and has no custom region,
  transparency map or alpha cutout: classic bitmaps have none.
- Every control is one the classic window has, in a place and size a classic
  sprite sheet can hold, with the states a classic sheet has (normal and
  pressed; on and off). A free-form element (an extra button, a second
  slider, a text field, a layer that moves) is a blocker.
- The images a sheet needs exist at the sizes the loader expects, or can be
  cut from the modern images without resampling.
- Nothing in the skin depends on layout at run time: no relative-position
  tricks that change the geometry, no drawers, no snap points.

Passing skins are in practice those made on the classic window set (most
often skins produced from a classic one). Scripts are not a blocker, because a
classic skin simply has no scripting, but they are a **warning**: the dialog
counts the scripts, says that they are removed. Other warnings: color themes a
classic text file cannot hold, and anything with partial alpha, which is
flattened onto a background the user picks.

The converter is `SkinProject.toClassic()`; it first runs `ClassicEligibility`
and returns a failure with the blockers instead of a project when any exist, so
no screen can skip the check. It returns the new project and a
`ConversionReport` (which images became which sprites, what was dropped).
Both directions are tested against the bundled skins, and the eligibility check
is tested with one skin per blocker. A skin that fails is never converted
approximately; the studio offers to start a blank classic project instead.

Classic skins from Bamp and Audacious already convert into the classic file
set on import (`SkinFileConverter`); the studio opens them as classic
projects, converted, and says so.

### Workspace layout

The studio's main area is a tabbed workspace, and each tab is one open file
of the project, whatever its kind: a Maki or XML file in the code editor, an
image in the graphics editor, a cursor in the cursor editor, the reference in
its own tab.

- **Tabs.** Any number of files stay open at once. Tabs can be reordered,
  closed (a middle click or a close button), and show a dot for unsaved
  changes and an error mark for a file with problems. Opening a file from the
  tree reuses its tab; a preview tab (italic title) is replaced by the next
  single click, as in code editors. Open tabs and their positions are
  restored with the project.
- **Quick switching.** Each file that has both a graphic and a code side
  (a modern skin's XML and the images it names, a classic sprite sheet and
  its text file) offers a one-key switch between its graphics view and its
  code view, plus a command palette and `Ctrl/Cmd+P` to jump to any file or
  symbol. Switching keeps scroll position and selection on each side.
- **Side by side.** The workspace can split into two panes, each with its own
  tab strip: vertically (left and right) or horizontally (top and bottom).
  The divider is dragged to resize, double-click resets it to half, and the
  sizes are remembered. A tab can be dragged to the other pane or to a pane
  edge to create a split. The common case is the graphics editor beside the
  code editor, so the layout menu offers "Graphics | Code" and "Graphics /
  Code" as presets next to a single pane. The live preview, the console and
  the reference are panes of the same kind and can be docked in the split
  as well.
- **Linked panes.** Beside each other, a graphics pane and a code pane act
  on the same project: selecting an element in a graphic reveals its XML,
  and the caret in an XML element selects its graphic.

The layout is a small tree (a pane holds tabs; a split holds two panes, an
axis and a ratio) kept in the project's studio state, so it is the same
model on the desktop and the web. A narrow window collapses a split to
tabs, since the website can be small. This tree and the tab bar live in
`amped_studio_ui` (phase 3), where the visualizer studio can also use them.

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
- **XML** files get the same shell with a lighter service: tag and attribute
  highlighting, id and attribute completion from the element table the
  loaders know, and a check that a `script file=` names an existing `.maki`.
  This is phase 4; before it XML is edited as plain text with highlighting.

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
  watch list. Until then the trace hook is available as a "log every handler
  call" toggle in the console.

### Reference guide

Generated, not hand-written, where the data is already structured:

- **Language reference** from `makiClasses`: each class with parent chain,
  members (functions, events), parameter types and return types, which
  members Amped's runtime implements (`runtime_members.g.dart`) and which it
  accepts but ignores (the compiler already reports those as warnings). A
  search box and an index; a member in the editor's hover links to its entry.
- **Guides** written for this repository, as Markdown in the studio package,
  rendered by the same Markdown view the visual studio's reference uses:
  anatomy of a script (header comment, includes, globals, `onScriptUnloading`,
  `onScriptLoaded`, handlers), events and handlers, how a script is attached to
  a group in `skin.xml`, animation by script, drawers, the classic bitmap
  sheets and what each sprite is for, and cursors. Every guide is original
  text with original examples; none is copied from another document.
- **Member descriptions** are the one piece that is not generated: the
  headers carry signatures and no prose. Descriptions are added over time as a
  small Markdown or JSON file keyed by `Class.member` and merged in at
  display, so the generated reference is complete on day one and gets better.

The reference opens as a drawer beside the editor (as in the visual studio)
and as its own tab, so it can stay open while working.

### Cursors

`amped_cursor` models a cursor as a list of frames (RGBA image, hotspot,
display time), a loop flag and a set of sizes. It reads and writes:

- `.cur`: an icon directory of images (BMP-in-ICO with AND mask, or PNG
  payloads), each with a hotspot. Reading and writing both; writing emits PNG
  payloads, with an AND-mask BMP fallback for readers that need it.
- `.ani`: a RIFF `ACON` container with an `anih` header, a `rate` chunk (per
  frame display time in 1/60 s jiffies), an optional `seq ` chunk (frame
  order) and a `LIST fram` of `icon` chunks that are `.cur` data, plus
  `LIST INFO` for the name and author.

Authoring: a pixel editor sized for cursors (pencil, eraser, fill, line,
rectangle, selection and move, palette, zoom, grid), hotspot placement, a
frame strip with duplicate, reorder and per-frame timing, onion skinning,
import from PNG or a sprite strip or a set of PNGs, live preview at real size
and on a light/dark/checker background, and export of a single `.cur` or an
animated `.ani`. Frame limits (32 by 32 is the classic cursor size) are shown.

A classic project lists its 29 cursor slots (the `SkinCursor` enum) with a
preview of each and a way to assign a file or draw one; a modern project lists
its `cursor` elements. Assigning places the file in the project and writes the
reference. Cross-platform note for the preview: Flutter on the desktop shows
the decoded frames through the `custom_cursor` fork; the studio's own preview
draws frames itself, so animation previews the same in a browser, where there
is no native cursor from bytes.

An open question for phase 6: whether the player itself animates `.ani`
cursors (the loader passes a skin's cursor files to the `custom_cursor` fork, and
whether that animates `.ani` files is not established in this review). The studio can author them
either way; the player's support is checked, and fixed if needed, before the
studio advertises animated cursors as working in skins.

### Export and packaging

- Classic: a zip with the `.wsz` suffix, files at the archive root, names as
  the loaders expect (case preserved, lower-cased on read).
- Modern: a zip with the `.wal` suffix, `skin.xml` at the root or in one top
  folder, the compiled scripts included, sources optionally included
  (default: yes, so the next author can read them).
- Validation before export: every file `skin.xml` names exists, every script
  compiles, every classic sprite sheet has the size the loader expects, the
  manifest has a name. Problems list with jump-to links; errors block,
  warnings do not.
- **Install**: in the app, "Use this skin" hands the exported bytes to
  `SkinManager` through a studio contract the app implements (a feature never
  depends on `amped_skins`), then the skin is active. On the web, the archive
  downloads.
- Open from: a folder (desktop), an installed skin, a dropped archive, or a
  blank starter. Starters are original skins written for the studio, the
  smallest valid classic and modern skin; the bundled base skins are *not*
  copied as templates unless their license allows it (check before phase 3).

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
  documentation is not redistributed. The base skins in `assets/skins` need a
  license check before being offered as editable templates.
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
| 3. Studio, first slice (desktop) | Extract `amped_studio_ui` (tabs, split panes); `amped_skin_studio` with project open/save/export, tabbed workspace with resizable split panes, Maki editor (highlighting, diagnostics, completion, format), file tree, generated reference panel, console, "run in preview" for modern skins; menu item and window in the app (desktop only), localized | `amped_skin_studio`, app |
| 4. Classic editing and kind switching (the conversions land here) | Graphics editor (sprite sheets, with the sheet beside its window) switchable with or docked beside the code editor, linked selection, classic preview, kind conversion with the classic-eligibility check; XML editor service | studio |
| 5. Debugger | VM debugger interface, line-table sidecar, breakpoints, step, call stack, variables, watch | `amped_wasabi`, `amped_maki`, studio |
| 6. Cursors | `amped_cursor` (`.cur`, `.ani` read and write), cursor editor, slots for classic and modern projects, player `.ani` support check | `amped_cursor`, studio |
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
