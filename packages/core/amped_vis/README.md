# amped_vis

Visualizations for Amped: the classic spectrum analyzer and oscilloscope, and the worker that runs visualizations.

## Use

This package is part of the Amped app repository, in `packages/core/amped_vis`, and the
app depends on it by path:

```yaml
dependencies:
  amped_vis:
    path: packages/core/amped_vis
```

It depends on other Amped packages:

- [amped_logging](../amped_logging)
- [amped_preset](../amped_preset)
- [amped_vis_api](../amped_vis_api)

## What it provides

- `ClassicAnalyzer`, `ClassicVisRenderer` and `ClassicVisController` draw the
  spectrum analyzer and the oscilloscope of the classic main window
  (`ClassicVisOptions` and `AnalyzerStyle` / `ScopeStyle` choose how).
- The visualization API (`VisPlugin`, `VisModule`, `VisFrame`,
  `VisContext`) is in [amped_vis_api](../amped_vis_api) and re-exported
  here.
- `VisWorker` runs a plug-in in an isolate of its own and hands back the
  pictures it drew (`VisWorkerFrame`). It is given a top-level function that
  makes the plug-ins (`VisPluginFactory`), as plug-ins can't be sent between
  isolates.

- Presets, the visualizations users write in a small language, are in
  [amped_preset](../amped_preset) and re-exported here. In this package, a
  `PresetVisPlugin`'s `factory` builds it again in a `VisWorker`'s isolate.

```sh
flutter test
```

## License

This package is covered by the license of the Amped repository it is part of.
