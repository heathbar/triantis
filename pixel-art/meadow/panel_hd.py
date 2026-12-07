"""The menus' panel (board) background, to go with the granite slab buttons
(buttons_hd.py): a dark carved stone tablet. A raised, chiselled border
band lit from the top left, a slightly sunken, darker field inside (cream
text reads on it; the lighter slab buttons stand out on it). Plain stone.

Saved as a nine-patch for scripts/ui/stone_panel_style.gd:
  PAD texels round the body for the drop shadow (and the rim),
  CORNER texels at each corner drawn once,
  the middle TILE texels repeat seamlessly both ways (TILE_FIT).
Two pictures, at x5 (UI units per texel):
  panel.png       the tablet
  panel-rim.png   a white rim round it alone, tinted in Godot (a player's or
                  squad's colour round a character select card, the cursor
                  round a modifier tile)
and the same again as panel-small(-rim).png: SMALL_CORNER corners and a
narrower band, for strips too short for the big corners (a controls hint).

python3 panel_hd.py [--install] -> out/ui/panel/, previews/panel_mock.png
                                   (--install: assets/ui/panel/)
"""
import os, shutil, sys
import numpy as np
from scipy import ndimage
from PIL import Image

import pixr
from palette import RAMPS, INK, hex_rgb
from misc_hd import lin, render

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "ui", "panel")
PREV = os.path.join(HERE, "previews")
INSTALL_DIR = os.path.join(HERE, "..", "..", "assets", "ui", "panel")
G, SG, E, S, Y, RO = (RAMPS[k] for k in ("grass", "sage", "earth", "stone", "sun", "rose"))

PAD = 3          # shadow / rim room round the body
CORNER = 18      # fixed texels at each corner
TILE = 48        # repeating middle, both ways
BORDER = 6       # the raised band's width
SMALL_CORNER = 8 # the small tablet's corners and band
SMALL_BORDER = 3
UI = 5


def main():
    out, rim_img = tablet(CORNER, BORDER, 71)
    small, small_rim = tablet(SMALL_CORNER, SMALL_BORDER, 72)
    os.makedirs(OUT, exist_ok=True)
    pics = (("panel", out), ("panel-rim", rim_img), ("panel-small", small), ("panel-small-rim", small_rim))
    for name, im in pics:
        pixr.save(im, os.path.join(OUT, name + "-1x.png"))
        pixr.save(np.repeat(np.repeat(im, UI, 0), UI, 1), os.path.join(OUT, name + ".png"))
    mock(out, rim_img)
    if "--install" in sys.argv:
        os.makedirs(INSTALL_DIR, exist_ok=True)
        for name, _ in pics:
            shutil.copy(os.path.join(OUT, name + ".png"), os.path.join(INSTALL_DIR, name + ".png"))
        print("installed into", os.path.normpath(INSTALL_DIR))
    print("drew panels")


def tablet(CORNER, BORDER, seed):
    """The tablet with CORNER-texel corners and a BORDER-texel band:
    (picture, rim) at 1 texel per pixel."""
    rng = np.random.default_rng(seed)
    size = 2 * (PAD + CORNER) + TILE
    y, x = np.mgrid[0:size, 0:size]
    # Indices into periodic fields: continuous across every seam both ways.
    ry = np.mod(y - (PAD + CORNER), TILE)
    rx = np.mod(x - (PAD + CORNER), TILE)

    def periodic(sigma):
        n = ndimage.gaussian_filter(rng.standard_normal((TILE, TILE)), sigma, mode="wrap")
        return ((n - n.mean()) / (n.std() + 1e-9))[ry, rx]

    def white():
        return rng.standard_normal((TILE, TILE))[ry, rx]

    body = size - 2 * PAD
    by, bx = y - PAD, x - PAD
    inside = (bx >= 0) & (bx < body) & (by >= 0) & (by < body)
    # Chamfered corners.
    cut = np.minimum(bx, body - 1 - bx) + np.minimum(by, body - 1 - by)
    mask = inside & (cut >= 3)
    d = ndimage.distance_transform_edt(np.pad(mask, 1))[1:-1, 1:-1]
    # Distance from the edge measured straight (so the band runs parallel
    # to the edges and tiles), chamfer aside.
    straight = np.minimum.reduce([bx, body - 1 - bx, by, body - 1 - by]).astype(float)
    corner_zone = ((bx < CORNER) | (bx >= body - CORNER)) & ((by < CORNER) | (by >= body - CORNER))
    edge_d = np.where(corner_zone, np.minimum(d - 0.5, straight), straight)

    speck = white()
    grain = periodic(0.55)
    blot = periodic(3.0)
    # Height: chamfer up to the band, flat band, a chiselled step down into
    # the field, the field gently uneven.
    band = np.clip(edge_d / min(2.2, BORDER * 0.6), 0, 1) ** 0.6 * 1.5 - 0.15 * np.clip((edge_d - 2.5) / 3, 0, 1)
    step = np.clip((edge_d - BORDER) / 1.0, 0, 1)
    height = band - 0.55 * step + 0.05 * periodic(0.7) + 0.03 * speck
    groove = (edge_d >= BORDER) & (edge_d < BORDER + 1)
    height[groove] -= 0.25

    # Darker than the slab buttons (buttons_hd.py) so they stand out.
    field = (lin(S[1]) * 0.55 + lin(E[0]) * 0.25 + lin(SG[0]) * 0.2) * 0.78 * 0.28
    rim = (lin(S[1]) * 0.8 + lin(E[2]) * 0.2) * 0.36
    albedo = np.where((edge_d < BORDER)[..., None], rim, field)
    albedo = albedo * (0.95 + 0.04 * blot + 0.05 * grain)[..., None]
    dark = (grain > 1.4) & (speck > 0.3)
    albedo[dark] *= 0.7
    light = (grain < -1.9) & (speck > 1.2)
    albedo[light] = albedo[light] * 0.5 + lin(S[2]) * 0.5
    albedo *= (1 + 0.035 * speck)[..., None]
    albedo[groove] *= 0.6

    # Plain stone: no moss, lichen or crack (the user had them taken off).

    img = render(np.where(mask, height, -1.0), albedo, wrap=False, bump=1.8, ambient=0.3,
                 exposure=1.05, shadow_len=2, shine=0.1, alpha=np.where(mask, 255, 0).astype(np.uint8))
    img[~mask] = 0
    out = np.zeros_like(img)
    sh = np.zeros_like(mask)
    sh[3:, 2:] = mask[:-3, :-2]
    sh &= ~mask
    out[sh, :3] = hex_rgb(INK)
    out[sh, 3] = 120
    out[mask] = img[mask]

    rim_img = np.zeros_like(img)
    r1 = ndimage.binary_dilation(mask) & ~mask
    r2 = ndimage.binary_dilation(mask, iterations=2) & ~mask & ~r1
    rim_img[r2] = (255, 255, 255, 110)
    rim_img[r1] = (255, 255, 255, 255)
    # The inner edge of the band too, so the colour reads as a frame.
    inner = mask & (edge_d < 1.0)
    rim_img[inner] = (255, 255, 255, 200)
    return out, rim_img


def stretch(img, w, h):
    """What Godot draws at a body size (whole tiles)."""
    c = PAD + CORNER
    def axis(a, n, ax):
        first, mid, last = np.split(a, [c, c + TILE], axis=ax)
        k = max(1, round((n - 2 * CORNER) / TILE))
        return np.concatenate([first] + [mid] * k + [last], ax)
    return axis(axis(img, h, 0), w, 1)


def mock(panel, rim):
    grass = np.array(Image.open(os.path.join(HERE, "..", "..", "assets", "meadow", "environment",
                                             "background-1.png")).convert("RGBA"))
    canvas = grass[300:300 + 240, 500:500 + 440].copy()
    def over(src, x0, y0, tint=(1, 1, 1)):
        h, w = src.shape[:2]
        a = src[..., 3:4] / 255.0
        reg = canvas[y0:y0 + h, x0:x0 + w, :3]
        canvas[y0:y0 + h, x0:x0 + w, :3] = (src[..., :3] * np.array(tint) * a + reg * (1 - a)).astype(np.uint8)
    p = stretch(panel, 260, 220)
    over(p, 6, 6)
    slab = np.array(Image.open(os.path.join(HERE, "out", "ui", "slab", "tall-normal.png")).convert("RGBA"))
    from buttons_hd import tiled
    for i in range(3):
        over(tiled(slab, 140), 6 + PAD + 60, 6 + PAD + 50 + i * 40)
    c = stretch(panel, 120, 220)
    over(c, 290, 6)
    over(stretch(rim, 120, 220), 290, 6, (0.3, 0.6, 1.0))
    os.makedirs(PREV, exist_ok=True)
    Image.fromarray(np.repeat(np.repeat(canvas, 3, 0), 3, 1)).save(os.path.join(PREV, "panel_mock.png"))


if __name__ == "__main__":
    main()
