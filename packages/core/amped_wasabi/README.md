# amped_wasabi

Modern (Wasabi 3 / Wasabi 5, `.wal`) skin support for Amped.

## Use

This package is part of the Amped app repository, in `packages/core/amped_wasabi`, and the
app depends on it by path:

```yaml
dependencies:
  amped_wasabi:
    path: packages/core/amped_wasabi
```

It depends on other Amped packages:

- [amped_logging](../amped_logging)
- [amped_maki](../amped_maki)
- [amped_skin](../amped_skin)
- [amped_vis](../amped_vis)

## What it provides

Loads `.wal` skins and renders their layouts as Flutter widgets:

- `WasabiSkinData` loads an extracted skin: its XML, bitmaps, fonts,
  containers and layouts. `WasabiArchive` installs one.
- `WasabiLayoutView` renders a layout and wires it to the player through a
  `WasabiHost`, which the application implements.
- `MakiVm` and the script runtime run the skin's MAKI scripts (compiled with
  [amped_maki](../amped_maki)), so buttons, drawers, menus and the color
  themes behave as the skin's author scripted them.
- `MakiDebugger` and `MakiDebugController` debug those scripts: breakpoints by
  file and line, pause, step over, into and out, the call stack, globals,
  locals and arguments with their values, and a watch of a variable name. They
  use the line table of `analyzeMaki(debugInfo: true)`; a script without one
  can only be paused. A VM with no debugger attached pays nothing for it.
- Plugin files that skins pull in through path variables (such as ClassicPro)
  can be mounted from a zip with `WasabiSkinData.mountPlugins`.
- `AmpedModernSkinLoader` loads the `.wal` skins bundled in the package's
  `assets/skins`.

## Tests

```sh
flutter test
```


## License

This package is covered by the license of the Amped repository it is part of.

## Skin schema

`schema/wasabi-skin.xsd` is an XML Schema for modern skin files, generated from
the loader's source:

```sh
dart run tool/gen_skin_schema.dart          # rewrite the schema
dart run tool/gen_skin_schema.dart --check  # fail when it is stale
```

`test/skin_schema_test.dart` fails when it is stale. See
[docs/skin-studio.md](../../../docs/skin-studio.md) for what it says and how to
use it in an editor.
