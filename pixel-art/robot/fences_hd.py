"""The robot works' fence between lanes: machine guarding, the steel mesh
panels that keep people away from a factory's robots.

Square posts in worn safety yellow, bolted to a low steel kerb, with a
welded mesh panel in a dark tube frame clipped between each pair, and one
small warning plate a pane. Nothing on it glows: beams of light are what the
Vault's lasers look like, and those hurt (this replaced a red laser fence
that got mistaken for a trap).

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

from pixr import Material, Scene, Shape, sd_box, sd_capsule, sd_cyl, noise, fbm
from palette import RAMPS, INK, SHADOW, hex_rgb
from grade import grade, srgb_to_linear, linear_to_srgb
import fence_common as fc
from fence_common import Frame, Wire, LENGTH, BAY

ACT = "robot"
C, S, H, RU = (RAMPS[k] for k in ("concrete", "steel", "hazard", "rust"))
KERB = 2.2                      # its height
KERB_HALF = 4.6                 # half its width
POST_TOP, POST_HALF = 30.0, 2.0
PANEL = (KERB + 1.6, 27.2)      # the panels' bottom and top
CLEAR = 3.4                     # px between a post's middle and its panel's frame


def lin(hexcol):
    return srgb_to_linear(np.array(hex_rgb(hexcol), float))


def mat(ramp, at=0.7, **kw):
    m = Material(ramp, **kw)
    m.albedo_at = at
    return m


def materials():
    return {
        "yellow": mat([INK, "#4a3812", H[0], H[1], H[2]], 0.84, albedo=1.05, ks=0.22, shin=14),
        "chipped": mat([INK, S[0], C[1], C[2]], 0.7, albedo=0.9, ks=0.2),
        "tube": mat([INK, SHADOW, C[0], S[1], C[3]], 0.62, albedo=1.0, ks=0.55, shin=12),
        "kerb": mat([INK, C[0], "#4c525e", C[2], C[3]], 0.52, albedo=0.95, ks=0.2, shin=12),
        "bolt": mat([INK, S[1], S[2], S[3]], 0.8, albedo=1.0, ks=0.5, shin=12),
        "rust": mat([INK, RU[0], RU[1], RU[2]], 0.6, albedo=0.9),
        "plate": mat([INK, H[0], H[1], H[2], C[4]], 0.8, albedo=1.0, ks=0.1),
        "black": mat([INK, INK, SHADOW], 0.8, albedo=0.8),
    }


def post_paint(seed):
    """Safety yellow, chipped along its edges and scuffed near the floor."""
    def f(pl, pw, n):
        mats = np.full(len(pl), "yellow", dtype=object)
        corner = np.minimum(np.abs(np.abs(pl[:, 0]) - POST_HALF), np.abs(np.abs(pl[:, 2]) - POST_HALF))
        wear = fbm(pl * np.array([0.6, 0.35, 0.6]) + seed * 5.3, 3, seed)
        low = np.clip(1 - pw[:, 1] / 10, 0, 1)
        mats[wear + 0.12 * low + 0.05 * (corner < 0.3) > 0.76] = "chipped"
        mats[pl[:, 1] > POST_TOP / 2 - 1.2] = "tube"           # a black plastic cap
        grime = 1 - 0.3 * low - 0.12 * (noise(pw * np.array([1.4, 0.3, 1.4]), seed + 2) > 0.66)
        return mats, grime * (0.92 + 0.14 * noise(pw * 0.9, seed + 3))
    return f


def kerb_paint(frame):
    """Painted steel channel: scuffed, a joint under every post, rust at the
    joints."""
    def f(pl, pw, n):
        x, y, _ = frame.screen(pw)
        a = (y + frame.cos * pw[:, 1] - fc.FOOT_SIDE + BAY / 2) if frame.side else x
        a = np.mod(a, LENGTH)
        off = np.abs(np.mod(a, BAY) - BAY / 2)                  # px from the nearest post
        q = np.stack([a * 0.11, pl[:, 1] * 0.3, pl[:, 2] * 0.3 + pl[:, 0] * 0.0], -1)
        mats = np.full(len(pl), "kerb", dtype=object)
        mats[(off < 8) & (fbm(q * 2.4 + 4, 3, 51) > 0.6)] = "rust"
        mult = 0.8 + 0.3 * fbm(q * 3.0, 3, 52)
        mult = mult * np.where(np.abs(off - 6.0) < 0.5, 0.55, 1.0)   # the joints
        return mats, mult
    return f


def plate_paint(pl, pw, n):
    """The warning plate's face: a dark exclamation mark."""
    u, v = pl[:, 0], pl[:, 1]
    mats = np.full(len(pl), "plate", dtype=object)
    mats[(np.abs(u) < 0.55) & (v < 2.4) & (v > -3.6) & (np.abs(v + 2.0) > 0.6)] = "black"
    return mats, 0.9 + 0.14 * noise(pw * 0.8, 61)


def plate_sd(p):
    """A triangular plate, point up, rounded at the corners."""
    side = (np.abs(p[:, 0]) * 1.06 + p[:, 1] * 0.6 - 3.0) / math.hypot(1.06, 0.6)
    return np.maximum(np.maximum(side, -p[:, 1] - 4.2), np.abs(p[:, 2]) - 0.3) - 0.35


def bays(frame):
    """[from, to] px along of each panel, the ones over the tile's ends too."""
    return [(BAY * (k + 0.5) + CLEAR, BAY * (k + 1.5) - CLEAR) for k in range(-1, LENGTH // BAY)]


def mesh(frame, out):
    """The panels' welded wire, in 5 px squares. Each wire is on a whole
    pixel, an odd number of them from the next: the camera zooms out to half
    at fences, showing every other pixel, and this way it always shows every
    other wire (an even spacing hid all of a panel's, or none)."""
    wires = []
    steel = lin(C[0]) * 0.8
    for a0, a1 in bays(frame):
        for k in range(8):
            up = np.linspace(*PANEL, 30)
            wires.append(Wire(frame.at((a0 + a1) / 2 + (k - 3.5) * 5, up, out + 0.3), 0.45, steel, shine=0.3))
        for row in (10.5, 15.5, 20.5):
            along = np.linspace(a0, a1, 40)
            wires.append(Wire(frame.at(along, (fc.FOOT_FRONT - row) / frame.cos, out), 0.45, steel * 0.55, shine=0.12))
    return wires


def model(side):
    frame = Frame(side)
    sc = Scene(materials())
    # From the side the panels hang on the posts' right faces, so the posts
    # stand clear of them.
    out = POST_HALF + 1.6 if side else 0.0
    turn = frame.turn()
    far = LENGTH * 2.0
    middle = frame.at(LENGTH / 2, KERB / 2, 0.0)
    sc.add(Shape(lambda p: sd_box(p, (far, KERB / 2, KERB_HALF), 0.4), "kerb", at=middle, R=turn, obj=0,
                 paint=kerb_paint(frame)))
    for i, a in enumerate(frame.posts):
        sc.add(Shape(lambda p: sd_box(p, (POST_HALF, POST_TOP / 2, POST_HALF), 0.35), "yellow",
                     at=frame.at(a, POST_TOP / 2), obj=1 + i, paint=post_paint(i + 1)))
        # Its foot plate and bolts.
        sc.add(Shape(lambda p: sd_box(p, (4.4, 0.5, 3.6), 0.2), "bolt", at=frame.at(a, KERB + 0.4), R=turn, obj=10 + i))
        for da in (-3.4, 3.4):
            for o in (-2.6, 2.6):
                sc.add(Shape(lambda p: sd_cyl(p, 0.8, 0.8, 0.2), "bolt",
                             at=frame.at(a, KERB + 1.0, o) + turn @ np.array([da, 0, 0]), obj=10 + i))
    for k, (a0, a1) in enumerate(bays(frame)):
        corners = [frame.at(a, up, out) for a, up in ((a0, PANEL[0]), (a0, PANEL[1]), (a1, PANEL[1]), (a1, PANEL[0]))]

        def tube(p, c=corners):
            d = sd_capsule(p, c[0], c[1], 0.85)
            for j in (1, 2, 3):
                d = np.minimum(d, sd_capsule(p, c[j], c[(j + 1) % 4], 0.85))
            return d
        sc.add(Shape(tube, "tube", obj=20 + k))
        # Clips from the frame to the posts.
        for a, da in ((a0, -CLEAR), (a1, CLEAR)):
            for up in (8.0, 23.0):
                ends = frame.at(a, up, out), frame.at(a + da, up, out * 0.6)
                sc.add(Shape(lambda p, e=ends: sd_capsule(p, *e, 0.7), "bolt", obj=20 + k))
    sc.add(Shape(plate_sd, "plate", at=frame.at(LENGTH / 2, 16.0, out + 0.9), R=turn,
                 obj=40, paint=plate_paint))
    return frame, sc, mesh(frame, out)


def to_act(rgb_lin):
    return grade(linear_to_srgb(rgb_lin))


def main():
    for name, side in (("fence-1", False), ("fence-side-1", True)):
        frame, sc, wires = model(side)
        fc.save(fc.draw(frame, sc, wires, to_act, seed=85, shadow=0.8, cast_gain=2.6 if side else 1.7), ACT, name)


if __name__ == "__main__":
    main()
