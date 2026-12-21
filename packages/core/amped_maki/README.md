# amped_maki

MAKI, the scripting language of Wasabi modern skins: its class table and `makic`, a compiler from `.m` source to `.maki` binaries.

## Use

In another package of this repository:

```yaml
dependencies:
  amped_maki:
    path: ../amped_maki
```

## What it provides

Modern (`.wal`) skins carry their behavior as MAKI scripts. This pure Dart
package holds what is needed to work with them:

- The table of the language's classes, members and events
  (`maki_classes.g.dart`, `runtime_members.g.dart`), which
  [amped_wasabi](../amped_wasabi)'s virtual machine runs scripts against.
- `compileMaki`: a compiler from `.m` source to `.maki` binaries. The skin
  headers it compiles against are embedded, so it needs no files at run time.
- `analyzeMaki` and `compileMakiSources`: the same compiler reading from a
  `MakiSourceProvider` (`MakiMemorySources` for texts held in memory,
  `MakiFileSources` for files). `analyzeMaki` reports every problem it finds
  as a `MakiDiagnostic` with file, line, column and length, going on after an
  error in a statement or declaration, and makes the binary only when there is
  none.
- `tokenizeMaki`: the tokens of a script for coloring it, for text that is
  still being typed.
- `MakiLanguageService`: the names a project's scripts declare (globals,
  functions, handlers, classes, defines, parameters, locals) and, for a place
  in a script, what completes there, what the name under the caret is, where
  it is declared and where it is used. It reads text with the tokenizer and the
  class table, so it works on a script that is half typed.
- `formatMaki`: sets out a script (indentation, spacing, blank lines) without
  changing a token or a line, so the compiled script is the same.
- Debug info: `analyzeMaki(..., debugInfo: true)` also returns a
  `MakiDebugInfo`, a sidecar with the line, column and file of each statement
  by code offset, the functions and handlers, and the variable names, for a
  debugger (see `MakiDebugger` in [amped_wasabi](../amped_wasabi)). It has
  `toJson` and `fromJson`. The `.maki` binary is the same with or without it.
- `makic`, the command line front end:

```sh
dart run amped_maki:makic [-I includedir]... [-o out.maki] script.m
```

- `makils`, a language server for editors (below).

## Editors: makils

`makils` is a Language Server Protocol server on standard input and output. It
publishes the compiler's diagnostics and offers completion, hover, go to
definition (also on an `#include`), references, the outline and formatting. The
skin headers are built in; headers that replace them are looked for in the
folders of `MAKI_INCLUDE` (separated like `PATH`), and includes come from disk
or, for a file that is open, from the editor.

```sh
dart run amped_maki:makils            # from a package that depends on amped_maki
dart compile exe bin/makils.dart -o makils
```

Set an editor up for the files `*.m` and `*.mi` with the command `makils` and no
arguments. For example, Neovim 0.11:

```lua
vim.filetype.add({ extension = { m = "maki", mi = "maki" } })
vim.lsp.config("makils", { cmd = { "makils" }, filetypes = { "maki" } })
vim.lsp.enable("makils")
```

Helix, in `languages.toml`:

```toml
[language-server.makils]
command = "makils"

[[language]]
name = "maki"
scope = "source.maki"
file-types = ["m", "mi"]
language-servers = ["makils"]
```

VS Code: build the extension in `editors/vscode-maki`.
[docs/skin-studio.md](../../../docs/skin-studio.md) has the steps for every
editor, and the XML Schema for modern skin files
([amped_wasabi/schema](../amped_wasabi/schema/wasabi-skin.xsd)).

## Libraries

`package:amped_maki/amped_maki.dart` is everything. Code that runs on the web
imports `package:amped_maki/amped_maki_core.dart`, which has no `dart:io`: the
class tables, `analyzeMaki`, `compileMakiSources`, the sources and the
tokenizer. Only `compileMaki` (a path) and `MakiFileSources` need files.

## Headers

`headers/lib/*.mi` declare the script API for `makic`: class IDs, member
signatures and constants. See [`headers/README.md`](headers/README.md) for
what they leave out.

After changing anything in `headers/`, regenerate the embedded copy and the
class table:

```sh
dart run tool/embed_headers.dart
dart run tool/gen_maki_classes.dart headers/lib
dart run tool/gen_runtime_members.dart ../amped_wasabi/lib/src
```

## Tests

```sh
dart test
```

## License

This package is covered by the license of the Amped repository it is part of.
