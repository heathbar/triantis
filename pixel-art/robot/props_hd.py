"""New robot props, rendered with pixr.py in the act's grade, scaled to fill
their canvas (props_common.finish: blocks collide as their whole rectangle).

  block-2d  64x64  robot arm: a yellow industrial arm on a striped plinth,
                   cables along it, a two-finger gripper
  block-2e  64x64  transformer: a finned steel cabinet, ceramic insulators
                   on top, a warning plate, conduit
  block-3d  48x48  gear pile: a big cog lying flat, a brass one leaning on
                   it, a small one in front
  block-3e  48x48  crate stack: three steel crates, hazard corners, a status
                   light

python3 props_hd.py [name ...]  -> out/environment/<name>.png, previews/hd_*.png
"""
import math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))

from pixr import (Material, Scene, Shape, sd_box, sd_cyl, sd_capsule, sd_ellipsoid, sd_torus, smin, rot, noise, fbm)
from palette import RAMPS, INK, SHADOW
import props_common as pc
from props_common import tube, radial, rand1, gear_sd

ACT = "robot"
CO, ST, HZ, RU, RD, GR, CY, VI, OL = (RAMPS[k] for k in ("concrete", "steel", "hazard", "rust", "red", "green", "cyan",
                                                         "violet", "olive"))
SH = SHADOW


def mat(ramp, at=0.7, **kw):
    m = Material(ramp, **kw)
    m.albedo_at = at
    return m


def materials():
    return {
        "yellow": mat([INK, HZ[0], HZ[1], HZ[2], CO[4]], 0.55, albedo=1.05, ks=0.35, shin=16),
        "black": mat([INK, INK, SH, ST[0], ST[1]], 0.6, albedo=0.8, ks=0.4, shin=18),
        "steel": mat([INK, SH, ST[0], ST[1], ST[2], ST[3], CO[4]], 0.62, albedo=1.0, ks=0.5, shin=22),
        "dark_steel": mat([INK, SH, ST[0], ST[1], ST[2]], 0.6, albedo=0.9, ks=0.4, shin=18),
        "plate": mat([INK, SH, CO[0], CO[1], CO[2], CO[3]], 0.62, albedo=0.95, ks=0.25, shin=14),
        "drab": mat([INK, SH, OL[0], OL[1], "#7e7650", "#a49c74"], 0.6, albedo=1.05, ks=0.2, shin=14),
        "brass": mat([INK, OL[0], HZ[0], HZ[1], HZ[2]], 0.5, albedo=1.0, ks=0.6, shin=22),
        "rust": mat([INK, RU[0], RU[1], RU[2]], 0.6, albedo=0.9),
        "cable": mat([INK, SH, ST[0], ST[1]], 0.6, albedo=0.85, ks=0.5, shin=20),
        "red_cable": mat([INK, RD[0], RD[1], RD[2]], 0.55, albedo=0.95, ks=0.4, shin=18),
        "ceramic": mat([SH, CO[1], CO[2], CO[3], CO[4]], 0.7, albedo=1.0, ks=0.7, shin=26),
        "warn": mat([INK, HZ[0], HZ[1], HZ[2]], 0.7, albedo=1.05, ks=0.2),
        # (Lit, but their own colour: any brighter and they came out white,
        # like stray pixels.)
        "led_green": mat([GR[0], GR[1], GR[2]], 0.75, albedo=1.0, ambient=1.0),
        "led_cyan": mat([CY[0], CY[1], CY[2]], 0.75, albedo=1.0, ambient=1.0),
        "oil": mat([INK, INK, SH], 0.6, albedo=0.7, ks=0.8, shin=30),
    }


def finish(sc, w, h, name, **kw):
    return pc.finish(sc, w, h, name, ACT, **kw)


def wear(mats, mult, pl, pw, n, seed, base, scuff=0.62):
    """Scuffs to bare steel on edges and upward faces, grime low down."""
    mats[(fbm(pw * 0.4, 3, seed) > scuff) & (mats == base)] = "dark_steel"
    mult *= 0.9 + 0.18 * noise(pl * 1.6, seed + 1)
    mult[pw[:, 1] < 2.5] *= 0.85
    return mats, mult


# ---------------------------------------------------------------------------
# Robot arm.

def plinth_paint(pl, pw, n):
    mats = np.full(len(pl), "plate", dtype=object)
    edge = (np.abs(pl[:, 0]) > 13.5) | (np.abs(pl[:, 2]) > 13.5)
    hz = edge & (pl[:, 1] > -1.5) & (np.mod((pl[:, 0] + pl[:, 2] + pl[:, 1] * 0.0) / 2.4, 2.0) < 1.0)
    mats[edge] = "black"
    mats[hz] = "yellow"
    mult = np.ones(len(pl))
    # Bolts in the corners of the top.
    for sx in (-1, 1):
        for sz in (-1, 1):
            b = np.hypot(pl[:, 0] - sx * 11.0, pl[:, 2] - sz * 11.0) < 1.0
            mats[b & (n[:, 1] > 0.8)] = "steel"
    return wear(mats, mult, pl, pw, n, 11, "plate")


def arm_paint(seed):
    def f(pl, pw, n):
        mats = np.full(len(pl), "yellow", dtype=object)
        mult = np.ones(len(pl))
        mats[(fbm(pw * 0.5, 3, seed) > 0.68)] = "dark_steel"    # chipped paint
        mats[(noise(pw * 0.7, seed + 2) > 0.9) & (pw[:, 1] < 30)] = "black"   # grease
        mult *= 0.9 + 0.16 * noise(pl * 1.5, seed + 1)
        return mats, mult
    return f


def robot_arm():
    sc = Scene(materials())
    # Plinth and turntable.
    sc.add(Shape(lambda p: sd_box(p - np.array([0, 2.5, 0]), (15.5, 2.5, 15.5), 0.6), "plate", obj=0, paint=plinth_paint))
    sc.add(Shape(lambda p: sd_cyl(p - np.array([0, 7.5, 0]), 9.0, 2.5, 0.8), "black", obj=1,
                 paint=lambda pl, pw, n: (None, 0.8 + 0.3 * (np.mod(np.arctan2(pl[:, 2], pl[:, 0]) * 6, 1.0) < 0.15))))
    # Base column, shoulder, upper arm, elbow, forearm, wrist, gripper: the arm
    # reaches up and over to the left, turned a little toward the viewer.
    yaw = rot(yaw=-25)
    shoulder = np.array([0.0, 17.0, 0.0])
    elbow = shoulder + yaw @ np.array([-11.0, 18.0, 0.0])
    wrist = elbow + yaw @ np.array([-11.0, -9.0, 0.0])
    sc.add(Shape(lambda p: smin(sd_cyl(p - np.array([0, 13.0, 0]), 6.5, 4.0, 1.5),
                                sd_capsule(p, (0, 13.0, 0), shoulder, 5.5), 2.0), "yellow", obj=2, paint=arm_paint(21)))
    sc.add(Shape(lambda p: sd_cyl(p, 5.0, 4.2, 1.2), "black", at=shoulder, R=yaw @ rot(pitch=90), obj=3))
    sc.add(Shape(lambda p: sd_capsule(p, shoulder, elbow, 3.6) - 0.6 * np.exp(-((p - (shoulder + elbow) / 2) ** 2).sum(-1) / 40),
                 "yellow", obj=4, paint=arm_paint(22)))
    sc.add(Shape(lambda p: sd_cyl(p, 3.8, 3.4, 1.0), "black", at=elbow, R=yaw @ rot(pitch=90), obj=5))
    sc.add(Shape(lambda p: sd_capsule(p, elbow, wrist, 2.8), "yellow", obj=6, paint=arm_paint(23)))
    sc.add(Shape(lambda p: sd_cyl(p, 2.6, 2.0, 0.6), "black", at=wrist, R=yaw @ rot(pitch=90), obj=7))
    # Gripper: a palm and two fingers pointing down.
    palm = wrist + np.array([0, -3.0, 0])
    sc.add(Shape(lambda p: sd_box(p, (3.2, 1.2, 2.0), 0.5), "steel", at=palm, R=yaw, obj=8))
    for s in (-1, 1):
        sc.add(Shape(tube([palm + yaw @ np.array([s * 2.2, -0.8, 0]), palm + yaw @ np.array([s * 2.8, -4.5, 0]),
                           palm + yaw @ np.array([s * 1.6, -6.5, 0])], 0.8), "steel", obj=9))
    # A cable loom running down the back of the arm into the plinth.
    sc.add(Shape(tube([wrist + yaw @ np.array([1.5, 2.5, -2.5]), elbow + yaw @ np.array([1.0, 3.0, -3.8]),
                       shoulder + yaw @ np.array([3.0, 3.0, -5.5]), np.array([6.0, 8.0, -8.0]),
                       np.array([9.0, 5.2, -10.5])], 1.0), "cable", obj=10,
                 bump=lambda p: 0.3 * np.sin(p[:, 1] * 3.0 + p[:, 0] * 2.0), bump_k=1.0))
    sc.add(Shape(tube([shoulder + yaw @ np.array([4.0, -1.0, -4.0]), np.array([7.5, 9.0, -6.0]),
                       np.array([10.5, 5.2, -8.0])], 0.7), "red_cable", obj=11))
    # Status lamp on the plinth corner.
    sc.add(Shape(lambda p: sd_cyl(p, 1.1, 1.0, 0.4), "led_green", at=(12.0, 5.8, 12.0), obj=12))
    return finish(sc, 64, 64, "block-2d")


# ---------------------------------------------------------------------------
# Transformer.

TR = dict(hx=17.0, hy=12.0, hz=11.0)


def cabinet_sd(p):
    hx, hy, hz = TR["hx"], TR["hy"], TR["hz"]
    body = sd_box(p - np.array([0, hy + 1.5, 0]), (hx, hy, hz), 1.2)
    # Cooling fins standing out of the front and the right side.
    u = np.mod(p[:, 0] + 0.75, 3.0) - 1.5
    fins_front = np.maximum(sd_box(np.stack([u, p[:, 1] - hy - 0.5, p[:, 2] - hz - 1.4], -1), (0.45, hy - 3.5, 1.8)),
                            np.abs(p[:, 0]) - (hx - 3.0))
    w = np.mod(p[:, 2] + 0.75, 3.0) - 1.5
    fins_side = np.maximum(sd_box(np.stack([p[:, 0] - hx - 1.4, p[:, 1] - hy - 0.5, w], -1), (1.8, hy - 3.5, 0.45)),
                           np.abs(p[:, 2]) - (hz - 3.0))
    feet = sd_box(np.stack([np.abs(p[:, 0]) - (hx - 3.0), p[:, 1] - 0.8, p[:, 2]], -1), (2.0, 0.8, hz - 1.0), 0.3)
    return np.minimum(np.minimum(body, feet), np.minimum(fins_front, fins_side))


def cabinet_paint(pl, pw, n):
    hx, hy, hz = TR["hx"], TR["hy"], TR["hz"]
    mats = np.full(len(pl), "steel", dtype=object)
    mult = np.ones(len(pl))
    fin = (pl[:, 2] > hz + 0.2) | (pl[:, 0] > hx + 0.2)
    mult[fin] *= 0.92
    # A yellow warning plate on the front top band, with a dark bolt symbol.
    plate = (pl[:, 2] > hz - 0.3) & (np.abs(pl[:, 0] + 0.0) < 5.0) & (pl[:, 1] > 2 * hy - 1.8) & (pl[:, 1] < 2 * hy + 1.6)
    mats[plate] = "warn"
    bolt = plate & (np.abs(pl[:, 0] - (pl[:, 1] - (2 * hy - 0.1)) * 0.7) < 0.55)
    mult[bolt] *= 0.3
    # Panel seams and a rating plate on the side.
    mult[(np.abs(pl[:, 1] - (2 * hy - 2.5)) < 0.3) & (pl[:, 2] > hz - 0.3) & ~fin] *= 0.5
    mats[(pl[:, 1] < 2.0)] = "dark_steel"
    mats[(fbm(pw * 0.25, 3, 51) > 0.66) & (mats == "steel")] = "rust"
    oil = (noise(np.stack([pw[:, 0] * 0.6, pw[:, 1] * 0.08, pw[:, 2] * 0.6], -1), 52) > 0.7) & (pl[:, 1] < 12)
    mats[oil & (mats == "steel")] = "oil"
    return wear(mats, mult, pl, pw, n, 53, "steel", scuff=0.7)


def insulator(at, h=8.0):
    def sd(p):
        q = p - np.asarray(at, float)
        r = np.linalg.norm(q[:, [0, 2]], axis=-1)
        y = q[:, 1]
        # Stacked sheds (discs) on a core.
        k = np.clip(np.round(y / 1.8), 1, int(h / 1.8))
        sheds = np.maximum(r - 2.6, np.abs(y - k * 1.8) - 0.45) - 0.2
        core = np.maximum(r - 1.2, np.abs(y - h / 2) - h / 2)
        cap = sd_cyl(q - np.array([0, h + 0.7, 0]), 1.0, 0.8, 0.3)
        return np.minimum(np.minimum(sheds, core), cap)
    return sd


def transformer():
    sc = Scene(materials())
    hx, hy, hz = TR["hx"], TR["hy"], TR["hz"]
    sc.add(Shape(cabinet_sd, "steel", obj=0, paint=cabinet_paint))
    top = 2 * hy + 1.5 + 1.2
    for k, x in enumerate((-10.0, 0.0, 10.0)):
        sc.add(Shape(insulator((x, top - 1.0, -2.0), 8.0), "ceramic", obj=1 + k,
                     paint=lambda pl, pw, n: (np.where(pw[:, 1] > top + 7.2, "steel", "ceramic").astype(object), None)))
    # Bus wires between the insulator caps and a thick conduit to the floor.
    sc.add(Shape(tube([(-10.0, top + 8.4, -2.0), (0.0, top + 7.6, -2.0), (10.0, top + 8.4, -2.0)], 0.45), "brass", obj=5))
    sc.add(Shape(tube([(-hx + 2.0, top - 1.0, -6.0), (-hx - 3.5, top - 3.0, -6.0), (-hx - 4.5, 6.0, -4.0),
                       (-hx - 4.5, 1.6, 2.0), (-hx - 4.5, 1.6, 8.0)], 1.6), "dark_steel", obj=6,
                 bump=lambda p: 0.35 * np.sin(p[:, 1] * 2.5 + p[:, 2] * 2.5), bump_k=1.0))
    sc.add(Shape(lambda p: sd_cyl(p, 0.9, 0.6, 0.3), "led_cyan", at=(hx - 3.0, 2 * hy - 1.0, hz + 0.6),
                 R=rot(pitch=90), obj=7))
    return finish(sc, 64, 64, "block-2e")


# ---------------------------------------------------------------------------
# Gear pile.

def gear_paint(base, seed, r_root):
    def f(pl, pw, n):
        r, ang = radial(pl)
        mats = np.full(len(pl), base, dtype=object)
        mult = 0.9 + 0.16 * noise(pl * 1.6, seed)
        # Machined rings on the faces, a darker hub, worn tooth tips.
        mult[(np.abs(np.sin(r * 2.6)) < 0.25) & (r < r_root - 1.0)] *= 0.88
        mats[(r < r_root * 0.32)] = "dark_steel"
        mats[(r > r_root) & (fbm(pw * 0.5, 2, seed + 1) > 0.55)] = "steel" if base != "steel" else "dark_steel"
        mats[(fbm(pw * 0.3, 3, seed + 2) > 0.68)] = "rust"
        return mats, mult
    return f


def gear_pile():
    sc = Scene(materials())
    # A big cog stood on edge leaning back, a brass one leaning on it, a small
    # one lying flat in front.
    big = gear_sd(12.5, 15.5, 16, 2.0, hole=2.6, windows=5)
    sc.add(Shape(big, "steel", at=(-4.5, 15.0, -7.0), R=rot(yaw=12) @ rot(pitch=72), obj=0,
                 paint=gear_paint("steel", 61, 12.5)))
    sc.add(Shape(lambda p: sd_cyl(p, 2.4, 3.6, 0.4), "dark_steel", at=(-4.5, 15.0, -7.0),
                 R=rot(yaw=12) @ rot(pitch=72), obj=3))
    mid = gear_sd(8.0, 10.5, 12, 1.8, hole=2.2, windows=4)
    sc.add(Shape(mid, "brass", at=(9.0, 10.0, 2.5), R=rot(yaw=-28) @ rot(pitch=62), obj=1,
                 paint=gear_paint("brass", 62, 8.0)))
    small = gear_sd(4.6, 6.4, 9, 1.4, hole=1.4)
    sc.add(Shape(small, "dark_steel", at=(-11.0, 1.4, 10.0), R=rot(yaw=30), obj=2,
                 paint=gear_paint("dark_steel", 63, 4.6)))
    # A few bolts lying about.
    rng = np.random.default_rng(6)
    for k in range(4):
        sc.add(Shape(lambda p: np.minimum(sd_cyl(p, 0.6, 1.8, 0.2), sd_cyl(p - np.array([0, 1.8, 0]), 1.2, 0.5, 0.2)),
                     "steel", at=(rng.uniform(0, 14), 0.6, rng.uniform(11, 15)), R=rot(yaw=rng.uniform(0, 180), roll=88),
                     obj=10 + k))
    return finish(sc, 48, 48, "block-3d")


# ---------------------------------------------------------------------------
# Crate stack.

CR = 7.0   # half size of a crate


def crate_sd(half):
    def sd(p):
        box = sd_box(p, half, 0.5)
        # Recessed side panels inside a raised frame.
        panels = [sd_box(p - np.array([0, 0, s * half[2]]), (half[0] - 1.4, half[1] - 1.4, 0.35)) for s in (-1, 1)]
        panels += [sd_box(p - np.array([s * half[0], 0, 0]), (0.35, half[1] - 1.4, half[2] - 1.4)) for s in (-1, 1)]
        d = box
        for pn in panels:
            d = np.maximum(d, -pn)
        return d
    return sd


def crate_paint(half, seed, light=None):
    def f(pl, pw, n):
        mats = np.full(len(pl), "drab", dtype=object)
        mult = np.ones(len(pl))
        # Distances to the box's faces, nearest first: the nearest is the face
        # the point is on, the next two say how near its edges it is.
        to_face = np.sort(np.stack([half[k] - np.abs(pl[:, k]) for k in range(3)], -1), -1)
        frame = to_face[:, 1] < 1.4
        mats[frame] = "dark_steel"
        # Hazard corners: diagonal stripes where two frame edges meet.
        near_corner = frame & (to_face[:, 2] < 3.4)
        st = np.mod((pl[:, 0] + pl[:, 1] + pl[:, 2]) / 1.6, 2.0) < 1.0
        mats[near_corner & st] = "yellow"
        mats[near_corner & ~st] = "black"
        # Stencilled code on the front panel.
        front = ~frame & (pl[:, 2] > half[2] - 1.0)
        code = front & (np.abs(pl[:, 1] + 0.5) < 1.0) & (np.mod(pl[:, 0] * 1.1, 1.6) < 0.9) & (np.abs(pl[:, 0]) < 3.6)
        mult[code] *= 0.45
        mats[(fbm(pw * 0.3, 3, seed) > 0.68) & (mats == "drab")] = "rust"
        return wear(mats, mult, pl, pw, n, seed + 1, "drab", scuff=0.7)
    return f


def crate_stack():
    sc = Scene(materials())
    wide = np.array([CR + 2.0, CR, CR])
    cube = np.array([CR, CR, CR])
    specs = [((-9.6, CR, 0.0), 4.0, 71, wide), ((9.4, CR, 1.5), -6.0, 72, wide), ((0.2, 3 * CR + 0.05, -0.5), 9.0, 73, cube)]
    for k, (at, yaw, seed, half) in enumerate(specs):
        sc.add(Shape(crate_sd(half), "drab", at=at, R=rot(yaw=yaw), obj=k, paint=crate_paint(half, seed)))
    # A long flat case lying in front.
    flat = np.array([10.0, 2.2, 3.6])
    sc.add(Shape(crate_sd(flat), "drab", at=(1.0, 2.2, 12.5), R=rot(yaw=-8), obj=3, paint=crate_paint(flat, 74)))
    sc.add(Shape(lambda p: sd_cyl(p, 0.9, 0.5, 0.3), "led_cyan", at=(7.0, CR + 4.0, 1.5 + CR + 0.3),
                 R=rot(yaw=-6) @ rot(pitch=90), obj=5))
    return finish(sc, 48, 48, "block-3e")


PROPS = {
    "block-2d": robot_arm,
    "block-2e": transformer,
    "block-3d": gear_pile,
    "block-3e": crate_stack,
}


def main(names=None):
    for n in names or list(PROPS):
        PROPS[n]()


if __name__ == "__main__":
    main(sys.argv[1:])
