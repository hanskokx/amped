# amped_preset

The engine of Amped's visualizer presets. It is pure Dart, with no Flutter,
`dart:io` or `dart:isolate`, so that the app and the studio on
[the website](../../website) run the same code.

## What it provides

- The preset language, described in
  [doc/preset-language.md](doc/preset-language.md). `Preset.parse` compiles
  one, or throws a `PresetError` with the line and column. `Preset.extensions`
  lists the extensions a preset file can have. How it fits into Amped is in
  [doc/implementation-notes.md](doc/implementation-notes.md).
- `PresetVisPlugin` runs a preset as a visualization plug-in of
  [amped_vis_api](../amped_vis_api), which is re-exported here. In the app,
  [amped_vis](../amped_vis) runs it in an isolate.
- `formatPreset` lays a preset out the usual way, `highlightPreset` says how
  to color it, and `presetErrorHelp` says what to do about an error.
- `bundledPresets` lists the presets in
  [`assets/visualizers`](../../assets/visualizers).

## Web builds

Compiled to JavaScript, whole numbers are doubles and bit operations keep
only 32 bits, without a sign. Code that shifts or masks must know its values
are small and not negative. `test/web_parity_test.dart` renders the bundled
presets and warps with extreme values on the Dart VM and under Node, and
compares the pictures; it is skipped without Node.

```sh
dart test
```

## License

This package is covered by the license of the Amped repository it is part of.
