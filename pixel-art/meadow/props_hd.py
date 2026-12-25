"""New meadow props, rendered with pixr.py in the act's grade
(props_common.finish: photo-real, a contact shadow baked in).

  block-2a  64x64  dark shrubs: yew, boxwood and berried holly packed together
                   (replaced the user's bright bush, asked 2026-12-25)
  block-2f  64x64  hay bales: three round bales stacked, twine, spiral faces
  block-2g  64x64  woodpile: stacked logs, end grain toward the viewer
  block-3c  48x48  mossy stump: sawn top with rings, roots, bracket fungi
  block-3d  48x48  split boulder: one big rock in the purple slate's colours
                   (block-3b), cracked in two, the halves leaning apart, grass

python3 props_hd.py [name ...]  -> out/environment/<name>.png, previews/hd_*.png
"""
import math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))

from pixr import (Material, Scene, Shape, sd_box, sd_cyl, sd_capsule, sd_ellipsoid, smin, rot, noise, fbm, cells)
from palette import RAMPS, INK, SHADOW
import props_common as pc
from props_common import tube, radial, rand1

ACT = "meadow"
G, SA, E, ST, BK, SU, SK, RO = (RAMPS[k] for k in ("grass", "sage", "earth", "stone", "bark", "sun", "sky", "rose"))
SH = SHADOW


def mat(ramp, at=0.7, **kw):
    m = Material(ramp, **kw)
    m.albedo_at = at
    return m


def materials():
    return {
        "straw": mat([INK, E[0], E[2], SU[0], E[4], SU[1], SU[2]], 0.54, albedo=1.05, ks=0.08, dither=0.5),
        "straw_dark": mat([INK, E[0], E[1], E[2], SU[0], SU[1]], 0.62, albedo=0.95),
        "bleached": mat([E[1], E[3], SU[1], E[4], SU[2], ST[4]], 0.6, albedo=1.0),
        "twine": mat([INK, BK[0], E[1], E[2]], 0.6, albedo=0.85, ks=0.1),
        "bark": mat([INK, SH, BK[0], BK[1], E[1], E[2]], 0.66, albedo=1.0, ks=0.05),
        "sapwood": mat([BK[0], E[1], E[2], E[3], E[4], ST[4]], 0.78, albedo=1.4),
        "heartwood": mat([INK, BK[0], BK[1], E[1], E[2], E[3]], 0.72, albedo=1.25),
        "split": mat([E[1], E[2], E[3], E[4], ST[4]], 0.72, albedo=0.95),
        "moss": mat([INK, G[0], G[1], G[2], G[3], G[4]], 0.6, albedo=0.95, ks=0.05),
        "lichen": mat([SA[0], SA[1], SA[2], G[4], G[5]], 0.75, albedo=0.95),
        "fungus": mat([BK[0], E[1], E[3], E[4], ST[4]], 0.7, albedo=0.95, ks=0.12),
        # Slate in the colours of the user's purple rock (block-3b), sampled
        # from its pixels: cool violet in shadow, warm mauve where lit.
        "slate": mat(["#2a272e", "#3e3544", "#4d4256", "#5a526a", "#7d6f6b", "#9c8688"], 0.6,
                     albedo=1.1, ks=0.12, shin=12, dither=0.4),
        "slate_top": mat(["#3e3544", "#5a526a", "#7d6f6b", "#9c8688", "#b59f8b"], 0.55, albedo=1.05, ks=0.1),
        "slate_dark": mat(["#2a272e", "#2f2b33", "#3e3544", "#4d4256", "#5a526a"], 0.6, albedo=1.0),
        "grass": mat([INK, G[0], G[1], G[2], G[3], G[4]], 0.62, albedo=0.95, ks=0.1),
        "leaf": mat([INK, G[0], G[1], G[2], G[3], G[4]], 0.6, albedo=0.95, ks=0.15, shin=12),
        "flower": mat([SU[0], SU[1], SU[2], "#fbf0b0"], 0.55, albedo=1.15),
        # Dark shrubs (block-2a): deeper than the ground's greens so they stand
        # off it. Yew blue-green, boxwood deep green, holly glossy and darkest.
        "yew": mat([INK, "#14241a", "#1e3a24", "#2b4f30", "#3f6a3e", "#5f8a52"], 0.55, albedo=1.05, ks=0.08),
        "box": mat([INK, "#22381c", G[0], G[1], G[2], G[3]], 0.5, albedo=1.05, ks=0.1),
        "holly": mat([INK, "#1a2c18", "#233f1f", G[0], "#4e6e38", "#7a9a58"], 0.62, albedo=1.05, ks=0.55, shin=26),
        "shade_leaf": mat([INK, SH, "#1d3027", SA[0], G[0]], 0.6, albedo=0.95),
        "berry": mat([RO[0], RO[1], "#e8705a", "#f6b49a"], 0.3, albedo=1.15, ks=0.6, shin=28),
    }


def finish(sc, w, h, name, **kw):
    return pc.finish(sc, w, h, name, ACT, **kw)


# ---------------------------------------------------------------------------
# Dark shrubs (replaced the user's bright bush, asked 2026-12-25): a yew, a
# boxwood and a holly with berries, packed together, leafy clumps on each.

def shrub_clumps(radii, seed, clump_r=(4.2, 6.2), count=26):
    """Leaf-clump centres packed over a dome (golden-angle spiral over its
    upper surface, pulled in a little), and each clump's radius."""
    rng = np.random.default_rng(seed)
    rx, ry, rz = radii
    pts, rs = [], []
    for i in range(count):
        t = (i + 0.5) / count
        y = 1 - t * 1.05                          # top down to just below the middle
        r = math.sqrt(max(0.0, 1 - y * y))
        a = i * 2.39996 + rng.uniform(-0.3, 0.3)
        k = rng.uniform(0.82, 0.98)
        pts.append((math.cos(a) * r * rx * k, ry * 0.85 + y * ry * k, math.sin(a) * r * rz * k))
        rs.append(rng.uniform(*clump_r))
    pts.append((0.0, ry * 0.75, 0.0)); rs.append(min(rx, ry, rz) * 0.6)   # the core
    return np.array(pts), np.array(rs)


def shrub_sd(centres, rs, seed):
    def sd(p):
        d = np.linalg.norm(p[:, None, :] - centres[None], axis=-1) - rs[None]
        d = d.min(1)
        d = d + (noise(p * 0.95, seed + 1) - 0.5) * 1.1     # ragged with small leaves
        return np.maximum(d, -p[:, 1] - 0.5)
    return sd


def shrub_paint(base, centres, rs, seed):
    tone = 0.86 + 0.28 * rand1(np.arange(len(centres)), seed)     # each clump a little different
    def f(pl, pw, n):
        d = np.linalg.norm(pl[:, None, :] - centres[None], axis=-1) - rs[None]
        who = d.argmin(1)
        ds = np.sort(d, 1)
        mats = np.full(len(pl), base, dtype=object)
        leaf = noise(pl * 1.5, seed + 2)
        mult = tone[who] * (0.88 + 0.24 * leaf)
        # Shade in the crevices where one clump meets the next.
        mult *= 0.5 + 0.5 * np.clip((ds[:, 1] - ds[:, 0]) / 1.6, 0, 1)
        mult[leaf > 0.82] *= 1.12                   # a leaf catching the light
        # Deep shade low down, under the skirt.
        mats[(pw[:, 1] < 2.5) & (noise(pw * 0.8, seed + 3) > 0.35)] = "shade_leaf"
        return mats, mult
    return f


def dark_shrubs():
    sc = Scene(materials())
    # (base x, z), radii (x, y, z), material, seed, berries
    shrubs = [((-11.5, -12.0), (14.5, 29.0, 11.0), "yew", 1, 0.0),
              ((12.5, -9.5), (13.5, 24.0, 10.5), "box", 2, 0.0),
              ((0.5, 5.5), (14.0, 14.0, 10.0), "holly", 3, 0.13),
              ((-19.5, 8.5), (8.5, 8.5, 7.0), "box", 4, 0.0),
              ((20.0, 7.5), (8.0, 9.5, 7.0), "yew", 5, 0.0)]
    for k, ((x, z), radii, m, seed, berries) in enumerate(shrubs):
        small = radii[0] < 10
        centres, rs = shrub_clumps(radii, seed, (3.8, 5.0) if small else (5.6, 7.4), 9 if small else 17)
        sc.add(Shape(shrub_sd(centres, rs, seed), m, at=(x, 0.0, z), obj=k,
                     paint=shrub_paint(m, centres, rs, seed),
                     bump=lambda p, s=seed: 0.35 * noise(p * 1.4, s + 7), bump_k=1.2))
        if berries:
            # Little bunches of red berries on the clumps facing the viewer.
            rng = np.random.default_rng(seed + 50)
            pts = []
            for c, r in zip(centres[:-1], rs[:-1]):
                if c[2] > 0 and rng.uniform() < berries * 5:
                    face = np.array([rng.uniform(-0.5, 0.5), 0.55, 0.8]); face /= np.linalg.norm(face)
                    for j in range(int(rng.integers(2, 4))):
                        pts.append(np.array([x, 0.0, z]) + c + face * (r - 0.2) + rng.uniform(-1.1, 1.1, 3) * [1, 0.6, 0.3])
            if pts:
                pts = np.array(pts)
                sc.add(Shape(lambda p, pts=pts: np.linalg.norm(p[:, None, :] - pts[None], axis=-1).min(1) - 0.85,
                             "berry", obj=40 + k))
    return finish(sc, 64, 64, "block-2a")


# ---------------------------------------------------------------------------
# Hay bales: three round bales, two below and one on top.

BALE_R, BALE_HALF = 13.0, 10.0


def bale_sd(seed):
    def sd(p):
        fray = (fbm(p * 0.45 + seed * 3.3, 3, seed) - 0.5) * 0.7
        return sd_cyl(p, BALE_R, BALE_HALF, 3.0) + fray
    return sd


def bale_bump(seed):
    def h(p):
        r, ang = radial(p)
        side = np.abs(p[:, 1]) < BALE_HALF - 1.5
        fibre = noise(np.stack([ang * BALE_R * 0.18, p[:, 1] * 2.6, r * 0.3], -1), seed + 1)
        spiral = np.sin((r / 1.25 + ang / (2 * math.pi)) * 2 * math.pi)
        return np.where(side, 0.35 * fibre, 0.22 * spiral + 0.15 * noise(p * 1.8, seed + 2))
    return h


def bale_paint(seed):
    def f(pl, pw, n):
        r, ang = radial(pl)
        y = pl[:, 1]
        face = np.abs(y) > BALE_HALF - 1.2
        mats = np.full(len(pl), "straw", dtype=object)
        mult = np.ones(len(pl))
        # The curved side: straw fibres running round the roll.
        fibre = noise(np.stack([ang * BALE_R * 0.2, y * 3.1, r * 0.2], -1), seed + 3)
        streak = noise(np.stack([ang * BALE_R * 0.08, y * 1.3, r * 0.1], -1), seed + 4)
        mult[~face] *= 0.72 + 0.42 * fibre[~face] + 0.12 * (streak[~face] - 0.5)
        mats[~face & (streak < 0.28)] = "straw_dark"
        # Twine bands round the roll.
        for b in (-BALE_HALF * 0.45, BALE_HALF * 0.1, BALE_HALF * 0.62):
            band = ~face & (np.abs(y - b - 0.4 * np.sin(ang * 2 + seed)) < 0.42)
            mats[band] = "twine"
            mult[band] *= 1.05
        # The flat faces: the rolled-up spiral, darker toward the core.
        phase = np.mod(r / 1.25 + ang / (2 * math.pi), 1.0)
        mult[face & (phase < 0.22)] *= 0.62
        mult[face & (phase > 0.75)] *= 1.08
        mult[face] *= 0.8 + 0.2 * np.clip(r[face] / BALE_R, 0, 1) + 0.2 * (noise(pl[face] * 2.2, seed + 5) - 0.5)
        mats[face & (r < 2.2)] = "straw_dark"
        # Sun-bleached straw on the upward faces.
        up = (n[:, 1] > 0.6) & (fbm(pw * 0.25, 3, seed + 6) > 0.6)
        mats[up & (mats == "straw")] = "bleached"
        return mats, mult
    return f


def hay_bales():
    sc = Scene(materials())
    lying = rot(pitch=90)
    dy = math.sqrt((2 * BALE_R) ** 2 - (BALE_R + 0.6) ** 2)
    bales = [(-BALE_R - 0.6, BALE_R, 0.5, 5.0, 1), (BALE_R + 0.6, BALE_R, 1.8, -4.0, 2),
             (0.3, BALE_R + dy - 0.4, -1.5, 3.0, 3)]
    for i, (x, y, z, yaw, seed) in enumerate(bales):
        sc.add(Shape(bale_sd(seed), "straw", at=(x, y, z), R=rot(yaw=yaw) @ lying, obj=i,
                     paint=bale_paint(seed), bump=bale_bump(seed), bump_k=1.2))
    # Loose straw dropped on the ground in front.
    rng = np.random.default_rng(4)
    for k in range(7):
        x0, z0 = rng.uniform(-24, 22), rng.uniform(11, 15)
        a = rng.uniform(0, math.pi)
        L = rng.uniform(2.5, 4.5)
        sc.add(Shape(lambda p, a0=(x0, 0.45, z0), b0=(x0 + math.cos(a) * L, 0.45, z0 + math.sin(a) * L * 0.5):
                     sd_capsule(p, a0, b0, 0.5), "bleached", obj=10 + k))
    return finish(sc, 64, 64, "block-2f")


# ---------------------------------------------------------------------------
# Woodpile: logs stacked in a low pyramid, their sawn ends toward the viewer.

LOG_HALF = 6.5


def log_sd(r, split=None, seed=0):
    def sd(p):
        d = sd_cyl(p, r, LOG_HALF, 0.6) + (noise(p * 0.8, seed) - 0.5) * 0.35
        if split is not None:
            nx, nz, off = split
            d = np.maximum(d, p[:, 0] * nx + p[:, 2] * nz - off)
        return d
    return sd


def log_paint(r_log, seed, split=None):
    def f(pl, pw, n):
        r, ang = radial(pl)
        y = pl[:, 1]
        end = np.abs(y) > LOG_HALF - 0.9
        mats = np.full(len(pl), "bark", dtype=object)
        mult = np.ones(len(pl))
        # Bark: deep fissures running along the log.
        fis = noise(np.stack([ang * r_log * 0.9, y * 0.22, r * 0.1], -1), seed + 1)
        mult[~end] *= 0.6 + 0.6 * fis[~end]
        mult[~end & (fis < 0.3)] *= 0.6
        # Sawn ends: growth rings, dark heart, radial checks, a bark rim.
        wob = (noise(np.stack([pl[:, 0] * 0.5, pl[:, 2] * 0.5, y * 0.1], -1), seed + 2) - 0.5) * 1.2
        rings = np.sin((r + wob) * 2.6)
        heart = end & (r < r_log * 0.45)
        mats[end] = "sapwood"
        mats[heart] = "heartwood"
        mult[end] *= 0.88 + 0.12 * rings[end]
        mult[end & (rings < -0.75)] *= 0.82
        check = end & (np.abs(np.sin(ang * 1.5 + seed)) < 0.07) & (r < r_log * 0.85) & (r > 0.6)
        mult[check] *= 0.45
        mats[end & (r > r_log - 0.95)] = "bark"
        mult[end] *= 0.92 + 0.16 * noise(pl[end] * 2.4, seed + 3)
        if split is not None:
            nx, nz, off = split
            face = np.abs(pl[:, 0] * nx + pl[:, 2] * nz - off) < 0.35
            mats[face & ~end] = "split"
            grain = noise(np.stack([pl[:, 0] * 2.5, y * 0.3, pl[:, 2] * 2.5], -1), seed + 4)
            mult[face & ~end] = 0.85 + 0.3 * grain[face & ~end]
        # Moss and lichen on the tops of the old ones.
        top = (n[:, 1] > 0.7) & ~end
        mats[top & (fbm(pw * 0.3, 3, seed + 5) > 0.62)] = "moss"
        mats[top & (noise(pw * 1.1, seed + 6) > 0.85)] = "lichen"
        return mats, mult
    return f


def woodpile():
    sc = Scene(materials())
    rng = np.random.default_rng(11)
    lying = rot(pitch=90)
    rows = [(5, 4.6), (4, 4.6), (5, 4.5), (4, 4.5), (5, 4.4), (4, 4.4), (3, 4.3)]
    pitch = 9.1
    obj = 0
    y = 0.0
    for row, (count, r) in enumerate(rows):
        y = (r if row == 0 else y + r * 1.72)
        x0 = -(count - 1) * pitch / 2
        for i in range(count):
            rr = r * rng.uniform(0.88, 1.1)
            x = x0 + i * pitch + rng.uniform(-0.6, 0.6)
            z = rng.uniform(-1.6, 1.6) + (0.8 if row % 2 else 0.0)
            split = None
            if rng.uniform() < 0.15 and row < 5:
                a = rng.uniform(0, 2 * math.pi)
                split = (math.cos(a), math.sin(a), rr * rng.uniform(0.1, 0.45))
            R = rot(yaw=rng.uniform(-4, 4)) @ lying @ rot(yaw=rng.uniform(0, 360))
            seed = obj * 7 + 1
            sc.add(Shape(log_sd(rr, split, seed), "bark", at=(x, y + rng.uniform(-0.3, 0.3), z), R=R, obj=obj,
                         paint=log_paint(rr, seed, split)))
            obj += 1
    # Stakes at the ends holding the stack in.
    for k, x in enumerate((-23.5, 23.5)):
        sc.add(Shape(lambda p: sd_cyl(p, 1.5, 26.0, 0.5) + (noise(p * 0.9, 70 + k) - 0.5) * 0.4, "bark",
                     at=(x, 25.0, 0.5), R=rot(roll=-4 if x < 0 else 4), obj=60 + k,
                     paint=lambda pl, pw, n: (None, 0.7 + 0.5 * noise(np.stack([pl[:, 0] * 2, pl[:, 1] * 0.3, pl[:, 2] * 2], -1), 72))))
    # A log that rolled off, lying across the front.
    R = rot(yaw=78) @ lying
    sc.add(Shape(log_sd(4.0, None, 99), "bark", at=(13.5, 4.0, 12.0), R=R, obj=obj, paint=log_paint(4.0, 99)))
    return finish(sc, 64, 64, "block-2g")


# ---------------------------------------------------------------------------
# Mossy stump: sawn off long ago, roots gripping the ground, bracket fungi.

STUMP_R = 11.5


def stump_sd(p):
    cut = np.array([0.12, 1.0, -0.06]); cut /= np.linalg.norm(cut)
    trunk = sd_cyl(p - np.array([0, 9.0, 0]), STUMP_R, 9.0, 1.2)
    trunk = np.maximum(trunk, p @ cut - 16.5)
    d = trunk
    for k in range(6):
        a = k * 2 * math.pi / 6 + 0.35 + 0.25 * math.sin(k * 2.7)
        L = 17.5 + 2.5 * math.sin(k * 1.9)
        root = tube([(math.cos(a) * 7, 6.5, math.sin(a) * 7), (math.cos(a) * 13, 2.2, math.sin(a) * 13),
                     (math.cos(a + 0.12) * L, -0.6, math.sin(a + 0.12) * L)], [3.6, 2.4, 1.2])(p)
        d = smin(d, root, 2.5)
    d = d + (fbm(p * 0.35, 3, 31) - 0.5) * 1.4
    return np.maximum(d, -p[:, 1] - 0.4)


def stump_paint(pl, pw, n):
    r, ang = radial(pl)
    top = (n[:, 1] > 0.8) & (pl[:, 1] > 13.0)
    mats = np.full(len(pl), "bark", dtype=object)
    mult = np.ones(len(pl))
    fis = noise(np.stack([ang * STUMP_R * 0.8, pl[:, 1] * 0.25, r * 0.15], -1), 32)
    mult[~top] *= 0.55 + 0.65 * fis[~top]
    # The sawn top: grey weathered rings, a rotten dark heart, checks.
    wob = (noise(pl * 0.4, 33) - 0.5) * 1.6
    rings = np.sin((r + wob) * 2.2)
    mats[top] = "split"
    mats[top & (noise(pw * 0.5, 39) > 0.6)] = "bleached"
    mult[top] *= 0.78 + 0.16 * rings[top]
    rot_ = top & (r < 3.2 + 1.4 * noise(pl * 0.6, 34))
    mats[rot_] = "heartwood"
    mult[rot_] *= 0.55
    for a0 in (0.4, 2.3, 4.1):
        crack = top & (np.abs(np.sin(ang - a0)) < 0.05 + 0.02 * r / STUMP_R) & (np.cos(ang - a0) > 0) & (r > 2.5)
        mult[crack] *= 0.4
    mats[top & (r > STUMP_R - 1.4)] = "bark"
    # Moss: thick on the top rim and running down the back and the roots.
    moss = fbm(pw * 0.22, 4, 35)
    mats[(moss > 0.58) & ~top & ((n[:, 1] > 0.35) | (pl[:, 2] < -3))] = "moss"
    mats[top & (r > STUMP_R - 2.5) & (moss > 0.6)] = "moss"
    mats[(noise(pw * 0.9, 36) > 0.86) & (mats == "bark")] = "lichen"
    mult[mats == "moss"] *= 0.85 + 0.35 * noise(pw[mats == "moss"] * 2.0, 37)
    return mats, mult


def fungus_paint(seed):
    def f(pl, pw, n):
        r = np.linalg.norm(pl[:, [0, 2]], axis=-1)
        mats = np.full(len(pl), "fungus", dtype=object)
        mult = 0.85 + 0.2 * np.sin(r * 3.2 + seed)
        mult[n[:, 1] < -0.2] *= 0.6
        return mats, mult
    return f


def mossy_stump():
    sc = Scene(materials())
    sc.add(Shape(stump_sd, "bark", obj=0, paint=stump_paint,
                 bump=lambda p: 0.5 * noise(np.stack([np.arctan2(p[:, 2], p[:, 0]) * 9, p[:, 1] * 0.3, p[:, 0] * 0.0], -1), 38),
                 bump_k=1.0))
    # Bracket fungi stepping up the front right of the trunk.
    for k, (a, y, s) in enumerate([(0.55, 4.5, 1.0), (0.85, 7.6, 0.8), (0.35, 9.8, 0.65)]):
        at = (math.cos(a) * (STUMP_R + 0.6), y, math.sin(a) * (STUMP_R + 0.6))
        R = rot(yaw=-math.degrees(a) + 90, pitch=-8)
        sc.add(Shape(lambda p, s=s: np.maximum(sd_ellipsoid(p, (4.6 * s, 1.1 * s, 3.4 * s)), -p[:, 2] - 0.5),
                     "fungus", at=at, R=R, obj=1 + k, paint=fungus_paint(k)))
    return finish(sc, 48, 48, "block-3c")


# ---------------------------------------------------------------------------
# Split boulder: one big rounded rock in the colours of the user's purple
# slate (block-3b), cracked down the middle with the halves leaning apart,
# grass and buttercups round the foot.

SPLIT_N = np.array([1.0, 0.05, -0.15]) / np.linalg.norm([1.0, 0.05, -0.15])  # the crack's plane (seen edge on)


def boulder_sd(p):
    """A big rounded boulder, a little faceted, its surface knocked about."""
    q = p - np.array([0.0, 15.0, 0.0])
    d = sd_ellipsoid(q, (19.5, 19.0, 15.0))
    for n, r in [((-0.5, 0.75, 0.42), 16.5), ((0.62, 0.7, 0.35), 17.0), ((0.1, 0.45, 0.89), 13.0),
                 ((-0.85, 0.1, 0.5), 16.5), ((0.9, 0.05, -0.4), 17.5)]:
        n = np.array(n) / np.linalg.norm(n)
        d = np.maximum(d, q @ n - r)                       # flattened facets
    d = d + (fbm(p * 0.13, 4, 81) - 0.5) * 3.0
    d = d + np.maximum(noise(p * 0.45, 82) - 0.7, 0) * 2.6    # chips
    return np.maximum(d, -p[:, 1] - 0.5)


def boulder_half(side):
    """One half of the split boulder (side -1 left, +1 right): the boulder
    cut along the crack's plane (rough), leaning outward from its foot."""
    def sd(p):
        rough = (fbm(p * 0.35, 3, 83) - 0.5) * 1.2
        cut = -side * (p @ SPLIT_N) + 0.45 + rough * 0.6
        return np.maximum(boulder_sd(p), cut)
    return sd


def crack_paint(side, seed):
    base = slate_paint(seed, (0.2, 1.0, 0.15))
    def f(pl, pw, n):
        mats, mult = base(pl, pw, n)
        # The split faces: fresher, darker stone, without the weathering.
        face = np.abs(side * (pl @ SPLIT_N) - 0.45) < 1.0
        mats[face] = "slate_dark"
        mult[face] *= 0.9 + 0.2 * noise(pl[face] * 1.5, seed + 7)
        # Moss along the top of the crack and the boulder's crown.
        crown = (n[:, 1] > 0.7) & (fbm(pw * 0.25, 3, seed + 8) > 0.66)
        mats[crown] = "moss"
        return mats, mult
    return f


def slate_paint(seed, layer=(0.25, 1.0, 0.1)):
    ln = np.array(layer, float); ln /= np.linalg.norm(ln)
    def f(pl, pw, n):
        mats = np.full(len(pl), "slate", dtype=object)
        # The lit faces turn warm mauve, like the original rock's tops.
        top = (n @ np.array([-0.3, 1.0, 0.25]) > 0.8) & (fbm(pw * 0.3, 3, seed) > 0.45)
        mats[top] = "slate_top"
        # Cleavage layers: thin dark seams along one plane, some chipped.
        u = pl @ ln
        layer_ = np.mod(u / 2.3 + 0.4 * noise(pl * 0.3, seed + 1), 1.0)
        mult = 0.88 + 0.18 * noise(pl * 1.4, seed + 2)
        seam = layer_ < 0.1
        mats[seam] = "slate_dark"
        mult[seam] *= 0.75
        mult[(layer_ > 0.1) & (layer_ < 0.2)] *= 1.08
        mats[(noise(pw * 1.2, seed + 3) > 0.84) & (mats != "slate_dark")] = "lichen"
        mats[(pw[:, 1] < 2.5) & (fbm(pw * 0.5, 2, seed + 4) > 0.55)] = "moss"
        return mats, mult
    return f


def split_boulder():
    sc = Scene(materials())
    for k, side in enumerate((-1, 1)):
        # Each half leans out about its foot on the crack.
        R = rot(roll=-side * 2.5, yaw=side * 1.5)
        sc.add(Shape(boulder_half(side), "slate", at=(side * 0.3, 0.0, 0.0), R=R, obj=k, paint=crack_paint(side, 90 + k),
                     bump=lambda p, s=k: 0.5 * fbm(p * 0.5, 2, 95 + s), bump_k=1.3))
    # Grass tufts round the foot, a few buttercups in them.
    rng = np.random.default_rng(12)
    for k, (x, z) in enumerate([(-19.0, 7.0), (-10.0, 13.0), (-1.0, 15.0), (8.5, 13.5), (18.5, 7.5)]):
        blades = []
        for b in range(7):
            a = rng.uniform(-1.0, 1.0)
            L = rng.uniform(2.5, 4.5)
            base = np.array([x + rng.uniform(-1.6, 1.6), 0.0, z + rng.uniform(-1.0, 1.0)])
            blades.append((base, base + np.array([a * 1.6, L, rng.uniform(-0.6, 0.6)])))
        def tuft(p, blades=blades):
            d = None
            for a0, b0 in blades:
                e = sd_capsule(p, a0, b0, 0.55)
                d = e if d is None else np.minimum(d, e)
            return d
        sc.add(Shape(tuft, "grass", obj=20 + k, paint=lambda pl, pw, n: (None, 0.75 + 0.35 * np.clip(pw[:, 1] / 4, 0, 1))))
        if k % 2 == 0:
            sc.add(Shape(lambda p, c=np.array([x + 0.8, 3.6, z + 0.4]): sd_ellipsoid(p - c, (1.0, 0.6, 1.0)), "flower",
                         obj=30 + k))
    # Softer light than the other props: the rock keeps the original's gentle range.
    return finish(sc, 48, 48, "block-3d", contrast=1.35, exposure=1.35)


PROPS = {
    "block-2a": dark_shrubs,
    "block-2f": hay_bales,
    "block-2g": woodpile,
    "block-3c": mossy_stump,
    "block-3d": split_boulder,
}


def main(names=None):
    for n in names or list(PROPS):
        PROPS[n]()


if __name__ == "__main__":
    main(sys.argv[1:])
