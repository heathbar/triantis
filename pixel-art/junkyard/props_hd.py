"""High-detail junkyard props, rendered with pixr.py in the act's palette.

  block-2e  64x64  scrap bales: three crushed-car cubes, strapped
  block-2f  64x64  tyre stacks: two leaning stacks, two tyres painted
  block-2g  64x64  junk heap: dirt mound full of scrap, girder, wheel, sign
  block-3e  48x48  cable spool: plank flanges, steel hub, wound cable
  block-3f  48x48  car seat: ripped blue vinyl, foam, a sprung coil
  block-3g  48x48  cinder blocks: a stacked pile, chipped, with rebar

python3 props_hd.py [name ...]  -> out/environment/<name>.png, previews/hd_*.png
"""
import math, os, sys
import numpy as np

import pixr
from pixr import (Material, Scene, Shape, sd_box, sd_ring, sd_cyl, sd_capsule, sd_ellipsoid,
                  sd_torus, smin, rot, noise, fbm, cells)
from palette import RAMPS, INK, SHADOW, hex_rgb

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "environment")
PREV = os.path.join(HERE, "previews")

E, S, RU, RD, Y, O, B, P = (RAMPS[k] for k in ("earth", "steel", "rust", "red", "mustard", "olive", "blue", "plum"))
SH = SHADOW


def materials():
    return {
        "rubber": Material([INK, SH, S[0], S[1], S[2]], albedo=0.72, ks=0.22, shin=9, dither=0.3),
        "steel": Material([INK, SH, S[0], S[1], S[2], S[3], S[4], S[5]], albedo=0.95, ks=0.45, shin=22),
        "scrap_steel": Material([INK, SH, S[0], S[1], S[2], S[3]], albedo=0.8, ks=0.2, shin=12),
        "dull_steel": Material([INK, SH, S[0], S[1], S[2], S[3], S[4]], albedo=0.85, ks=0.15, shin=10),
        "rust": Material([INK, SH, RU[0], RU[1], RU[2], RU[3]], albedo=0.85, ks=0.05),
        "dark_rust": Material([INK, SH, E[0], RU[0], RU[1], RU[2]], albedo=0.8),
        "red": Material([INK, SH, RD[0], RD[1], RU[2], RU[3]], albedo=0.82, ks=0.25, shin=14),
        "door_red": Material([INK, SH, RD[0], RD[1], RU[2]], albedo=0.75, ks=0.3, shin=14),
        "dark_glass": Material([INK, SH, B[0], B[1], B[2]], albedo=0.8, ks=0.6, shin=24),
        "yellow": Material([RU[0], RU[1], Y[0], Y[1], S[5]], albedo=1.15, ks=0.2, shin=14, dither=0.3),
        "blue": Material([SH, B[0], B[1], B[2], S[4]], albedo=1.1, ks=0.3, shin=16, dither=0.3),
        "olive": Material([INK, SH, O[0], O[1], O[2], O[3]], albedo=0.95, ks=0.15),
        "white": Material([SH, S[1], S[2], S[3], S[4], S[5]], albedo=0.95, ks=0.25, shin=16),
        "plum": Material([INK, P[0], P[1], P[2], S[5]], albedo=0.95, ks=0.3),
        "wood": Material([INK, SH, E[0], E[1], E[2], E[3], E[4], E[5]], albedo=0.92, dither=0.55),
        "dark_wood": Material([INK, SH, E[0], E[1], E[2], E[3]], albedo=0.9),
        "dirt": Material([INK, SH, E[0], E[1], E[2], E[3], E[4]], albedo=0.9, dither=0.7),
        "dust": Material([SH, E[0], E[1], E[2], E[3], E[4], E[5]], albedo=0.95, dither=0.7),
        "concrete": Material([INK, SH, S[0], S[1], S[2], S[3], S[4]], albedo=0.9, dither=0.4),
        "vinyl": Material([INK, SH, B[0], B[1], B[2], S[4]], albedo=0.72, ks=0.4, shin=20, dither=0.15),
        "foam": Material([E[1], E[3], E[4], E[5]], albedo=0.9, dither=0.6),
        "cable": Material([INK, SH, B[0], B[1], B[2], S[4]], albedo=0.9, ks=0.5, shin=20),
        "black": Material([INK, INK, SH, S[0]], albedo=0.7, ks=0.3),
        "glass": Material([INK, B[0], B[1], B[2], S[4], S[5]], albedo=0.9, ks=0.8, shin=30),
    }


def finish(scene, w, h, name, anchor="bottom", margin=3, gamma=1.25, overlay=None, zoom=1.0, photo=True):
    """Renders `scene` into a w x h picture: photo-real (pixr.to_photo: real
    surface colours, soft edges, a shadow on the ground baked in, graded) or
    the older ramp-shaded look with outlines."""
    center, size = pixr.fit_center(scene, w, h, margin, anchor, zoom)
    if size[0] > w or size[1] > h - margin:
        print("  warning: %s is %dx%d, canvas %dx%d" % (name, size[0], size[1], w, h))
    buf = scene.render(w, h, center, zoom=zoom, ground=photo)
    if photo:
        img = pixr.to_photo(scene, buf, seed=sum(map(ord, name)))
    else:
        img = pixr.to_pixels(scene, buf, gamma=gamma)
    if overlay:
        overlay(img, buf)
    os.makedirs(OUT, exist_ok=True)
    pixr.save(img, os.path.join(OUT, name + ".png"))
    big = np.repeat(np.repeat(img, 8, 0), 8, 1)
    bg = np.zeros_like(big)
    bg[..., :3] = hex_rgb(E[1])
    bg[..., 3] = 255
    a = big[..., 3:4] / 255.0
    bg[..., :3] = (big[..., :3] * a + bg[..., :3] * (1 - a)).astype(np.uint8)
    pixr.save(bg, os.path.join(PREV, "hd_%s.png" % name))
    print("drew", name, size)
    return img


def put(img, x, y, color):
    if 0 <= y < img.shape[0] and 0 <= x < img.shape[1] and img[y, x, 3]:
        img[y, x, :3] = hex_rgb(color)


# ---------------------------------------------------------------------------
# Tyre stacks.

TYRE = dict(r_in=8.0, r_out=16.5, half_h=4.1, round_=1.7)


def tyre_paint(paint=None, seed=0):
    def f(pl, pw, n):
        r = np.linalg.norm(pl[:, [0, 2]], axis=-1)
        theta = np.arctan2(pl[:, 2], pl[:, 0])
        y = pl[:, 1]
        mult = np.ones(len(pl))
        tread = r > TYRE["r_out"] - 1.6
        # Chevron tread blocks and a groove round the middle.
        chev = np.mod(theta * 30 / (2 * math.pi) + 0.18 * np.abs(y), 1.0)
        groove = tread & ((chev < 0.28) | (np.abs(y) < 0.5))
        mult[groove] *= 0.5
        mult[tread & ~groove & (chev > 0.9)] *= 1.15  # block edges catch light
        # Sidewall: a raised lettering band and moulded ridges.
        side = ~tread & (np.abs(y) > 1.5)
        band = side & (np.abs(r - 12.4) < 0.9)
        letters = band & (np.mod(theta * 44 / (2 * math.pi), 1.0) < 0.55) & (noise(np.stack([theta * 6, r, y], -1), seed) > 0.35)
        mult[letters] *= 1.2
        mult[side & (np.abs(r - 10.4) < 0.4)] *= 0.75
        mult[side & (np.abs(r - TYRE["r_in"] - 0.9) < 0.45)] *= 1.15  # bead ridge
        mats = np.full(len(pl), "rubber", dtype=object)
        wear = fbm(pw * 0.35, 3, seed)
        if paint:
            painted = (wear < 0.72) & ~(groove & (wear > 0.55))
            mats[painted] = paint
        # Dust settled on the upward faces.
        dusty = (n[:, 1] > 0.85) & (fbm(pw * 0.5, 3, seed + 5) > 0.64)
        mats[dusty & (mats == "rubber")] = "dust"
        mult[dusty] *= 0.8
        return mats, mult
    return f


def tyre_stacks():
    sc = Scene(materials())
    rng = np.random.default_rng(7)
    sd = lambda p: sd_ring(p, TYRE["r_in"], TYRE["r_out"], TYRE["half_h"], TYRE["round_"])
    stacks = [((-13.0, -7.0), 5, {2: "yellow"}), ((14.5, 7.0), 3, {1: "blue"})]
    obj = 0
    for (x, z), count, paints in stacks:
        y = TYRE["half_h"]
        for i in range(count):
            jx, jz = rng.uniform(-1.1, 1.1, 2)
            tilt = rot(yaw=rng.uniform(0, 360), pitch=rng.uniform(-2.5, 2.5), roll=rng.uniform(-2.5, 2.5))
            sc.add(Shape(sd, "rubber", at=(x + jx, y, z + jz), R=tilt, obj=obj,
                         paint=tyre_paint(paints.get(i), seed=obj)))
            obj += 1
            y += TYRE["half_h"] * 2 - 0.3
    return finish(sc, 64, 64, "block-2f")

# ---------------------------------------------------------------------------
# Scrap bales: crushed cars squashed into cubes.

PANEL_PAINTS = ["dark_rust", "dark_rust", "dark_rust", "dark_rust", "dark_rust", "rust", "scrap_steel",
                "scrap_steel", "scrap_steel", "red", "blue", "olive", "white", "yellow"]


def bale_shape(half, seed):
    half = np.asarray(half, float)
    def sd(p):
        lumps = (fbm(p * 0.22 + seed * 3.1, 3, seed) - 0.5) * 1.0
        return sd_box(p, half, 1.2) + lumps
    return sd


def bale_bump(seed):
    def h(p):
        warp = fbm(p * 0.18, 2, seed + 40) * 5.0
        folds = np.sin(p[:, 1] * 1.35 + warp + p[:, 0] * 0.12)
        return 0.55 * folds + 0.35 * (noise(p * 0.7, seed + 41) - 0.5)
    return h


def bale_paint(seed):
    def f(pl, pw, n):
        ident, edge = cells(pl * np.array([0.055, 0.3, 0.055]) + seed * 7.3, seed)
        mats = np.array(PANEL_PAINTS, dtype=object)[(ident * len(PANEL_PAINTS)).astype(int) % len(PANEL_PAINTS)]
        rusty = fbm(pl * 0.3 + 11, 3, seed + 3) > 0.64
        mats[rusty] = "dark_rust"
        chips = noise(pl * 1.3, seed + 4) > 0.86
        mats[chips & (mats != "dark_rust")] = "scrap_steel"
        warp = fbm(pl * 0.18, 2, seed + 40) * 5.0
        folds = np.sin(pl[:, 1] * 1.35 + warp + pl[:, 0] * 0.12)
        mult = np.ones(len(pl))
        mult[folds < -0.55] *= 0.45         # deep creases
        mult[folds > 0.8] *= 1.12           # crumpled ridges catch the light
        mult[edge < 0.045] *= 0.5           # gaps between panels
        mult[(edge > 0.045) & (edge < 0.09)] *= 1.1
        return mats, mult
    return f


def strap(half, x, seed):
    half = np.asarray(half, float)
    def sd(p):
        shell = np.abs(sd_box(p, half + 0.35, 1.2)) - 0.4
        return np.maximum(shell, np.abs(p[:, 0] - x) - 0.85)
    def paint(pl, pw, n):
        mats = np.full(len(pl), "steel", dtype=object)
        mats[fbm(pl * 0.5, 2, seed) > 0.62] = "rust"
        return mats, None
    return sd, paint


def wire(a, b, r=0.45):
    return lambda p: sd_capsule(p, a, b, r)


def scrap_bales():
    sc = Scene(materials())
    bales = [  # half size, centre, yaw, seed
        ((14.8, 13.5, 10.0), (-15.6, 13.5, 4.0), 4.0, 1),
        ((14.6, 13.0, 10.0), (15.4, 13.0, 5.5), -3.0, 2),
        ((16.0, 12.0, 9.0), (-0.5, 38.6, -1.5), 5.0, 3),
    ]
    obj = 0
    for half, at, yaw, seed in bales:
        R = rot(yaw=yaw)
        sc.add(Shape(bale_shape(half, seed), "rust", at=at, R=R, obj=obj,
                     paint=bale_paint(seed), bump=bale_bump(seed), bump_k=1.5))
        for x in (-half[0] * 0.5, half[0] * 0.5):
            sd, paint = strap(half, x, seed * 5 + int(x))
            sc.add(Shape(sd, "steel", at=at, R=R, obj=obj, paint=paint))
        obj += 1
    # Bits poking out: wires, a bumper, a pipe.
    for a, b, mat in [((-27, 19, 13), (-31, 24, 17), "dull_steel"), ((25, 5, 15), (29, 2, 19), "rust"),
                      ((5, 44, 6), (9, 50, 9), "dull_steel"), ((-14, 4, 14.5), (-2, 4, 15.6), "steel")]:
        sc.add(Shape(wire(a, b, 0.55 if mat != "steel" else 0.9), mat, obj=obj))
        obj += 1
    return finish(sc, 64, 64, "block-2e")


# ---------------------------------------------------------------------------
# Junk heap.

def sd_triangle_plate(p, r, half_t):
    """Equilateral triangle (point up, circumradius-ish r) in local xy, half_t thick."""
    k = math.sqrt(3.0)
    x = np.abs(p[:, 0]) - r
    y = p[:, 1] + r / k
    flip = x + k * y > 0
    x2 = np.where(flip, (x - k * y) / 2, x)
    y2 = np.where(flip, (-k * x - y) / 2, y)
    x2 = x2 - np.clip(x2, -2 * r, 0)
    d2 = -np.sqrt(x2 * x2 + y2 * y2) * np.sign(y2)
    q = np.stack([d2, np.abs(p[:, 2]) - half_t], -1)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(np.max(q, axis=-1), 0)


def mound_sd(blobs):
    def sd(p):
        d = None
        for c, radii in blobs:
            e = sd_ellipsoid(p - np.asarray(c, float), radii)
            d = e if d is None else smin(d, e, 4.0)
        d = d + (fbm(p * 0.35, 3, 61) - 0.5) * 1.6
        return np.maximum(d, -p[:, 1])
    return sd


SCRAP_BITS = ["rust", "dark_rust", "scrap_steel", "red", "blue", "olive", "yellow", "white"]


def mound_paint(pl, pw, n):
    mats = np.full(len(pl), "dirt", dtype=object)
    ident, edge = cells(pl * 0.26, 62)
    bits = ident < 0.24
    mats[bits] = np.array(SCRAP_BITS, dtype=object)[(ident[bits] / 0.24 * len(SCRAP_BITS)).astype(int) % len(SCRAP_BITS)]
    mult = np.ones(len(pl))
    mult[bits & (edge < 0.08)] *= 0.55
    dusty = (n[:, 1] > 0.7) & (fbm(pl * 0.5, 2, 63) > 0.66) & ~bits
    mats[dusty] = "dust"
    mult[~bits] *= 0.72 + 0.3 * fbm(pl[~bits] * 0.8, 2, 64)
    return mats, mult


def ibeam(length):
    def sd(p):
        f1 = sd_box(p - np.array([0, 0, 1.9]), (2.2, length, 0.45))
        f2 = sd_box(p - np.array([0, 0, -1.9]), (2.2, length, 0.45))
        web = sd_box(p, (0.45, length, 1.9))
        return np.minimum(np.minimum(f1, f2), web)
    return sd


def pipe(r_out, r_in, half):
    return lambda p: np.maximum(sd_cyl(p, r_out, half), -sd_cyl(p, r_in, half + 1))


def door_paint(pl, pw, n):
    mats = np.full(len(pl), "door_red", dtype=object)
    window = (pl[:, 1] > 1.0) & (np.abs(pl[:, 0] + 1.0) < 6.2) & (pl[:, 1] < 5.6)
    mats[window] = "dark_glass"
    rusty = fbm(pl * 0.4, 3, 71) > 0.6
    mats[rusty & ~window] = "rust"
    mult = np.ones(len(pl))
    mult[np.abs(pl[:, 1] - 0.6) < 0.3] *= 0.6   # window seal
    mult[np.abs(pl[:, 1] + 3.0) < 0.35] *= 1.25  # body crease
    return mats, mult


def sheet_bump(p):
    return 0.9 * np.sin(p[:, 0] * 1.4)


def sheet_paint(pl, pw, n):
    mats = np.full(len(pl), "blue", dtype=object)
    mats[fbm(pl * 0.3, 3, 81) > 0.57] = "rust"
    mult = 0.85 + 0.3 * (np.sin(pl[:, 0] * 1.4) > 0.3)
    return mats, mult


def junk_heap():
    sc = Scene(materials())
    obj = iter(range(100))
    # Behind: a corrugated sheet leaning on the heap, and a girder.
    sc.add(Shape(lambda p: sd_box(p, (9.5, 14, 0.5), 0.3), "blue", at=(-15, 17, -9), R=rot(roll=18, pitch=-18),
                 obj=next(obj), paint=sheet_paint, bump=sheet_bump, bump_k=1.0))
    sc.add(Shape(ibeam(15), "rust", at=(13, 20, -7), R=rot(yaw=20, roll=-28), obj=next(obj),
                 paint=lambda pl, pw, n: (None, 0.85 + 0.3 * fbm(pl * 0.6, 2, 91))))
    # The mound.
    blobs = [((0, 0, 0), (29, 20, 15)), ((-14, 4, 3), (15, 17, 11)), ((14, 2, 2), (15, 14, 11)),
             ((1, 15, -3), (14, 15, 10))]
    sc.add(Shape(mound_sd(blobs), "dirt", obj=next(obj), paint=mound_paint,
                 bump=lambda p: 0.6 * fbm(p * 0.6, 2, 65), bump_k=1.2))
    # A tyre half buried at the front left, standing on its tread.
    sc.add(Shape(lambda p: sd_ring(p, 5.0, 10.0, 2.6, 1.3), "rubber", at=(-18, 7, 9), R=rot(yaw=25, pitch=75),
                 obj=next(obj), paint=tyre_paint(None, 3)))
    # A red car door lying on the slope.
    sc.add(Shape(lambda p: sd_box(p, (9, 6.5, 0.7), 0.5), "door_red", at=(-4, 9, 12.5), R=rot(yaw=-18, pitch=-18, roll=8),
                 obj=next(obj), paint=door_paint))
    # A pipe poking out to the right, open end toward us.
    sc.add(Shape(pipe(2.6, 1.7, 7.5), "steel", at=(19, 6, 12), R=rot(yaw=-35, pitch=90), obj=next(obj),
                 paint=lambda pl, pw, n: (np.where(fbm(pl * 0.5, 2, 93) > 0.6, "rust", "steel").astype(object), None)))
    # A bicycle wheel stuck in the right slope.
    wheel_R = rot(yaw=24, pitch=58)
    at = np.array([17.0, 19.0, 5.0])
    sc.add(Shape(lambda p: sd_torus(p, 9.0, 1.0), "rubber", at=at, R=wheel_R, obj=next(obj)))
    spokes_obj = next(obj)
    sc.add(Shape(lambda p: sd_torus(p, 7.9, 0.55), "steel", at=at, R=wheel_R, obj=spokes_obj))
    def spokes(p):
        ang = np.arctan2(p[:, 2], p[:, 0])
        sector = np.round(ang / (math.pi / 6)) * (math.pi / 6)
        q = np.stack([p[:, 0] * np.cos(-sector) - p[:, 2] * np.sin(-sector), p[:, 1],
                      p[:, 0] * np.sin(-sector) + p[:, 2] * np.cos(-sector)], -1)
        return sd_box(q - np.array([3.9, 0, 0]), (3.9, 0.22, 0.22))
    sc.add(Shape(spokes, "dull_steel", at=at, R=wheel_R, obj=spokes_obj))
    sc.add(Shape(lambda p: sd_cyl(p, 0.9, 1.0), "steel", at=at, R=wheel_R, obj=spokes_obj))
    # A warning sign on a post, stuck in the top.
    sc.add(Shape(lambda p: sd_cyl(p, 0.6, 9.0), "dull_steel", at=(-4, 31, -3), R=rot(roll=8), obj=next(obj)))
    sc.add(Shape(lambda p: sd_triangle_plate(p, 6.6, 0.4), "yellow", at=(-5.5, 41.5, -2.6), R=rot(yaw=-10, roll=8),
                 obj=next(obj)))

    def overlay(img, buf):
        # The sign's "!" and dark border are painted on by hand.
        ys, xs = np.nonzero(buf["obj"] == buf["obj"].max())
        if len(xs):
            cx = int(round(xs.mean()))
            top, bottom = ys.min(), ys.max()
            for y in range(top + 3, bottom - 2):
                put(img, cx, y, INK)
            put(img, cx, bottom - 1, INK)
            put(img, cx, bottom - 2, Y[1])
    return finish(sc, 64, 64, "block-2g", overlay=overlay)


# ---------------------------------------------------------------------------
# Cable spool, standing on its flanges, turned to show the wound cable.

SPOOL_R = rot(yaw=-32) @ rot(pitch=90)   # local y (the axle) points across, toward the viewer's left


def plank_paint(seed):
    def f(pl, pw, n):
        # Planks run along local x across the flange face (local x/z plane).
        z = pl[:, 2] + 30.0
        plank = np.floor(z / 5.2)
        frac = z / 5.2 - plank
        mult = 0.88 + 0.22 * _rand(plank, seed)
        grain = fbm(np.stack([pl[:, 0] * 0.15, z * 1.6, pl[:, 1] * 0.2], -1), 3, seed + 1)
        mult = mult * (0.85 + 0.3 * grain)
        mult[(frac < 0.1) | (frac > 0.95)] *= 0.5          # gaps between planks
        r = np.linalg.norm(pl[:, [0, 2]], axis=-1)
        edge = r > 18.2
        mult[edge] *= 0.8
        mats = np.full(len(pl), "wood", dtype=object)
        mats[(fbm(pl * 0.45, 2, seed + 2) > 0.68) & ~edge] = "dark_wood"   # weathered
        nails = (np.abs(np.abs(pl[:, 0]) - 14.0) < 0.6) & (np.abs(frac - 0.5) < 0.12)
        mats[nails] = "steel"
        return mats, mult
    return f


def _rand(x, seed):
    return _hash1(np.asarray(x) * 12.9898 + seed * 78.233)


def _hash1(x):
    return np.mod(np.sin(x) * 43758.5453, 1.0)


def cable_bump(p):
    return 0.45 * np.sin(p[:, 1] * 3.1 + 0.4 * np.arctan2(p[:, 2], p[:, 0]))


def cable_spool():
    sc = Scene(materials())
    centre = np.array([0.0, 18.6, 0.0])
    axis = SPOOL_R @ np.array([0.0, 1.0, 0.0])
    flange = lambda p: sd_cyl(p, 18.6, 1.2, 0.5)
    for i, side in enumerate((-1, 1)):
        sc.add(Shape(flange, "wood", at=centre + axis * side * 7.4, R=SPOOL_R, obj=i, paint=plank_paint(i * 7)))
    sc.add(Shape(lambda p: sd_cyl(p, 15.2, 6.3, 0.8), "cable", at=centre, R=SPOOL_R, obj=2,
                 bump=cable_bump, bump_k=1.2,
                 paint=lambda pl, pw, n: (np.where(np.mod(np.floor(pl[:, 1] * 3.1 / math.pi), 7) == 3,
                                                   "black", "cable").astype(object), None)))
    # Steel hub through both flanges, with a hole down the middle.
    sc.add(Shape(lambda p: np.maximum(sd_cyl(p, 4.4, 9.2, 0.4), -sd_cyl(p, 2.3, 10.5)), "steel",
                 at=centre, R=SPOOL_R, obj=3))
    # Bolts round the front flange.
    front = centre + axis * 8.8
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        off = SPOOL_R @ np.array([math.cos(a) * 10.0, 0.0, math.sin(a) * 10.0])
        sc.add(Shape(lambda p: sd_cyl(p, 0.8, 0.5, 0.2), "steel", at=front + off, R=SPOOL_R, obj=4 + k))
    # The loose cable end, drooping to the ground.
    pts = [(-11.0, 30.5, 4.0), (-16.5, 26.0, 7.5), (-18.5, 18.0, 10.0), (-19.0, 9.0, 11.5), (-20.0, 1.0, 12.5),
           (-22.5, 0.8, 14.0)]
    def droop(p):
        d = None
        for a, b in zip(pts, pts[1:]):
            e = sd_capsule(p, a, b, 0.9)
            d = e if d is None else np.minimum(d, e)
        return d
    sc.add(Shape(droop, "cable", obj=9))
    return finish(sc, 48, 48, "block-3e")


# ---------------------------------------------------------------------------
# Car seat: ripped blue vinyl, foam showing, a spring sticking out.

SEAT_R = rot(yaw=-42)


def vinyl_paint(channels_axis, seed, rips=0.7):
    def f(pl, pw, n):
        mats = np.full(len(pl), "vinyl", dtype=object)
        u = pl[:, channels_axis]
        frac = np.mod(u / 3.6, 1.0)
        mult = np.ones(len(pl))
        mult[frac < 0.14] *= 0.6                 # stitched channels
        mult[(frac > 0.14) & (frac < 0.3)] *= 1.12
        rip = fbm(pl * 0.32, 3, seed) > rips
        mats[rip] = "foam"
        edge = (fbm(pl * 0.32, 3, seed) > rips - 0.035) & ~rip
        mult[edge] *= 0.55
        mats[(fbm(pl * 0.5, 2, seed + 9) > 0.8) & ~rip] = "dust"
        return mats, mult
    return f


def car_seat():
    sc = Scene(materials())
    # Rails and feet.
    for x in (-6.0, 6.0):
        sc.add(Shape(lambda p: sd_box(p, (0.8, 0.9, 9.0), 0.3), "dull_steel", at=SEAT_R @ np.array([x, 1.0, 0.0]),
                     R=SEAT_R, obj=0))
    # Cushion.
    sc.add(Shape(lambda p: sd_box(p, (9.5, 3.4, 9.5), 2.4), "vinyl", at=SEAT_R @ np.array([0, 5.6, 1.0]), R=SEAT_R,
                 obj=1, paint=vinyl_paint(0, 1, 0.7)))
    # Backrest, leaning back, with side bolsters.
    back_R = SEAT_R @ rot(pitch=-14)
    sc.add(Shape(lambda p: sd_box(p, (9.5, 11.0, 2.8), 2.2), "vinyl", at=SEAT_R @ np.array([0, 18.0, -8.5]), R=back_R,
                 obj=2, paint=vinyl_paint(0, 2, 0.7)))
    for x in (-8.6, 8.6):
        sc.add(Shape(lambda p: sd_capsule(p, (x, -9.0, 1.5), (x, 8.0, 1.0), 2.0), "vinyl",
                     at=SEAT_R @ np.array([0, 18.0, -8.5]), R=back_R, obj=2, paint=vinyl_paint(1, 3, 0.74)))
    # Headrest on two posts.
    head_at = SEAT_R @ np.array([0, 33.0, -12.6])
    for x in (-3.0, 3.0):
        sc.add(Shape(lambda p: sd_cyl(p, 0.55, 2.8), "steel", at=head_at + SEAT_R @ np.array([x, -4.0, 0.3]),
                     R=back_R, obj=3))
    sc.add(Shape(lambda p: sd_box(p, (5.8, 3.0, 2.2), 1.8), "vinyl", at=head_at, R=back_R, obj=4,
                 paint=vinyl_paint(1, 4, 0.75)))
    # A spring coiling out of the cushion's rip.
    coil_at = SEAT_R @ np.array([-3.0, 8.0, 3.5])
    def coil(p):
        t = np.clip((p[:, 1]) / 6.0, 0, 1)
        ang = np.arctan2(p[:, 2], p[:, 0])
        r = np.linalg.norm(p[:, [0, 2]], axis=-1)
        # Distance to a helix of radius 1.6 rising 6 px over 3 turns (approximate).
        phase = np.mod(ang - p[:, 1] * (3 * 2 * math.pi / 6.0), 2 * math.pi)
        phase = np.minimum(phase, 2 * math.pi - phase)
        d_tube = np.sqrt((r - 1.6) ** 2 + (phase * 6.0 / (3 * 2 * math.pi)) ** 2) - 0.4
        return np.maximum(d_tube, np.maximum(-p[:, 1], p[:, 1] - 6.0))
    sc.add(Shape(coil, "steel", at=coil_at, R=rot(roll=-18), obj=5))
    return finish(sc, 48, 48, "block-3f", zoom=1.12)


# ---------------------------------------------------------------------------
# Cinder blocks: a stacked pile, chipped, one stained, rebar sticking up.

def cmu(seed):
    def sd(p):
        body = sd_box(p, (7.7, 3.8, 3.8), 0.35)
        # Lying on its side: the two cores face the viewer.
        cores = np.minimum(sd_box(p - np.array([3.7, 0, 0]), (2.6, 2.2, 5.0), 0.4),
                           sd_box(p - np.array([-3.7, 0, 0]), (2.6, 2.2, 5.0), 0.4))
        chips = (noise(p * 0.9 + seed * 5.7, seed) - 0.5) * 0.7
        return np.maximum(body, -cores) + np.maximum(chips, 0)
    return sd


def cmu_paint(seed, stain=False):
    def f(pl, pw, n):
        grain = noise(pl * 2.3, seed + 1)
        mult = 0.92 + 0.16 * grain
        mult[noise(pl * 3.1, seed + 2) > 0.8] *= 0.7      # pits
        mats = np.full(len(pl), "concrete", dtype=object)
        if stain:
            drip = (np.abs(pl[:, 0] - 2.0 - np.sin(pl[:, 1] * 0.8)) < 1.3) & (fbm(pl * 0.4, 2, seed) > 0.45)
            mats[drip & (pl[:, 2] > 3.0)] = "rust"
        moss = (n[:, 1] > 0.7) & (fbm(pl * 0.5, 2, seed + 3) > 0.7)
        mats[moss] = "olive"
        return mats, mult
    return f


def cinder_blocks():
    sc = Scene(materials())
    rows = [  # y centre, x centres, z, roll (90 = stood on its end)
        (3.85, (-15.8, 0.0, 15.8), 2.0, 0),
        (11.6, (-7.9, 7.9), 0.5, 0),
        (19.35, (0.0,), -1.0, 0),
    ]
    rng = np.random.default_rng(5)
    obj = 0
    for y, xs, z, roll in rows:
        for x in xs:
            R = rot(yaw=rng.uniform(-5, 5), roll=roll)
            sc.add(Shape(cmu(obj), "concrete", at=(x + rng.uniform(-0.6, 0.6), y, z + rng.uniform(-0.8, 0.8)), R=R,
                         obj=obj, paint=cmu_paint(obj, stain=obj in (1, 3))))
            obj += 1
    # A broken half block lying in front.
    half = lambda p: np.maximum(sd_box(p, (3.8, 3.8, 3.8), 0.35) + np.maximum((noise(p * 0.9, 17) - 0.5) * 0.9, 0),
                                -sd_box(p - np.array([0, 0, 0]), (1.6, 5, 2.2), 0.4))
    # Rebar sticking up out of the top block's core, bent over.
    pts = [(3.6, 17.5, -1.0), (3.9, 27.5, -1.2), (4.8, 31.0, -1.3), (8.5, 32.0, -1.0)]
    def bar(p):
        d = None
        for a, b in zip(pts, pts[1:]):
            e = sd_capsule(p, a, b, 0.8)
            d = e if d is None else np.minimum(d, e)
        return d
    sc.add(Shape(bar, "rust", obj=obj, bump=lambda p: 0.25 * np.sin(p[:, 1] * 4.0), bump_k=1.0))
    return finish(sc, 48, 48, "block-3g")



PROPS = {
    "block-3e": cable_spool,
    "block-3f": car_seat,
    "block-3g": cinder_blocks,
    "block-2g": junk_heap,
    "block-2e": scrap_bales,
    "block-2f": tyre_stacks,
}


if __name__ == "__main__":
    names = sys.argv[1:] or list(PROPS)
    for n in names:
        PROPS[n]()
