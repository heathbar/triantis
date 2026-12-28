"""The junkyard's Grenadier (scripts/enemyai/grenadier.gd): a battered old
toaster that hops along on its bottom and pops a slice of burning toast up
out of its slot and flings it.

Out (out/enemies/, installed into assets/junkyard/enemies/ by build.py):
  grenadier-1a..d       hopping along (sat down, leaning into the hop, at the
                        top, coming down nose up)
  grenadier-throw-1     the wind-up: a charred, glowing slice popped up
  grenadier-shell-1a..d the slice in flight, a quarter turn per frame
All frames of the toaster share one canvas, its bottom on the bottom row
when sat down, facing right (the game mirrors it to face left).

Modelled with pixr, outlined by ../grenadier_common.py, then given the same
treatment and grade as the junkyard's other enemies (harmonize: actor_upgrade
defaults). The toast is drawn pixel by pixel (too small to model).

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
from grenadier_common import ell, cap, box, cyl, blend, tube, bezier

OUT = os.path.join(HERE, "out", "enemies")
PREVIEW = os.path.join(HERE, "previews", "grenadier.png")

W, H = 24, 20
SHELL = 11
# (No `halo` or `close`: the toast's glowing edges aren't stray specks.)
ACTOR = {"grime": 0.09, "texture": 0.09, "halo": False, "close": False}
SMALL = {"spec": 0.3, "volume": 0.22, "parts": 0.15, "relief": 0.3, "texture": 0.04, "halo": False, "close": False}

MATS = {
    "chrome": Material(["#201e24", "#3c3a42", "#625e64", "#8c8682", "#b8b0a4", "#dcd4c2"], ks=0.9, shin=36),
    "enamel": Material(["#2e0e10", "#5c1a1c", "#8c2c26", "#b84634", "#d87050"], ks=0.4, shin=24),
    "rust": Material(["#3a160e", "#6b2c1e", "#9a4524", "#c66e30"]),
    "dark": Material(["#100c0e", "#1e1619", "#33262b", "#4a3c40"]),
    "steel": Material(["#1e1c22", "#3b3b46", "#57565e", "#7a7678", "#a19c96"], ks=0.6, shin=24),
}
TOAST_HEX = {
    "crust": ["#2a140a", "#5a3014", "#8a5424", "#b47a3a"],
    "crumb": ["#7a5428", "#b08048", "#d8ac6a", "#f0d49a"],
    "char": ["#140c08", "#2a1a10", "#46301e"],
    "ember": ["#8a2a10", "#d05a1c", "#f8a038", "#fff0a8"],
}
BODY_C = np.array([0.0, 6.4, 0.0])   # sat on the ground, no legs
BODY_HALF = (7.6, 6.2, 5.0)


BAND = -0.6   # the enamel panel's top, below the body's middle


def body_paint(pl, pw, n):
    """Chrome over a red enamel panel (chipped, rust showing through where
    it's worn), rust freckles on the chrome. The chrome reflects the world:
    bright sky on top and the upper sides, a dark horizon band across the
    middle, the brown ground below it."""
    y = pl[:, 1] - BODY_C[1]
    band = y < BAND
    wear = fbm(pl * 0.7, 3, 21)
    chips = band & (wear > 0.66)
    freckle = ~band & (fbm(pl * 1.3, 2, 5) > 0.66)
    names = np.where(chips | freckle, "rust", np.where(band, "enamel", "chrome"))
    yr = y / BODY_HALF[1]
    side = 1.22 - 0.5 * np.exp(-((yr - 0.15) / 0.3) ** 2)   # the horizon band
    side = np.where(yr < -0.05, 0.75, side)
    refl = np.where(n[:, 1] > 0.6, 1.25, side)
    light = np.where(band | chips | freckle, 1.0, refl)
    seam = np.abs(y - BAND) < 0.4
    # Soot round the slots (years of burnt toast).
    soot = np.clip((y - BODY_HALF[1] + 2.2) / 2.2, 0, 1) * (0.5 + 0.5 * fbm(pl * 1.6, 2, 13))
    light = np.where(seam, 0.4, light) * (0.94 + 0.12 * fbm(pl * 2.0, 2, 8)) * (1 - 0.45 * soot)
    return names, light


def toaster(pose):
    """pose: bob (body up off the ground, px), tilt (degrees, + leans
    forward: nose down), toast (how far up the slice has popped, px;
    0 = none)."""
    s = Scene(dict(MATS))
    bob = pose["bob"]
    up = np.array([0.0, bob, 0.0])
    c = BODY_C + up
    hull = box(c, BODY_HALF, round_=1.7)
    top_y = c[1] + BODY_HALF[1]
    slots = [box(c + np.array([0.0, BODY_HALF[1], z]), (5.4, 2.4, 1.0)) for z in (-2.1, 2.1)]

    def body(p):
        d = hull(p)
        for sl in slots:
            d = np.maximum(d, -sl(p))
        return d

    def paint(pl, pw, n):
        names, light = body_paint(pl - up, pw, n)
        # Slot insides: dark.
        inside = (pl[:, 1] < top_y - 0.25) & (pl[:, 1] > top_y - 3.0) & \
                 (np.abs(pl[:, 0] - c[0]) < 5.3) & (np.abs(np.abs(pl[:, 2] - c[2]) - 2.1) < 1.15)
        names = np.where(inside, "dark", names)
        light = np.where(inside, 0.3, light)
        return names, light
    s.add(Shape(body, "chrome", paint=paint, bump=lambda p: fbm(p * 0.6, 2, 3) * 0.25, bump_k=0.6, obj=0))

    # The lever (right end) in its slot, and the browning dial on the front.
    s.add(Shape(box(c + np.array([BODY_HALF[0] + 0.1, 0.6, 0.0]), (0.4, 3.0, 0.5)), "dark", obj=1))
    s.add(Shape(box(c + np.array([BODY_HALF[0] + 0.7, 1.6 - (2.2 if pose["toast"] == 0 else 0.0), 0.0]),
                    (1.0, 0.7, 1.3), round_=0.3), "dark", obj=2))
    s.add(Shape(cyl(c + np.array([4.2, -3.6, BODY_HALF[2] + 0.2]), 1.35, 0.55, rot(pitch=90), round_=0.3),
                "chrome", obj=3))
    s.add(Shape(box(c + np.array([4.2, -3.0, BODY_HALF[2] + 0.8]), (0.25, 0.75, 0.2)), "dark", obj=4))

    if pose["tilt"]:
        # Rock the whole toaster about the middle of its bottom edge.
        pivot = np.array([0.0, c[1] - BODY_HALF[1], 0.0])
        a = math.radians(-pose["tilt"])
        R = np.array([[math.cos(a), -math.sin(a), 0.0], [math.sin(a), math.cos(a), 0.0], [0.0, 0.0, 1.0]])
        for sh in s.shapes:
            sh.at, sh.R = pivot, R
            sh.sdf = (lambda f: lambda q: f(q + pivot))(sh.sdf)
            if sh.paint:
                sh.paint = (lambda f: lambda pl, pw, n: f(pl + pivot, pw, n))(sh.paint)
            if sh.bump:
                sh.bump = (lambda f: lambda q: f(q + pivot))(sh.bump)
    return s


def toast_pixels(n=SHELL):
    """A slice of toast face on, drawn pixel by pixel: a bread-slice shape
    (square with a domed top), a brown crust round a golden middle with
    scorch marks, glowing red-hot along its edges. Ungraded."""
    from grade import from_oklab
    labs = {k: gc.ramp_lab(v) for k, v in TOAST_HEX.items()}

    def col(name, f):
        L = labs[name]
        f = float(np.clip(f, 0, 1)) * (len(L) - 1)
        i = int(min(np.floor(f), len(L) - 2))
        t = f - i
        return np.clip(np.round(from_oklab((L[i] * (1 - t) + L[i + 1] * t)[None])[0]), 0, 255)
    img = np.zeros((n, n, 4), np.uint8)
    cx = (n - 1) / 2
    shape = np.zeros((n, n), bool)
    for y in range(n):
        for x in range(n):
            dx = x - cx
            # Bottom: a square 8 wide; top: two shoulders domed over it.
            body = abs(dx) <= 3.6 and 3 <= y <= n - 2
            dome = (dx + 1.6) ** 2 / 3.0 ** 2 + (y - 3.6) ** 2 / 2.4 ** 2 <= 1 or \
                   (dx - 1.6) ** 2 / 3.0 ** 2 + (y - 3.6) ** 2 / 2.4 ** 2 <= 1
            shape[y, x] = body or dome
    pad = np.pad(shape, 1)
    edge = shape & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
    pad2 = np.pad(shape & ~edge, 1)
    rim = shape & ~edge & ~(pad2[:-2, 1:-1] & pad2[2:, 1:-1] & pad2[1:-1, :-2] & pad2[1:-1, 2:])
    rng = np.random.default_rng(7)
    # Browned toward one corner (not spots: spots made a face).
    for y in range(n):
        for x in range(n):
            if not shape[y, x]:
                continue
            lit = 0.55 - 0.05 * (x - cx) - 0.04 * (y - 5) + 0.15 * rng.random()
            if edge[y, x]:
                img[y, x, :3] = col("crust", lit * 0.5)
                if (x + 2 * y) % 3 == 0:
                    img[y, x, :3] = col("ember", 0.3 + 0.25 * rng.random())
            elif rim[y, x]:
                img[y, x, :3] = col("crust", lit + 0.2)
            else:
                burn = np.clip((x + y - n * 0.9) / (n * 0.6), 0, 1)
                img[y, x, :3] = col("crumb", lit + 0.2 - 0.75 * burn)
            img[y, x, 3] = 255
    return img


def render(scene, center, pose, w=W, h=H):
    buf = scene.render(w, h, center=center, ss=4, steps=160)
    img = gc.source_pixels(scene, buf, inner=0.55)
    if pose["toast"]:
        # The slice stands in the near slot, its bottom hidden inside.
        top_y = BODY_C[1] + BODY_HALF[1] + pose["bob"]
        lip = np.array([0.4, top_y, 2.1])
        tx, ty = gc.project(pixr, lip + np.array([0.0, pose["toast"], 0.0]), center, w, h)
        _, cut = gc.project(pixr, lip, center, w, h)
        t = toast_pixels()
        t[int(round(cut - (ty - t.shape[0] / 2))):] = 0
        gc.stamp(img, t, tx, ty)
    return img


POSES = {
    "a": dict(bob=0.0, tilt=0.0, toast=0),
    "b": dict(bob=1.4, tilt=5.0, toast=0),
    "c": dict(bob=3.0, tilt=0.0, toast=0),
    "d": dict(bob=1.4, tilt=-4.0, toast=0),
    "throw": dict(bob=0.0, tilt=0.0, toast=6.0),
}


def build():
    with gc.side_view(pixr, 40):
        _build()


def _build():
    center, size = pixr.fit_center(toaster(POSES["a"]), W, H, margin=0, anchor="bottom")
    raw = {k: render(toaster(p), center, p) for k, p in POSES.items()}
    fin = {k: gc.finish(v, ACTOR) for k, v in raw.items()}
    for k in "abcd":
        gc.save(fin[k], os.path.join(OUT, "grenadier-1%s.png" % k))
    gc.save(fin["throw"], os.path.join(OUT, "grenadier-throw-1.png"))
    shell = gc.finish(toast_pixels(), SMALL)
    shells = gc.tumble(shell)
    for k, f in zip("abcd", shells):
        gc.save(f, os.path.join(OUT, "grenadier-shell-1%s.png" % k))
    others = [os.path.join(gc.ASSETS, "junkyard", "enemies", n) for n in
              ("grunt-1a.png", "shooter-1a.png", "bomber-1a.png", "runner-1a.png")]
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    gc.preview("junkyard", [("walk a-d, throw", [fin[k] for k in ("a", "b", "c", "d", "throw")] + shells[:1]),
                            ("raw", [raw[k] for k in ("a", "b", "c", "d", "throw")])],
               PREVIEW, scale=6, ink=(30, 22, 25), others=others)
    print("junkyard grenadier ->", OUT, "size", size)


if __name__ == "__main__":
    build()
