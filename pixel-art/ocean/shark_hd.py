"""The Lighthouse's sharks (scripts/bosses/lighthouse_sharks.gd): a slate-blue
reef shark with a pale belly. Most of the time only its dorsal fin shows,
cutting through the water; when it finds a player it leaps out, jaws wide,
and chomps.

Out (out/boss/, installed into assets/ocean/boss/ by build.py):
  shark-fin-side      the dorsal fin above the water, swimming right
  shark-fin-qdown     ... swimming right and down the screen (towards us)
  shark-fin-qup       ... swimming right and up the screen (away)
  shark-fin-edown     ... swimming straight down the screen (nearly end on)
  shark-fin-eup       ... swimming straight up the screen
  shark-leap-open     the whole shark in the air, facing right, jaws wide
  shark-leap-shut     the same, jaws snapped shut (the chomp)
The game mirrors them to face left. Fins are bottom-anchored (their foot is
the waterline); the leaping shark is centred on its canvas.

Modelled with pixr (signed distances), outlined by ../grenadier_common.py,
then given the ocean's creature treatment and grade (harmonize.WET), like
the act's other fish.

python3 shark_hd.py  -> out/boss/shark-*.png + previews/shark.png
"""
import math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))

import pixr
from pixr import Scene, Shape, Material, fbm, rot
import grenadier_common as gc
from grenadier_common import ell, blend, tube

OUT = os.path.join(HERE, "out", "boss")
PREVIEW = os.path.join(HERE, "previews", "shark.png")

LEAP_W, LEAP_H = 56, 32
FIN_W, FIN_H = 18, 19
## The fin alone is drawn bigger than the leaping shark's, so it can be
## spotted cutting through the busy sea floor.
FIN_ZOOM = 1.45
# (No `halo`: its teeth aren't stray specks.)
WET = {"spec": 0.9, "halo": False}
# The fin is out of the water, and the only warning: a darker line round it.
FIN_FX = {"spec": 0.8, "volume": 0.25, "parts": 0.15, "relief": 0.35, "halo": False, "water": 0.0,
          "rim": (0.62, 0.45), "rim_ink": 0.6}

MATS = {
    # Slate blue-grey back, lit aqua from above like the act's other fish.
    "skin": Material(["#0f1726", "#172238", "#203048", "#2c405c", "#3a5272", "#4e6a8a", "#6c88a6"],
                     ks=0.35, shin=26),
    # The pale belly (countershading).
    "belly": Material(["#3a4456", "#6a7888", "#a4b0ba", "#d2dade", "#eef2f0"], ks=0.3, shin=20),
    "mouth": Material(["#1a0610", "#3e0e1c", "#6a1a2a", "#9a3040", "#c25462"]),
    "gum": Material(["#5c1a2a", "#9a3646", "#d0646c", "#ec9a96"]),
    "eye": Material(["#06080c", "#0c1018", "#1a2230"], ks=0.9, shin=40),
}
TOOTH = ["#c8ccc4", "#eef2ea", "#fafcf6"]
CATCHLIGHT = "#e8f0ee"
EYE = 40


# --- shapes ----------------------------------------------------------------------

def sd_poly2(px, py, verts):
    """Signed distance to a 2D polygon (any shape, not self-crossing)."""
    v = [np.asarray(q, float) for q in verts]
    d = (px - v[0][0]) ** 2 + (py - v[0][1]) ** 2
    s = np.ones_like(px)
    for i in range(len(v)):
        a, b = v[i], v[i - 1]
        ex, ey = a[0] - b[0], a[1] - b[1]
        wx, wy = px - b[0], py - b[1]
        h = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey), 0, 1)
        bx, by = wx - ex * h, wy - ey * h
        d = np.minimum(d, bx * bx + by * by)
        c1 = py >= b[1]
        c2 = py < a[1]
        c3 = ex * wy > ey * wx
        flip = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
        s = np.where(flip, -s, s)
    return s * np.sqrt(d)


def fin(verts, z=0.0, half=0.8, round_=0.35, R=None):
    """A flat fin: polygon `verts` (x, y) extruded `half` either side of z,
    edges rounded; turned by R (local = p @ R) about the polygon's plane."""
    R = np.eye(3) if R is None else np.asarray(R, float)

    def f(p):
        q = p @ R
        d2 = sd_poly2(q[:, 0], q[:, 1], verts)
        wz = np.abs(q[:, 2] - z) - (half - round_)
        out = np.sqrt(np.maximum(d2, 0) ** 2 + np.maximum(wz, 0) ** 2)
        return out + np.minimum(np.maximum(d2, wz), 0) - round_
    return f


def spine_y(x):
    """The body's centre line (slightly nose-up, the tail dropping)."""
    return 0.9 * np.tanh((x - 2.0) / 14.0) - 0.004 * (x - 2.0) ** 2 + 0.6


# Along the body: (x, radius) from the tail stalk to the snout.
BODY = [(-22.0, 1.4), (-17.0, 2.5), (-11.0, 4.2), (-4.0, 5.8), (3.0, 6.5), (9.0, 6.2),
        (14.0, 5.3), (18.5, 4.0), (22.0, 2.5), (24.5, 1.1)]
Z_SQUASH = 1.22   # a little narrower than it is tall


def body_sdf(open_mouth):
    pts = [(x, float(spine_y(x)), 0.0) for x, _ in BODY]
    radii = [r for _, r in BODY]
    core = tube(pts, radii, 1.2)

    def f(p):
        q = p * np.array([1.0, 1.0, Z_SQUASH])
        d = core(q) / Z_SQUASH
        if open_mouth:
            # The gape: everything between the jaws, from the hinge forward.
            gap = sd_poly2(p[:, 0], p[:, 1], [(10.8, -2.0), (27.5, 0.6), (28.0, -18.0), (17.0, -18.0)])
            d = np.maximum(d, -gap)
        return d
    return f


def jaw_sdf(open_mouth):
    """The lower jaw: hinged under the eye, dropped wide open or shut."""
    hinge = np.array([11.6, -3.2, 0.0]) if open_mouth else np.array([12.8, -3.0, 0.0])
    if open_mouth:
        tip = hinge + np.array([8.0, -10.6, 0.0])
        mid = hinge + np.array([4.6, -5.2, 0.0])
    else:
        tip = np.array([21.6, -2.6, 0.0])
        mid = np.array([17.0, -3.6, 0.0])
    core = tube([hinge, mid, tip], [2.6, 2.1, 1.1], 0.9)
    return lambda p: core(p * np.array([1.0, 1.0, 1.3])) / 1.3


def skin_paint(pl, pw, n):
    """Countershaded: slate on the back and sides, a ragged pale belly; a
    little mottling, and five gill slits behind the eye."""
    x, y = pw[:, 0], pw[:, 1]
    mid = spine_y(x)
    wave = 0.9 * (fbm(pw * 0.45, 2, 3) - 0.5)
    belly = (y < mid - 1.0 + wave) & (n[:, 1] < 0.45)
    names = np.where(belly, "belly", "skin")
    light = 0.9 + 0.22 * fbm(pw * 0.8, 3, 7)
    for gx in (10.6, 9.3, 8.0, 6.7, 5.4):
        slit = (np.abs(x - gx + 0.25 * (y - mid)) < 0.38) & (y > mid - 3.4) & (y < mid + 2.2) & (n[:, 2] > 0.15)
        light = np.where(slit, light * 0.55, light)
    return names, light


def jaw_paint(pl, pw, n):
    """The lower jaw: pale underneath, pink gum along its top inside."""
    names = np.where(n[:, 1] > 0.55, "gum", "belly")
    return names, 0.95 + 0.1 * fbm(pw * 0.9, 2, 4)


TOP = float(spine_y(0.0)) + 5.0
DORSAL = [(7.0, TOP - 1.5), (-0.8, TOP + 5.0), (-5.0, TOP + 11.0), (-3.7, TOP + 6.8),
          (-4.0, TOP + 2.8), (-7.0, TOP - 1.5)]


def shark(open_mouth, tail=0.0):
    """The whole shark facing right. tail: the tail's swing (radians, about
    y: + towards us)."""
    s = Scene(dict(MATS))
    s.add(Shape(body_sdf(open_mouth), "skin", paint=skin_paint,
                bump=lambda p: fbm(p * 1.3, 2, 11) * 0.25, bump_k=0.6, obj=0))
    s.add(Shape(jaw_sdf(open_mouth), "belly", paint=jaw_paint, obj=1))
    if open_mouth:
        # The throat, deep red, seen between the jaws.
        s.add(Shape(ell((15.0, -4.6, 0.0), (6.0, 4.6, 3.2)), "mouth", obj=2))
    # Dorsal fin: tall, swept back, its trailing edge curved in.
    s.add(Shape(fin(DORSAL, half=0.9), "skin", paint=skin_paint, obj=3))
    # Second dorsal and anal fins, small, near the tail.
    s.add(Shape(fin([(-12.5, 1.6), (-15.5, 4.8), (-16.4, 4.4), (-16.0, 1.0)], half=0.55), "skin",
                paint=skin_paint, obj=4))
    s.add(Shape(fin([(-12.8, -2.6), (-15.8, -5.6), (-16.6, -5.0), (-16.2, -1.6)], half=0.55), "skin",
                paint=skin_paint, obj=5))
    # Pectoral fins: big, swept back and down, one each side.
    for z, o in ((3.4, 6), (-3.4, 7)):
        s.add(Shape(fin([(9.5, -2.2), (4.0, -3.0), (-3.2, -10.5), (-0.6, -10.0), (5.2, -5.6), (9.0, -4.4)],
                        z=z, half=0.6, R=rot(pitch=(-18 if z > 0 else 18))), "skin", paint=skin_paint, obj=o))
    # Pelvic fins, small.
    s.add(Shape(fin([(-7.0, -3.4), (-10.6, -6.6), (-11.4, -5.8), (-10.6, -3.0)], z=1.6, half=0.5), "skin",
                paint=skin_paint, obj=8))
    # The tail: a big upper lobe and a smaller lower one, swinging about
    # the stalk.
    R = rot(yaw=math.degrees(tail))
    sy = float(spine_y(-22.0))
    def tail_fn(p, R=R):
        q = (p - np.array([-21.0, 0.0, 0.0])) @ R + np.array([-21.0, 0.0, 0.0])
        return fin([(-19.5, sy + 1.4), (-24.0, sy + 5.0), (-30.4, sy + 11.6), (-29.0, sy + 7.0),
                    (-26.0, sy + 1.2), (-29.4, sy - 6.4), (-25.0, sy - 3.4), (-19.5, sy - 1.4)],
                   half=0.7)(q)
    s.add(Shape(tail_fn, "skin", paint=skin_paint, obj=9))
    # The eye: a small black bead.
    s.add(Shape(ell((17.4, float(spine_y(17.4)) + 1.3, 2.9), (0.9, 0.8, 0.6)), "eye", obj=EYE))
    return s


def dorsal(yaw):
    """Just the dorsal fin (and a sliver of back) above the waterline, the
    shark turned `yaw` degrees about the vertical (+: nose towards us)."""
    s = Scene(dict(MATS))
    R = rot(yaw=-yaw)
    # The waterline: just over the top of its back, so only the fin shows.
    water = TOP + 1.8
    fn = fin(DORSAL, half=0.9)

    def f(p):
        return np.maximum(fn(p @ R), -(p[:, 1] - water))   # nothing under the water
    s.add(Shape(f, "skin", paint=lambda pl, pw, n: skin_paint(pl @ R.T, pw @ R.T, n), obj=0))
    return s


# --- pixels -------------------------------------------------------------------------

def teeth(img, buf, open_mouth, center, w, h):
    """Rows of small white teeth along the jaws' edges, drawn pixel by pixel
    (they're thinner than the renderer can hold)."""
    def px(p):
        x, y = gc.project(pixr, p, center, w, h)
        return int(math.floor(x)), int(math.floor(y))

    if open_mouth:
        # Upper row: along the gape's top edge, pointing down.
        rows = [((12.0, -2.0), (26.2, 0.3), +1), ((13.0, -5.4), (19.4, -13.2), -1)]
    else:
        rows = [((15.0, -2.6), (22.6, -1.8), +1)]
    for (x0, y0), (x1, y1), down in rows:
        n = 14
        last = None
        for i in range(n + 1):
            t = i / n
            p = (x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, 2.0)
            x, y = px(p)
            if (x, y) == last:
                continue
            last = (x, y)
            if not (0 <= x < w and 0 <= y < h) or not buf["alpha"][y, x]:
                continue
            gc.put(img, x, y, TOOTH[1])
            if i % 2 == 0:
                gc.put(img, x, y + down, TOOTH[2] if down > 0 else TOOTH[0])


def render_leap(open_mouth, center):
    s = shark(open_mouth, tail=0.35 if open_mouth else -0.25)
    with_ink = s.render(LEAP_W, LEAP_H, center=center, ss=4, steps=180)
    img = gc.source_pixels(s, with_ink, inner=0.55)
    teeth(img, with_ink, open_mouth, center, LEAP_W, LEAP_H)
    gc.highlight(img, with_ink, EYE, CATCHLIGHT)
    return img


def render_fin(yaw):
    s = dorsal(yaw)
    center, _ = pixr.fit_center(s, FIN_W, FIN_H, margin=0, anchor="bottom", zoom=FIN_ZOOM)
    buf = s.render(FIN_W, FIN_H, center=center, ss=4, steps=160, zoom=FIN_ZOOM)
    return gc.source_pixels(s, buf, inner=0.55)


FINS = {"side": 0.0, "qdown": 50.0, "qup": -50.0, "edown": 82.0, "eup": -82.0}


def build():
    with gc.side_view(pixr, 24):
        return _build()


def _build():
    # Both leap frames share one view centre (the open frame's middle).
    center, size = pixr.fit_center(shark(True, 0.35), LEAP_W, LEAP_H, margin=0, anchor="center")
    raw = {"open": render_leap(True, center), "shut": render_leap(False, center)}
    fins_raw = {k: render_fin(v) for k, v in FINS.items()}
    fin = {k: gc.finish(v, WET) for k, v in raw.items()}
    fins = {k: gc.finish(v, FIN_FX) for k, v in fins_raw.items()}
    for k, v in fin.items():
        gc.save(v, os.path.join(OUT, "shark-leap-%s.png" % k))
    for k, v in fins.items():
        gc.save(v, os.path.join(OUT, "shark-fin-%s.png" % k))
    others = [os.path.join(gc.ASSETS, "ocean", "enemies", n) for n in
              ("charger-1a.png", "grunt-1a.png", "brute-1a.png")]
    others.append(os.path.join(gc.ASSETS, "player", "adventurer.png"))
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    gc.preview("ocean", [("leap open, shut", [fin["open"], fin["shut"]]),
                         ("fins", [fins[k] for k in FINS]),
                         ("raw", [raw["open"], raw["shut"]] + [fins_raw[k] for k in FINS])],
               PREVIEW, scale=6, ink=(15, 23, 38), others=others)
    print("ocean shark ->", OUT, "size", size)


if __name__ == "__main__":
    build()
