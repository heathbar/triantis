"""The ocean's Grenadier (scripts/enemyai/grenadier.gd): a coral-red octopus
that creeps along on its arms, then curls one arm high over its head round a
purple sea urchin and lobs it.

Out (out/enemies/, installed into assets/ocean/enemies/ by build.py):
  grenadier-1a..d       creeping (arms stepping in two alternating sets)
  grenadier-throw-1     the wind-up: one arm up, the urchin over its head
  grenadier-shell-1a..d the urchin in flight, a quarter turn per frame
All frames of the octopus share one canvas, arms on the bottom row, facing
right (the game mirrors it to face left).

Modelled with pixr, outlined by ../grenadier_common.py, then given the same
treatment and grade as the ocean's other creatures (harmonize.WET).

python3 grenadier_hd.py  -> out/enemies/grenadier-*.png + previews/grenadier.png
"""
import math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))

import pixr
from pixr import Scene, Shape, Material, fbm, rot
import grenadier_common as gc
from grenadier_common import ell, cap, blend, tube, bezier

OUT = os.path.join(HERE, "out", "enemies")
PREVIEW = os.path.join(HERE, "previews", "grenadier.png")

W, H = 28, 33
SHELL = 13
# (No `halo`: the pale tips of the urchin's spines aren't stray specks.)
WET = {"spec": 0.9, "halo": False}
SMALL = {"spec": 0.3, "volume": 0.22, "parts": 0.15, "relief": 0.3, "texture": 0.04, "halo": False}

MATS_HEX = {
    "urchin": ["#120a20", "#2a1a44", "#4c3474", "#7a5aa8", "#b496d8"],
    "spine": ["#3a2a5c", "#6a52a0", "#a68cd4", "#e2d4f6"],
}
MATS = {
    "skin": Material(["#3a0e16", "#6a1c24", "#a0302e", "#d0503a", "#ec7a50", "#f6a87a"], ks=0.35, shin=24),
    "under": Material(["#6a3438", "#a8605a", "#dc9a84", "#f2c8a8", "#fae6d2"]),
    "eye": Material(["#5a4a1c", "#a8902e", "#e8d06a", "#f8ecb0"], ks=0.6, shin=30),
    "pupil": Material(["#06080c", "#10141c", "#202634"]),
    "urchin": Material(["#120a20", "#2a1a44", "#4c3474", "#7a5aa8", "#b496d8"], ks=0.4, shin=20),
    "spine": Material(["#2a1a44", "#5a4286", "#9a7cc6", "#d6c4ee"]),
}
CATCHLIGHT = "#f4f6ee"
EYE, URCHIN = 20, 30


def skin_paint(pl, pw, n):
    """Skin mottled with darker spots; paler underneath (the suckers' side)."""
    spots = fbm(pw * 0.9, 2, 5)
    under = n[:, 1] < -0.35
    return np.where(under, "under", "skin"), 0.86 + 0.32 * spots


def arm(base, contact, tip_dir, lift=0.0, z=0.0, r0=1.6):
    """One arm from the body (`base`) down to the ground at `contact` (x),
    its last part curling up and outward (`tip_dir` +-1)."""
    bx, by, bz = base
    gy = 0.8 + lift
    pts = list(bezier((bx, by, bz), (bx + (contact - bx) * 0.2, gy + 2.0, z), (contact, gy, z), 5))
    pts += [(contact + tip_dir * 1.8, gy + 0.3, z), (contact + tip_dir * 2.8, gy + 1.6, z)]
    radii = np.linspace(r0, 0.8, len(pts))
    return tube(pts, radii, 0.7)


def octopus(pose):
    """pose: bob (body up, px), step (0 or 1: which set of arms is lifted),
    arm ("walk" or "up"), squash (mantle squash, 0-1)."""
    s = Scene(dict(MATS))
    bob, sq = pose["bob"], pose["squash"]
    up = np.array([0.0, bob, 0.0])
    # The mantle: a big bulb leaning back, over a rounder head with the eyes.
    mantle = ell(np.array([-1.6, 15.0 - sq, -0.2]) + up, (5.4, 6.6 - sq, 4.8), rot(roll=28))
    head = ell(np.array([1.6, 9.2, 0.0]) + up, (4.6, 3.8, 4.2))
    s.add(Shape(blend([mantle, head], 2.4), "skin", paint=skin_paint,
                bump=lambda p: fbm(p * 1.1, 3, 9) * 0.35, bump_k=0.8, obj=0))
    # Eyes: yellow with a dark slit, under a bump of brow.
    for z, o in ((3.4, EYE), (-3.2, EYE + 1)):
        ec = np.array([3.2, 10.4, z]) + up
        def eye_paint(pl, pw, n, ec=ec):
            slit = np.abs(pw[:, 1] - ec[1]) < 0.42
            return np.where(slit, "pupil", "eye"), None
        s.add(Shape(ell(ec, (1.35, 1.2, 0.9)), "eye", paint=eye_paint, obj=o))
        s.add(Shape(ell(ec + np.array([-0.3, 1.0, -0.2]), (1.6, 0.8, 1.0)), "skin", obj=o + 2))

    # Arms: near and far sets; one set lifts while the other is planted.
    step = pose["step"]
    near = [((3.6, 6.4, 2.6), 9.0, 1), ((1.0, 6.0, 3.0), 3.4, 1), ((-1.6, 6.4, 2.4), -5.6, -1)]
    far = [((3.0, 6.4, -2.4), 7.0, 1), ((-0.4, 6.0, -2.8), -1.0, -1), ((-2.4, 6.6, -2.0), -8.0, -1)]
    arms = []
    for i, (b, cx, d) in enumerate(near + far):
        if pose["arm"] == "up" and i == 1:
            continue  # This one holds the urchin up.
        lifted = (i % 2) == step
        shift = (0.9 if lifted else -0.4) * d
        b = np.array(b) + up
        arms.append((arm(b, cx + shift, d, lift=1.2 if lifted else 0.0, z=b[2] * 1.15), 10 + i))
    for fn, o in arms:
        s.add(Shape(fn, "skin", paint=skin_paint, obj=o))

    if pose["arm"] == "up":
        urchin_c = up + np.array(URCHIN_CENTRE)
        pts = list(bezier(np.array([2.4, 7.0, 3.2]) + up, np.array([7.4, 14.0, 4.2]) + up,
                          urchin_c + np.array([1.8, -2.4, 0.4]), 6))
        pts += [urchin_c + np.array([2.6, 0.2, 0.6]), urchin_c + np.array([1.4, 2.4, 1.0])]
        s.add(Shape(tube(pts, np.linspace(2.1, 1.1, len(pts)), 0.8), "skin", paint=skin_paint, obj=16))
    return s


URCHIN_CENTRE = (3.6, 26.2, 3.0)   # where the raised arm holds it (before bob)


def urchin_pixels(n=SHELL):
    """A sea urchin drawn pixel by pixel (spines are thinner than the
    renderer can hold): a dark purple ball, lit from the top left, with
    sixteen spines radiating out, pale at their tips. Ungraded."""
    from grade import to_oklab, from_oklab
    img = np.zeros((n, n, 4), np.uint8)
    c = (n - 1) / 2
    body = gc.ramp_lab(MATS_HEX["urchin"])
    spine = gc.ramp_lab(MATS_HEX["spine"])

    def col(L, f):
        f = np.clip(f, 0, 1) * (len(L) - 1)
        i = int(min(np.floor(f), len(L) - 2))
        t = f - i
        return np.clip(np.round(from_oklab((L[i] * (1 - t) + L[i + 1] * t)[None])[0]), 0, 255)
    # Spines first (the ball covers their roots): 16 directions, long and short.
    for k in range(16):
        ang = k * math.pi / 8 + 0.2
        length = 5.4 if k % 2 == 0 else 4.4
        for step in np.arange(2.2, length, 0.35):
            x, y = int(round(c + math.cos(ang) * step)), int(round(c + math.sin(ang) * step))
            if 0 <= x < n and 0 <= y < n:
                lit = 0.35 + 0.55 * (step - 2.2) / (length - 2.2) + 0.15 * (-math.cos(ang - 0.8))
                img[y, x, :3] = col(spine, lit)
                img[y, x, 3] = 255
    for y in range(n):
        for x in range(n):
            dx, dy = x - c, y - c
            r = math.hypot(dx, dy)
            if r <= 2.7:
                nz = math.sqrt(max(0.0, 1 - (r / 2.9) ** 2))
                lit = 0.25 + 0.6 * max(0.0, (-dx * 0.6 - dy * 0.6) / 2.9 + nz * 0.5) * 0.9
                knob = 0.12 if (x + y) % 2 == 0 and r < 2.2 else 0.0   # the tubercles
                img[y, x, :3] = col(body, lit + knob)
                img[y, x, 3] = 255
                if r > 2.2:
                    img[y, x, :3] = (img[y, x, :3] * 0.55).astype(np.uint8)
    return img


def render(scene, center, pose, w=W, h=H):
    buf = scene.render(w, h, center=center, ss=4, steps=160)
    img = gc.source_pixels(scene, buf, inner=0.5)
    gc.highlight(img, buf, EYE, CATCHLIGHT)
    if pose["arm"] == "up":
        at = np.array(URCHIN_CENTRE) + np.array([0.0, pose["bob"], 0.0])
        x, y = gc.project(pixr, at, center, w, h)
        gc.stamp(img, urchin_pixels(), x, y)
    return img


POSES = {
    "a": dict(bob=0.0, step=0, squash=0.0, arm="walk"),
    "b": dict(bob=0.8, step=0, squash=0.3, arm="walk"),
    "c": dict(bob=0.0, step=1, squash=0.0, arm="walk"),
    "d": dict(bob=0.8, step=1, squash=0.3, arm="walk"),
    "throw": dict(bob=0.4, step=0, squash=-0.4, arm="up"),
}


def build():
    with gc.side_view(pixr, 22):
        _build()


def _build():
    center, size = pixr.fit_center(octopus(POSES["a"]), W, H, margin=0, anchor="bottom")
    raw = {k: render(octopus(p), center, p) for k, p in POSES.items()}
    fin = {k: gc.finish(v, WET) for k, v in raw.items()}
    for k in "abcd":
        gc.save(fin[k], os.path.join(OUT, "grenadier-1%s.png" % k))
    gc.save(fin["throw"], os.path.join(OUT, "grenadier-throw-1.png"))
    shell = gc.finish(urchin_pixels(), SMALL)
    shells = gc.tumble(shell)
    for k, f in zip("abcd", shells):
        gc.save(f, os.path.join(OUT, "grenadier-shell-1%s.png" % k))
    others = [os.path.join(gc.ASSETS, "ocean", "enemies", n) for n in
              ("shooter-1.png", "grunt-1a.png", "bomber-1.png", "brute-1a.png")]
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    gc.preview("ocean", [("walk a-d, throw", [fin[k] for k in ("a", "b", "c", "d", "throw")] + shells[:1]),
                         ("raw", [raw[k] for k in ("a", "b", "c", "d", "throw")])],
               PREVIEW, scale=6, ink=(15, 23, 38), others=others)
    print("ocean grenadier ->", OUT, "size", size)


if __name__ == "__main__":
    build()
