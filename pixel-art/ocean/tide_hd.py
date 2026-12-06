"""The ocean tide: a wave breaking along the lane (scripts/braid/tide_looks/wave_look.gd).

  tide-body-1.png    512x512 seamless rough open water: dark swell, chop,
                     white caps and glints (the tide covers the calm, clear
                     sea of the act's ground with it)
  tide-layer-1a.png  256x256 seamless see-through foam marbling, and
  tide-layer-1b.png  128x128 seamless glints: the game slides both slowly
                     across the body, so the water churns
  tide-front-1a..h   64x72 crest, 8 looping frames: laid along the front as a
                     ribbon (top row behind it, bottom row ahead): the wave's
                     face rising out of the water, its white foaming lip, then
                     broken foam washing out ahead
  tide-smoke-1a..c   spray mist puffs (28, 20, 14 px) rising off the crest

Everything goes through the act's grade (grade.py).

python3 tide_hd.py  -> out/environment/tide-*.png
"""
import os
import sys
import numpy as np
from PIL import Image

from grade import grade_image
from palette import RAMPS, hex_rgb

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from tide_common import SS, periodic_noise, sample, ramp, lit, down, opaque  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
FRAMES = 8
## The crest's lip lies on this row of the 72-row front ribbon (WaveLook's
## CREST_BACK: the ribbon runs this far behind the front edge).
LIP_ROW = 34


def C(h):
    return hex_rgb(h)


WATER = RAMPS["water"]
TEAL = RAMPS["teal"]
FOAM = RAMPS["stone"][-1]          # sea foam
FOAM_SHADE = RAMPS["stone"][2]
# The open sea's surface, by light: trough to lit slope.
SEA = [(0.0, C(RAMPS["ink"][1])), (0.3, C(WATER[0])), (0.6, C(WATER[1])),
       (0.82, C(TEAL[1])), (1.0, C(TEAL[2]))]


def body(size=512, seed=4):
    rng = np.random.default_rng(seed)
    swell = periodic_noise((size, size), 2.4, rng, low_cut=2.0)
    chop = periodic_noise((size, size), 1.5, rng, low_cut=8.0)
    fine = periodic_noise((size, size), 0.8, rng, low_cut=40.0)
    height = swell * 1.0 + chop * 0.3 + fine * 0.04
    shade = lit(height, 9.0)
    t = np.clip(0.3 + (shade - 1.0) * 0.5 + swell * 0.1 + fine * 0.03, 0.03, 0.9)
    rgb = ramp(t, SEA)
    # White caps: where the chop peaks on the swell's crests.
    cap = np.clip((chop * 0.7 + swell * 0.6 + fine * 0.25 - 0.78) * 4.0, 0, 1)[..., None]
    foam = np.array(C(FOAM), float) * (0.82 + 0.18 * np.clip(shade, 0.6, 1.4)[..., None] / 1.4)
    rgb = rgb * (1 - cap * 0.8) + foam * cap * 0.8
    # Glints: the steepest lit facets catch the light.
    glint = np.clip((shade - 1.45) * 5.0, 0, 1)[..., None]
    rgb = rgb * (1 - glint * 0.8) + np.array(C(TEAL[2]), float) * glint * 0.8
    rgb = np.clip(rgb + rng.normal(0, 1.5, rgb.shape), 0, 255)
    return grade_image(opaque(rgb))


def foam_layer(size=256, seed=8):
    """Thin white veins of foam (where noise crosses zero), see-through."""
    rng = np.random.default_rng(seed)
    n = periodic_noise((size, size), 1.6, rng, low_cut=3.0)
    m = periodic_noise((size, size), 1.0, rng, low_cut=12.0)
    vein = np.clip(1 - np.abs(n + m * 0.25) / 0.05, 0, 1)
    patchy = np.clip(m * 1.5 + 0.4, 0, 1)
    a = vein * patchy
    a = np.where(a > 0.5, 0.75, np.where(a > 0.2, 0.35, 0.0))
    img = np.zeros((size, size, 4), np.uint8)
    img[..., :3] = C(FOAM)
    img[..., 3] = (a * 255).astype(np.uint8)
    return grade_image(img)


def glint_layer(size=128, seed=9, count=60):
    rng = np.random.default_rng(seed)
    img = np.zeros((size, size, 4), np.uint8)
    for _ in range(count):
        x, y = rng.integers(0, size, 2)
        img[y, x] = [*C(FOAM), 255]
        if rng.random() < 0.4:
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                img[(y + dy) % size, (x + dx) % size] = [*C(TEAL[2]), 140]
    return grade_image(img)


def crest_frames(w=64, h=72, seed=12):
    """Across the ribbon (row 0 behind the front, the last row ahead):
    white water churning behind the crest, thinning out toward the back;
    the lip, a thick roll of white foam on the front edge (LIP_ROW); the
    wave's glassy face dropping away ahead of it, light where it thins
    under the lip, dark at its foot; a line of foam at the foot and a thin
    sheet of water sliding out ahead."""
    rng = np.random.default_rng(seed)
    W, H = w * SS, h * SS
    # Noise fields mixed round a circle, so the frames loop.
    line_a = periodic_noise((8, W), 1.3, rng, low_cut=1.0)[0]
    line_b = periodic_noise((8, W), 1.3, rng, low_cut=1.0)[0]
    foam_a = periodic_noise((H, W), 1.0, rng, low_cut=5.0)
    foam_b = periodic_noise((H, W), 1.0, rng, low_cut=5.0)
    lace_a = periodic_noise((H, W), 1.4, rng, low_cut=3.0)
    lace_b = periodic_noise((H, W), 1.4, rng, low_cut=3.0)
    streak = periodic_noise((H, W), 1.4, rng, low_cut=3.0)
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    foam_rgb = np.array(C(FOAM), float)
    shade_rgb = np.array(C(FOAM_SHADE), float)
    FACE = [(0.0, C(TEAL[2])), (0.35, C(TEAL[1])), (0.75, C(TEAL[0])), (1.0, C(WATER[0]))]
    frames = []
    for i in range(FRAMES):
        ph = 2 * np.pi * i / FRAMES
        roll = W * i / FRAMES / 4          # the foam drifts along the crest
        cs, sn = np.cos(ph), np.sin(ph)
        line = line_a * cs + line_b * sn
        lip = (LIP_ROW + line * 5.0) * SS  # where the lip sits, per column
        d = (yy - lip[None, :]) / SS       # px from the lip (- behind it)
        foam = sample(foam_a, yy, xx + roll) * cs + sample(foam_b, yy, xx + roll) * sn
        lace = sample(lace_a, yy, xx + roll * 0.5) * cs + sample(lace_b, yy, xx + roll * 0.5) * sn
        bump = lit(foam, 16.0)
        lit_foam = foam_rgb * np.clip(0.78 + 0.22 * bump, 0.68, 1.0)[..., None]
        rgb = np.zeros((H, W, 3))
        alpha = np.zeros((H, W))
        # White water behind: churned foam, breaking up toward the back.
        back = np.clip(-d / 30.0, 0, 1)
        ww = (d < 0) & ((foam > -0.45 + back * 1.1) | (np.abs(lace) < 0.1 * (1 - back)))
        rgb = np.where(ww[..., None], lit_foam * (0.92 + 0.08 * (1 - back))[..., None], rgb)
        alpha = np.where(ww, 1.0 - back * 0.45, alpha)
        # The lip: a thick roll of foam, shaded on its forward side as it
        # curls over the face.
        half = 6.0 + 1.5 * foam
        inside = np.abs(d) < half
        curl = np.clip(d / half, 0, 1)[..., None] ** 1.6
        lip_c = lit_foam * (1 - curl * 0.75) + shade_rgb * curl * 0.75
        rgb = np.where(inside[..., None], lip_c, rgb)
        alpha = np.where(inside, 1.0, alpha)
        # The face: glassy water dropping away ahead, streaked downward.
        face_d = np.clip((d - half) / 18.0, 0, 1)
        on_face = (d >= half) & (face_d < 1.0)
        face_c = ramp(face_d, FACE)
        st = np.clip((sample(streak, yy, xx * 0.25) - 0.45) * 3.0, 0, 1) * (1 - face_d)
        face_c = face_c * (1 - st[..., None] * 0.5) + np.array(C(TEAL[2]), float) * st[..., None] * 0.5
        rgb = np.where(on_face[..., None], face_c, rgb)
        alpha = np.where(on_face, 0.95, alpha)
        # A line of foam at its foot, then a lace of it and a thin sheet of
        # water sliding out ahead.
        foot = d - half - 18.0
        foot_foam = (foot >= -2.0) & (foot < 3.0 + 2.0 * foam) & (foam > -0.4)
        ahead = np.clip(foot / 14.0, 0, 1)
        lace_on = (foot >= 0) & (np.abs(lace) < 0.08 * (1.1 - ahead))
        sheet = (foot >= 0) & ~lace_on & ~foot_foam
        rgb = np.where((foot_foam | lace_on)[..., None], foam_rgb * 0.96, rgb)
        alpha = np.where(foot_foam, 1.0, np.where(lace_on, 0.85 * (1 - ahead * 0.5), alpha))
        rgb = np.where(sheet[..., None], np.array(C(TEAL[1]), float), rgb)
        alpha = np.where(sheet, 0.3 * (1 - ahead), alpha)
        rgba = np.concatenate([rgb, alpha[..., None]], -1)
        out = down(rgba)
        # A few alpha steps: pixel art, not a blur.
        a = out[..., 3].astype(float) / 255
        out[..., 3] = (np.round(a * 6) / 6 * 255).astype(np.uint8)
        frames.append(grade_image(out))
    return frames


def mist(size, seed):
    rng = np.random.default_rng(seed)
    S = size * SS
    yy, xx = np.mgrid[0:S, 0:S].astype(float)
    c = (S - 1) / 2
    n = periodic_noise((S, S), 1.4, rng, low_cut=1.5)
    dens = np.zeros((S, S))
    for _ in range(3):
        ang = rng.uniform(0, 2 * np.pi)
        off = rng.uniform(0.0, 0.2) * S
        rad = rng.uniform(0.26, 0.36) * S
        r = np.hypot(xx - c - np.cos(ang) * off, yy - c - np.sin(ang) * off) / rad + n * 0.25
        dens = np.maximum(dens, np.clip(1 - r, 0, 1) ** 0.7)
    light = 0.5 + 0.5 * np.clip(((c - xx) + (c - yy)) / S, -1, 1)
    rgb = np.array(C(TEAL[2]), float) * (1 - light[..., None]) + np.array(C(FOAM), float) * light[..., None]
    rgba = np.concatenate([rgb, np.clip(dens * 1.1, 0, 0.85)[..., None]], -1)
    out = down(rgba)
    a = out[..., 3].astype(float) / 255
    out[..., 3] = (np.round(a * 5) / 5 * 255).astype(np.uint8)
    return grade_image(out)


def build():
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(body()).save(os.path.join(OUT, "tide-body-1.png"))
    Image.fromarray(foam_layer()).save(os.path.join(OUT, "tide-layer-1a.png"))
    Image.fromarray(glint_layer()).save(os.path.join(OUT, "tide-layer-1b.png"))
    for i, f in enumerate(crest_frames()):
        Image.fromarray(f).save(os.path.join(OUT, "tide-front-1%s.png" % "abcdefgh"[i]))
    for letter, size, seed in (("a", 28, 3), ("b", 20, 5), ("c", 14, 7)):
        Image.fromarray(mist(size, seed)).save(os.path.join(OUT, "tide-smoke-1%s.png" % letter))


if __name__ == "__main__":
    build()
    print("built tide art")
