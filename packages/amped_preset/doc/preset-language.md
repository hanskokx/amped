# Amped visualizer presets: format 1

**Status: draft.** The core and motion stages are implemented in
`packages/amped_preset`. Format 1 can still change until it ships in a release.
Numbers marked *(provisional)* are to be tuned with real music and slower
machines before then.

A preset is a text file that describes one visualization. The preset says
where to draw; Amped does the drawing. It runs on every platform Amped does,
with nothing to compile.

## Goals

- One short file per visualization, easy to read, edit and share.
- Safe to open from a stranger: no files, no network, no open-ended loops, and
  a fixed ceiling on the work one frame can ask for.
- Every mistake is reported when the preset loads, with a line number. A
  loaded preset has no runtime errors.
- The same file is accepted or rejected the same way on every machine.

Not goals: per-pixel code, user shaders, or reading other players' preset
formats.

## A complete preset

```text
amped-preset 1
name: Pulse Ring
author: Example
description: A ring that swells with the bass.

slider ring_size "Ring size" 10..100 = 50
color tint "Colour" = #40c0ff

[init]
spin = 0

[frame]
spin += dt * (0.5 + bass * 3)

[shape ring]
points: 800
draw: lines
r = ring_size / 100 + wave(abs(i * 2 - 1)) * 0.2
x = r * cos(i * tau + spin)
y = r * sin(i * tau + spin)
color = tint
```

## File layout

The file is UTF-8, at most 64 KiB, with the extension `.ampvis`, `.avz` or
`.aviz`, in either case. The three differ in name alone: each holds this same
language. Amped saves with `.ampvis` unless asked for another. Lines end in
LF or CRLF. `//` starts a comment that runs to the end of the line, except
inside a quoted string or an information value (which can hold a web
address). Blank lines are ignored. Names, keywords and function
names are case-sensitive.

In order:

1. **Version line:** `amped-preset 1`. It must be the first line.
2. **Information:** `key: value` lines. The value is the rest of the line.
   `name` is required (1 to 80 characters). `author` and `description` are
   optional. `title: on` shows the [song title](#song-title) over the picture;
   it is `off` by default.
3. **Controls:** the options shown in the settings dialog.
4. **Blocks:** `[init]`, `[frame]`, `[warp]`, `[palette]` and
   `[shape NAME]`. All are optional, but a preset needs at least one `[shape]`
   block. There is at most one each of `[init]`, `[frame]`, `[warp]` and
   `[palette]`, and at most 8 shapes with different names.

An unknown key, control, block or property is an error.

## Controls

```text
slider ID "Label" MIN..MAX = DEFAULT
toggle ID "Label" = on|off
choice ID "Label" "First" | "Second" | "Third" = "First"
color  ID "Label" = #RRGGBB
```

| Control | Value in code | Settings dialog |
|---|---|---|
| `slider` | number, a whole number from MIN to MAX | `VisSliderSetting` |
| `toggle` | number, 1 (on) or 0 (off) | `VisToggleSetting` |
| `choice` | number, the option's position from 0 | `VisChoiceSetting` |
| `color` | color | `VisColorSetting` |

Slider limits and defaults are whole numbers from -1000000 to 1000000, because
the settings dialog has only whole-number sliders. Divide in code for finer
steps. A preset has at most 16 controls, and a choice has 2 to 16 options.

Controls are read-only. Saved values are keyed by ID. A saved value that no
longer fits its control (out of range or of another type) gives way to the
default.

## Code

### Statements

Each line is one assignment:

```text
name = expression
name += expression      // also -=  *=  /=
```

A line continues onto the next while a parenthesis is open. The only other
statement is `repeat`. There are no jumps or user functions.

### Repeat

```text
total = 0
repeat 4 as k
  total += spec(k / 4)
end
```

The lines up to `end` run the written number of times, with `k` counting from
0. The number is a whole number from 1 to 64 written out, never a variable, so
the work is still known when the preset loads. One repeat can't hold another.
The counter is read-only and exists only between `repeat` and `end`. A variable
first assigned inside is an ordinary variable of the block.

### Types

There are two types, **number** (64-bit floating point) and **color**. A
variable's type is set by its first assignment and cannot change. There are no
booleans: 0 is false, anything else is true, and comparisons give 1 or 0.

Colors can be assigned, passed to functions and chosen with `if`. Operators
do not apply to them. The compound assignments are for numbers only.

### Operators

From tightest to loosest:

| Operators | Notes |
|---|---|
| `( )`, function call | |
| `^` | power; groups right to left; `-2 ^ 2` is -4, `2 ^ -1` is 0.5 |
| unary `-` | |
| `*` `/` `%` | `a % b` takes the sign of `b` |
| `+` `-` | |
| `<` `<=` `>` `>=` `==` `!=` | cannot be chained |
| `not` | |
| `and` | skips the right side when the left is false |
| `or` | skips the right side when the left is true |

Numbers are written `12`, `0.5` or `.5`.

### Safe arithmetic

Any operator or function whose result would be infinite or not a number gives
0 instead. So `1 / 0`, `x % 0`, `sqrt(-1)` and `log(0)` are all 0. A number
literal too large to hold is a load error.

### Variables

Names match `[a-z_][a-z0-9_]*`, up to 32 characters. A control ID follows the
same rule. A control or variable cannot be named after a keyword, function,
input, constant or any block's output, even in a block that does not have that
input or output.

- A variable first assigned in `[init]` or `[frame]` is **shared**. It keeps
  its value from frame to frame, and every later block can read it.
- A variable first assigned in `[warp]`, `[palette]` or a `[shape]` is
  **local** to that block. It does not carry over from one point to the next.
- A shape can also have [kept variables](#kept-variables).
- `[warp]`, `[palette]` and `[shape]` blocks cannot assign shared variables.
- Reading a variable before the line that first assigns it, in the order
  `[init]`, `[frame]`, then the current block, is a load error. So state such
  as `spin` above is given its starting value in `[init]`.

The order of blocks in the file does not change this. A preset has at most
256 variables.

### Outputs

Outputs are names with a meaning to Amped. They can be assigned only in the
blocks listed below, and they return to their defaults before each run of the
block (each frame, grid point or shape point). Reading one gives its current
value.

## Running order

When a preset starts, shared variables are created and `[init]` runs once.
Then, for each frame:

1. The inputs are updated.
2. `[frame]` runs once.
3. The picture is prepared from `background`, `fade`, `dim` and `[warp]`.
4. Each shape with a trail runs its block once per point, in file order, and
   is drawn.
5. The picture is saved, for the next frame to start from.
6. `[palette]`, if there is one, colors the picture that is shown.
7. Each shape without a trail is run and drawn over it, in file order.

The audio inputs and `dt` can be read in `[init]`, where they are 0. Changing
a control restarts the preset.

## Coordinates

(0, 0) is the center. `x` grows to the right and `y` grows **up**. The shorter
side of the picture runs from -1 to 1, so a circle stays round at any size.
The longer side reaches further: `xmax` and `ymax` give the edges.

Angles are in radians.

## Inputs

All are numbers and read-only.

### Everywhere

| Name | Meaning |
|---|---|
| `time` | seconds since the preset started |
| `dt` | seconds since the last frame, at most 0.1; 1/60 on the first |
| `frame` | frame count, from 0 |
| `position`, `length` | playback position and track length in whole seconds; 0 when unknown |
| `xmax`, `ymax` | the right and top edges |
| `pixel` | the size of one pixel in coordinate units |
| `bass`, `mid`, `treble` | band level, 0 to 1 |
| `bass_rel`, `mid_rel`, `treble_rel` | band level against its recent average, 0 to 4; about 1 is usual |
| `beat` | 1 on a frame where a bass beat starts, else 0 |
| `pi`, `tau` | constants; `tau` is 2 pi |

Use `dt` for anything that moves, so the speed does not depend on the frame
rate.

### In a shape

| Name | Meaning |
|---|---|
| `n` | point number, from 0 |
| `count` | the shape's number of points |
| `i` | `n / (count - 1)`, from 0 to 1; 0 when `count` is 1 |

### In the warp

| Name | Meaning |
|---|---|
| `x`, `y` | the grid point being computed |
| `rad` | its distance from the center |
| `ang` | its angle, `atan2(y, x)` |

### In the palette

| Name | Meaning |
|---|---|
| `i` | the entry, from 0 to 1 |

## Functions

Arguments and results are numbers unless noted.

| Function | Result |
|---|---|
| `sin cos tan asin acos atan` | the usual functions |
| `atan2(y, x)` | angle of the point (x, y) |
| `sqrt(a)`, `exp(a)`, `log(a)` | `log` is the natural logarithm |
| `pow(a, b)` | the same as `a ^ b` |
| `abs(a)`, `sign(a)` | |
| `floor(a)`, `ceil(a)`, `round(a)` | `round` takes halves away from 0 |
| `fract(a)` | `a - floor(a)` |
| `min(a, b)`, `max(a, b)` | |
| `clamp(a, low, high)` | `min(max(a, low), high)` |
| `mix(a, b, t)` | `a + (b - a) * t`; also takes two colors, with `t` held to 0..1 |
| `step(edge, a)` | 0 if `a < edge`, else 1 |
| `smoothstep(a, b, v)` | with `t = clamp((v - a) / (b - a), 0, 1)`: `t * t * (3 - 2 * t)` |
| `if(c, a, b)` | `a` if `c` is true, else `b`; only that one is computed; both are numbers or both colors |
| `select(k, a, b, ...)` | the choice at `floor(k)`, counting from 0 and held to the first and last; only that one is computed; all are numbers or all colors |
| `rand()` | at least 0 and less than 1; the sequence differs between runs |
| `rgb(r, g, b)` | color; each part 0 to 1 |
| `hsv(h, s, v)` | color; `h` wraps every 1, `s` and `v` 0 to 1 |
| `spec(f)` | spectrum, 0 to 1, at `f` from 0 (low) to 1 (high) |
| `wave(p)` | waveform, -1 to 1, at `p` from 0 (oldest) to 1 (newest) |
| `specl specr wavel waver` | the same for the left or right channel alone |

Out-of-range arguments to `rgb`, `hsv` (except `h`), `spec` and `wave` are
held to the range. `spec` and `wave` interpolate between neighboring values.
`spec` and `wave` mix the two channels equally.

## Frame block and the background

| Output | Default | Meaning |
|---|---|---|
| `background` (color) | black | the color behind everything |
| `fade` (number) | 0 | how much of the previous picture is left after 1/60 s, 0 to 1 |
| `dim` (number) | 0 | how much of full brightness each channel then loses in 1/60 s, toward `background`, 0 to 1 |

`[frame]` also has the [song title's outputs](#song-title).

`dim` needs a `fade` above 0. It takes the same amount from bright and faint
trails alike. Amounts smaller than one color step add up over frames.

With `fade` at 0, each frame starts as plain `background`. Above 0, Amped
starts from the previous picture, moved by the warp, and blends it toward
`background`. It keeps `fade ^ (dt * 60)` of the difference, so trails last
the same time at any frame rate. When that is less than 1, a color channel
that differs from the background moves at least one step toward it, so trails
disappear completely. A `fade` of 1 keeps the picture.

When the picture changes size, the previous picture is scaled to the new size.
The first frame has a previous picture of plain `background`.

## Song title

When a song starts, Amped can show its name near the bottom of the picture,
as in "Artist - Song", for **2 seconds**. The letters then **melt into the
picture** over the next 3 seconds.

**Whether it shows is the user's choice.** The options of every preset have a
**Show song title** check box, which Amped saves for each preset. `title: on`
only says how that box starts: checked, or without the line, not. Phones have
the same switch in the visualizer's menu. It isn't one of the preset's
controls, so it doesn't count toward their limit, can't collide with a control
ID, and code can't read it.

**How it looks is up to the preset**, through outputs of `[frame]`. With none
of them set, the title is white and centered near the bottom. A preset can
style the title and still leave `title:` off, for users who turn it on.

| Output | Default | Meaning |
|---|---|---|
| `title_x` | 0 | where the line is across the picture |
| `title_y` | `0.16 - ymax` | where the middle of the line is |
| `title_align` | 0 | which part of the line is at `title_x`: -1 its left end, 0 its middle, 1 its right end; values between slide from one to the next |
| `title_size` | 0.07 | the size of the text (its font size) in coordinate units, 0.03 to 0.4 |
| `title_color` (color) | white | the color of the text |
| `title_alpha` | 1 | opacity, 0 to 1; 0 hides the line |

All are ordinary outputs: they may use controls, shared variables and the
audio inputs, they may change every frame, and they return to their defaults
before the next one.

```text
[frame]
title_x = -xmax          // against the left edge,
title_y = ymax           // at the top
title_align = -1
title_color = tint
title_size = 0.06 + beat * 0.02
```

**The whole line stays inside the picture**, with a small margin: a position at
or past an edge puts it against that edge. A title too wide for the picture is
cut short with "…". Positions follow the picture's [coordinates](#coordinates),
so use `xmax` and `ymax` for the edges.

**While it shows**, Amped draws the line over everything else, at the screen's
own resolution, so it stays sharp when the picture is scaled up. The text is
bold, with a thin dark edge to keep it readable over bright pictures. It is
never drawn smaller than 11 of the screen's logical pixels (skin pixels, in a
skinned window), whatever `title_size` says. The font may differ between
systems.

**To melt**, the letters are blended once into the picture, after the shapes
with a trail, while the sharp line fades in the first half second. After that,
each frame puts some back, less as the 3 seconds run out: at least what `fade`
wore away, and more where the trails fade, so that a moving picture shows the
letters for the whole melt. The letters are part of the picture: the warp carries them
off, `fade` and `dim` wear them away, and `[palette]` colors them by their red
channel, as it does everything it is given. So the melt looks different in
each preset. With `fade` at 0 they dissolve where they are. With `fade` at 1
there is just the one copy, which stays in the picture until the preset moves
it out or `dim` wears it away, however long that takes. Shapes without a trail
are drawn over the letters.

A song starts when playback of it begins, when it begins again, or when a
stream names its next one. The title doesn't come back when the user seeks
within the song, switches presets or opens the visualizer part way through.
Pausing holds it as it is. While stopped there is no title.

## Warp block

The warp moves the previous picture, for tunnels, zooms and swirls. It has no
effect while `fade` is 0.

```text
[warp]
grid: 32x24
sx = x * 0.98
sy = y * 0.98
```

`grid` is the number of cells across and down, from 2x2 to 64x48; the default
is 32x24. The block runs at every cell corner, 33 x 25 times for the default.

| Output | Default | Meaning |
|---|---|---|
| `sx`, `sy` | `x`, `y` | where in the previous picture this point's color comes from |

Amped interpolates `sx` and `sy` between corners. A source outside the picture
is `background`. The example above spreads the picture outward.

Amped scales the fade by frame rate, but not the warp. For steady motion,
scale the movement by `dt * 60`.

## Palette block

A palette gives the picture its colors by brightness, as old demo effects do.

```text
[palette]
color = rgb(i, i * i, 0.3 * i)
```

The block runs 256 times a frame, with `i` from 0 to 1, and sets `color`
(black by default). Each pixel of the picture is then shown as the entry that
its **red** channel points at, so the shapes with a trail, `background`, `fade`
and `dim` work on brightness: use grays. The picture the next frame starts from
stays gray. Shapes without a trail are drawn after the palette, in their own
colors.

## Shape blocks

Properties come first, one `key: value` per line, then code.

| Property | Values | Default |
|---|---|---|
| `points` | a literal whole number, 1 to 4096 | required |
| `draw` | `lines` or `dots` | `lines` |
| `blend` | `normal` or `add` (brightens what is under it) | `normal` |
| `trail` | `on`, or `off` to leave the shape out of the picture the next frame starts from | `on` |
| `keep` | up to 8 names, separated by commas: [kept variables](#kept-variables) | none |

| Output | Default | Meaning |
|---|---|---|
| `x`, `y` | 0 | the point's position |
| `color` | white | its color |
| `alpha` | 1 | opacity, 0 to 1 |
| `size` | 0 | line width or dot diameter in coordinate units, 0 to 0.2; never thinner than one pixel |
| `move` | 0 | if true, no line joins this point to the one before |
| `visible` | 1 | if false, the point is not drawn, and no line reaches it from either side |

With `lines`, each segment takes the color, alpha and size of its end point.
A single point draws nothing. To close a ring, make the point at `i = 1` land
on the point at `i = 0`. With `dots`, each point is a round dot.

### Kept variables

```text
[shape peaks]
points: 64
keep: height
height = max(spec(i), height - dt * 0.5)
x = mix(-xmax, xmax, i)
y = height * 2 - 1
```

A name on the `keep:` line is a number that **each point keeps for itself**
from one frame to the next, as falling peaks and particles need. It starts at 0
when the preset starts. It is local to its shape, and its name can't be one
that is already shared. It is saved even when the point isn't visible. One
point can't read another's value.

`points` is fixed. To draw fewer, set `visible` to 0 for the rest.

Edges are not smoothed yet. They may be in a later version of Amped, so
pictures need not match pixel for pixel across versions.

## Limits

| Limit | Value |
|---|---|
| File size | 64 KiB |
| Shapes | 8 |
| Points in all shapes together | 16384 |
| Controls | 16 |
| Variables, kept ones and repeat counters included | 256 |
| Times a `repeat` runs | 64 |
| Kept variables in a shape | 8 |
| Nested parentheses, calls and prefix operators | 64 |
| Operations deep in one expression, such as a long sum | 256 |
| Operations per frame | 1,000,000 *(provisional)* |
| Pixels painted by shapes per frame | 8 times the picture's pixels *(provisional)* |

**Operations** are counted from the source when it loads. Each operator,
function call, variable or input read and assignment counts as 1, and a
compound assignment as 3. Of the choices of `if` and `select`, only the one
that takes the most counts, as only one is computed. Both sides of `and` and
`or` count. The lines of a `repeat` count once for each time they run. A kept
variable adds 2 to each point. Each block's total is multiplied by the times it
runs per frame (256 for `[palette]`), and the results are added. `[init]` is left out. A preset over the limit does not load, and
the message shows the count for each block. The count depends only on the
file, so it is the same on every machine.

The operation count does not cover drawing, which depends on how long and
wide the shapes turn out. Once a frame reaches the painted-pixel limit, the
rest of its shapes are skipped. The studio on Amped's website says when this
happens; the app doesn't.

## Audio analysis

Amped computes the audio inputs from a `VisFrame`
([amped_vis_api](../../amped_vis_api)), which holds each channel's waveform
and spectrum. It is made from the latest 1024 samples, as the decoder produced
them: the volume doesn't change them. When nothing is playing or playback is
paused, the frame is silent.

- **Waveform:** the newest 576 samples of each channel, from -1 to 1.
- **Spectrum:** 512 values for each channel. The last 1024 samples are shaped
  with a periodic Hann window (`0.5 - 0.5 cos(2 pi n / 1024)`) and Fourier
  transformed. Value `i`, from 0, is for `(i + 1) / 1024` of the sample rate,
  so the first is one step above 0 Hz and the last is half the sample rate.
  It is `min(1, 4 * a)`, where `a` is the amplitude a steady sine in that
  place would have: `4 |X| / 1024` for the transform's value `X`, and half
  that for the last. So a sine at a quarter of full scale reads 1, and the
  Hann window shows half as much in each neighbor.

Both scales are linear: in amplitude, so quiet sounds read low and the high
frequencies of most music lowest (`sqrt` or a lift that grows with `f` brings
them out), and in frequency, so music crowds toward low `f` (`spec(i ^ 2)`
spreads it out).

A band's raw level is the mean of its spectrum values over both channels.
*(The bands and everything below are provisional.)*

| Band | Values | At 44.1 kHz |
|---|---|---|
| bass | 0 to 5 | 43 to 258 Hz |
| mid | 6 to 79 | 301 Hz to 3.4 kHz |
| treble | 80 to 511 | 3.5 to 22.05 kHz |

For each band, starting from 0:

- `level = max(raw, level * exp(-dt / 0.15))`: rises at once, falls smoothly.
- `average += (raw - average) * (1 - exp(-dt / 1.0))`
- `_rel = clamp(level / max(average, 0.005), 0, 4)`

`beat` is 1 when the raw bass is more than 1.4 times the bass average from
the previous frame and more than 0.05, and at least 0.2 s have passed since
the last beat.

The frequencies the values stand for depend on the audio sample rate.

## Errors and versions

A load error gives the line, the column and a plain sentence, for example:

```text
Line 14, column 5: "spin" is read before it has a value. Set it in [init].
```

A file with a higher version number is rejected with a message that it needs a
newer Amped. Any addition to the language, including a new function or input,
raises the number. Amped keeps reading older versions with their original
meaning, so a new name cannot break a variable in an old preset.

## More examples

### Spectrum Bars

```text
amped-preset 1
name: Spectrum Bars

slider bars "Bars" 8..128 = 48
color low "Low colour" = #20ff60
color high "High colour" = #ff4020

[shape bars]
points: 256
bar = floor(n / 2)
top = n % 2
at = bar / max(bars - 1, 1)
level = spec(at ^ 2)
visible = bar < bars
move = not top
x = mix(-xmax, xmax, (bar + 0.5) / bars)
y = -ymax + top * level * 2 * ymax
size = min(xmax / bars, 0.2)
color = mix(low, high, level)
```

### Beat Tunnel

```text
amped-preset 1
name: Beat Tunnel

toggle swirl "Swirl" = on

[init]
hue = 0
turn = 0

[frame]
hue += dt * 0.05 + beat * 0.13
turn = swirl * (0.3 + mid) * dt
fade = 0.94

[warp]
zoom = 1 - 1.5 * dt * (0.3 + bass)
a = ang + turn
sx = rad * zoom * cos(a)
sy = rad * zoom * sin(a)

[shape scope]
points: 512
blend: add
r = 0.35 + bass * 0.2 + wave(abs(i * 2 - 1)) * 0.25
x = r * cos(i * tau)
y = r * sin(i * tau)
color = hsv(hue + i * 0.2, 0.8, 1)
size = 0.008
```

## How it fits the visualization API

A preset runs as a `VisModule`, so the host, the visualization window,
fullscreen and Random treat it like any other.

| `VisModule` | Preset module |
|---|---|
| `description` | `name` |
| `settings` | built from the controls |
| `showTitle`, `titleStyle` | the [song title](#song-title); `VisTitledModule` in `amped_vis` adds them to `VisModule` |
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
with the extension it came with, and loads every `.ampvis`, `.avz` and
`.aviz` file there. On macOS, Windows and Linux, each of the three extensions
is a file type that opens in Amped. The app ships [its own](#bundled-presets)
presets in `assets/visualizers`.

## Bundled presets

The first is the one selected until the user picks another.

| File | Name | What it shows, and what it uses |
|---|---|---|
| `shapeshifter.ampvis` | Shapeshifter | six wave forms and six warps that change on separate clocks and slide into each other: `select`, `mix`, `rand`, `beat`, kept particles |
| `harbor_lights.ampvis` | Harbor Lights | an analyzer of lit windows with beacons and a reflection, under an oscilloscope: `move` for blocks, `keep` for falling levels, trails on the oscilloscope alone |
| `sediment.ampvis` | Sediment | an analyzer over a voiceprint that sinks from it: a warp by whole pixels, `[palette]`, `repeat` |
| `long_exposure.ampvis` | Long Exposure | a voiceprint rolling sideways, the channels together or mirrored: a warp by whole pixels, `dim`, `[palette]`, `specl` and `specr` |
| `waveform.ampvis` | Waveform | the waveform as one line |
| `milkdrop.ampvis` | MilkDrop (classic motion) | see [below](#what-porting-milkdrop-showed) |
| `pulse_ring.ampvis` | Pulse Ring | the first example above |
| `spectrum_bars.ampvis` | Spectrum Bars | the second example |
| `beat_tunnel.ampvis` | Beat Tunnel | the third example |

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

`assets/visualizers/milkdrop.ampvis` ports MilkDrop 2's per-vertex warp, decay,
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
