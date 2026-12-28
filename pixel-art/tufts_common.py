"""Little things lying at the foot of an act's walls, drawn pixel by pixel:
shared by the junkyard's and the robot act's tufts_hd.py (the meadow's grass and
the ocean's seagrass are drawn with their own). Import it with the pixel-art
folder on the path:
    sys.path.insert(0, os.path.join(HERE, ".."))

A piece is a W x H RGBA array, whatever is on it rooted along its bottom row
(scripts/braid/braid_block.gd). The act's grade, colour mixing and shadow
colour are imported by name, so they are the calling act's own.
"""
import os
import numpy as np
from PIL import Image

from cast_shadows import SHADE
from decals_hd import mix
from grade import grade
from palette import hex_rgb

W, H = 16, 12


def blank():
    return np.zeros((H, W, 4), np.uint8)


def put(img, x, y, colour, alpha=1.0):
    x, y = int(round(x)), int(round(y))
    if 0 <= x < W and 0 <= y < H:
        img[y, x, :3] = np.clip(np.round(grade(np.array([colour], float))[0]), 0, 255)
        img[y, x, 3] = int(alpha * 255)


def put_shade(img, x, y, alpha):
    """A bit of its shadow on the ground, where nothing's drawn."""
    x, y = int(round(x)), int(round(y))
    if 0 <= x < W and 0 <= y < H and img[y, x, 3] == 0:
        img[y, x] = (*hex_rgb(SHADE), int(alpha * 255))


def lump(img, x0, w, h, ramp, rng, rough=0.12):
    """A stone or a heap `w` px wide and `h` high, its middle at x0, lit from
    the top left, its shaded foot on the ground."""
    for y in range(h):
        for x in range(w):
            u = (x + 0.5) / w * 2 - 1
            v = (y + 0.5) / h                       # 0 at its foot, 1 at its top
            edge = 1 - abs(u) ** 2.4
            if v > edge + rng.uniform(-rough, rough):
                continue
            light = 0.52 - 0.3 * u + 0.42 * (v - 0.5) + 0.1 * rng.standard_normal()
            put(img, x0 - w / 2 + x + 0.5, H - 1 - y, mix(ramp, np.clip(light, 0, 1)))
    # (its shade on the ground, down and right of it)
    for k in range(2):
        put_shade(img, x0 + w / 2 + k, H - 1, 0.42 - 0.16 * k)


def save(pieces, folder):
    """The act's (`folder`: its art's) tuft-1.png, `pieces` side by side, and a
    preview of it on the act's ground."""
    sheet = np.concatenate(pieces, 1)
    out, previews = os.path.join(folder, "out", "environment"), os.path.join(folder, "previews")
    os.makedirs(out, exist_ok=True)
    Image.fromarray(sheet, "RGBA").save(os.path.join(out, "tuft-1.png"))
    os.makedirs(previews, exist_ok=True)
    ground = Image.open(os.path.join(folder, "..", "..", "assets", os.path.basename(folder), "environment",
                                     "background-1.png"))
    back = ground.convert("RGBA").crop((300, 200, 300 + sheet.shape[1] + 8, 200 + H + 10))
    back.alpha_composite(Image.fromarray(sheet, "RGBA"), (4, 5))
    back.resize((back.width * 8, back.height * 8), Image.NEAREST).save(os.path.join(previews, "hd_tufts.png"))
    print("drew tuft-1")
