"""The junkyard tide: toxic green ooze oozing along the lane
(scripts/braid/tide_looks/ooze_look.gd).

  tide-body-1.png    512x512 seamless sludge: glossy, lumpy, oily film,
                     the odd bit of junk half sunk in it
  tide-layer-1a.png  128x128 seamless see-through bubbles (the game pulses
                     it, so they swell and sink), and
  tide-layer-1b.png  256x256 seamless lighter swirls the game slides slowly
  tide-front-1a..h   48x40 lip, 8 looping frames: laid along the front as a
                     ribbon (top row behind it, bottom row ahead): the sludge
                     swelling into a glossy bulging lip on the edge, its
                     dark meniscus, then drips and a corroded stain ahead
  tide-bubble-1a..f  12x12 a bubble swelling and popping (frames)
  tide-smoke-1a..c   toxic vapour puffs (26, 20, 14 px)

The ooze glows, so it goes through the act's grade gently (grade.py's
grade() with soft strengths), like the meadow's fire.

python3 tide_hd.py  -> out/environment/tide-*.png
"""
import os
import sys
import numpy as np
from PIL import Image

from grade import grade

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from tide_common import SS, periodic_noise, sample, ramp, lit, down, opaque  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
FRAMES = 8
## The lip's crest lies on this row of the front ribbon (OozeLook's LIP_BACK).
LIP_ROW = 22

SLUDGE = [(0.0, (16, 30, 12)), (0.25, (34, 70, 16)), (0.5, (70, 140, 20)),
          (0.72, (122, 200, 32)), (0.88, (156, 222, 72)), (1.0, (214, 246, 150))]
STAIN = (40, 44, 22)


def soft(img):
    """The act's grade, gently: the ooze glows, so it keeps its colour."""
    out = img.copy()
    out[..., :3] = np.clip(np.round(grade(img[..., :3].astype(float), hue_pull=0.1,
                                          chroma_scale=1.0, chroma_knee=0.2, tone=0.15)), 0, 255)
    return out


def steps(img, n=6):
    a = img[..., 3].astype(float) / 255
    img[..., 3] = (np.round(a * n) / n * 255).astype(np.uint8)
    return img


def body(size=512, seed=21):
    """Smooth, heavy liquid: broad swells lit from the top left, dark where
    it pools, crisp pale reflections on the lit swells (liquid, not turf:
    no fine grain), an oily film in bands, junk half sunk in it."""
    rng = np.random.default_rng(seed)
    blobs = periodic_noise((size, size), 3.0, rng, low_cut=3.0)
    lumps = periodic_noise((size, size), 2.0, rng, low_cut=10.0)
    film = periodic_noise((size, size), 2.2, rng, low_cut=4.0)
    sheen = periodic_noise((size, size), 2.4, rng, low_cut=6.0)
    height = blobs + lumps * 0.025
    shade = lit(height, 22.0)
    t = np.clip(0.34 + (shade - 1.0) * 0.5 + blobs * 0.22, 0.04, 0.8)
    rgb = ramp(t, SLUDGE)
    # Reflections: crisp pale patches on the lit swells, broken up.
    refl = (shade > 1.42) & (sheen > 0.15)
    soft_refl = (shade > 1.3) & ~refl & (sheen > 0.0)
    rgb[refl] = rgb[refl] * 0.25 + np.array(SLUDGE[-1][1], float) * 0.75
    rgb[soft_refl] = rgb[soft_refl] * 0.6 + np.array(SLUDGE[-2][1], float) * 0.4
    # An oily film: thin-film colours in bands across it.
    band = np.clip(1 - np.abs(film - 0.25) / 0.1, 0, 1) ** 0.7
    hue = (film * 9.0) % 1.0
    oil = ramp(hue, [(0.0, (150, 70, 160)), (0.33, (60, 110, 170)), (0.66, (200, 170, 60)),
                     (1.0, (150, 70, 160))])
    rgb = rgb * (1 - band[..., None] * 0.3) + oil * band[..., None] * 0.3
    # Junk half sunk in it: dull rusty and steel bits, each with a dark rim.
    yy, xx = np.mgrid[0:size, 0:size]
    for _ in range(14):
        cx, cy = rng.uniform(0, size, 2)
        rx, ry = rng.uniform(3, 7), rng.uniform(2, 4)
        col = np.array([(120, 80, 50), (110, 110, 118), (140, 60, 40)][rng.integers(0, 3)], float)
        dx = (xx - cx + size / 2) % size - size / 2
        dy = (yy - cy + size / 2) % size - size / 2
        r = (dx / rx) ** 2 + (dy / ry) ** 2
        rim = (r < 1.6) & (r >= 1.0)
        top = r < 1.0
        lightness = 1.15 - 0.35 * (dy / ry + dx / rx + 2) / 4
        rgb[top] = col * lightness[top][:, None]
        rgb[rim] = rgb[rim] * 0.45
    rgb = np.clip(rgb + rng.normal(0, 0.8, rgb.shape), 0, 255)
    return soft(opaque(rgb))


def bubbles_layer(size=128, seed=22, count=28):
    rng = np.random.default_rng(seed)
    S = size * SS
    rgba = np.zeros((S, S, 4))
    yy, xx = np.mgrid[0:S, 0:S].astype(float)
    for _ in range(count):
        cx, cy = rng.uniform(0, S, 2)
        r = rng.uniform(1.2, 3.5) * SS
        dx = (xx - cx + S / 2) % S - S / 2
        dy = (yy - cy + S / 2) % S - S / 2
        q = np.hypot(dx, dy) / r
        dome = q < 1.0
        light = np.clip(1 - np.hypot(dx + r * 0.4, dy + r * 0.4) / r, 0, 1)
        col = ramp(0.6 + 0.4 * light, SLUDGE)
        edge = (q > 0.75) & dome
        col[edge] = col[edge] * 0.6
        rgba[dome, :3] = col[dome]
        rgba[dome, 3] = 1.0
    return soft(steps(down(rgba)))


def swirl_layer(size=256, seed=23):
    rng = np.random.default_rng(seed)
    n = periodic_noise((size, size), 1.7, rng, low_cut=3.0)
    m = periodic_noise((size, size), 1.0, rng, low_cut=10.0)
    vein = np.clip(1 - np.abs(n + m * 0.2) / 0.03, 0, 1) * np.clip(m + 0.6, 0, 1)
    img = np.zeros((size, size, 4), np.uint8)
    img[..., :3] = SLUDGE[4][1]
    img[..., 3] = (np.where(vein > 0.45, 0.45, 0) * 255).astype(np.uint8)
    return soft(img)


def lip_frames(w=48, h=40, seed=24):
    """Across the ribbon (row 0 behind the front, the last row ahead)."""
    rng = np.random.default_rng(seed)
    W, H = w * SS, h * SS
    line_a = periodic_noise((8, W), 1.6, rng, low_cut=1.0)[0]
    line_b = periodic_noise((8, W), 1.6, rng, low_cut=1.0)[0]
    tex_a = periodic_noise((H, W), 1.3, rng, low_cut=4.0)
    tex_b = periodic_noise((H, W), 1.3, rng, low_cut=4.0)
    drip_a = periodic_noise((8, W), 0.6, rng, low_cut=6.0)[0]
    drip_b = periodic_noise((8, W), 0.6, rng, low_cut=6.0)[0]
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    frames = []
    for i in range(FRAMES):
        ph = 2 * np.pi * i / FRAMES
        cs, sn = np.cos(ph), np.sin(ph)
        line = line_a * cs + line_b * sn
        crest = (LIP_ROW + line * 3.5) * SS
        d = (yy - crest[None, :]) / SS          # px from the lip's crest
        tex = sample(tex_a, yy, xx) * cs + sample(tex_b, yy, xx) * sn
        # The ooze's surface height across the ribbon: flat sludge behind,
        # swelling into a rounded lip, falling off steeply at its edge.
        lip_half = 7.0 + 1.2 * tex
        hgt = np.where(d < 0, 0.6 + 0.4 * np.clip(1 + d / 14.0, 0, 1) ** 2,
                       np.sqrt(np.clip(1 - (d / lip_half) ** 2, 0, 1)))
        # Lit from behind-and-above: slopes rising toward the lip catch the
        # light, its forward slope falls into shade.
        slope = np.gradient(hgt, axis=0) * SS
        t = np.clip(0.36 + 0.25 * hgt - slope * 1.6 + tex * 0.04, 0.02, 1.0)
        rgb = ramp(t, SLUDGE)
        spec = ((d > -lip_half * 0.75) & (d < -lip_half * 0.2) & (tex > -0.2))[..., None]
        rgb = np.where(spec, rgb * 0.3 + np.array(SLUDGE[-1][1], float) * 0.7, rgb)
        on = (d < lip_half)
        # (Behind the lip it fades in, so the sludge flows into it.)
        alpha = np.where(on, np.clip((d + lip_half + 6.0) / 5.0, 0, 1), 0.0)
        # The meniscus: a dark line where the lip meets the ground.
        men = (d >= lip_half - 1.2) & (d < lip_half + 0.8)
        rgb = np.where(men[..., None], np.array(SLUDGE[0][1], float), rgb)
        alpha = np.where(men, 1.0, alpha)
        # Drips ahead: rounded runs that crept out of the lip (as long as
        # `dr` says, per column; smooth across, so they come out round).
        dr = drip_a * cs + drip_b * sn
        ahead = d - lip_half
        run = np.clip(dr * 9.0 - 1.0, 0, 6.0)
        blob = (ahead > 0) & (ahead < run[None, :])
        rgb = np.where(blob[..., None], ramp(0.55 + 0.3 * np.clip(1 - ahead / 4, 0, 1), SLUDGE), rgb)
        alpha = np.where(blob, 1.0, alpha)
        # A corroded stain on the ground ahead, fading out.
        stain = (ahead >= 0.8) & ~blob
        fade = np.clip(1 - (ahead - 0.8) / 10.0, 0, 1)
        rgb = np.where(stain[..., None], np.array(STAIN, float), rgb)
        alpha = np.where(stain, 0.5 * fade, alpha)
        out = down(np.concatenate([rgb, alpha[..., None]], -1))
        frames.append(soft(steps(out)))
    return frames


def bubble_frames(size=12, seed=25):
    """A bubble swelling (a..d), popping in a ring of droplets (e), the ring
    fading (f)."""
    S = size * SS
    yy, xx = np.mgrid[0:S, 0:S].astype(float)
    c = (S - 1) / 2
    frames = []
    for k, r in enumerate((1.5, 2.5, 3.5, 4.5)):
        R = r * SS
        q = np.hypot(xx - c, (yy - c) * 1.15) / R
        dome = q < 1.0
        light = np.clip(1 - np.hypot(xx - c + R * 0.4, yy - c + R * 0.4) / R, 0, 1)
        col = ramp(0.55 + 0.45 * light, SLUDGE)
        col[(q > 0.78) & dome] *= 0.65
        rgba = np.zeros((S, S, 4))
        rgba[dome, :3] = col[dome]
        rgba[dome, 3] = 1.0
        frames.append(soft(steps(down(rgba))))
    for k, (rad, a) in enumerate(((4.8, 1.0), (5.4, 0.5))):
        R = rad * SS
        q = np.hypot(xx - c, (yy - c) * 1.15) / R
        ring = (q > 0.8) & (q < 1.0)
        ang = np.arctan2(yy - c, xx - c)
        drops = ring & (np.cos(ang * 7.0) > (0.2 if k == 0 else 0.6))
        rgba = np.zeros((S, S, 4))
        rgba[drops, :3] = SLUDGE[3][1]
        rgba[drops, 3] = a
        frames.append(soft(steps(down(rgba))))
    return frames


def vapour(size, seed):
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
    rgb = ramp(0.45 + 0.4 * light, SLUDGE)
    out = down(np.concatenate([rgb, np.clip(dens, 0, 0.8)[..., None]], -1))
    return soft(steps(out, 5))


def build():
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(body()).save(os.path.join(OUT, "tide-body-1.png"))
    Image.fromarray(bubbles_layer()).save(os.path.join(OUT, "tide-layer-1a.png"))
    Image.fromarray(swirl_layer()).save(os.path.join(OUT, "tide-layer-1b.png"))
    for i, f in enumerate(lip_frames()):
        Image.fromarray(f).save(os.path.join(OUT, "tide-front-1%s.png" % "abcdefgh"[i]))
    for i, f in enumerate(bubble_frames()):
        Image.fromarray(f).save(os.path.join(OUT, "tide-bubble-1%s.png" % "abcdef"[i]))
    for letter, size, seed in (("a", 26, 3), ("b", 20, 5), ("c", 14, 7)):
        Image.fromarray(vapour(size, seed)).save(os.path.join(OUT, "tide-smoke-1%s.png" % letter))


if __name__ == "__main__":
    build()
    print("built tide art")
