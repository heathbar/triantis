"""The robot tide: digital corruption eating along the lane
(scripts/braid/tide_looks/glitch_look.gd).

  tide-body-1.png    256x256 seamless dead space: the floor derezzed to a
                     dim wireframe grid over near-black, scanlines, dead
                     pixels
  tide-layer-1a.png  128x128 seamless see-through static (the game jumps it
                     about every tick, so it flickers), and
  tide-layer-1b.png  128x128 seamless scan band (the game rolls it down)
  tide-glitch-1.png  128x128 corrupted pixels: the act's own ground and
                     enemies, posterized, channel-shifted, rows torn and
                     sorted, stripes of solid signal colour. The game tears
                     blocks out of it along the front.

Everything goes through the act's grade (grade.py), gently (it's light
from a screen).

python3 tide_hd.py  -> out/environment/tide-*.png
"""
import glob
import os
import sys
import numpy as np
from PIL import Image

from grade import grade
from palette import RAMPS, hex_rgb

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from tide_common import opaque  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
ASSETS = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "robot"))

INK = np.array(hex_rgb(RAMPS["ink"][0]), float)
GRID = np.array(hex_rgb(RAMPS["steel"][0]), float)
GRID_MAJOR = np.array(hex_rgb(RAMPS["cyan"][0]), float)
SIGNAL = [hex_rgb(c) for c in (RAMPS["cyan"][2], RAMPS["cyan"][1], RAMPS["red"][2],
                               RAMPS["violet"][2], RAMPS["concrete"][-1], RAMPS["hazard"][2])]


def soft(img):
    out = img.copy()
    out[..., :3] = np.clip(np.round(grade(img[..., :3].astype(float), hue_pull=0.1,
                                          chroma_scale=1.0, chroma_knee=0.2, tone=0.15)), 0, 255)
    return out


def body(size=256, seed=41):
    rng = np.random.default_rng(seed)
    rgb = np.tile(INK, (size, size, 1)) * (0.8 + 0.1 * rng.random((size, size, 1)))
    yy, xx = np.mgrid[0:size, 0:size]
    minor = (yy % 16 == 0) | (xx % 16 == 0)
    major = (yy % 64 == 0) | (xx % 64 == 0)
    rgb[minor] = GRID * 0.9
    rgb[major] = GRID_MAJOR * 0.85
    # Where the lines cross, a brighter node.
    node = (yy % 64 == 0) & (xx % 64 == 0)
    rgb[node] = np.array(SIGNAL[0], float) * 0.8
    # Scanlines.
    rgb[yy % 2 == 1] *= 0.86
    # Dead pixels: dim stuck ones of every signal colour.
    for _ in range(140):
        x, y = rng.integers(0, size, 2)
        rgb[y, x] = np.array(SIGNAL[rng.integers(0, len(SIGNAL))], float) * rng.uniform(0.25, 0.5)
    return soft(opaque(rgb))


def static_layer(size=128, seed=42):
    rng = np.random.default_rng(seed)
    img = np.zeros((size, size, 4), np.uint8)
    for _ in range(170):
        x, y = rng.integers(0, size, 2)
        ln = rng.integers(1, 7)
        col = SIGNAL[rng.integers(0, len(SIGNAL))]
        a = int(rng.choice([140, 200, 255]))
        for k in range(ln):
            img[y, (x + k) % size] = [*col, a]
    return soft(img)


def scan_layer(size=128):
    img = np.zeros((size, size, 4), np.uint8)
    for y in range(12):
        a = np.sin(np.pi * (y + 0.5) / 12) ** 2 * 0.3
        img[y, :, :3] = SIGNAL[0]
        img[y, :, 3] = int(a * 255)
    img[5, ::3, 3] = 150
    return soft(img)


def glitch_atlas(size=128, seed=43):
    """The act's own art, corrupted."""
    rng = np.random.default_rng(seed)
    ground = np.asarray(Image.open(os.path.join(ASSETS, "environment", "background-1.png")).convert("RGB"))
    atlas = ground[200:200 + size, 300:300 + size].astype(float).copy()
    # Paste some enemies in, whole, so bits of them show up torn.
    sprites = sorted(glob.glob(os.path.join(ASSETS, "enemies", "*.png")))
    for path in rng.choice(sprites, size=min(10, len(sprites)), replace=False):
        spr = np.asarray(Image.open(path).convert("RGBA")).astype(float)
        h, w = spr.shape[:2]
        if h >= size or w >= size:
            continue
        x, y = rng.integers(0, size - w), rng.integers(0, size - h)
        a = spr[..., 3:4] / 255
        atlas[y:y + h, x:x + w] = atlas[y:y + h, x:x + w] * (1 - a) + spr[..., :3] * a
    # Posterize hard and push toward the signal colours.
    atlas = np.round(atlas / 64) * 64
    lum = atlas.mean(-1, keepdims=True) / 255
    tint = np.array(SIGNAL[0], float)
    atlas = atlas * 0.55 + tint * lum * 0.6
    # Channel shift: red and blue slide apart.
    atlas[..., 0] = np.roll(atlas[..., 0], 3, axis=1)
    atlas[..., 2] = np.roll(atlas[..., 2], -3, axis=1)
    # Tear rows: runs of rows slid sideways.
    y = 0
    while y < size:
        run = int(rng.integers(1, 7))
        if rng.random() < 0.6:
            atlas[y:y + run] = np.roll(atlas[y:y + run], int(rng.integers(-24, 24)), axis=1)
        y += run
    # Pixel-sorted rows and stripes of solid signal colour.
    for _ in range(22):
        y = int(rng.integers(0, size))
        x0 = int(rng.integers(0, size - 16))
        x1 = x0 + int(rng.integers(8, size - x0))
        row = atlas[y, x0:x1]
        atlas[y, x0:x1] = row[np.argsort(row.sum(-1))]
    for _ in range(14):
        y = int(rng.integers(0, size))
        h = int(rng.integers(1, 3))
        atlas[y:y + h] = np.array(SIGNAL[rng.integers(0, len(SIGNAL))], float) * rng.uniform(0.6, 1.0)
    # Blocks inverted.
    for _ in range(8):
        x, y = rng.integers(0, size - 16, 2)
        w, h = rng.integers(4, 24), rng.integers(2, 10)
        atlas[y:y + h, x:x + w] = 255 - atlas[y:y + h, x:x + w]
    return soft(opaque(np.clip(atlas, 0, 255)))


def build():
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(body()).save(os.path.join(OUT, "tide-body-1.png"))
    Image.fromarray(static_layer()).save(os.path.join(OUT, "tide-layer-1a.png"))
    Image.fromarray(scan_layer()).save(os.path.join(OUT, "tide-layer-1b.png"))
    Image.fromarray(glitch_atlas()).save(os.path.join(OUT, "tide-glitch-1.png"))


if __name__ == "__main__":
    build()
    print("built tide art")
