#!/usr/bin/env python3
"""Makes the Android app icon from the macOS one (macos/AppIcon.icon), which
Android can't read: run it again when that artwork changes. Needs Pillow.

Android's adaptive icon is two 108 dp layers, of which the middle 72 dp show:
that square is the whole of the macOS icon.
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android/app/src/main/res"
HAND = ROOT / "macos/AppIcon.icon/Assets/amped-10x.png"

# The icon's canvas, and where icon.json puts the hand on it.
CANVAS = 1024
HAND_SCALE = 2.25
HAND_DOWN = 72

# The background as the system draws the icon's default appearance: colors by
# distance from the middle.
STOPS = [
    (0, (150, 127, 152)),
    (254, (131, 109, 131)),
    (332, (110, 89, 111)),
    (417, (91, 72, 92)),
    (500, (72, 55, 74)),
]

DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def color_at(distance):
    for (near, a), (far, b) in zip(STOPS, STOPS[1:]):
        if distance <= far:
            t = (distance - near) / (far - near)
            return tuple(round(x + (y - x) * t) for x, y in zip(a, b))
    return STOPS[-1][1]


def background(size, span):
    """A square of `size` pixels in which the icon takes the middle `span`."""
    small = 256
    image = Image.new("RGB", (small, small))
    unit = CANVAS * size / span / small
    image.putdata(
        [
            color_at(math.dist((x, y), (small / 2, small / 2)) * unit)
            for y in range(small)
            for x in range(small)
        ]
    )
    return image.resize((size, size), Image.LANCZOS).convert("RGBA")


def hand(size, span, source):
    """The hand where it sits, on a clear square laid out as `background`."""
    # Drawn large with hard edges and then shrunk, which keeps the pixel art
    # even at sizes its pixels don't divide into.
    over = 4
    scale = HAND_SCALE * span * over / CANVAS
    drawn = source.resize(
        (round(source.width * scale), round(source.height * scale)),
        Image.NEAREST,
    )
    layer = Image.new("RGBA", (size * over, size * over))
    left = (layer.width - drawn.width) // 2
    top = (layer.height - drawn.height) // 2
    top += round(HAND_DOWN * span * over / CANVAS)
    layer.alpha_composite(drawn, (left, top))
    return layer.resize((size, size), Image.LANCZOS)


def silhouette(image):
    """For themed icons, which take one color: the hand with its dark lines
    cut out, so that the fingers still show."""
    mask = Image.new("RGBA", image.size, (255, 255, 255, 0))
    pixels, out = image.load(), mask.load()
    for y in range(image.height):
        for x in range(image.width):
            r, g, b, a = pixels[x, y]
            if (r * 3 + g * 6 + b) / 10 > 85:
                out[x, y] = (255, 255, 255, a)
    return mask


def main():
    source = Image.open(HAND).convert("RGBA")
    for density, factor in DENSITIES.items():
        folder = RES / f"mipmap-{density}"
        folder.mkdir(parents=True, exist_ok=True)

        full = round(108 * factor)
        seen = full * 2 / 3
        background(full, seen).save(folder / "ic_launcher_background.png")
        hand(full, seen, source).save(folder / "ic_launcher_foreground.png")
        hand(full, seen, silhouette(source)).save(
            folder / "ic_launcher_monochrome.png"
        )

        # For Android before adaptive icons (8.0): a rounded square.
        legacy = round(48 * factor)
        flat = background(legacy, legacy)
        flat.alpha_composite(hand(legacy, legacy, source))
        mask = Image.new("L", (legacy * 4, legacy * 4))
        ImageDraw.Draw(mask).rounded_rectangle(
            (0, 0, legacy * 4 - 1, legacy * 4 - 1), radius=legacy, fill=255
        )
        flat.putalpha(mask.resize((legacy, legacy), Image.LANCZOS))
        flat.save(folder / "ic_launcher.png")


if __name__ == "__main__":
    main()
