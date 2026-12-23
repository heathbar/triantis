"""The Shooter's glowing yellow orb, outside the meadow (2026-12-23).

Run from anywhere:  python3 pixel-art/shooter-orb/build.py [--install]

Writes out/shooter-orb-1..6.png (1x, 11x11) and preview.png (zoomed, on
grass, concrete and sea, next to the meadow's thistle dart for scale). With
--install it copies them to assets/misc/shooter-orb-1..6.png, which
scripts/enemyai/enemy_bullet.gd plays in a loop (never turned: the light
comes from the top left).

The look: a hard yellow ball (white core, cream, yellow, gold rim, darker
lower right) inside a soft see-through glow that slowly breathes, with a
brighter fleck drifting round the rim. Fire ramp from the house palette
(#fff6c4, #ffe762, #ffce48, #feae34, #f77622). Deterministic.
"""
import math
import shutil
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE / "out"
GAME = HERE.parent.parent / "assets"

SIZE = 11
C = 5  # centre pixel
FRAMES = 6


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


WHITE = hexc("#ffffff")
CREAM = hexc("#fff6c4")
YELLOW = hexc("#ffe762")
GOLD = hexc("#ffce48")
AMBER = hexc("#feae34")
ORANGE = hexc("#f77622")
GLOW = (255, 214, 72)  # the glow's colour; alpha per ring and frame


def frame(i):
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    # The glow breathes: 0 at rest, 1 at its brightest, smoothly round the loop.
    breath = 0.5 - 0.5 * math.cos(i / FRAMES * math.tau)
    inner_a = round(95 + 70 * breath)
    outer_a = round(28 + 42 * breath)
    outer_r = 5.0 + 0.45 * breath
    for y in range(SIZE):
        for x in range(SIZE):
            d = math.hypot(x - C, y - C)
            # Lower right (away from the light) a little deeper.
            shade = ((x - C) + (y - C)) / 2.0
            if d <= 1.0:
                col = WHITE
            elif d <= 2.0:
                col = CREAM
            elif d <= 2.9:
                col = YELLOW if shade < 1.2 else GOLD
            elif d <= 3.7:
                col = GOLD if shade < 1.0 else AMBER
            elif d <= 4.4:
                col = GLOW + (inner_a,)
            elif d <= outer_r:
                col = GLOW + (outer_a,)
            else:
                continue
            img.putpixel((x, y), col)
    # A glint top left, a deeper rim lower right.
    img.putpixel((C - 1, C - 2), WHITE)
    for (x, y) in [(C + 3, C + 1), (C + 1, C + 3)]:
        img.putpixel((x, y), AMBER)
    img.putpixel((C + 2, C + 2), ORANGE)
    # A bright fleck drifting round the rim, a sixth of a turn a frame.
    a = i / FRAMES * math.tau - math.pi * 0.75
    fx = round(C + 3.2 * math.cos(a))
    fy = round(C + 3.2 * math.sin(a))
    img.putpixel((fx, fy), CREAM)
    return img


def preview(frames):
    """8x: the loop on three grounds, plus the dart for scale."""
    scale = 8
    grounds = [hexc("#4f7a3a"), hexc("#6b6b6b"), hexc("#2e6f8e"), hexc("#3b2f2a")]
    dart_path = GAME / "meadow/enemies/shooter-dart-1a.png"
    dart = Image.open(dart_path).convert("RGBA") if dart_path.exists() else None
    cell = 15
    cols = FRAMES + 1
    sheet = Image.new("RGBA", (cols * cell, len(grounds) * cell), (0, 0, 0, 255))
    for r, g in enumerate(grounds):
        for c in range(cols):
            tile = Image.new("RGBA", (cell, cell), g)
            img = frames[c] if c < FRAMES else dart
            if img is not None:
                tile.alpha_composite(img, ((cell - img.width) // 2, (cell - img.height) // 2))
            sheet.paste(tile, (c * cell, r * cell))
    sheet = sheet.resize((sheet.width * scale, sheet.height * scale), Image.NEAREST)
    sheet.save(HERE / "preview.png")
    # And as an animated GIF, for watching the pulse.
    gif = []
    for f in frames:
        tile = Image.new("RGBA", (cell, cell), grounds[0])
        tile.alpha_composite(f, ((cell - SIZE) // 2, (cell - SIZE) // 2))
        gif.append(tile.resize((cell * 12, cell * 12), Image.NEAREST).convert("RGB"))
    gif[0].save(HERE / "preview.gif", save_all=True, append_images=gif[1:], duration=100, loop=0)


def main():
    OUT.mkdir(exist_ok=True)
    frames = [frame(i) for i in range(FRAMES)]
    for i, img in enumerate(frames):
        img.save(OUT / ("shooter-orb-%d.png" % (i + 1)))
    preview(frames)
    if "--install" in sys.argv:
        for i in range(FRAMES):
            name = "shooter-orb-%d.png" % (i + 1)
            dest = GAME / "misc" / name
            shutil.copyfile(OUT / name, dest)
            print("installed", dest.relative_to(GAME.parent))


if __name__ == "__main__":
    main()
