"""New ocean props, rendered with pixr.py, put under a light water veil
(water.py, like the reef walls) and the act's grade.

  block-2e  64x64  brain coral: a big grooved dome, a violet sea fan, a red
                   ball coral, reef rocks
  block-2f  64x64  sunken ruins: a broken fluted column, a fallen drum,
                   barnacles, kelp ribbons, a sea star
  block-3d  48x48  treasure chest: half sunk in the sand, lid ajar, coins
  block-3e  48x48  amphorae: one stood in the sand, one lying broken

python3 props_hd.py [name ...]  -> out/environment/<name>.png, previews/hd_*.png
"""
import math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))

from pixr import (Material, Scene, Shape, sd_box, sd_cyl, sd_capsule, sd_ellipsoid, sd_torus, smin, rot, noise,
                  fbm, cells)
from palette import RAMPS, INK, SHADOW
from grade import grade
from water import veil
import props_common as pc
from props_common import tube, radial, rand1

ACT = "ocean"
WA, TE, SA, KE, CO, GO, VI, ST, WO = (RAMPS[k] for k in ("water", "teal", "sand", "kelp", "coral", "gold", "violet",
                                                         "stone", "wood"))
SH = SHADOW
VEIL = 0.26   # lighter than the floor's: props rise toward the light (walls_hd.py uses 0.28)


def mat(ramp, at=0.7, **kw):
    m = Material(ramp, **kw)
    m.albedo_at = at
    return m


def materials():
    return {
        "brain": mat([INK, "#5a4a2a", "#8e7a44", "#bca660", "#dccc88", "#eee4b0"], 0.66, albedo=1.0, ks=0.15),
        "brain_groove": mat([INK, "#3e3a24", "#5e6232", "#86884a"], 0.66, albedo=0.9),
        "fan": mat([INK, VI[0], VI[1], VI[2], "#d8b4ea"], 0.66, albedo=1.05, ks=0.1),
        "ball": mat([INK, CO[0], CO[1], CO[2], CO[3]], 0.62, albedo=1.0, ks=0.2),
        "rock": mat([INK, SH, ST[0], ST[1], ST[2]], 0.7, albedo=0.95, dither=0.5),
        "algae": mat([INK, KE[0], KE[1], KE[2], TE[2]], 0.62, albedo=0.95),
        "marble": mat([INK, ST[0], ST[1], ST[2], SA[3], ST[3]], 0.62, albedo=1.0, ks=0.12),
        "marble_dark": mat([INK, ST[0], ST[1], ST[2], SA[2]], 0.66, albedo=0.95),
        "barnacle": mat([INK, SA[0], SA[1], SA[3], ST[3]], 0.7, albedo=1.0, ks=0.2),
        "kelp": mat([INK, KE[0], KE[1], KE[2], GO[2]], 0.6, albedo=1.0, ks=0.25, shin=12),
        "star": mat([CO[0], CO[1], CO[2], CO[3], GO[2]], 0.6, albedo=1.05, ks=0.1),
        "wood": mat([INK, SH, WO[0], WO[1], SA[1], SA[2]], 0.6, albedo=0.95, dither=0.5),
        "wood_dark": mat([INK, SH, WO[0], WO[1]], 0.66, albedo=0.9),
        "iron": mat([INK, SH, ST[0], ST[1], ST[2]], 0.55, albedo=0.9, ks=0.35, shin=18),
        "rust": mat([INK, "#4e2a1e", "#7c4228", "#a86a3c"], 0.66, albedo=0.95),
        "gold": mat([INK, GO[0], GO[1], GO[2], ST[3]], 0.5, albedo=1.0, ks=0.45, shin=26),
        "pearl": mat([SA[2], SA[3], ST[3], "#f4f8f4"], 0.6, albedo=1.1, ks=0.8, shin=30),
        "dark": mat([INK, INK, SH, WA[0]], 0.5, albedo=0.6),
        "clay": mat([INK, "#5c2c1e", "#8e4a2c", "#b86c3e", "#d89a62", "#ecc08e"], 0.6, albedo=1.0, ks=0.1),
        "clay_dark": mat([INK, "#3e1e16", "#5c2c1e", "#8e4a2c"], 0.7, albedo=0.9),
        "sand": mat([SA[0], SA[1], SA[2], SA[3]], 0.62, albedo=0.95, dither=0.6),
    }


def finish(sc, w, h, name, **kw):
    return pc.finish(sc, w, h, name, ACT, overlay=_water, grade_it=False, **kw)


def _water(img, buf):
    """The water's veil, then the act's grade, over the opaque pixels."""
    solid = img[..., 3] == 255
    rgb = veil(img[solid, :3].astype(float), VEIL)
    img[solid, :3] = np.clip(np.round(grade(rgb)), 0, 255).astype(np.uint8)


# ---------------------------------------------------------------------------
# Brain coral.

def brain_sd(R, H, seed):
    def sd(p):
        d = sd_ellipsoid(p, (R, H, R * 0.88))
        lump = (fbm(p * 0.12 + seed, 3, seed) - 0.5) * 2.0
        return np.maximum(d + lump, -p[:, 1] - 1.0)
    return sd


def _maze(p, seed):
    """Meandering ridges: a domain-warped stripe pattern, 0 in the grooves."""
    warp = fbm(p * 0.09 + seed, 3, seed) * 9.0 + fbm(p * 0.21 + seed * 2, 2, seed + 1) * 3.0
    return np.abs(np.sin(p[:, 0] * 0.85 + p[:, 2] * 0.5 + p[:, 1] * 0.3 + warp * 1.3))


def brain_paint(seed):
    def f(pl, pw, n):
        m = _maze(pl, seed)
        mats = np.full(len(pl), "brain", dtype=object)
        groove = m < 0.32
        mats[groove] = "brain_groove"
        mult = 0.7 + 0.4 * m
        mult *= 0.92 + 0.16 * noise(pl * 2.0, seed + 3)
        mats[(pl[:, 1] < 1.8) & (fbm(pw * 0.5, 2, seed + 4) > 0.5)] = "algae"   # skirt of algae
        return mats, mult
    return f


def sea_fan_sd(p):
    # A flat, rounded fan standing up, a trunk at its foot; holes where the
    # lattice opens.
    q = p - np.array([0, 16.0, 0])
    disc = sd_ellipsoid(q, (14.0, 15.5, 0.8))
    ident, edge = cells(np.stack([p[:, 0] * 0.42, p[:, 1] * 0.36, p[:, 2] * 0.0], -1), 81)
    holes = 0.2 - edge * 2.2
    d = np.maximum(disc, holes)
    trunk = sd_capsule(p, (0, -0.5, 0), (0.6, 4.5, 0), 1.3)
    branches = tube([(0.6, 4.0, 0), (-5.0, 13.0, 0), (-7.5, 24.0, 0)], 0.6)(p)
    branches = np.minimum(branches, tube([(0.6, 4.0, 0), (6.0, 14.0, 0), (7.5, 25.0, 0)], 0.6)(p))
    branches = np.minimum(branches, tube([(0.6, 4.0, 0), (0.0, 17.0, 0), (1.0, 30.0, 0)], 0.6)(p))
    return np.minimum(np.minimum(d, trunk), branches)


def ball_sd(p):
    d = sd_ellipsoid(p - np.array([0, 5.0, 0]), (6.5, 6.0, 6.0))
    return d + 0.45 * (noise(p * 0.9, 91) - 0.5)


def ball_paint(pl, pw, n):
    _, edge = cells(pl * 0.75, 92)
    mult = 0.8 + 0.35 * np.clip(edge * 4, 0, 1)
    mats = np.full(len(pl), "ball", dtype=object)
    mats[edge < 0.06] = "brain_groove"
    return mats, mult


def rocks(sc, specs, obj0, seed=0):
    for k, (at, radii) in enumerate(specs):
        def sd(p, radii=radii, s=seed + k):
            return sd_ellipsoid(p, radii) + (fbm(p * 0.3 + s, 3, s) - 0.5) * 1.6
        def paint(pl, pw, n, s=seed + k):
            mats = np.full(len(pl), "rock", dtype=object)
            mats[(n[:, 1] > 0.5) & (fbm(pw * 0.35, 3, s + 5) > 0.55)] = "algae"
            return mats, 0.82 + 0.3 * noise(pl * 1.2, s + 6)
        sc.add(Shape(sd, "rock", at=at, obj=obj0 + k, paint=paint))


def brain_coral():
    sc = Scene(materials())
    sc.add(Shape(sea_fan_sd, "fan", at=(4.0, 5.0, -11.0), R=rot(yaw=-12, roll=-4), obj=0,
                 paint=lambda pl, pw, n: (None, 0.85 + 0.3 * noise(pl * 1.4, 82))))
    rocks(sc, [((7.0, 2.5, -9.0), (9.0, 6.0, 6.0)), ((-20.0, 1.5, 6.0), (5.0, 3.6, 4.0)),
               ((21.0, 1.2, 10.0), (4.0, 3.0, 3.4))], 10, seed=20)
    sc.add(Shape(brain_sd(17.0, 13.5, 3), "brain", at=(-5.5, 0.0, 1.0), obj=1, paint=brain_paint(3),
                 bump=lambda p: 0.5 * _maze(p, 3), bump_k=1.4))
    sc.add(Shape(ball_sd, "ball", at=(15.0, 0.0, 6.5), obj=2, paint=ball_paint))
    # Two little anemone tufts on the rocks.
    for k, (x, y, z) in enumerate([(-22.0, 4.5, 6.0), (19.0, 3.8, -4.0)]):
        def tuft(p, c=np.array([x, y, z])):
            q = p - c
            r, ang = radial(q)
            fingers = r - 1.4 - 0.9 * np.clip(q[:, 1], 0, 3) / 3 * np.abs(np.sin(ang * 5))
            return np.maximum(fingers, np.abs(q[:, 1] - 1.5) - 1.5) - 0.2
        sc.add(Shape(tuft, "star", obj=30 + k))
    return finish(sc, 64, 64, "block-2e")


# ---------------------------------------------------------------------------
# Sunken ruins.

COL_R = 6.4


def column_sd(height, seed, broken=True):
    def sd(p):
        r, ang = radial(p)
        flute = 0.8 * np.abs(np.sin(ang * 8))
        d = sd_cyl(p - np.array([0, height / 2, 0]), COL_R, height / 2, 0.6) + (0.8 - flute)
        if broken:
            # A jagged break across the top.
            cut = height - 2.5 + 3.0 * (noise(np.stack([p[:, 0] * 0.35, p[:, 2] * 0.35, p[:, 0] * 0], -1), seed) - 0.5) \
                + p[:, 0] * 0.22
            d = np.maximum(d, p[:, 1] - cut)
        chips = np.maximum(noise(p * 0.5, seed + 1) - 0.72, 0) * 6.0
        return d + chips
    return sd


def marble_paint(seed, axis=1):
    def f(pl, pw, n):
        r, ang = radial(pl, (0, 2) if axis == 1 else (0, 1))
        mats = np.full(len(pl), "marble", dtype=object)
        flute = np.abs(np.sin(ang * 8))
        mult = 0.62 + 0.45 * flute ** 0.7
        veins = np.abs(np.sin(fbm(pl * 0.15, 3, seed) * 14.0)) < 0.08
        mats[veins] = "marble_dark"
        mats[(fbm(pw * 0.3, 3, seed + 2) > 0.6) & (n[:, 1] > 0.2)] = "algae"
        mats[(noise(pw * 1.3, seed + 3) > 0.83) & (mats == "marble")] = "barnacle"
        mult *= 0.9 + 0.2 * noise(pl * 1.8, seed + 4)
        mats[pw[:, 1] < 1.4] = "sand"   # silt drifted round the foot
        return mats, mult
    return f


def kelp_sd(base, height, sway, seed, width=1.6):
    """A kelp ribbon: a flat blade swaying up from `base`."""
    base = np.asarray(base, float)
    def sd(p):
        q = p - base
        t = np.clip(q[:, 1] / height, 0, 1)
        cx = sway * np.sin(t * 2.4 + seed) * t
        cz = 0.8 * sway * np.sin(t * 1.7 + seed * 2) * t
        w = width * (0.6 + 0.6 * np.sin(t * math.pi) )
        dx = np.abs(q[:, 0] - cx) - w
        dz = np.abs(q[:, 2] - cz) - 0.35
        dy = np.maximum(-q[:, 1], q[:, 1] - height)
        return np.maximum(np.maximum(dx, dz), dy)
    return sd


def ruins():
    sc = Scene(materials())
    # A tall broken column at the back left on its plinth, a shorter one in
    # front on the right, a chunk of capital and kelp.
    sc.add(Shape(lambda p: sd_box(p, (9.0, 2.2, 8.0), 0.6) + (noise(p * 0.4, 101) - 0.5) * 0.8, "marble",
                 at=(-8.0, 2.2, -6.0), R=rot(yaw=8), obj=0, paint=marble_paint(101)))
    sc.add(Shape(column_sd(40.0, 102), "marble", at=(-8.0, 4.4, -6.0), obj=1, paint=marble_paint(102)))
    sc.add(Shape(column_sd(19.0, 103), "marble", at=(13.0, 0.0, 4.0), R=rot(yaw=40, roll=-4), obj=2,
                 paint=marble_paint(103)))
    sc.add(Shape(lambda p: sd_box(p, (6.0, 2.6, 5.0), 0.8) + np.maximum(noise(p * 0.45, 104) - 0.6, 0) * 5,
                 "marble", at=(-15.0, 2.4, 9.0), R=rot(yaw=-25, pitch=8), obj=3, paint=marble_paint(104)))
    rocks(sc, [((19.0, 1.6, 11.0), (4.0, 3.0, 3.4)), ((5.0, 1.2, -10.0), (4.5, 3.0, 3.5))], 4, seed=40)
    # Kelp rising round the columns.
    for k, (base, h, sway) in enumerate([((-19.0, 0, -4.0), 34.0, 3.0), ((3.0, 0, -9.5), 36.0, -2.5),
                                         ((22.0, 0, -3.0), 26.0, 2.0)]):
        sc.add(Shape(kelp_sd(base, h, sway, k * 2.1), "kelp", obj=10 + k,
                     paint=lambda pl, pw, n, k=k: (None, 0.8 + 0.35 * np.sin(pw[:, 1] * 0.9 + k))))
    # A sea star on the short column's top.
    def star(p):
        r, ang = radial(p)
        a = np.mod(ang + math.pi / 5, 2 * math.pi / 5) - math.pi / 5
        arm = r * np.abs(np.sin(a)) - 1.6 * np.clip(1 - r / 4.6, 0, 1) - 0.25
        d = np.maximum(arm, r - 4.6)
        return np.maximum(d, np.abs(p[:, 1]) - 0.9 * np.clip(1 - r / 5.5, 0.3, 1))
    sc.add(Shape(star, "star", at=(13.5, 17.8, 4.5), R=rot(yaw=20, roll=-10), obj=20,
                 paint=lambda pl, pw, n: (None, 0.8 + 0.4 * (noise(pl * 2.6, 105) > 0.6))))
    return finish(sc, 64, 64, "block-2f")


# ---------------------------------------------------------------------------
# Treasure chest.

CH_W, CH_H, CH_D = 11.0, 6.0, 7.0   # half sizes of the box


def chest_box(p):
    outer = sd_box(p, (CH_W, CH_H, CH_D), 0.6)
    inner = sd_box(p - np.array([0, 1.5, 0]), (CH_W - 1.2, CH_H, CH_D - 1.2))
    return np.maximum(outer, -inner)


def lid_sd(p):
    # Half a cylinder along x (the curved top), hollow underneath.
    q = p
    r = np.linalg.norm(q[:, [1, 2]], axis=-1)
    d = np.maximum(np.maximum(r - CH_D, np.abs(q[:, 0]) - CH_W), -q[:, 1])
    hollow = np.maximum(np.maximum(r - (CH_D - 1.2), np.abs(q[:, 0]) - (CH_W - 1.2)), -q[:, 1] + 0.01)
    return np.maximum(d, -hollow)


def plank_paint(axis, seed):
    def f(pl, pw, n):
        u = pl[:, axis]
        plank = np.floor(u / 3.0)
        frac = u / 3.0 - plank
        mats = np.full(len(pl), "wood", dtype=object)
        mult = (0.86 + 0.2 * rand1(plank, seed)) * (0.85 + 0.3 * noise(np.stack([pl[:, 0] * 0.2, u * 2.0, pl[:, 2] * 0.2], -1), seed))
        mult[(frac < 0.12)] *= 0.55
        # Iron bands near the ends and corner straps.
        band = (np.abs(np.abs(pl[:, 0]) - (CH_W - 3.0)) < 0.9)
        mats[band] = "iron"
        mats[band & (fbm(pw * 0.6, 2, seed + 1) > 0.55)] = "rust"
        mats[(fbm(pw * 0.3, 3, seed + 2) > 0.66) & ~band & (n[:, 1] > 0.3)] = "algae"
        return mats, mult
    return f


def treasure_chest():
    sc = Scene(materials())
    tilt = rot(yaw=-22, roll=-5, pitch=4)
    at = np.array([0.0, 4.0, 0.0])   # sunk about 2 px in the sand
    sc.add(Shape(chest_box, "wood", at=at, R=tilt, obj=0, paint=plank_paint(1, 1)))
    # The lid, hinged at the back edge and open about 35 degrees.
    hinge = at + tilt @ np.array([0.0, CH_H, -CH_D])
    lid_R = tilt @ rot(pitch=-70)
    sc.add(Shape(lambda p: lid_sd(p - np.array([0, 0, CH_D])), "wood", at=hinge, R=lid_R, obj=1,
                 paint=plank_paint(2, 2)))
    # Gold heaped inside and spilling out of the front.
    sc.add(Shape(lambda p: np.maximum(sd_ellipsoid(p, (CH_W - 1.5, 3.2, CH_D - 1.5)), -p[:, 1] - 2),
                 "gold", at=at + tilt @ np.array([0, CH_H - 0.4, 0]), R=tilt, obj=2,
                 paint=lambda pl, pw, n: (None, 0.55 + 0.55 * np.clip(cells(pl * 0.75, 111)[1] * 5, 0, 1) ** 0.5)))
    rng = np.random.default_rng(3)
    for k in range(9):
        x, z = rng.uniform(-10, 12), rng.uniform(8.5, 13.5)
        sc.add(Shape(lambda p: sd_cyl(p, 1.4, 0.35, 0.15), "gold", at=(x, 0.4 + rng.uniform(0, 0.6), z),
                     R=rot(pitch=rng.uniform(-25, 25), roll=rng.uniform(-25, 25)), obj=10 + k))
    sc.add(Shape(lambda p: sd_ellipsoid(p, (1.2, 1.2, 1.2)), "pearl", at=(7.0, 1.2, 12.0), obj=20))
    # Sand drifted against its front corner.
    sc.add(Shape(lambda p: np.maximum(sd_ellipsoid(p, (5.0, 1.8, 3.5)) + (fbm(p * 0.3, 3, 112) - 0.5) * 1.0,
                                      -p[:, 1]),
                 "sand", at=(-10.0, 0.0, 6.5), obj=30,
                 paint=lambda pl, pw, n: (None, 0.85 + 0.25 * np.sin(pl[:, 0] * 0.9 + pl[:, 2] * 0.4))))
    return finish(sc, 48, 48, "block-3d")


# ---------------------------------------------------------------------------
# Amphorae.

def amphora_sd(scale=1.0, broken=None):
    s = scale
    def sd(p):
        q = p / s
        r = np.linalg.norm(q[:, [0, 2]], axis=-1)
        y = q[:, 1]
        # Profile: pointed foot, fat belly, shoulder, narrow neck, lip.
        belly = sd_ellipsoid(q - np.array([0, 10.5, 0]), (6.0, 8.5, 6.0))
        foot = sd_capsule(q, (0, 0.8, 0), (0, 5.0, 0), 1.3)
        neck = sd_cyl(q - np.array([0, 21.5, 0]), 2.2, 3.5, 0.4)
        lip = sd_torus(q - np.array([0, 24.8, 0]), 2.4, 0.9)
        d = smin(smin(belly, foot, 2.5), neck, 2.0)
        d = np.minimum(d, lip)
        hollow = np.maximum(r - 1.5, 19.0 - y)
        d = np.maximum(d, -hollow)
        for side in (-1, 1):
            handle = tube([(side * 2.0, 23.0, 0), (side * 5.2, 22.5, 0), (side * 5.4, 18.5, 0),
                           (side * 4.6, 16.5, 0)], 0.85)(q)
            d = np.minimum(d, handle)
        if broken is not None:
            nx, ny, nz, off = broken
            jag = (noise(q * 0.6, 7) - 0.5) * 1.6
            d = np.maximum(d, q[:, 0] * nx + q[:, 1] * ny + q[:, 2] * nz - off + jag)
            # ... and hollow: the jar's wall shows at the break.
            d = np.maximum(d, -(sd_ellipsoid(q - np.array([0, 10.5, 0]), (5.0, 7.5, 5.0))))
        return d * s
    return sd


def clay_paint(seed):
    def f(pl, pw, n):
        mats = np.full(len(pl), "clay", dtype=object)
        mult = 0.88 + 0.16 * noise(pl * 1.6, seed)
        # Painted bands round the shoulder.
        y = pl[:, 1]
        mats[(np.abs(y - 15.5) < 0.6) | (np.abs(y - 13.5) < 0.35)] = "clay_dark"
        mats[(fbm(pw * 0.35, 3, seed + 1) > 0.6) & (n[:, 1] > 0.2)] = "algae"
        mats[(noise(pw * 1.2, seed + 2) > 0.85) & (mats == "clay")] = "barnacle"
        return mats, mult
    return f


def amphorae():
    sc = Scene(materials())
    sc.add(Shape(amphora_sd(1.0), "clay", at=(-6.5, -1.5, -4.0), R=rot(yaw=15, roll=6), obj=0, paint=clay_paint(1)))
    sc.add(Shape(amphora_sd(0.78), "clay", at=(6.0, -1.0, 0.0), R=rot(yaw=-30, roll=-10), obj=1, paint=clay_paint(3)))
    lying = rot(yaw=-12) @ rot(roll=-84)
    sc.add(Shape(amphora_sd(0.62, broken=(0.0, -1.0, 0.0, -6.5)), "clay", at=(-1.0, 3.6, 10.0), R=lying, obj=2,
                 paint=clay_paint(2)))
    # Sherds and a rock.
    rng = np.random.default_rng(9)
    for k in range(3):
        sc.add(Shape(lambda p: sd_box(p, (1.8, 0.5, 1.3), 0.3), "clay", at=(rng.uniform(-14, 14), 0.6, rng.uniform(9, 13)),
                     R=rot(yaw=rng.uniform(0, 180), roll=rng.uniform(-15, 15)), obj=10 + k))
    rocks(sc, [((-14.0, 1.6, 6.0), (3.6, 3.0, 3.2))], 20, seed=60)
    return finish(sc, 48, 48, "block-3e")


PROPS = {
    "block-2e": brain_coral,
    "block-2f": ruins,
    "block-3d": treasure_chest,
    "block-3e": amphorae,
}


def main(names=None):
    for n in names or list(PROPS):
        PROPS[n]()


if __name__ == "__main__":
    main(sys.argv[1:])
