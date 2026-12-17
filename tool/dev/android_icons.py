#!/usr/bin/env python3
"""Makes the Android app icon from the macOS one (macos/AppIcon.icon), which
Android can't read: run it again when that artwork changes. Needs Pillow.

Android's adaptive icon is two 108 dp layers, of which the middle 72 dp show:
that square is the whole of the macOS icon. A launcher's mask never cuts into
the middle 66 dp circle, which holds all of the hand but the bare arm.
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent.parent
RES = ROOT / "android/app/src/main/res"
ASSETS = ROOT / "macos/AppIcon.icon/Assets"
HAND = ASSETS / "amped-10x.png"
BACKGROUND = ASSETS / "amped-background.png"

# The icon's canvas, and where icon.json puts the hand on it.
CANVAS = 1024
HAND_SCALE = 2.25
HAND_DOWN = 72
# A pixel of the pixel art, which has the arm end in an outline this tall.
ART_PIXEL = 10

DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def background(size, span):
    """A square of `size` pixels in which the icon takes the middle `span`.
    Around it, the artwork's plain edge color carries on."""
    art = Image.open(BACKGROUND).convert("RGBA")
    # Worked out at the artwork's own scale, then shrunk in one step.
    full = round(art.width * size / span)
    image = Image.new("RGBA", (full, full), art.getpixel((0, 0)))
    image.paste(art, ((full - art.width) // 2, (full - art.height) // 2))
    return image.resize((size, size), Image.LANCZOS)


def long_armed(source):
    """The hand with its arm carried on, so that it runs off the icon instead
    of ending where a mask or a launcher's motion could show it."""
    end = source.height - ART_PIXEL  # Where the closing outline starts.
    reach = source.height  # More than the layer has below the hand.
    image = Image.new("RGBA", (source.width, end + reach))
    image.paste(source.crop((0, 0, source.width, end)), (0, 0))
    arm = source.crop((0, end - 1, source.width, end))
    image.paste(arm.resize((source.width, reach), Image.NEAREST), (0, end))
    return image


def hand(size, span, source):
    """The hand where it sits, on a clear square laid out as `background`."""
    # Drawn large with hard edges and then shrunk, which keeps the pixel art
    # even at sizes its pixels don't divide into.
    over = 4
    scale = HAND_SCALE * span * over / CANVAS
    arm = long_armed(source)
    drawn = arm.resize(
        (round(arm.width * scale), round(arm.height * scale)),
        Image.NEAREST,
    )
    layer = Image.new("RGBA", (size * over, size * over))
    left = (layer.width - drawn.width) // 2
    # Placed by the artwork's own height, as icon.json does.
    top = (layer.height - round(source.height * scale)) // 2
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
