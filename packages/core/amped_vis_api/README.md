# amped_vis_api

The visualization API of Amped: the audio analysis a visualization draws from, the surface it draws on and the options it offers. It is pure Dart, with no dependencies, so it also works without Flutter.

## Use

This package is part of the Amped app repository, in `packages/core/amped_vis_api`.
[amped_vis](../amped_vis) depends on it by path and re-exports it, so the app
doesn't depend on it directly.

## What it provides

- `VisFrame` holds what a visualization draws from, for each of the two
  channels: a spectrum of 512 values (0 to 1, from low to high frequency in
  even steps) and a waveform of the newest 576 samples (-1 to 1).
  `VisFrame.analyze` works one out from the latest samples.
- `VisModule` is one visualization: its settings, and `init`, `render` and
  `quit`. `VisPlugin` is a set of them with a configuration it can save and
  load. In Amped, each [preset](../amped_preset/doc/preset-language.md) is one.
- `VisSurface` is the picture it draws into, with a line of text the host
  draws over it, and `VisContext` is what a running module can ask of the
  player (the song's name and the position).
- `VisSetting` and its subclasses describe a module's options.

```sh
dart test
```

## License

This package is covered by the license of the Amped repository it is part of.
