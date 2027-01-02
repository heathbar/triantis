"""python3 props2_hd.py [name ...]"""
import math, os, sys
import numpy as np
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))

from pixr import Scene, Shape, sd_box, sd_capsule, sd_cyl, sd_ellipsoid, noise, fbm, cells, rot
from palette import RAMPS, INK
from props_hd import finish, mat, materials, rocks
from props_common import radial, rand1

CO, GO, VI, SA, ST, WO, KE, TE = (RAMPS[k] for k in (
    "coral", "gold", "violet", "sand", "stone", "wood", "kelp", "teal"))
GAP = 6.0
STEP = 0.5


def coral_materials():
    return dict(materials(), **{
        "stag": mat([CO[1], CO[2], CO[3]], 0.42, albedo=1.3, ks=0.1),
        "stag_deep": mat([CO[0], CO[1], CO[2]], 0.5, albedo=1.3),
        "stag_tip": mat([CO[2], CO[3], "#ffd2a0"], 0.5, albedo=1.3, ks=0.05),
        "finger": mat([VI[0], VI[1], VI[2], "#dcb6ee"], 0.55, albedo=1.25, ks=0.1),
        "finger_tip": mat([VI[1], VI[2], "#ecd0fa"], 0.8, albedo=1.25, ks=0.12),
        "plate": mat([GO[0], "#e8a636", GO[2]], 0.42, albedo=1.2, ks=0.06),
        "plate_deep": mat(["#7a4a24", GO[0], GO[1]], 0.5, albedo=1.15),
        "plate_rim": mat([GO[1], GO[2], "#ffe9a0"], 0.5, albedo=1.2, ks=0.06),
        "plate_under": mat([INK, "#4a3024", "#7a4a24", GO[0]], 0.5, albedo=1.0),
        "pink": mat(["#8a2e5c", "#c8548a", "#ec8cb4"], 0.5, albedo=1.25, ks=0.08),
        "pink_tip": mat(["#c8548a", "#ec8cb4", "#ffd0e0"], 0.6, albedo=1.25, ks=0.08),
        "dead": mat(["#2c2a3a", "#4e4652", "#6e6068", SA[1]], 0.6, albedo=1.25),
    })


class Baked:
    """Distances on a grid: a colony has hundreds of branches, far too many to
    measure at every step of every ray."""

    def __init__(self, lo, hi):
        self.lo = np.asarray(lo, float) - 2.0
        self.hi = np.asarray(hi, float) + 2.0
        self.n = np.ceil((self.hi - self.lo) / STEP).astype(int) + 1
        self.d = np.full(self.n, GAP)
        self.tip = np.zeros(self.n)
        self.kind = np.zeros(self.n, np.int8)

    def stamp(self, lo, hi, measure, kind=0):
        a = np.clip(np.floor((np.asarray(lo) - GAP - self.lo) / STEP).astype(int), 0, self.n)
        b = np.clip(np.ceil((np.asarray(hi) + GAP - self.lo) / STEP).astype(int) + 1, 0, self.n)
        if (b <= a).any():
            return
        box = tuple(slice(i, j) for i, j in zip(a, b))
        grid = np.stack(np.meshgrid(*[np.arange(i, j) for i, j in zip(a, b)], indexing="ij"), -1) * STEP + self.lo
        d, tip = measure(grid.reshape(-1, 3))
        d, tip = d.reshape(grid.shape[:3]), np.broadcast_to(tip, d.shape).reshape(grid.shape[:3])
        closer = d < self.d[box]
        self.d[box] = np.where(closer, d, self.d[box])
        self.tip[box] = np.where(closer, tip, self.tip[box])
        self.kind[box] = np.where(closer, kind, self.kind[box])

    def _at(self, p):
        return ((p - self.lo) / STEP).T

    def sd(self, p):
        c = np.clip(p, self.lo, self.hi - STEP)
        out = np.linalg.norm(p - c, axis=-1)
        return np.maximum(ndimage.map_coordinates(self.d, self._at(c), order=1, mode="nearest") - out, out)

    def tips(self, p):
        return ndimage.map_coordinates(self.tip, self._at(p), order=1, mode="nearest")

    def kinds(self, p):
        return ndimage.map_coordinates(self.kind, self._at(p), order=0, mode="nearest")


def grow(rng, inside, lo, hi, roots, points=900, step=1.5, reach=15.0, kill=4.2, lift=0.25):
    """Branches grow towards empty water until none is left, so the colony
    fills `inside` whatever its shape."""
    food = rng.uniform(lo, hi, (points * 8, 3))
    food = food[inside(food)][:points]
    at = [np.asarray(r, float) for r in roots]
    parent = [-1] * len(at)
    for _ in range(140):
        P = np.array(at)
        gap = np.linalg.norm(food[:, None] - P[None], axis=-1)
        near = gap.argmin(1)
        dist = gap[np.arange(len(food)), near]
        pull = {}
        for i in np.nonzero(dist < reach)[0]:
            pull.setdefault(int(near[i]), []).append((food[i] - P[near[i]]) / max(dist[i], 1e-6))
        if not pull:
            break
        for k, ways in pull.items():
            way = np.mean(ways, 0) + np.array([0, lift, 0]) + rng.normal(0, 0.12, 3)
            new = P[k] + way / max(np.linalg.norm(way), 1e-6) * step
            if np.linalg.norm(P - new, axis=-1).min() > step * 0.45:
                at.append(new)
                parent.append(k)
        food = food[np.linalg.norm(food[:, None] - np.array(at)[None], axis=-1).min(1) > kill]
        if len(food) == 0:
            break
    return np.array(at), np.array(parent)


def branches(baked, at, parent, thin, thick, kind=0, power=2.6):
    n = len(at)
    load = np.zeros(n)
    to_tip = np.zeros(n)
    kids = np.bincount(parent[parent >= 0], minlength=n)
    for i in range(n - 1, -1, -1):
        if kids[i] == 0:
            load[i] = 1.0
        if parent[i] >= 0:
            load[parent[i]] += load[i]
            to_tip[parent[i]] = max(to_tip[parent[i]], to_tip[i] + np.linalg.norm(at[i] - at[parent[i]]))
    r = np.minimum(thin * load ** (1 / power), thick)
    for i in range(n):
        if parent[i] < 0:
            continue
        a, b, ra, rb = at[parent[i]], at[i], r[parent[i]], r[i]
        ta, tb = to_tip[parent[i]], to_tip[i]
        # A side branch leaves a thick one at its own width.
        ra = min(ra, rb * 1.35)
        ta = min(ta, tb + np.linalg.norm(b - a))

        def measure(p):
            pa, ba = p - a, b - a
            h = np.clip((pa @ ba) / max(ba @ ba, 1e-9), 0, 1)
            return np.linalg.norm(pa - h[:, None] * ba, axis=-1) - (ra + (rb - ra) * h), ta + (tb - ta) * h
        big = max(ra, rb)
        baked.stamp(np.minimum(a, b) - big, np.maximum(a, b) + big, measure, kind)


def polyps(p, seed, f=0.62):
    return np.clip(cells(p * f, seed)[1] * 3.2, 0, 1)


def colony(baked, seed, mid, half, roots, thin, thick, kind=0, points=900, **kw):
    """Grown in a box with its corners barely rounded: the block it stands for
    is square."""
    rng = np.random.default_rng(seed)
    mid, half = np.asarray(mid, float), np.asarray(half, float)

    def inside(p):
        q = np.abs((p - mid) / half)
        return q[:, 0] ** 7 + q[:, 1] ** 7 + q[:, 2] ** 4 < 1.0
    at, parent = grow(rng, inside, mid - half, mid + half, roots, points=points, **kw)
    branches(baked, at, parent, thin, thick, kind)


def coral_paint(baked, seed, looks, tall):
    def paint(pl, pw, n):
        left, kind = baked.tips(pl), baked.kinds(pl)
        grain = noise(pl * 0.5, seed)
        mats = np.empty(len(pl), dtype=object)
        for k, (body, deep, tip) in enumerate(looks):
            own = kind == k
            mats[own] = body
            mats[own & (left > 12 + 8 * grain)] = deep
            mats[own & (left < 0.5 + 1.3 * grain)] = tip
        low = 0.72 + 0.28 * np.clip(pw[:, 1] / tall, 0, 1)
        return mats, low * (0.84 + 0.26 * polyps(pl, seed + 1))
    return paint


def staghorn():
    """A thicket, not one fan of branches: it has to look as solid as it is."""
    baked = Baked((-32, -2, -24), (32, 50, 30))
    colony(baked, 21, (0, 26, -3), (30, 23, 15), [(x, 0.0, z) for x, z in (
        (-14, -6), (-5, 4), (6, -8), (15, 3))], 1.6, 3.4, points=1700, kill=3.5, lift=0.05)
    colony(baked, 8, (-19, 5.5, 18), (11, 7, 6), [(-25, 0, 18), (-14, 0, 18)], 1.3, 2.4, 1, 320, kill=2.7)
    colony(baked, 9, (19, 5, 18), (11, 6.5, 6), [(13, 0, 19), (25, 0, 18)], 1.3, 2.4, 1, 320, kill=2.7)
    colony(baked, 10, (0, 4, 20), (10, 5, 5), [(-4, 0, 20), (5, 0, 20)], 1.3, 2.2, 2, 260, kill=2.7)

    sc = Scene(coral_materials())
    sc.add(Shape(baked.sd, "stag", obj=0, paint=coral_paint(
        baked, 7, [("stag", "stag_deep", "stag_tip"), ("finger", "finger", "finger_tip"),
                   ("plate", "plate", "plate_rim")], 26.0),
        bump=lambda p: 0.5 * polyps(p, 8), bump_k=0.7))
    rocks(sc, [((0.0, 1.5, 14.0), (30.0, 4.0, 9.0)), ((0.0, 4.0, -6.0), (28.0, 14.0, 13.0))], 10, seed=70)
    return finish(sc, 64, 64, "block-2a")


def plate(at, wide, seed, lean=0.0):
    """A dish on a short stalk. Also says how far in from the rim a point is."""
    rng = np.random.default_rng(seed)
    f = rng.uniform(0, math.tau, 4)
    at = np.asarray(at, float)

    def measure(p):
        q = p - at
        r, ang = radial(q)
        rim = wide * (1 + 0.07 * np.sin(2 * ang + f[0]) + 0.05 * np.sin(5 * ang + f[1]) + 0.035 * np.sin(11 * ang + f[2]))
        k = np.clip(r / rim, 0, 1.3)
        top = 2.6 * k ** 2 + lean * q[:, 0] + 0.5 * np.sin(5 * ang + f[3]) * k ** 2
        dish = np.maximum(np.abs(q[:, 1] - top + 0.9) - (1.9 - 0.9 * k), (r - rim) * 0.85)
        stalk = np.maximum(r - 2.5 - wide * 0.45 * np.clip(1 + q[:, 1] / 7.0, 0, 1),
                           np.maximum(q[:, 1], -q[:, 1] - 14.0))
        return np.minimum(dish, stalk) * 0.75, np.clip(rim - r, 0, 40)
    return at, wide, measure


PLATES = [((-25.0, 41.0, -19.0), 18.5), ((23.0, 42.0, -20.0), 19.5), ((-2.0, 36.0, -8.0), 15.5),
          ((-31.0, 28.0, -5.0), 13.0), ((27.0, 28.0, -3.0), 16.0), ((-15.0, 20.0, 5.0), 15.0),
          ((10.0, 17.0, 9.0), 14.5), ((-31.0, 9.0, 11.0), 14.0), ((34.0, 12.0, 9.0), 11.5), ((-6.0, 6.0, 17.0), 11.5)]


def plates():
    """Plate coral climbing a reef head like shelves, the back ones highest."""
    baked = Baked((-44, -2, -40), (44, 58, 38))
    for k, (at, wide) in enumerate(PLATES):
        at, w, measure = plate(at, wide, 200 + k, 0.006 * -at[0])
        baked.stamp(at - (w * 1.2, 14, w * 1.2), at + (w * 1.2, 5, w * 1.2), measure, 0)
    colony(baked, 30, (0, 40, -25), (15, 18, 5), [(-5, 22, -25), (6, 22, -25)], 1.6, 2.8, 1, 420, kill=3.5)
    colony(baked, 31, (16, 6, 21), (11, 8, 7), [(10, 0, 21), (21, 0, 21)], 1.9, 3.0, 1, 320, kill=3.3)
    colony(baked, 32, (-25, 3, 26), (17, 4.5, 6), [(-35, 0, 26), (-25, 0, 26), (-15, 0, 26)], 1.5, 2.6, 2, 380, kill=2.9)
    colony(baked, 33, (35, 4, 22), (9, 6, 7), [(31, 0, 23), (38, 0, 21)], 1.5, 2.6, 2, 300, kill=2.9)
    colony(baked, 35, (-1, 3, 28), (9, 4, 4), [(-4, 0, 28), (4, 0, 28)], 1.5, 2.4, 2, 200, kill=2.9)

    def head(p):
        return sd_ellipsoid(p - np.array([0, 2.0, -9.0]), (40.0, 35.0, 16.0)) + (fbm(p * 0.16, 3, 31) - 0.5) * 5.0

    small = coral_paint(baked, 41, [("plate", "plate", "plate"), ("pink", "pink", "pink_tip"),
                                    ("finger", "finger", "finger_tip")], 12.0)

    def paint(pl, pw, n):
        mats, mult = small(pl, pw, n)
        own = baked.kinds(pl) == 0
        rim = baked.tips(pl)
        grain = fbm(pl * 0.35, 3, 33)
        rings = 0.5 + 0.5 * np.sin(rim * 1.5 + 4.0 * grain)
        mats[own & (rim > 3.5 + 12 * noise(pl * 0.7, 38))] = "plate_deep"
        mats[own & (rim < 0.9 + 1.0 * grain)] = "plate_rim"
        mats[own & (n[:, 1] < 0.1)] = "plate_under"
        mult[own] = (0.74 + 0.24 * polyps(pl, 34, 0.5) + 0.16 * rings + 0.16 * (noise(pl * 1.1, 37) - 0.5))[own]
        return mats, mult

    sc = Scene(coral_materials())
    sc.add(Shape(head, "dead", obj=1, paint=lambda pl, pw, n: (
        np.where(fbm(pw * 0.3, 3, 35) > 0.55, "algae", "dead").astype(object), 0.7 + 0.4 * noise(pl * 0.8, 36))))
    sc.add(Shape(baked.sd, "plate", obj=0, paint=paint, bump=lambda p: 0.45 * polyps(p, 34, 0.55), bump_k=0.8))
    return finish(sc, 64, 64, "block-2b")


def ship_materials():
    return dict(coral_materials(), **{
        "plank": mat([WO[0], WO[1], "#b07c48", SA[2]], 0.5, albedo=1.35, ks=0.06),
        "plank_dark": mat(["#33251e", WO[0], WO[1], "#8e6440"], 0.55, albedo=1.35),
        "trim": mat([WO[0], GO[0], GO[1], GO[2]], 0.5, albedo=1.15, ks=0.2),
        "deck": mat([WO[0], "#8a6a48", SA[1], SA[2]], 0.5, albedo=1.15),
        "hold": mat([INK, "#131a28", "#1e2430"], 0.5, albedo=0.8),
        "rib": mat([WO[0], WO[1], "#a87848"], 0.6, albedo=1.9),
        "glass": mat([TE[0], TE[1], TE[2]], 0.6, albedo=1.3, ks=0.5),
        "spar": mat([INK, WO[0], WO[1], "#a87848"], 0.66, albedo=1.2),
        "rope": mat([WO[0], SA[0], SA[1]], 0.5, albedo=1.2),
        "sail": mat([SA[1], SA[2], SA[3], "#f4e6c4"], 0.7, albedo=1.2),
        "sail_stain": mat([SA[0], SA[1], SA[2]], 0.7, albedo=1.2),
        "weed": mat([KE[0], KE[1], KE[2]], 0.5, albedo=1.2),
    })


SHIP_L, SHIP_B = 35.0, 15.0
TALL = np.array([1.0, 1.9, 1.0])  # Stretched upwards: its block is square.


def ship_width(x, y):
    u = x / SHIP_L
    fore, aft = np.clip((u - 0.15) / 0.85, 0, 1), np.clip((-u - 0.3) / 0.7, 0, 1)
    plan = np.maximum(1 - fore ** 2.3, 0.0) ** 0.75 * (1 - 0.2 * aft ** 2)
    low = np.clip(y / 15.0, 0.0, 1.0)
    return SHIP_B * plan * (0.3 + 0.7 * low ** (0.45 + 0.7 * fore)) * (1 - 0.01 * np.clip(y - 15, 0, 20))


def ship_rail(x):
    u = x / SHIP_L
    return 16.0 + 3.0 * u * u + 7.0 * (u < -0.34) + 5.0 * (u < -0.7) + 4.5 * (u > 0.56)


def ship_hull(p):
    p = p / TALL
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    wide, rail = ship_width(x, y), ship_rail(x)
    rail = rail - 5.0 * np.clip(noise(np.stack([x * 0.45, 0 * x, np.sign(z) * 3], -1), 51) - 0.62, 0, 1) * 2.0
    ends = np.maximum(x - SHIP_L * (0.84 + 0.16 * np.clip(y / 18, 0, 1)), -x - SHIP_L * (0.9 + 0.1 * np.clip(y / 26, 0, 1)))
    side = np.abs(z) - wide
    out = np.maximum(np.maximum(side * 0.75, ends * 0.9), np.maximum(y - rail, -y))
    well = np.maximum(np.maximum(side + 1.3, ends + 1.3), ship_rail(x) - 3.4 - y)
    d = np.maximum(out, -well * 0.75)
    torn = sd_ellipsoid(p - np.array([8.0, 8.5, 14.0]), (9.0, 5.5, 6.0)) + (noise(p * 0.5, 52) - 0.5) * 3.5
    return np.maximum(d, -torn) * 0.8


PORTS = (-27.0, -18.5, -9.5, 24.0)


def ship_paint(pl, pw, n):
    pl = pl / TALL
    x, y, z = pl[:, 0], pl[:, 1], pl[:, 2]
    rail = ship_rail(x)
    row = np.floor((y - 0.07 * x * x / SHIP_L) / 2.1)
    frac = (y - 0.07 * x * x / SHIP_L) / 2.1 - row
    butt = np.mod(x + rand1(row, 3) * 11.0, 11.0) < 0.5
    grain = noise(np.stack([x * 0.35, y * 2.2, z * 0.35], -1), 53)
    mats = np.full(len(pl), "plank", dtype=object)
    mult = (0.8 + 0.3 * rand1(row, 4)) * (0.82 + 0.34 * grain)
    mult[(frac < 0.2) | butt] *= 0.62
    inner = np.abs(z) < ship_width(x, y) - 1.0
    deck = inner & (n[:, 1] > 0.5)
    mats[deck] = "deck"
    board = np.mod(z / 1.9, 1.0)
    mult[deck] = ((0.84 + 0.3 * rand1(np.floor(z / 1.9), 5)) * np.where(board < 0.2, 0.7, 1.0))[deck]
    hold = inner & (y < rail - 4.6) & (x > -3) & (x < 19) & (np.abs(x + SHIP_L) > 1)
    mats[hold] = "hold"
    mats[hold & (np.mod(x, 4.2) < 1.7)] = "rib"
    shell = ~inner
    mats[shell & (np.abs(y - 13.4 - 0.07 * x * x / SHIP_L) < 0.75)] = "trim"
    mats[shell & (y > rail - 1.1)] = "trim"
    mats[shell & (y < 4.0 + 2.5 * noise(pl * 0.3, 54))] = "plank_dark"
    side = shell & (np.abs(n[:, 0]) < 0.8)
    for at in PORTS:
        mid = 9.6 + 0.07 * at * at / SHIP_L
        frame = np.maximum(np.abs(x - at), np.abs(y - mid))
        mats[side & (frame < 2.1)] = "trim"
        mats[side & (frame < 1.35)] = "hold"
    for at in (-31.0, -25.5, -20.0, -15.0):
        frame = np.maximum(np.abs(x - at), np.abs(y - 20.6) * 0.8)
        mats[side & (frame < 1.9)] = "trim"
        mats[side & (frame < 1.15)] = "glass"
    stern = shell & (x < -SHIP_L * 0.9)
    for cz in (-6.0, -2.0, 2.0, 6.0):
        for cy, high in ((20.6, 2.3), (13.6, 1.9)):
            frame = np.maximum(np.abs(z - cz) * 1.4, np.abs(y - cy) * 2.1 / high)
            mats[stern & (frame < 2.6)] = "trim"
            mats[stern & (frame < 1.6)] = "glass"
    grown = fbm(pw * 0.22, 3, 55)
    mats[(grown > 0.63) & ~hold & (mats != "glass") & (y < 15)] = "weed"
    mats[deck & (grown > 0.6)] = "weed"
    mats[(noise(pw * 1.2, 56) > 0.86) & shell & (y < 9)] = "barnacle"
    return mats, mult


def sail_sd(wide, tall, seed, holes, rag=0.3):
    def sd(p):
        x, y = p[:, 0], p[:, 1]
        k = np.clip(-y / tall, 0, 1)
        belly = 3.0 * np.sin(k * math.pi) * np.cos(np.clip(x / wide, -1, 1) * 1.3) + 0.5 * np.sin(x * 0.9)
        sheet = np.abs(p[:, 2] - belly) - 0.6
        foot = tall * (1 - rag * 1.5 * noise(np.stack([x * 0.4, 0 * x, 0 * x], -1), seed))
        edge = np.maximum(np.abs(x) - wide * (1 - 0.06 * np.sin(k * math.pi)), np.maximum(y, -y - foot))
        torn = np.stack([r - np.hypot(x - hx * wide, (y + hy * tall) / 1.5) for hx, hy, r in holes], 0).max(0)
        return np.maximum(np.maximum(sheet, edge), torn + (noise(p * 0.7, seed + 1) - 0.5) * 2.0) * 0.6
    return sd


def sail_paint(wide, seed):
    def f(pl, pw, n):
        seam = np.mod(pl[:, 0] + wide, 5.0) < 0.7
        stain = fbm(pl * np.array([0.25, 0.09, 0.25]), 3, seed)
        mats = np.full(len(pl), "sail", dtype=object)
        mats[stain > 0.56] = "sail_stain"
        mats[(stain < 0.34) & (pl[:, 1] < -4)] = "weed"
        return mats, np.where(seam, 0.8, 1.0) * (0.86 + 0.26 * noise(pl * np.array([1.4, 0.3, 1.0]), seed + 2))
    return f


def wreck():
    """Its sails are still up because the top of the block is as solid as the
    hull."""
    sc = Scene(ship_materials())
    lie = rot(yaw=-13) @ rot(roll=5) @ rot(pitch=-4)
    at = np.array([0.0, -2.0, 0.0])

    def put(sdf, kind, local=(0, 0, 0), R=None, obj=None, paint=None):
        sc.add(Shape(sdf, kind, at=at + lie @ np.asarray(local, float), R=lie if R is None else lie @ R, obj=obj,
                     paint=paint))

    def spar(pl, pw, n):
        return (np.where(fbm(pw * 0.35, 3, 58) > 0.64, "weed", "spar").astype(object),
                0.8 + 0.4 * noise(pl * np.array([1.5, 0.4, 1.5]), 57))

    put(ship_hull, "plank", obj=0, paint=ship_paint)
    for k, (x, top, lean, r, yard, wide, tall, tip, seed, holes) in enumerate([
            (0.0, 87.0, 1.0, 2.1, 82.0, 21.0, 38.0, 3, 61, [(-0.5, 0.55, 2.4), (0.45, 0.75, 2.0)]),
            (23.0, 84.0, -4.0, 1.9, 79.0, 17.5, 35.0, -4, 71, [(0.35, 0.5, 2.2)]),
            (-25.0, 84.0, 3.0, 1.9, 79.0, 15.0, 25.0, -3, 81, [(-0.3, 0.6, 1.9)])]):
        tilt = rot(roll=lean)
        foot = np.array([x, 23.0, 0.0])
        put(lambda p, top=top, r=r: np.maximum(
            sd_capsule(p, (0, 0, 0), (0, top - 23, 0), r), p[:, 1] - (top - 24) - p[:, 0] * 1.2), "spar", foot, tilt,
            1 + k, spar)
        hang = tilt @ rot(yaw=8) @ rot(roll=tip)
        local = foot + tilt @ np.array([0, yard - 23, 0]) + np.array([0, 0, 2.4])
        put(lambda p, w=wide: sd_capsule(p, (-w - 1.5, 0.6, 0), (w + 1.5, 0.6, 0), 1.1), "spar", local, hang, 5 + k, spar)
        put(sail_sd(wide, tall, seed, holes), "sail", local, hang, 10 + k, sail_paint(wide, seed + 3))
    put(lambda p: sd_capsule(p, (0, 0, 0), (10, 9, 0), 1.4), "spar", (SHIP_L - 5, 39, 0), None, 20, spar)
    for k, (a, b) in enumerate([((-24, 78, 0), (-33, 56, 12)), ((0, 82, 0), (-10, 34, 14)), ((0, 82, 0), (-4, 33, 14)),
                                ((24, 78, 0), (16, 34, 12)), ((26, 80, 0), (39, 50, 0))]):
        put(lambda p, a=a, b=b: sd_capsule(p, a, b, 0.55), "rope", obj=30 + k)

    baked = Baked((-48, -2, -6), (48, 22, 50))
    for k, (x, z, w, h, kind) in enumerate([(-34, 13, 7, 10, 0), (-22, 18, 9, 6, 1), (-5, 21, 10, 5, 2), (11, 23, 9, 5, 0),
                                            (26, 24, 8, 6, 2), (37, 16, 6, 12, 1)]):
        colony(baked, 300 + k, (x, h, z), (w, h, 5), [(x - w / 2, 0, z), (x + w / 2, 0, z)], 1.6, 2.8, kind, 260, kill=3.1)
    sc.add(Shape(baked.sd, "finger", obj=50, paint=coral_paint(
        baked, 91, [("finger", "finger", "finger_tip"), ("stag", "stag", "stag_tip"), ("pink", "pink", "pink_tip")], 12.0)))
    rocks(sc, [((-25.0, 0.0, 14.0), (16.0, 6.0, 8.0)), ((-4.0, 0.0, 17.0), (19.0, 5.0, 9.0)),
               ((18.0, 0.0, 19.0), (16.0, 5.0, 9.0)), ((33.0, 0.0, 16.0), (10.0, 7.0, 9.0))], 40, seed=90)
    return finish(sc, 64, 64, "block-2c")


PROPS = {
    "block-2a": staghorn,
    "block-2b": plates,
    "block-2c": wreck,
}


def main(names=None):
    for n in names or list(PROPS):
        PROPS[n]()


if __name__ == "__main__":
    main(sys.argv[1:])
