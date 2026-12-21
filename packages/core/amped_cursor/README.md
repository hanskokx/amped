# amped_cursor

Reads and writes Windows cursor files. Pure Dart with no `dart:io`, so it runs
on the web too.

- `CursorImage`: RGBA pixels, size and hotspot. `CursorFrame`: one picture in
  one or more sizes. `AnimatedCursor`: frames and the steps (frame, jiffies)
  that play them.
- `readCur` / `writeCur`: `.cur` files, with DIB images (1, 4, 8, 24 and 32
  bits, AND mask) or embedded PNGs. Writing defaults to a 32-bit DIB with a
  mask, which every reader takes; `CurEncoding.png` embeds PNGs instead.
- `readAni` / `writeAni`: animated `.ani` files (RIFF `ACON`: `anih`, `rate`,
  `seq `, `LIST fram`, optional `INAM` and `IART`).
- `cursorImageFromPng`, `cursorImageToPng`, `animatedCursorFromPngs`,
  `animatedCursorToPngs`: PNG conversion.

Reading never throws. It returns a `CursorRead`: a `CursorReadSucceeded` with
the value, or a `CursorReadFailed` with a `CursorProblem` (no words; the caller
words it). `CursorLimits` bounds dimensions, frames, steps, total pixels and
file size, and files beyond them fail with `tooLarge` or `tooManyFrames`.

A cursor's inverting pixels (AND mask 1 with XOR 1) read as transparent.

See [docs/skin-studio.md](../../../docs/skin-studio.md) for where this fits.
