"""The Crusher's trail: pools of acid it leaves behind (scripts/bosses/crusher_fire.gd),
in the same toxic green as the junkyard's ooze tide (tide_hd.py).

  acid-pool-1a..1c, 2a..2c, 3a..3c  24x16  three puddle shapes, three frames
                                     each of the surface shimmering (looped
                                     in the game); glossy, a thin meniscus
                                     at the edge, no halo (the game draws
                                     the stain under it)
  acid-stain-1, -2, -3              24x16  what's left once a pool dries: the
                                     ground etched dark, pitted, a pale crust
                                     round the rim

The game also bubbles them with the tide's tide-bubble-1a..f and lets the odd
wisp of tide-smoke-1c rise off them.

python3 acid_hd.py [--install] -> out/boss/acid-*.png, previews/hd_acid.png
"""
import os
import shutil
import sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from tide_common import SS, periodic_noise, ramp, down  # noqa: E402
from tide_hd import SLUDGE, STAIN, soft, steps  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "boss")
PREV = os.path.join(HERE, "previews")
ASSETS = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "junkyard", "boss"))
W, H = 24, 16
FRAMES = 3
CRUST = (150, 160, 96)


def shape(seed):
    """The puddle's outline at supersampled size: a squashed blob with a
    wobbly edge and a droplet or two splashed off it. Returns (inside 0..1
    soft distance in from the edge in px, mask)."""
    rng = np.random.default_rng(seed)
    S = (H * SS, W * SS)
    yy, xx = np.mgrid[0:S[0], 0:S[1]].astype(float) / SS
    cx, cy = W / 2 + rng.uniform(-0.8, 0.8), H / 2 + rng.uniform(-0.5, 0.5)
    rx, ry = rng.uniform(8.0, 9.6), rng.uniform(4.8, 5.8)
    ang = np.arctan2(yy - cy, xx - cx)
    wob = 1.0 + 0.13 * np.sin(ang * 3 + rng.uniform(0, 6)) + 0.08 * np.sin(ang * 5 + rng.uniform(0, 6))
    q = np.hypot((xx - cx) / rx, (yy - cy) / ry) / wob
    # Distance in from the edge, roughly, in pixels.
    depth = (1.0 - q) * min(rx, ry)
    for _ in range(rng.integers(1, 3)):
        a = rng.uniform(0, 2 * np.pi)
        dx, dy = np.cos(a) * rx * 1.15, np.sin(a) * ry * 1.2
        r = rng.uniform(1.0, 1.7)
        d = (r - np.hypot(xx - cx - dx, yy - cy - dy))
        depth = np.maximum(depth, d)
    return depth


def pool(seed, frame):
    depth = shape(seed)
    rng = np.random.default_rng(seed + 100)
    S = depth.shape
    inside = depth > 0
    # Surface: a meniscus rounding the edge, then slow ripples that move
    # from frame to frame (the noise field slides a little each frame).
    ripple_field = periodic_noise((S[0] * 2, S[1] * 2), 2.6, rng, low_cut=4.0)
    oy, ox = frame * 3 * SS // 2, frame * 5 * SS // 2
    ripple = np.roll(np.roll(ripple_field, oy, 0), ox, 1)[:S[0], :S[1]]
    height = np.clip(depth / 1.2, 0, 1) ** 0.5 * 0.5 + ripple * 0.3
    gy, gx = np.gradient(height * SS)
    shade = 1.0 - (gx + gy) * 0.55
    t = np.clip(0.46 + (shade - 1.0) * 0.6 + ripple * 0.16, 0.05, 0.86)
    rgb = ramp(t, SLUDGE)
    # Crisp pale reflections on the lit side of the swell; a soft glow.
    refl = inside & (shade > 1.32) & (depth > 0.9)
    rgb[refl] = rgb[refl] * 0.25 + np.array(SLUDGE[-1][1], float) * 0.75
    glow = inside & (shade > 1.15) & ~refl
    rgb[glow] = rgb[glow] * 0.6 + np.array(SLUDGE[-2][1], float) * 0.4
    # Dark meniscus right at the edge.
    rim = inside & (depth < 0.45)
    rgb[rim] *= 0.78
    rgba = np.zeros(S + (4,))
    rgba[inside, :3] = rgb[inside]
    rgba[inside, 3] = 1.0
    # (No halo: the game draws the pool's stain under it, so pools laid
    # over each other run together into one streak.)
    return soft(steps(down(rgba), 6))


def stain(seed):
    depth = shape(seed) + 0.6
    rng = np.random.default_rng(seed + 200)
    S = depth.shape
    inside = depth > 0
    pits = periodic_noise(S, 1.2, rng, low_cut=2.0)
    blot = periodic_noise(S, 2.4, rng, low_cut=4.0)
    rgb = np.broadcast_to(np.array(STAIN, float), S + (3,)).copy()
    rgb *= (0.85 + 0.35 * blot)[..., None]
    deep = inside & (pits > 0.55)
    rgb[deep] *= 0.55
    # A pale dried crust round the rim, broken.
    crust = inside & (depth < 0.9) & (blot > -0.15)
    rgb[crust] = rgb[crust] * 0.4 + np.array(CRUST, float) * 0.6
    rgba = np.zeros(S + (4,))
    rgba[inside, :3] = rgb[inside]
    rgba[inside, 3] = np.clip(0.55 + 0.25 * blot[inside], 0.35, 0.8)
    return soft(steps(down(rgba), 6))


def build():
    os.makedirs(OUT, exist_ok=True)
    names = {}
    for s in range(3):
        for f in range(FRAMES):
            names["acid-pool-%d%s" % (s + 1, "abc"[f])] = pool(31 + s * 7, f)
        names["acid-stain-%d" % (s + 1)] = stain(31 + s * 7)
    for name, img in names.items():
        Image.fromarray(img).save(os.path.join(OUT, name + ".png"))
    # Preview: each shape's frames and stain on the junkyard ground, x6.
    ground = Image.open(os.path.join(HERE, "..", "..", "assets", "junkyard", "environment",
                                     "background-1.png")).convert("RGBA")
    cols = FRAMES + 1
    sheet = ground.crop((200, 200, 200 + cols * (W + 4) + 4, 200 + 3 * (H + 4) + 4)).copy()
    for s in range(3):
        for f in range(cols):
            name = "acid-pool-%d%s" % (s + 1, "abc"[f]) if f < FRAMES else "acid-stain-%d" % (s + 1)
            sheet.alpha_composite(Image.fromarray(names[name]), (4 + f * (W + 4), 4 + s * (H + 4)))
    # And a trail: pools every 12 px, as the game lays them.
    trail = ground.crop((400, 400, 400 + 160, 400 + 40)).copy()
    for i in range(11):
        trail.alpha_composite(Image.fromarray(names["acid-stain-%d" % (i % 3 + 1)]), (8 + i * 12, 12))
    for i in range(11):
        img = Image.fromarray(names["acid-pool-%d%s" % (i % 3 + 1, "abc"[i % FRAMES])])
        if i % 2:
            img = img.transpose(Image.FLIP_LEFT_RIGHT)
        trail.alpha_composite(img, (8 + i * 12, 12))
    out = Image.new("RGBA", (max(sheet.width, trail.width), sheet.height + trail.height + 4), (0, 0, 0, 255))
    out.alpha_composite(sheet, (0, 0))
    out.alpha_composite(trail, (0, sheet.height + 4))
    out.resize((out.width * 6, out.height * 6), Image.NEAREST).save(os.path.join(PREV, "hd_acid.png"))
    print("drew", len(names), "acid pictures")
    if "--install" in sys.argv:
        for name in names:
            shutil.copyfile(os.path.join(OUT, name + ".png"), os.path.join(ASSETS, name + ".png"))
        print("installed into", ASSETS)


if __name__ == "__main__":
    build()
