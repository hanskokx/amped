# Amped visualizer presets: notes for developers

How the [preset language](preset-language.md) fits into Amped, and where it may
go next. The Visualizer Studio shows the language's reference, not this file.

Format 1 can still change until it ships in a release. The limits on work per
frame, and the audio bands and everything made from them, are still to be tuned
with real music and slower machines.

## How it fits the visualization API

A preset runs as a `VisModule`, so the host, the visualization window,
fullscreen and Random treat it like any other.

| `VisModule` | Preset module |
|---|---|
| `description` | `name` |
| `settings` | built from the controls |
| `showTitle`, `titleStyle` | the [song title](preset-language.md#song-title); `VisTitledModule` in `amped_vis` adds them to `VisModule` |
| `init` / `render` / `quit` | create state / run a frame / drop state |

A preset's picture follows its window, which Amped keeps within 1080p, and a
frame is drawn at most every 16 ms.

The preset's source reaches the worker isolate, which builds its own
plug-ins, through the plug-in's factory. Every plug-in the host lists is a
preset: the list is empty while they load, and changes as the user adds and
removes them.

Sharing is the file itself: import it or drop it on Amped, export it, or copy
and paste its text. A preset is added only after it loads without errors. The
app keeps added presets in the `presets` folder of its support directory, each
and loads every `.ampvis` file there. On macOS, Windows and Linux, `.ampvis`
is a file type that opens in Amped. The app ships [its own](#bundled-presets)
presets in this package's `assets/visualizers`.

## Bundled presets

The first is the one selected until the user picks another.

| File | Name | What it shows, and what it uses |
|---|---|---|
| `odyssey.ampvis` | Odyssey | one sheet of strands that folds in space from a black hole, a planet or a knot into a valley, a tunnel or silk, and back: perspective and bent light in a shape block, `select` between places, `keep` for strands that carry a spectrum along |
| `shapeshifter.ampvis` | Shapeshifter | six wave forms and six warps that change on separate clocks and slide into each other: `select`, `mix`, `rand`, `beat`, kept particles |
| `harbor_lights.ampvis` | Harbor Lights | an analyzer of lit windows with beacons and a reflection, under an oscilloscope: `move` for blocks, `keep` for falling levels, trails on the oscilloscope alone |
| `sediment.ampvis` | Sediment | an analyzer over a voiceprint that sinks from it: a warp by whole pixels, `[palette]`, `repeat` |
| `long_exposure.ampvis` | Long Exposure | a voiceprint rolling sideways, the channels together or mirrored: a warp by whole pixels, `dim`, `[palette]`, `specl` and `specr` |
| `waveform.ampvis` | Waveform | the waveform as one line |
| `milkdrop.ampvis` | MilkDrop (classic motion) | see [below](#what-porting-milkdrop-showed) |
| `pulse_ring.ampvis` | Pulse Ring | the [first example](preset-language.md#a-complete-preset) |
| `spectrum_bars.ampvis` | Spectrum Bars | the [second example](preset-language.md#spectrum-bars) |
| `beat_tunnel.ampvis` | Beat Tunnel | the [third example](preset-language.md#beat-tunnel) |

All but MilkDrop are Amped's own. MilkDrop's file carries the BSD notice of
the source it ports from; Amped also lists that notice with its licenses.

**Moving by whole pixels.** A warp that moves the picture by a fraction of a
pixel blends neighboring pixels, which blurs a picture that is kept for long.
Sediment and Long Exposure add up the distance in a shared variable, move
only by its whole part (`sy = y + rows * pixel`), and draw the new row or
column that thick.

## Build stages

1. **Core** (done): parsing, errors, limits, controls, audio inputs,
   `[init]`, `[frame]`, shapes, `background`, import and export.
2. **Motion** (done): `fade` and `[warp]`.
3. **Editor** (done): the studio on Amped's website, with a live preview.
4. **Gallery:** browsing and sharing on the website.

## What porting MilkDrop showed

`packages/amped_preset/assets/visualizers/milkdrop.ampvis` ports MilkDrop 2's per-vertex warp, decay,
and circle and spiral waves, from a mirror of its BSD-licensed source. The
warp, with its zoom, zoom exponent, stretch, rotation, translation and
time-varying ripple, is written out in full. `rad` and `ang` are taken to be
measured after the aspect correction; the source that computes them was not
read. The preset's per-frame motion is new.

Where the port differs, or MilkDrop needs something format 1 lacks:

| MilkDrop | In format 1 |
|---|---|
| Waveform smoothing, a filter running along the points | no value carries from point to point (a kept value is each point's own); the port weighs four samples |
| The same calculation on several samples | no user functions; the port repeats it |
| The picture wraps around at its edges | a source outside the picture is `background` |
| Motion is per frame | the preset scales it by `dt * 60` |
| `bass_att` and friends | the preset smooths `bass_rel` itself |
| Its own waveform and band scaling | Amped's, so the response differs |
| Video echo | the previous picture can only be read once |
| Custom shapes | no filled shapes |
| Custom waves that keep state | `keep` now covers a point's own state; not ported |
| `megabuf` | no memory that any point can read |
| MilkDrop 2 pixel shaders | not possible |
| `.milk` files | not read |

Motion vectors, borders, the other wave modes, blending between presets and
the post-processing switches are not ported.

## Left out of format 1

Each can be added in a later version without changing what existing presets
mean:

- arrays, or memory that other points can read
- shape blocks that change shared variables
- smooth noise
- wrapping the previous picture around its edges
- filled shapes
- user functions
- values carried from one point to the next, as filters along a wave need
- images and text, and a say in the title line's words or font
- a live change of code that keeps variables and trails (editor behavior,
  not part of the file)
