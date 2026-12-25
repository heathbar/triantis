"""More junkyard props, rendered with pixr.py like props_hd.py, scaled to fill
their canvas (props_common.finish: blocks collide as their whole rectangle).

  block-2h  64x64  pallet stacks: two leaning stacks of wooden pallets
  block-2i  64x64  boiler: an upright riveted boiler, valve wheel, gauge,
                   pipes, and a small tank lying in front
  block-3h  48x48  wheelbarrow: rusty tray full of rubble, flat tyre
  block-3i  48x48  gas pump: an old faded petrol pump, globe on top, hose

python3 props2_hd.py [name ...]  -> out/environment/<name>.png, previews/hd_*.png
"""
import math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))

from pixr import (Material, Scene, Shape, sd_box, sd_cyl, sd_capsule, sd_ellipsoid, sd_torus, sd_ring, smin, rot,
                  noise, fbm, cells)
from palette import RAMPS, INK, SHADOW
import props_hd
import props_common as pc
from props_common import tube, radial, rand1

ACT = "junkyard"
E, S, RU, RD, Y, O, B, P = (RAMPS[k] for k in ("earth", "steel", "rust", "red", "mustard", "olive", "blue", "plum"))
SH = SHADOW


def materials():
    m = props_hd.materials()
    m.update({
        "pallet": Material([INK, SH, E[1], E[2], E[3], E[4], E[5]], albedo=0.95, dither=0.5),
        "pallet_grey": Material([INK, SH, S[0], S[1], E[3], S[3]], albedo=0.9, dither=0.5),
        "pallet_blue": Material([INK, SH, B[0], B[1], B[2], S[4]], albedo=1.0, dither=0.4),
        "teal": Material([INK, SH, "#2e4e4c", "#4a7470", "#7ea49a", "#b4cabe"], albedo=1.0, ks=0.25, shin=14),
        "cream": Material([SH, E[2], E[3], E[4], E[5], S[5]], albedo=1.0, ks=0.25, shin=14),
        "rubble": Material([INK, SH, E[0], RD[0], RU[1], E[3]], albedo=0.9, dither=0.6),
        "brick": Material([INK, RD[0], RU[0], RU[1], RU[2]], albedo=0.9, dither=0.5),
    })
    return m


def finish(sc, w, h, name, **kw):
    return pc.finish(sc, w, h, name, ACT, **kw)


# ---------------------------------------------------------------------------
# Pallet stacks.

PAL = dict(hx=12.0, hz=8.0, slat=0.55, block=1.3)   # half sizes
PAL_H = 6 * PAL["slat"] + 2 * PAL["block"]           # one pallet's height


def _rep(u, pitch, count):
    """Folds u into the nearest of `count` copies spaced `pitch` apart."""
    k = np.clip(np.round(u / pitch + (count - 1) / 2), 0, count - 1)
    return u - (k - (count - 1) / 2) * pitch


def pallet_sd(seed):
    hx, hz, t, b = PAL["hx"], PAL["hz"], PAL["slat"], PAL["block"]
    def sd(p):
        y = p[:, 1]
        # Top deck: 5 slats running along x; bottom deck: 3.
        top = sd_box(np.stack([p[:, 0], y - (2 * b + 5 * t), _rep(p[:, 2], hz * 2 / 4.6, 5)], -1),
                     (hx, t, 1.45), 0.15)
        bottom = sd_box(np.stack([p[:, 0], y - t, _rep(p[:, 2], hz - 1.4, 3)], -1), (hx, t, 1.4), 0.15)
        # Stringer boards across, over 3 x 3 blocks.
        stringer = sd_box(np.stack([_rep(p[:, 0], hx - 1.5, 3), y - (2 * b + 3 * t), p[:, 2]], -1), (1.5, t, hz), 0.15)
        blocks = sd_box(np.stack([_rep(p[:, 0], hx - 1.5, 3), y - (2 * t + b - 0.0) + 0.0, _rep(p[:, 2], hz - 1.4, 3)], -1),
                        (1.5, b, 1.4), 0.2)
        return np.minimum(np.minimum(top, bottom), np.minimum(stringer, blocks))
    return sd


def pallet_paint(seed, colour):
    def f(pl, pw, n):
        hz = PAL["hz"]
        slat = np.round(pl[:, 2] / (hz * 2 / 4.6))
        mats = np.full(len(pl), colour, dtype=object)
        mult = (0.85 + 0.25 * rand1(slat + seed * 13, seed)) * \
            (0.82 + 0.3 * noise(np.stack([pl[:, 0] * 0.25, pl[:, 1] * 2.2, pl[:, 2] * 2.2], -1), seed))
        # Weathered grey boards and the odd dark (wet, rotten) one.
        grey = rand1(slat * 3.1 + seed * 7, seed + 1) < 0.25
        mats[grey & (mats == "pallet")] = "pallet_grey"
        mult[rand1(slat * 5.3 + seed * 3, seed + 2) < 0.12] *= 0.6
        # Nail heads.
        nails = (np.abs(np.abs(pl[:, 0]) - (PAL["hx"] - 1.5)) < 0.35) & (n[:, 1] > 0.8)
        nails |= (np.abs(pl[:, 0]) < 0.35) & (n[:, 1] > 0.8)
        mats[nails & (noise(pl * 3.0, seed + 3) > 0.45)] = "dull_steel"
        mats[(fbm(pw * 0.3, 3, seed + 4) > 0.68) & (n[:, 1] > 0.6)] = "dust"
        # The blocks and boards deep inside sit in the pallet's shade.
        inner = (pl[:, 1] < 2 * PAL["block"] + 4 * PAL["slat"]) & (np.abs(pl[:, 2]) < PAL["hz"] - 3.0)
        mult[inner] *= 0.5
        return mats, mult
    return f


def pallet_stacks():
    sc = Scene(materials())
    rng = np.random.default_rng(21)
    obj = 0
    stacks = [((-13.0, -5.0), 8, 4.0), ((14.0, 5.0), 6, -6.0)]
    for (x, z), count, yaw in stacks:
        y = 0.0
        for i in range(count):
            colour = "pallet_blue" if rng.uniform() < 0.15 else "pallet"
            R = rot(yaw=yaw + rng.uniform(-6, 6), roll=rng.uniform(-1.2, 1.2))
            sc.add(Shape(pallet_sd(obj), "pallet", at=(x + rng.uniform(-1.2, 1.2), y, z + rng.uniform(-1.0, 1.0)), R=R,
                         obj=obj, paint=pallet_paint(obj, colour)))
            obj += 1
            y += PAL_H - 0.05
    # A loose board dropped in front.
    sc.add(Shape(lambda p: sd_box(p, (8.0, 0.55, 1.45), 0.15), "pallet", at=(0.0, 0.6, 14.0), R=rot(yaw=-20), obj=obj,
                 paint=pallet_paint(99, "pallet")))
    return finish(sc, 64, 64, "block-2h")


# ---------------------------------------------------------------------------
# Boiler.

BOIL_R, BOIL_H = 12.5, 17.0   # radius, half height


def boiler_sd(p):
    body = sd_cyl(p - np.array([0, BOIL_H, 0]), BOIL_R, BOIL_H, 1.0)
    dome = sd_ellipsoid(p - np.array([0, 2 * BOIL_H - 1.0, 0]), (BOIL_R, 5.0, BOIL_R))
    d = smin(body, dome, 1.0)
    # Riveted seam bands stand proud a little.
    r, ang = radial(p)
    for y in (6.0, 18.0, 30.0):
        d = np.minimum(d, sd_torus(p - np.array([0, y, 0]), BOIL_R + 0.1, 0.55))
    dents = np.maximum(noise(p * 0.3, 201) - 0.7, 0) * 3.0
    return d + dents


def boiler_paint(pl, pw, n):
    r, ang = radial(pl)
    y = pl[:, 1]
    mats = np.full(len(pl), "dark_rust", dtype=object)
    paint_left = fbm(pl * 0.12, 4, 202)
    mats[paint_left > 0.46] = "olive"                        # flaking green paint
    mats[(paint_left < 0.36) & (noise(pl * 0.5, 208) > 0.6)] = "rust"
    mult = 0.85 + 0.25 * noise(pl * 1.2, 203)
    # Rivets along the seams and up one vertical seam.
    for yy in (6.0, 18.0, 30.0):
        riv = (np.abs(y - yy) < 0.8) & (np.mod(ang * BOIL_R / 2.2, 1.0) < 0.35)
        mats[riv] = "steel"
        mult[np.abs(y - yy) < 1.1] *= 1.08
    seam = np.abs(np.sin((ang - 0.9) / 2)) < 0.04
    mult[seam] *= 0.6
    # Rust streaks running down from the seams.
    streak = (noise(np.stack([ang * 9.0, y * 0.12, r * 0], -1), 204) > 0.64) & (mats == "olive")
    mats[streak] = "dark_rust"
    # A stencilled warning plate.
    plate = (np.abs(ang - 1.35) < 0.28) & (np.abs(y - 24.0) < 3.0)
    mats[plate] = "yellow"
    mult[plate & (np.abs(y - 24.0) < 0.6)] *= 0.35
    return mats, mult


def boiler():
    sc = Scene(materials())
    at = np.array([-8.0, 0.0, -5.0])
    sc.add(Shape(boiler_sd, "dark_rust", at=at, obj=0, paint=boiler_paint))
    # A chimney stub, pipes, a valve wheel and a pressure gauge.
    sc.add(Shape(lambda p: np.maximum(sd_cyl(p, 3.0, 4.0, 0.3), -sd_cyl(p, 2.0, 5.0)), "dull_steel",
                 at=at + np.array([2.0, 2 * BOIL_H + 5.0, -2.0]), obj=1))
    pipe = tube([at + np.array([BOIL_R - 1.0, 12.0, 5.0]), at + np.array([BOIL_R + 7.0, 12.0, 5.0]),
                 at + np.array([BOIL_R + 7.0, 1.0, 5.0])], 1.8)
    sc.add(Shape(pipe, "dark_rust", obj=2, paint=lambda pl, pw, n: (np.where(fbm(pw * 0.5, 2, 205) > 0.55, "dull_steel", "dark_rust").astype(object), None)))
    for k, (y,) in enumerate([(12.0,)]):
        sc.add(Shape(lambda p: sd_torus(p, 1.6 * 1.6, 0.7), "steel", at=at + np.array([BOIL_R + 7.0, 1.0 + 5.5, 5.0]),
                     R=rot(roll=90), obj=3 + k))
    wheel_at = at + np.array([2.0, 13.0, BOIL_R + 1.3])
    sc.add(Shape(lambda p: sd_torus(p, 3.6, 0.6), "red", at=wheel_at, R=rot(pitch=90), obj=5))
    sc.add(Shape(lambda p: np.minimum(sd_box(p, (3.4, 0.35, 0.35)), sd_box(p, (0.35, 3.4, 0.35))), "red", at=wheel_at,
                 obj=5))
    sc.add(Shape(lambda p: sd_cyl(p, 0.8, 1.2), "steel", at=wheel_at - np.array([0, 0, 0.8]), R=rot(pitch=90), obj=5))
    gauge_at = at + np.array([-6.0, 24.0, BOIL_R - 1.0])
    sc.add(Shape(lambda p: sd_cyl(p, 2.6, 0.8, 0.3), "white", at=gauge_at, R=rot(yaw=-25) @ rot(pitch=90), obj=6,
                 paint=lambda pl, pw, n: (np.where((np.linalg.norm(pl[:, [0, 2]], axis=-1) > 2.0) | (n[:, 2] < 0.5),
                                                   "steel", "white").astype(object), None)))
    # A small tank lying in front on the right.
    tank_R = rot(yaw=-20) @ rot(roll=90)
    sc.add(Shape(lambda p: smin(sd_cyl(p, 5.5, 9.5, 2.0), sd_ellipsoid(p - np.array([0, 0, 0]), (5.5, 11.5, 5.5)), 2.0),
                 "door_red", at=(13.0, 5.5, 9.0), R=tank_R, obj=7,
                 paint=lambda pl, pw, n: (np.where(fbm(pl * 0.3, 3, 206) > 0.62, "door_red", "dark_rust").astype(object),
                                          0.85 + 0.25 * noise(pl * 1.1, 207))))
    rng = np.random.default_rng(8)
    for k in range(3):
        sc.add(Shape(lambda p: sd_box(p, (2.2, 0.6, 1.4), 0.3), "scrap_steel",
                     at=(rng.uniform(-22, 0), 0.6, rng.uniform(10, 15)), R=rot(yaw=rng.uniform(0, 180)), obj=10 + k))
    return finish(sc, 64, 64, "block-2i")


# ---------------------------------------------------------------------------
# Wheelbarrow.

WB_R = rot(yaw=-58)


def tray_sd(p):
    # A tapered tub: wider at the top, narrower at the bottom, sloping at
    # the front (toward the wheel, +x).
    y = p[:, 1]
    t = np.clip((y + 5.0) / 10.0, 0, 1)
    hx = 9.0 + 3.5 * t
    hz = 6.0 + 2.5 * t
    q = np.stack([np.abs(p[:, 0] - 1.6 * t) - hx, np.abs(y) - 5.0, np.abs(p[:, 2]) - hz], -1)
    outer = np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(np.max(q, axis=-1), 0) - 0.8
    q2 = np.stack([np.abs(p[:, 0] - 1.6 * t) - (hx - 1.0), np.abs(y - 1.0) - 5.0, np.abs(p[:, 2]) - (hz - 1.0)], -1)
    inner = np.linalg.norm(np.maximum(q2, 0), axis=-1) + np.minimum(np.max(q2, axis=-1), 0)
    return np.maximum(outer * 0.7, -inner)


def wheelbarrow():
    sc = Scene(materials())
    tray_at = WB_R @ np.array([0.0, 13.0, 0.0])
    sc.add(Shape(tray_sd, "rust", at=tray_at, R=WB_R, obj=0,
                 paint=lambda pl, pw, n: (np.where(fbm(pl * 0.22, 3, 301) > 0.5, "blue", "rust").astype(object),
                                          0.82 + 0.3 * noise(pl * 1.1, 302)),
                 bump=lambda p: 0.4 * np.maximum(noise(p * 0.35, 303) - 0.5, 0), bump_k=2.0))
    # Rubble heaped inside: bricks and broken concrete in dirt.
    def heap(p):
        _, edge = cells(p * 0.33, 305)
        chunks = np.clip(0.12 - edge, 0, None) * 9.0       # cracks between the lumps
        return np.maximum(sd_ellipsoid(p - np.array([0.5, 3.0, 0]), (11.0, 8.0, 7.6)) + (fbm(p * 0.35, 3, 304) - 0.5) * 2.0
                          + chunks, -(p[:, 1] - 0.0))
    def heap_paint(pl, pw, n):
        ident, edge = cells(pl * 0.33, 305)
        mats = np.where(ident < 0.3, "brick", np.where(ident < 0.55, "concrete", "dirt")).astype(object)
        mult = 0.8 + 0.3 * np.clip(edge * 6, 0, 1)
        return mats, mult
    sc.add(Shape(heap, "dirt", at=tray_at, R=WB_R, obj=1, paint=heap_paint))
    # Wheel at the front (flat on the bottom), forks, legs, handles.
    wheel_at = WB_R @ np.array([15.5, 5.0, 0.0])
    sc.add(Shape(lambda p: sd_ring(p, 2.0, 5.2, 1.7, 0.8) + np.maximum(-(p[:, 2] + 4.4), 0) * 0.0, "rubber", at=wheel_at,
                 R=WB_R @ rot(pitch=90), obj=2, paint=props_hd.tyre_paint(None, 9)))
    sc.add(Shape(lambda p: sd_cyl(p, 2.0, 2.0), "dull_steel", at=wheel_at, R=WB_R @ rot(pitch=90), obj=2))
    for side in (-1, 1):
        rail = tube([WB_R @ np.array([15.5, 5.0, side * 2.6]), WB_R @ np.array([9.0, 9.5, side * 5.5]),
                     WB_R @ np.array([-11.0, 10.0, side * 6.5]), WB_R @ np.array([-21.0, 12.5, side * 7.5])], 0.75)
        sc.add(Shape(rail, "dull_steel", obj=3))
        leg = tube([WB_R @ np.array([-7.0, 9.5, side * 6.2]), WB_R @ np.array([-8.5, 0.6, side * 6.8]),
                    WB_R @ np.array([-11.5, 0.6, side * 6.8])], 0.7)
        sc.add(Shape(leg, "dull_steel", obj=4))
        sc.add(Shape(lambda p, side=side: sd_capsule(p, WB_R @ np.array([-19.0, 12.2, side * 7.3]),
                                                     WB_R @ np.array([-23.5, 13.0, side * 7.8]), 1.1),
                     "black", obj=5))
    return finish(sc, 48, 48, "block-3h")


# ---------------------------------------------------------------------------
# Gas pump.

PUMP_R = rot(yaw=-24)


def pump_body(p):
    y = p[:, 1]
    # Rounded cabinet, narrower at the top, on a plinth.
    t = np.clip(y / 26.0, 0, 1)
    body = sd_box(p - np.array([0, 13.5, 0]), np.array([1.0, 1.0, 1.0]) * 0 + (6.5, 12.5, 5.0), 2.2)
    body = body + 0.6 * t
    plinth = sd_box(p - np.array([0, 1.0, 0]), (8.0, 1.0, 6.5), 0.4)
    return np.minimum(body, plinth)


def pump_paint(pl, pw, n):
    y = pl[:, 1]
    mats = np.full(len(pl), "teal", dtype=object)
    front = n @ (PUMP_R @ np.array([0, 0, 1.0])) > 0.6
    # Cream band round the middle, a dial window and a price panel.
    mats[(y > 12.0) & (y < 15.5)] = "cream"
    dial = front & (np.abs(pl[:, 0]) < 4.2) & (y > 17.0) & (y < 23.0)
    mats[dial] = "cream"
    mult = 0.88 + 0.18 * noise(pl * 1.4, 401)
    mult[dial & ((np.abs(pl[:, 0]) > 3.6) | (y < 17.6) | (y > 22.4))] *= 0.45   # the window's frame
    mult[dial & (np.abs(y - 20.0) < 0.4) & (np.abs(pl[:, 0]) < 3.0)] *= 0.55    # dial numbers
    mult[dial & (np.abs(pl[:, 0] - 0.0) < 0.35) & (y > 19.0)] *= 0.45            # the needle
    # Rust and flaking paint, worst near the bottom.
    rust = fbm(pl * 0.25, 4, 402) + (5.0 - np.clip(y, 0, 5.0)) * 0.05
    mats[rust > 0.6] = "rust"
    mats[(rust > 0.55) & (rust <= 0.6)] = "dark_rust"
    mats[y < 2.0] = "concrete"
    return mats, mult


def gas_pump():
    sc = Scene(materials())
    sc.add(Shape(pump_body, "teal", R=PUMP_R, obj=0, paint=pump_paint))
    # The glass globe on top, on a short neck, with a red band.
    globe_at = PUMP_R @ np.array([0.0, 31.0, 0.0])
    sc.add(Shape(lambda p: sd_cyl(p, 2.0, 1.5), "dull_steel", at=PUMP_R @ np.array([0.0, 27.2, 0.0]), obj=1))
    sc.add(Shape(lambda p: sd_ellipsoid(p, (4.6, 4.0, 2.4)), "white", at=globe_at, R=PUMP_R, obj=2,
                 paint=lambda pl, pw, n: (np.where(np.abs(pl[:, 1]) < 1.1, "red", "white").astype(object), None)))
    # The nozzle hooked on the side and its hose looping to the ground.
    side = PUMP_R @ np.array([7.4, 0.0, 0.0])
    holster = PUMP_R @ np.array([7.4, 16.0, 1.5])
    sc.add(Shape(lambda p: sd_box(p, (1.0, 2.6, 1.4), 0.4), "dull_steel", at=holster, R=PUMP_R, obj=3))
    hose = tube([PUMP_R @ np.array([6.0, 9.0, 3.5]), PUMP_R @ np.array([10.0, 4.0, 6.0]),
                 PUMP_R @ np.array([12.0, 0.9, 10.0]), PUMP_R @ np.array([6.0, 0.9, 12.5]),
                 PUMP_R @ np.array([-2.0, 0.9, 11.0]), PUMP_R @ np.array([-8.0, 0.9, 12.0])], 0.95)
    sc.add(Shape(hose, "black", obj=4))
    sc.add(Shape(lambda p: sd_capsule(p, PUMP_R @ np.array([7.8, 14.5, 2.5]), PUMP_R @ np.array([8.8, 19.0, 3.5]), 0.8),
                 "steel", obj=5))
    # An oil can and a tyre leaning on it.
    sc.add(Shape(lambda p: sd_ring(p, 3.4, 7.2, 2.2, 1.0), "rubber", at=PUMP_R @ np.array([-8.5, 7.0, 4.0]),
                 R=PUMP_R @ rot(yaw=10) @ rot(pitch=80, roll=-10), obj=6, paint=props_hd.tyre_paint(None, 4)))
    # A jerry can stood on the right.
    can_R = rot(yaw=-50)
    can_at = PUMP_R @ np.array([12.0, 0.0, 3.0]) + np.array([0, 6.5, 0])
    sc.add(Shape(lambda p: sd_box(p, (4.6, 6.5, 2.2), 1.0) - 0.3 * (np.abs(p[:, 2]) > 1.8) * (np.abs(np.abs(p[:, 0]) - 2.0) < 0.5),
                 "door_red", at=can_at, R=can_R, obj=7,
                 paint=lambda pl, pw, n: (np.where(fbm(pl * 0.35, 3, 403) > 0.58, "dark_rust", "door_red").astype(object),
                                          np.where(np.abs(np.abs(pl[:, 0] + pl[:, 1] * 0.5) - 2.0) < 0.5, 0.7, 1.0))))
    sc.add(Shape(lambda p: sd_capsule(p, (-1.5, 7.4, 0), (2.0, 7.4, 0), 0.7), "door_red", at=can_at - np.array([0, 6.5, 0]),
                 R=can_R, obj=7))
    sc.add(Shape(lambda p: sd_cyl(p, 1.0, 1.0), "dull_steel", at=can_at + can_R @ np.array([3.2, 7.0, 0.0]), R=can_R, obj=8))
    return finish(sc, 48, 48, "block-3i")


PROPS = {
    "block-2h": pallet_stacks,
    "block-2i": boiler,
    "block-3h": wheelbarrow,
    "block-3i": gas_pump,
}


def main(names=None):
    for n in names or list(PROPS):
        PROPS[n]()


if __name__ == "__main__":
    main(sys.argv[1:])
