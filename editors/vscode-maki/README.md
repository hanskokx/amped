# Maki and visualizer presets for VS Code

An extension for two of Amped's languages: Maki scripts (`*.m`, `*.mi`), the
scripting language of modern skins, and visualizer presets (`*.ampvis`,
`*.avz`, `*.aviz`). It colors both, and starts a language server for each:
`makils` of [`amped_maki`](../../packages/core/amped_maki) and `presetls` of
[`amped_preset`](../../packages/core/amped_preset). They add diagnostics,
completion, hover, go to definition, references, the outline and formatting,
and `presetls` signature help. A server starts with the first file of its
language, so you only need the one you use.

The extension is not published. Build it from this repository and install the
file it makes, as below. CI builds it too: the `vscode_extension` job of a
pull request keeps `maki-0.1.0.vsix` as the `maki-vscode-extension` artifact,
which saves the build (steps 2 and 3) but not step 1.

## What you need

- **Dart**, from the Flutter SDK this repository uses (`flutter` puts `dart` on
  the `PATH`), to compile the server.
- **Node.js 20 or later** with npm, to build the extension.
- **VS Code 1.85 or later**, with the `code` command on the `PATH` (VS Code:
  "Shell Command: Install 'code' command in PATH") if you install from the
  command line.

## 1. Compile the server

From the root of the repository:

```sh
flutter pub get
cd packages/core/amped_maki
dart compile exe bin/makils.dart -o makils
```

`makils` is now in `packages/core/amped_maki`. Put it where VS Code can find it:
copy it to a folder on your `PATH` (for example `~/.local/bin`), or keep it
where it is and set `maki.server.path` to its full path (step 5). On Windows
the output is `makils.exe`.

Compile it again after pulling changes to `amped_maki`; the extension and the
server are separate, and the extension does not need rebuilding for that.

For presets, compile `presetls` the same way:

```sh
cd packages/core/amped_preset
dart compile exe bin/presetls.dart -o presetls
```

## 2. Install the extension's packages

```sh
cd editors/vscode-maki
npm ci
```

`npm ci` installs exactly what `package-lock.json` lists.

## 3. Build the `.vsix`

```sh
npm run check      # validates the manifest, grammar and language configuration
npx vsce package --skip-license
```

This writes `maki-0.1.0.vsix` in the same folder.

## 4. Install it

From the command line:

```sh
code --install-extension maki-0.1.0.vsix
```

Or in VS Code: open the Extensions view, choose the `...` menu at its top, then
"Install from VSIX...", and pick the file. Reload the window afterwards.

To install a new build over an old one, run the same command again. To remove
it: `code --uninstall-extension amped.maki`.

## 5. Settings

Open a `.m` file; the status of the language is "Maki". Settings are under
"Maki" in the settings editor:

| Setting | Meaning |
| --- | --- |
| `maki.server.path` | The `makils` executable. Default `makils`, found on the `PATH`. |
| `maki.server.args` | Its arguments. None for `makils`. |
| `maki.includePaths` | Folders searched for headers, passed to the server as `MAKI_INCLUDE`. |
| `ampedPreset.server.path` | The `presetls` executable. Default `presetls`, found on the `PATH`. |
| `ampedPreset.server.args` | Its arguments. None for `presetls`. |

To run the server from source instead of the compiled file, set
`maki.server.path` to `dart`, `maki.server.args` to
`["run", "amped_maki:makils"]`, and open the repository as the workspace.

Changing a setting restarts its server. "Maki: Restart Language Server" and
"Amped Preset: Restart Language Server" in the command palette do too.

## Troubleshooting

- **"Could not start the Maki language server"**: VS Code did not find the
  executable. Run `makils` in a terminal; if that fails, set `maki.server.path`
  to the full path. VS Code started from the Dock or a launcher may not see
  the `PATH` of your shell, so a full path is the sure fix.
- **Colors but no diagnostics or completion**: the server is not running. Open
  the Output panel and choose "Maki Language Server" in its list.
- **Scripts open as Objective-C or MATLAB**: those also use `.m`. Choose
  "Maki" from the language picker in the status bar, or add
  `"files.associations": {"*.m": "maki"}` to the settings of the skin's
  folder.
- **An include is not found**: it is looked for next to the script, then in the
  folders of `maki.includePaths`. The skin headers are built into the server.
- **`npm ci` fails with an out-of-date lock file**: run `npm install` once and
  commit the new `package-lock.json`.

## Files

- `package.json`: the manifest, the settings and the build scripts.
- `extension.js`: starts the servers and restarts them when settings change.
- `syntaxes/`: the highlighting of the two languages. Their lists of names are
  fixed; the servers do not color text. A test in `amped_preset` keeps the
  preset grammar's names those of the language.
- `language-configuration.json`, `preset-language-configuration.json`:
  comments, brackets and indentation.
- `test/grammar.test.js`: what `npm run check` runs.
