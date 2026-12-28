"""The junkyard's fence between lanes: chain-link on galvanised steel posts.

Each post is a scaffold pipe in a concrete footing half buried in the dirt,
with a domed cap, a top rail through it and clamp bands holding the mesh.
The mesh is woven (each wire rises over and under the ones it crosses), has
been leant on and driven into (it bellies out between the posts), and rusts
from the ground up. Dry weeds grow along its foot, where no wheel reaches.

Modelled in 3D and drawn from the front and from the side: see
../fence_common.py.

python3 fences_hd.py -> out/environment/fence-1.png, fence-side-1.png,
                        previews/hd_fence*.png
"""
import math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))

from pixr import Material, Scene, Shape, sd_capsule, sd_ellipsoid, sd_torus, noise, fbm
from palette import RAMPS, INK, SHADOW, hex_rgb
from grade import grade, srgb_to_linear, linear_to_srgb
import fence_common as fc
from fence_common import Frame, Wire, LENGTH, BAY

ACT = "junkyard"
E, S, RU, O = (RAMPS[k] for k in ("earth", "steel", "rust", "olive"))
POST_TOP, RAIL = 30.0, 27.0
PITCH = 7.68                    # px between the mesh's wires (25 a tile)
POST_R = 2.0


def lin(hexcol):
    return srgb_to_linear(np.array(hex_rgb(hexcol), float))


def mat(ramp, at=0.7, **kw):
    m = Material(ramp, **kw)
    m.albedo_at = at
    return m


def materials():
    return {
        "zinc": mat([INK, S[0], S[1], S[2], S[3], S[4]], 0.86, albedo=1.05, ks=0.4, shin=16),
        "rust": mat([INK, "#4a2418", RU[0], RU[1], RU[2]], 0.66, albedo=0.95, ks=0.05),
        "band": mat([INK, S[0], S[1], S[2]], 0.8, albedo=0.95, ks=0.4, shin=14),
        "concrete": mat([INK, SHADOW, S[1], S[3], S[4]], 0.6, albedo=0.95),
        "dirt": mat([INK, SHADOW, E[0], E[1], E[2]], 0.7, albedo=0.95),
    }


def pipe_paint(seed, foot):
    """Galvanised pipe: a spangled grey, rusty at the foot (`foot` high) and
    in runs below the bands."""
    def f(pl, pw, n):
        mats = np.full(len(pl), "zinc", dtype=object)
        spots = fbm(pw * np.array([0.5, 0.22, 0.5]) + seed * 7.1, 3, seed)
        mats[spots + np.clip(1 - pw[:, 1] / foot, 0, 1) * 0.5 > 0.68] = "rust"
        return mats, 0.86 + 0.24 * noise(pw * 0.9, seed + 3)
    return f


def rail_paint(pl, pw, n):
    mats = np.full(len(pl), "zinc", dtype=object)
    mats[fbm(pw * 0.21 + 3.0, 3, 21) > 0.61] = "rust"
    return mats, 0.86 + 0.2 * noise(pw * 0.7, 22)


def footing_paint(pl, pw, n):
    mats = np.full(len(pl), "concrete", dtype=object)
    mats[(pw[:, 1] < 0.7) | (fbm(pw * 0.5, 3, 31) > 0.62)] = "dirt"
    return mats, 0.8 + 0.35 * noise(pw * 1.3, 32)


BULGE = [0.62, 1.0, 0.45, 0.85]  # how far each bay's mesh bellies out (share of `most`)


def bulge(along, up, frame):
    """How far out of line the mesh is. It's tied to the rail and the posts,
    and bellies out between them. From the side it would be a bare line, so
    there its foot has come loose and curls out too."""
    most = 4.0
    bay = (np.asarray(along, float) - BAY / 2) / BAY
    k = np.floor(bay).astype(int) % len(BULGE)
    t = bay - np.floor(bay)
    down = 1 - np.clip(np.asarray(up, float) / RAIL, 0, 1)
    belly = np.array(BULGE)[k] * np.sin(math.pi * t) ** 1.5
    if frame.side:
        return (3.5 + 6.0 * belly) * down ** 1.3
    return most * belly * np.sin(math.pi * down) ** 0.8


def rail_out(frame):
    """Which way the rail and the mesh hang: on the posts, or on their right
    side, so the posts stand clear of them from the side."""
    return POST_R + 0.6 if frame.side else 0.0


def rust_tint(p, color, seed, amount=1.0):
    """Mixes rust into a wire's colour along it: more toward the ground."""
    r = np.clip((fbm(p * 0.09 + seed, 3, seed) - 0.5) * 5 + np.clip(1 - p[:, 1] / 9, 0, 1) * 0.6, 0, 1) * amount
    rust = lin(RU[1]) * 0.45 + lin(E[1]) * 0.35
    return np.asarray(color) * (1 - r[:, None]) + rust * r[:, None]


def mesh(frame):
    """The chain-link: two sets of slanting wires, woven."""
    wires = []
    zinc = lin(S[3]) * 0.62
    face = rail_out(frame) + 0.7
    up = np.linspace(0.6, RAIL, 60)
    for sign in (1, -1):
        for k in range(-8, int(LENGTH / PITCH) + 9):
            along = k * PITCH + sign * (up - 0.6)
            # Over and under: a wire meets one of the other set every half
            # pitch along.
            over = np.cos(2 * math.pi * (up - 0.6) / PITCH + (math.pi if sign > 0 else 0) + k * 0)
            p = frame.at(along, up, face + bulge(along, up, frame) + 0.22 * over)
            wires.append(Wire(p, 0.3 if frame.side else 0.4, rust_tint(frame.at(np.mod(along, LENGTH), up), zinc, 41), shine=0.35,
                              light=0.84 + 0.16 * over, casts=0.9))
    # The tension wire along the bottom.
    along = np.linspace(-20, LENGTH + 20, 400)
    p = frame.at(along, 1.2, face + bulge(along, 1.2, frame))
    wires.append(Wire(p, 0.45, rust_tint(frame.at(np.mod(along, LENGTH), 1.2), zinc * 0.7, 43), shine=0.2, casts=0.8))
    return wires


def weeds(frame, rng):
    """Dry grass in clumps along the foot, thickest round the posts."""
    wires = []
    wide = 2.2 if frame.side else 1.0
    spots = [(a + rng.normal(0, 2.4), 1.0) for a in frame.posts for _ in range(int(9 * wide))] + \
        [(rng.uniform(0, LENGTH), 0.7) for _ in range(int(34 * wide))]
    straw, green = lin(E[4]), lin(O[2])
    for a, tall in spots:
        height = rng.uniform(3.0, 7.5) * tall
        lean, out = rng.normal(0, 0.45), rng.uniform(-3.5, 9.0) if frame.side else rng.uniform(-1.2, 2.6)
        t = np.linspace(0, 1, 8)
        c = straw * rng.uniform(0.45, 1.0) if rng.random() < 0.62 else green * rng.uniform(0.6, 1.05)
        for wrap in (-LENGTH, 0, LENGTH):
            if -10 < a + wrap < LENGTH + 10:
                p = frame.at(a + wrap + lean * height * t ** 1.8, height * t * (1 - 0.18 * t * abs(lean)), out + 0.5 * t)
                wires.append(Wire(p, 0.4, c, light=0.45 + 0.55 * t, casts=0.35))
    return wires


def model(side):
    frame = Frame(side)
    sc = Scene(materials())
    leans = [0.0, 1.1, -0.5, 0.4]
    for i, a in enumerate(frame.posts):
        foot, top = frame.at(a, -1.0), frame.at(a + leans[i], POST_TOP)
        sc.add(Shape(lambda p, f=foot, t=top: sd_capsule(p, f, t, POST_R), "zinc", obj=i, paint=pipe_paint(i, 9.0)))
        cap = frame.at(a + leans[i], POST_TOP + 0.4)
        sc.add(Shape(lambda p: sd_ellipsoid(p, (2.7, 1.8, 2.7)), "zinc", at=cap, obj=i))
        for up in (5.0, 12.5, 20.0):
            at = frame.at(a + leans[i] * up / POST_TOP, up)
            sc.add(Shape(lambda p: sd_torus(p, POST_R, 0.5), "band", at=at, obj=i))
        sc.add(Shape(lambda p, k=i: sd_ellipsoid(p, (4.0, 1.5, 4.0)) + (fbm(p * 0.4 + k * 5, 3, k) - 0.5) * 1.3,
                     "concrete", at=frame.at(a, 0.0), obj=10 + i, paint=footing_paint))
    ends = [frame.at(a, RAIL, rail_out(frame)) for a in (-30, LENGTH + 30)]
    sc.add(Shape(lambda p: sd_capsule(p, *ends, 0.9), "zinc", obj=20, paint=rail_paint))
    return frame, sc, mesh(frame) + weeds(frame, np.random.default_rng(65))


def to_act(rgb_lin):
    return grade(linear_to_srgb(rgb_lin))


def main():
    for name, side in (("fence-1", False), ("fence-side-1", True)):
        frame, sc, wires = model(side)
        fc.save(fc.draw(frame, sc, wires, to_act, seed=65, shadow=0.78), ACT, name)


if __name__ == "__main__":
    main()
