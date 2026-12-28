"""The ocean's fence between lanes: the piles of a drowned jetty with an old
fishing net strung between them.

Weathered timber piles, no two the same height, silvered at the top and
furred with algae and barnacles lower down. Tarred rope is lashed round each
one and runs to the next, holding up a net on glass floats and corks; the
current fills the net, a strand of kelp has snagged on it, and seagrass has
grown up round the piles' feet. (It replaced a row of bright corals that
looked like stickers.)

Modelled in 3D and drawn from the front and from the side: see
../fence_common.py. Seen through a little of the ground's water (water.py)
like the act's props, then graded.

python3 fences_hd.py -> out/environment/fence-1.png, fence-side-1.png,
                        previews/hd_fence*.png
"""
import math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))

from pixr import Scene, Shape, sd_ellipsoid, sd_torus, noise, fbm, cells, rot
from palette import RAMPS, INK, hex_rgb
from grade import grade, srgb_to_linear, linear_to_srgb
from water import veil
from cast_shadows import SHADE
import props_hd
from props_hd import mat
import fence_common as fc
from fence_common import Frame, Wire, LENGTH, BAY

ACT = "ocean"
TE, SA, KE, CO, WO = (RAMPS[k] for k in ("teal", "sand", "kelp", "coral", "wood"))
WATER = 0.16                    # how much of the ground's water is over it
PITCH = 7.68                    # px between the net's strands (25 a tile)
# Each pile: radius, height, lean (px along at its top).
PILES = [(3.7, 30.5, -0.8), (3.2, 27.5, 1.2), (4.0, 31.0, 0.5), (3.4, 28.5, -1.1)]
LASH = 23.0                     # the height the rope is lashed at
FOOT = 1.6                      # the net's foot rope
SAG = [3.4, 2.2, 3.0, 4.2]      # how far each bay's rope hangs
BELLY = [0.7, 1.0, 0.55, 0.9]   # how full the current blows each bay's net


def lin(hexcol):
    return srgb_to_linear(np.array(hex_rgb(hexcol), float))


def materials():
    m = props_hd.materials()
    m.update({
        "timber": mat([INK, "#2e2118", WO[0], WO[1], "#a07a52", SA[2]], 0.74, albedo=1.0),
        "silver": mat([INK, "#3a332c", SA[0], "#9a9080", SA[3]], 0.76, albedo=1.0),
        "check": mat([INK, "#1c1512", "#2e2118"], 0.7, albedo=0.8),
        "endgrain": mat([INK, WO[0], WO[1], SA[2], SA[3]], 0.8, albedo=1.0),
        "rope": mat([INK, "#4a3c26", "#7c6640", "#b09862", SA[3]], 0.7, albedo=1.0),
        "glass": mat([INK, "#143c3c", TE[0], TE[1]], 0.72, albedo=1.0, ks=0.5, shin=26),
        "cork": mat([INK, "#6a3420", CO[2], CO[3]], 0.62, albedo=1.0, ks=0.1),
    })
    return m


def pile_paint(seed, top, axis):
    """Split, silvered timber: a long grain, dark checks (drying cracks),
    pale rings on the sawn top; algae and barnacles toward the foot."""
    def f(pl, pw, n):
        ang = np.arctan2(pw[:, 2] - axis[2], pw[:, 0] - axis[0])
        r = np.hypot(pw[:, 2] - axis[2], pw[:, 0] - axis[0])
        y = pw[:, 1]
        mats = np.full(len(pl), "timber", dtype=object)
        # Silver-grey where the light bleached it: the upper half, in streaks.
        streak = fbm(np.stack([ang * 2.6, y * 0.07, ang * 0 + seed], -1), 3, seed)
        mats[streak + 0.35 * np.clip(y / top, 0, 1) > 0.72] = "silver"
        grain = noise(np.stack([ang * 7.0, y * 0.16, ang * 0 + seed * 3], -1), seed + 1)
        mult = 0.68 + 0.5 * grain
        check = noise(np.stack([ang * 5.0, y * 0.09, ang * 0 + seed * 7], -1), seed + 2)
        mats[check > 0.8] = "check"
        end = (n[:, 1] > 0.72) & (y > top - 4)
        mats[end] = "endgrain"
        mult[end] = 0.84 + 0.22 * np.cos(r[end] * 4.2) ** 2
        low = np.clip(1 - y / 15.0, 0, 1)
        fur = fbm(pw * 0.42 + seed * 2.0, 3, seed + 3) + 0.42 * low
        mats[(fur > 0.74) & ~end] = "algae"
        ident, edge = cells(pw * 0.62 + seed, seed + 4)
        shell = (edge > 0.1) & (ident < 0.75) & (fbm(pw * 0.2 + seed, 2, seed + 5) + 0.45 * low > 0.86)
        mats[shell & ~end] = "barnacle"
        mult[shell & ~end] = 0.7 + 1.1 * edge[shell & ~end]
        return mats, mult * (0.8 + 0.2 * np.clip(y / 9.0, 0, 1))
    return f


def rope_paint(twist):
    """Laid rope: slanting strands."""
    def f(pl, pw, n):
        return None, 0.72 + 0.4 * np.abs(np.sin(twist(pw)))
    return f


def bay_of(along):
    b = (np.asarray(along, float) - BAY / 2) / BAY
    k = np.floor(b)
    return k.astype(int) % 4, b - k


def head(along):
    """The head rope's height: lashed at the piles, sagging between."""
    k, t = bay_of(along)
    return LASH - np.array(SAG)[k] * np.sin(math.pi * t) ** 1.2


def belly(along, v, frame):
    """How far the current pushes the net out, v 0 (head rope) .. 1 (foot)."""
    k, t = bay_of(along)
    full = np.array(BELLY)[k] * np.sin(math.pi * t) ** 1.3
    if frame.side:
        # The net is a bare line from here: let it stream out to the right.
        return (3.0 + 9.0 * full) * np.sin(math.pi * np.clip(v, 0, 1) * 0.72)
    return 4.5 * full * np.sin(math.pi * np.clip(v, 0, 1)) + 1.5 * full * v


def tone(p, dark, light, seed):
    """A strand's colour along it: bleached, with darker algae patches."""
    g = np.clip((fbm(p * 0.13 + seed, 3, seed) - 0.42) * 4, 0, 1)[:, None]
    return dark * g + light * (1 - g)


def net(frame, face):
    wires = []
    light, dark = lin(SA[3]) * 0.66, lin(KE[1]) * 0.8 + lin(SA[0]) * 0.3
    v = np.linspace(0, 1, 56)
    drop = LASH - FOOT
    for sign in (1, -1):
        for k in range(-8, int(LENGTH / PITCH) + 9):
            along = k * PITCH + sign * v * drop * 0.98
            up = head(along) * (1 - v) + FOOT * v
            p = frame.at(along, up, face + belly(along, v, frame))
            home = frame.at(np.mod(along, LENGTH), up)
            # A knot where two strands cross, every half pitch along.
            knot = np.abs(np.cos(math.pi * v * drop * 0.98 / (PITCH / 2)))
            wires.append(Wire(p, 0.36 if frame.side else 0.42, tone(home, dark, light, 71),
                              light=0.74 + 0.36 * knot ** 6, casts=0.8))
    return wires


def ropes(frame, face):
    """The head rope and the foot rope, laid from strands (light and dark by
    turns along them)."""
    wires = []
    hemp = lin("#b09862")
    along = np.linspace(-26, LENGTH + 26, 1400)
    twist = 0.62 + 0.5 * np.abs(np.sin(along * math.pi / 2.0))
    p = frame.at(along, head(along), face)
    wires.append(Wire(p, 0.95, tone(frame.at(np.mod(along, LENGTH), 20.0), hemp * 0.7, hemp, 72), light=twist, casts=1.0))
    v = np.ones_like(along)
    p = frame.at(along, FOOT + 0.5 * np.sin(along * 2 * math.pi / LENGTH * 7), face + belly(along, v, frame))
    wires.append(Wire(p, 0.75, hemp * 0.42, light=twist, casts=1.0))
    return wires


def growth(frame, rng):
    """Seagrass round the piles' feet, thinner between them, and a strand of
    kelp hung over the rope."""
    wires = []
    blades = [(a + rng.normal(0, 3.4), 1.0) for a in frame.posts for _ in range(20)] + \
        [(rng.uniform(0, LENGTH), 0.6) for _ in range(40)]
    for a, tall in blades:
        height = rng.uniform(3.5, 9.0) * tall
        lean, out = rng.normal(0.25, 0.4), rng.uniform(-3.5, 8.0) if frame.side else rng.uniform(-1.0, 5.5)
        t = np.linspace(0, 1, 9)
        c = (lin(KE[0]) * 1.3 if rng.random() < 0.5 else lin(TE[0])) * rng.uniform(0.6, 1.4)
        for wrap in (-LENGTH, 0, LENGTH):
            if -12 < a + wrap < LENGTH + 12:
                p = frame.at(a + wrap + lean * height * t ** 1.7, height * t, out + 0.8 * t)
                wires.append(Wire(p, 0.46, c, light=0.4 + 0.65 * t, casts=0.4))
    # The kelp: a few ribbons over the rope, streaming out with the net.
    for a, long_, sway in ((79.0, 15.0, 2.2), (81.5, 19.0, -1.6), (84.0, 12.0, 1.4), (150.0, 11.0, -1.8), (152.0, 15.0, 1.5)):
        t = np.linspace(0, 1, 60)
        along = a + sway * np.sin(t * 5.0) * t + (a - 80 if a < 100 else a - 151) * 0.4 * t
        out = 1.5 + (5.5 if frame.side else 3.0) * np.sin(t * 2.2)
        p = frame.at(along, head(along) + 1.2 - long_ * t, (4.4 if frame.side else 0.0) + out)
        c = lin(KE[1]) * 0.75
        wires.append(Wire(p, 0.95, c, shine=0.12, light=0.62 + 0.4 * np.abs(np.sin(t * long_ * 0.55 + a)), casts=0.9))
    return wires


def model(side):
    frame = Frame(side)
    sc = Scene(materials())
    rng = np.random.default_rng(73)
    # From the side the net hangs on the piles' right, so they stand clear.
    face = 4.4 if side else 0.0
    for i, a in enumerate(frame.posts):
        r, top, lean = PILES[i]
        foot, tip = frame.at(a, -1.0), frame.at(a + lean, top)
        axis = tip - foot
        def pile(p, f=foot, ax=axis, r=r, i=i):
            h = np.clip((p[:, 1] - f[1]) / ax[1], 0, 1)
            q = p - f - h[:, None] * ax
            rough = 0.5 * (noise(np.stack([np.arctan2(q[:, 2], q[:, 0]) * 3.0, p[:, 1] * 0.12, h * 0 + i], -1), 80 + i) - 0.5)
            d = np.hypot(q[:, 0], q[:, 2]) - r * (1.06 - 0.1 * h) + rough
            cut = ax[1] + f[1] + 0.25 * q[:, 0] * (1 if i % 2 else -1)      # sawn a little off square
            return np.maximum(d, p[:, 1] - cut) * 0.85
        sc.add(Shape(pile, "timber", obj=i, paint=pile_paint(80 + i, top, (foot + tip) / 2)))
        # The lashing: rope wound round it.
        for k in range(3):
            up = LASH - 1.6 + k * 1.55
            at = frame.at(a + lean * up / top, up)
            sc.add(Shape(lambda p, r=r: sd_torus(p, r + 0.25, 0.85), "rope", at=at, R=rot(roll=(-4, 3, -2, 4)[i]), obj=10 + i,
                         paint=rope_paint(lambda w, c=at: np.arctan2(w[:, 2] - c[2], w[:, 0] - c[0]) * 5 + w[:, 1] * 1.5)))
        # Stones packed round its foot.
        for da, o, rad in ((-4.6, 1.5, 2.3), (4.4, 2.6, 2.7), (0.6, 4.6, 1.9)):
            size = rad * rng.uniform(0.85, 1.15)
            sc.add(Shape(lambda p, s=size, k=i: sd_ellipsoid(p, (s * 1.2, s * 0.8, s)) + 0.5 * (noise(p * 0.9 + k, 90) - 0.5),
                         "rock", at=frame.at(a, 0.4) + np.array([da, 0, o + rng.uniform(-0.6, 0.6)]), obj=20 + i * 3 + int(da > 0) + 2 * int(o > 4),
                         paint=lambda pl, pw, n: (np.where((n[:, 1] > 0.6) & (noise(pw * 0.8, 91) > 0.5), "algae", "rock").astype(object),
                                                  0.8 + 0.4 * noise(pw * 1.4, 92))))
    # Floats on the head rope: a glass ball or two a bay, corks between.
    for along, kind in ((3.5, "cork"), (12.0, "cork"), (36.0, "cork"), (48.0, "glass"), (60.0, "cork"), (84.0, "cork"), (92.0, "cork"),
                        (103.0, "cork"), (132.0, "cork"), (145.0, "glass"), (157.0, "cork"), (180.0, "cork"), (187.0, "cork")):
        at = frame.at(along, head(along) + (0.6 if kind == "glass" else 0.0), face + 0.4)
        if kind == "glass":
            sc.add(Shape(lambda p: sd_ellipsoid(p, (3.1, 3.1, 3.1)), "glass", at=at, obj=50 + int(along),
                         paint=lambda pl, pw, n: (np.where(np.minimum(np.abs(pl[:, 0]), np.abs(pl[:, 1] + pl[:, 0] * 0.3)) < 0.35,
                                                           "rope", "glass").astype(object), None)))
        else:
            sc.add(Shape(lambda p: sd_ellipsoid(p, (1.9, 1.45, 1.45)), "cork", at=at, R=frame.turn(), obj=50 + int(along),
                         paint=lambda pl, pw, n: (None, 0.8 + 0.35 * noise(pw * 1.6, 95))))
    # A sea star on the tallest pile.
    r, top, lean = PILES[2]

    def star(p):
        rr, ang = np.hypot(p[:, 0], p[:, 1]), np.arctan2(p[:, 1], p[:, 0])
        s = np.mod(ang - math.pi / 2 + math.pi / 5, 2 * math.pi / 5) - math.pi / 5
        arm = rr * np.abs(np.sin(s)) - 1.45 * np.clip(1 - rr / 4.4, 0, 1) - 0.25
        return np.maximum(np.maximum(arm, rr - 4.0), np.abs(p[:, 2] + 0.08 * p[:, 0] ** 2) - 0.7)
    sc.add(Shape(star, "star", at=frame.at(frame.posts[2] + 0.2, 11.0) + np.array([0, 0, r + 0.3]), R=rot(roll=14), obj=40,
                 paint=lambda pl, pw, n: (None, 0.85 + 0.35 * (noise(pl * 2.4, 96) > 0.6))))
    return frame, sc, net(frame, face) + ropes(frame, face) + growth(frame, rng)


def to_act(rgb_lin):
    return grade(veil(linear_to_srgb(rgb_lin), WATER))


def main():
    for name, side in (("fence-1", False), ("fence-side-1", True)):
        frame, sc, wires = model(side)
        fc.save(fc.draw(frame, sc, wires, to_act, seed=73, exposure=1.75, shadow=0.85, cast_gain=2.0, ink=SHADE), ACT, name)


if __name__ == "__main__":
    main()
