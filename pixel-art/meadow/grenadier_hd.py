"""The meadow's Grenadier (scripts/enemyai/grenadier.gd): a red squirrel that
hops along on its hind legs hugging a pinecone, then sits up tall with the
pinecone held high over its head and lobs it.

Out (out/enemies/, installed into assets/meadow/enemies/ by build.py):
  grenadier-1a..d       hopping (a crouch, b push off, c in the air, d landing)
  grenadier-throw-1     the wind-up: sitting tall, pinecone over its head
  grenadier-shell-1a..d the pinecone in flight, a quarter turn per frame
All frames of the squirrel share one canvas, feet on the bottom row, facing
right (the game mirrors it to face left).

Modelled with pixr (signed-distance shapes, lit from the top left, seen
nearly side-on like the act's other animals), turned into outlined pixel
art by ../grenadier_common.py, then given the same treatment and grade as
the meadow's other furry enemies (harmonize.FUR).

python3 grenadier_hd.py  -> out/enemies/grenadier-*.png + previews/grenadier*.png
"""
import math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))

import pixr
from pixr import Scene, Shape, Material, sd_ellipsoid, sd_capsule, smin, fbm, rot
import grenadier_common as gc

OUT = os.path.join(HERE, "out", "enemies")
PREVIEW = os.path.join(HERE, "previews", "grenadier.png")

W, H = 25, 33
SHELL = 13
FUR = {"spec": 0.0}
SMALL = {"spec": 0.0, "volume": 0.22, "parts": 0.15, "relief": 0.3, "texture": 0.04}

MATS = {
    "fur": Material(["#1e0e08", "#42200f", "#6c3418", "#964c22", "#bc6a30", "#d89050"]),
    "cream": Material(["#4a3a2a", "#86704e", "#bba47a", "#ddcca2", "#efe4c6"]),
    "tuft": Material(["#140a06", "#30180c", "#552c16", "#7a4220"]),
    "eye": Material(["#08070a", "#141216", "#2a2628"], ks=0.6, shin=30),
    "cone": Material(["#24160c", "#4e321c", "#7e5a34", "#ae8656", "#d8b884"]),
}
CATCHLIGHT = "#f2eee0"
EYE, NOSE, CONE = 20, 21, 30


def ell(c, r, R=None):
    c = np.asarray(c, float)
    R = np.eye(3) if R is None else R
    return lambda p: sd_ellipsoid((p - c) @ R, r)


def cap(a, b, r):
    a, b = np.asarray(a, float), np.asarray(b, float)
    return lambda p: sd_capsule(p, a, b, r)


def blend(fns, k):
    def f(p):
        d = fns[0](p)
        for g in fns[1:]:
            d = smin(d, g(p), k)
        return d
    return f


def fur_bump(scale=0.9, amp=0.35, seed=3):
    return lambda p: fbm(p * scale, 3, seed) * amp


def squirrel(pose):
    """pose: lift (whole body up, px), lean (deg forward), leg ("down",
    "push", "tuck", "reach"), tail (deg of sway), arm ("hug" or "up")."""
    s = Scene(dict(MATS))
    lift, lean = pose["lift"], pose["lean"]
    up = np.array([0.0, lift, 0.0])
    Rl = rot(roll=-lean)

    def tilt(v, pivot=(0.0, 3.0, 0.0)):
        """A body point leaned forward round the hips, then lifted."""
        pv = np.asarray(pivot, float)
        return (np.asarray(v, float) - pv) @ Rl.T + pv + up

    # Body: a sitting pear, cream down the chest and belly.
    body = blend([ell(tilt((0.0, 6.0, 0.0)), (5.4, 5.3, 4.3)),
                  ell(tilt((1.4, 11.4, 0.2)), (3.9, 4.4, 3.4), rot(roll=lean - 10))], 2.0)

    def body_paint(pl, pw, n):
        chest = (n[:, 0] > 0.42) & (pw[:, 1] - lift > 3.5) & (pw[:, 1] - lift < 14.0)
        return np.where(chest, "cream", "fur"), None
    s.add(Shape(body, "fur", paint=body_paint, bump=fur_bump(), bump_k=0.8, obj=0))

    # Head: round, with a snout; cream cheek and chin.
    hc = tilt((3.0, 16.6, 0.3))
    sc = tilt((6.5, 15.7, 0.3))
    head = blend([ell(hc, (4.3, 3.9, 3.6)), ell(sc, (2.4, 2.1, 2.1))], 1.4)

    def head_paint(pl, pw, n):
        cheek = (pw[:, 1] < sc[1] - 0.6) & (pw[:, 0] > hc[0] - 0.5)
        return np.where(cheek, "cream", "fur"), None
    s.add(Shape(head, "fur", paint=head_paint, bump=fur_bump(1.1, 0.25), bump_k=0.6, obj=1))
    # Pointed ears with dark tufts (the far one a little behind).
    for z, o, dx in ((1.4, 2, 0.0), (-1.6, 3, -0.8)):
        ec = tilt((1.8 + dx, 20.6, z))
        Re = rot(roll=12)
        s.add(Shape(ell(ec, (1.3, 2.3, 0.8), Re), "fur", obj=o))
        s.add(Shape(ell(ec + np.array([-0.5, 2.1, 0.0]), (0.8, 1.6, 0.6), rot(roll=20)), "tuft", obj=o + 2))
    s.add(Shape(ell(tilt((4.8, 17.4, 3.0)), (1.25, 1.45, 0.9)), "eye", obj=EYE))
    s.add(Shape(ell(sc + np.array([2.3, 0.4, 0.3]), (0.7, 0.6, 0.7)), "eye", obj=NOSE))

    # Tail: a big bushy question mark behind, taller than the head.
    sway = math.radians(pose["tail"])
    pts = [(-3.8, 3.0, -1.0, 2.6), (-7.6, 6.0, -1.4, 3.4), (-9.4, 10.6, -1.6, 3.8),
           (-9.2, 15.6, -1.6, 3.9), (-7.4, 20.2, -1.4, 3.6), (-4.4, 23.0, -1.0, 3.0),
           (-1.8, 22.2, -0.6, 2.2)]
    blobs = []
    for i, (x, y, z, r) in enumerate(pts):
        k = i / (len(pts) - 1)
        dx, dy = x + 3.8, y - 3.0
        ang = sway * k
        xr = -3.8 + dx * math.cos(ang) - dy * math.sin(ang)
        yr = 3.0 + dx * math.sin(ang) + dy * math.cos(ang)
        r *= 0.9
        blobs.append(ell(np.array([xr, yr, z]) + up * 0.7, (r, r, r * 0.8)))

    def tail_paint(pl, pw, n):
        return None, 0.9 + 0.25 * fbm(pl * 1.3, 2, 11)
    s.add(Shape(blend(blobs, 2.2), "fur", paint=tail_paint, bump=fur_bump(1.4, 0.6, 7), bump_k=1.0, obj=4))

    # Hind legs: the near thigh and long foot; the far foot behind.
    leg = pose["leg"]
    foot = {"down": (2.0, 0.9), "push": (-1.0, 0.7), "tuck": (1.6, 2.4), "reach": (3.2, 1.2)}[leg]
    fy = foot[1] + (lift if leg in ("tuck", "reach") else 0.0)
    th = tilt((0.6, 4.4, 2.4), pivot=(0.0, 3.0, 0.0))
    s.add(Shape(ell(th, (3.3, 3.1, 1.8)), "fur", bump=fur_bump(), obj=6))
    s.add(Shape(ell((foot[0] + 1.0, fy, 2.4), (2.5, 0.9, 1.1)), "fur", obj=7))
    s.add(Shape(ell((foot[0] - 0.2, fy, -1.8), (2.3, 0.8, 1.0)), "tuft", obj=8))

    # Arms and the pinecone.
    if pose["arm"] == "hug":
        cone_c = tilt((7.0, 9.4, 3.0))
        s.add(Shape(cap(tilt((3.0, 12.4, 2.6)), cone_c + np.array([-0.6, 1.6, 1.6]), 1.05), "fur", obj=9))
        s.add(Shape(cap(tilt((3.0, 12.4, -1.6)), cone_c + np.array([1.2, 1.4, -1.6]), 0.95), "fur", obj=10))
        cone_R = rot(roll=-35)
    else:
        cone_c = up + np.array([2.2, 27.6, 2.4])
        s.add(Shape(cap(tilt((2.0, 12.8, 3.0)), cone_c + np.array([0.0, -3.0, 1.0]), 1.05), "fur", obj=9))
        s.add(Shape(cap(tilt((2.8, 12.4, -1.6)), tilt((4.8, 9.6, -0.4)), 0.9), "fur", obj=10))
        cone_R = rot(roll=12)
    s.add(cone_shape(cone_c, cone_R, 1.15))
    return s


def cone_shape(c, R, scale=1.0):
    """A pinecone: an egg of overlapping scales in offset rows."""
    c = np.asarray(c, float)
    radii = np.array([2.2, 3.3, 2.2]) * scale

    def sdf(p):
        return sd_ellipsoid((p - c) @ R, radii)

    def paint(pl, pw, n):
        q = (pw - c) @ R
        ang = np.arctan2(q[:, 2], q[:, 0])
        row = q[:, 1] * 1.25 / scale
        col = ang * 7 / (2 * math.pi) + 0.5 * np.floor(row)
        fr, fc = row - np.floor(row), col - np.floor(col)
        # Each scale lit at its lip, dark in the gaps between rows and scales.
        light = 0.45 + 0.8 * fr ** 1.5 - 0.4 * (np.abs(fc - 0.5) > 0.34) - 0.3 * (fr < 0.18)
        return None, light
    return Shape(sdf, "cone", paint=paint, obj=CONE)


def render(scene, center, w=W, h=H):
    buf = scene.render(w, h, center=center, ss=4, steps=160)
    img = gc.source_pixels(scene, buf, inner=0.5)
    gc.highlight(img, buf, EYE, CATCHLIGHT)
    return img


POSES = {
    "a": dict(lift=0.0, lean=8, leg="down", tail=0, arm="hug"),
    "b": dict(lift=1.0, lean=16, leg="push", tail=-5, arm="hug"),
    "c": dict(lift=3.0, lean=12, leg="tuck", tail=-11, arm="hug"),
    "d": dict(lift=1.0, lean=4, leg="reach", tail=-4, arm="hug"),
    "throw": dict(lift=0.0, lean=-6, leg="down", tail=7, arm="up"),
}


def build():
    with gc.side_view(pixr, 16):
        _build()


def _build():
    base = squirrel(POSES["a"])
    center, size = pixr.fit_center(base, W, H, margin=0, anchor="bottom")
    center = (center[0] - 0.5, center[1])
    raw = {k: render(squirrel(p), center) for k, p in POSES.items()}
    fin = {k: gc.finish(v, FUR) for k, v in raw.items()}
    for k in "abcd":
        gc.save(fin[k], os.path.join(OUT, "grenadier-1%s.png" % k))
    gc.save(fin["throw"], os.path.join(OUT, "grenadier-throw-1.png"))
    s = Scene(dict(MATS))
    s.add(cone_shape((0, 0, 0), rot(roll=30), 1.45))
    buf = s.render(SHELL, SHELL, center=(0.0, 0.0), ss=4, steps=120)
    shell = gc.finish(gc.source_pixels(s, buf, inner=0.5), SMALL)
    shells = gc.tumble(shell)
    for k, f in zip("abcd", shells):
        gc.save(f, os.path.join(OUT, "grenadier-shell-1%s.png" % k))
    others = [os.path.join(gc.ASSETS, "meadow", "enemies", n) for n in
              ("shooter-1a.png", "runner-1a.png", "sprayer-1a.png", "grunt-1a.png")]
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    gc.preview("meadow", [("walk a-d, throw", [fin[k] for k in ("a", "b", "c", "d", "throw")] + shells[:1]),
                          ("raw", [raw[k] for k in ("a", "b", "c", "d", "throw")])],
               PREVIEW, scale=6, ink=(26, 32, 25), others=others)
    print("meadow grenadier ->", OUT, "size", size)


if __name__ == "__main__":
    build()
