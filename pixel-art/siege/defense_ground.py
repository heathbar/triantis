"""What lies on the floor and is walked over."""
from defense_common import *  # noqa: F401,F403


@prop("spike_trap", 64, 76, frames=3, zoom=0.86)
def spike_trap(k):
    """Spikes down, half out, out."""
    out = (0.4, 3.4, 7.4)[k]
    sc = scene()
    # Staggered, or the spikes line up one behind another.
    spots = [(-10.0 + i * 6.7 + (j % 2) * 3.35 - 1.7, -18.6 + j * 12.4) for j in range(4) for i in range(4)]

    def holes(p):
        d = np.full(len(p), 5.0)
        for x, z in spots:
            d = np.minimum(d, np.hypot(p[:, 0] - x, p[:, 2] - z) - 2.1)
        return d

    add(sc, lambda p: np.maximum(sd_box(p - [0, 0.9, 0], (15.4, 0.9, 25.0), 0.4), -holes(p)) * 0.9, "iron", paint=rusty("gunmetal", 5, 0.42,
        extra=lambda pl, n, m, mult: (m, mult * np.where((np.abs(np.abs(pl[:, 0]) - 13.4) < 0.4) | (np.abs(np.abs(pl[:, 2]) - 23.0) < 0.5), 0.6, 1.0))))
    box(sc, (14.6, 0.2, 24.4), (0, 0.1, 0), "black", 0.1)
    rivets(sc, [(x, 1.9, z) for x in (-14.4, 14.4) for z in (-23.8, 0, 23.8)], 0.7, "chrome")
    for i, (x, z) in enumerate(spots):
        spike(sc, (x, 0.2, z), (x, 1.4 + out, z), 1.75, "blade", obj=60 + i % 3,
              paint=lambda pl, pw, n: (np.where((pl[:, 1] > 3.4) & (fbm(pw * 0.6, 2, seed=4) > 0.58), "red", "blade"), None))
    return sc


@prop("razor_wire", 72, 80, zoom=0.86)
def razor_wire(k):
    sc = scene()
    n = 0
    for z in (-11.0, 14.0):
        for x in (-14.0, 14.0):
            n += 1
            log(sc, (x, 0, z), (x + 0.4 * math.sin(n * 3), 14.5, z), 1.35, seed=n + 4, mat="wood", obj=40 + n)

    # Loops leaning one way crossed with loops leaning the other, so each
    # shows as a ring from the front and not edge on.
    def coil(p, z, lean, phase, r0=6.6, pitch=7.2):
        q = p - [0, 6.8, z]
        ang = np.arctan2(q[:, 2], q[:, 1])
        r = np.hypot(q[:, 1], q[:, 2])
        x = q[:, 0] + lean * q[:, 1] + lean * 0.5 * q[:, 2]
        along = np.mod(x + phase + pitch / 2, pitch) - pitch / 2
        wire = np.hypot(r - r0, along * 0.75) - 0.5
        step = 2 * math.pi / 8
        a = np.mod(ang + step / 2, step) - step / 2
        barb = np.maximum(np.maximum(np.abs(a) * r0 - 0.55, np.abs(r - r0) - 1.5), np.abs(along) * 0.75 - 0.42)
        return np.maximum(np.minimum(wire, barb), np.abs(q[:, 0]) - 14.6) * 0.5

    for i, (z, lean) in enumerate(((-11.0, 0.62), (-11.0, -0.62), (14.0, 0.62), (14.0, -0.62))):
        add(sc, lambda p, z=z, lean=lean, i=i: coil(p, z, lean, i * 1.9), "chrome", obj=60 + i,
            paint=worn("chrome" if i % 2 else "steel", 5 + i, 0.3, 0.6, chip="rust", chip_at=0.62))
    return sc


def _caltrop(sc, at, size, yaw, seed, obj):
    at = np.array(at, float) + [0, size * 0.42, 0]
    R = rot(yaw=yaw)
    for d in ((0, 1, 0), (0.94, -0.34, 0), (-0.47, -0.34, 0.82), (-0.47, -0.34, -0.82)):
        spike(sc, at, at + R @ np.array(d, float) * size, size * 0.24, "blade", obj=obj)


@prop("caltrop", 24, 34, frames=4, zoom=1.2, exposure=1.9)
def caltrop(k):
    sc = scene()
    _caltrop(sc, (0, 0, 0), 4.4, k * 31 + 8, k, 1)
    return sc


@prop("caltrop_sack", 60, 70, exposure=1.8)
def caltrop_sack(k):
    sc = scene()

    def sack(p):
        body = sd_ellipsoid(p - [0, 4.6, 0], (7.6, 5.6, 9.0)) * 0.9
        mouth = sd_ellipsoid(p - [4.8, 5.2, 5.6], (3.9, 3.7, 4.4)) * 0.9
        return np.maximum(np.maximum(body, -mouth), -p[:, 1])

    def cloth(pl, n, m, mult):
        inside = np.linalg.norm((pl - [4.8, 5.2, 5.6]) / [3.9, 3.7, 4.4], axis=-1) < 1.08
        return m, mult * np.where(inside, 0.45, 1.0)

    R = rot(yaw=-28)
    add(sc, sack, "jute", (-5.4, 0, -10.6), R=R, paint=worn("jute", 5, 0.34, 0.6, extra=cloth), bump=weave, bump_k=0.8)
    rod(sc, (-8.6, 0.9, -2.0), (-2.0, 0.6, 1.4), 0.55, "rope")
    n = 0
    for x, z in ((1.6, -4.0), (7.6, -10.0), (6.2, 0.6), (-0.6, 5.2), (-9.4, 6.0), (11.4, -18.4), (12.2, 6.8), (4.8, 10.6), (-5.0, 13.8),
                 (-12.4, 17.6), (1.6, 19.6), (10.8, 18.6), (-13.0, -22.0), (3.2, -21.6)):
        n += 1
        _caltrop(sc, (x, 0, z), 3.7, n * 47, n, 60 + n)
    return sc


@prop("deadfall_pit", 64, 76, frames=4, zoom=0.82, pit=(13.4, 23.0))
def deadfall_pit(k):
    """Covered, giving way, open, open with somebody just swallowed (doors
    swinging back)."""
    drop = (0, 34, 82, 58)[k]
    sc = scene()
    outer, inner = (15.6, 1.4, 25.4), (12.0, 21.2)
    add(sc, lambda p: np.maximum(sd_box(p, outer, 0.4), -sd_box(p, (inner[0], 9, inner[1]))) * 0.95, "wood", (0, 0.6, 0),
        paint=grain("wood", 2, 5, plank=3.6, across=0))
    for x in (-13.8, 13.8):
        rivets(sc, [(x, 2.2, z) for z in (-22, -11, 0, 11, 22)], 0.8, "iron")
    # The shaft, earth all the way down to the stakes.
    deep = 24.0
    add(sc, lambda p: np.maximum(np.maximum(sd_box(p - [0, -deep / 2 - 1, 0], (15.0, deep / 2, 24.4)), -sd_box(p - [0, -deep / 2 + 1, 0], (inner[0] + 0.6, deep / 2, inner[1] + 0.6))),
                                 p[:, 1]) * 0.95, "dirt", paint=lambda pl, pw, n: (
        np.where(cells(pl * 0.2, 5)[0] > 0.8, "stone", "dirt"), (0.7 + 0.6 * fbm(pl * 0.4, 3, seed=6)) * np.clip(1.0 + pl[:, 1] * 0.034, 0.16, 1.0)),
        bump=pits(8, 1.0, 0.6))
    if k:
        for x in (-7.4, 0, 7.4):
            for z in (-15, -5, 5, 15):
                spike(sc, (x + 1.2 * math.sin(z), -deep + 1, z), (x + 1.2 * math.sin(z), -deep + 13, z), 1.6, "cutwood",
                      paint=lambda pl, pw, n: (None, 0.45 + 0.03 * pl[:, 1]))

    def leaves(pl, n, m, mult):
        ident, edge = cells(pl * np.array([0.34, 0.1, 0.34]) + 3, seed=9)
        m[ident > 0.56] = "olive"
        m[ident > 0.86] = "straw"
        return m, mult * (0.7 + 0.5 * np.mod(ident * 5, 1)) * np.where(edge < 0.05, 0.6, 1)

    for side in (-1, 1):
        # Hinged along the outside, dropping in the middle.
        R = rot(roll=side * drop)
        add(sc, lambda p, side=side: sd_box(p + [side * inner[0] / 2, 0, 0], (inner[0] / 2 - 0.2, 0.7, inner[1] - 0.3), 0.3), "oldwood",
            (side * inner[0], 0.9 if not k else 0.2, 0), R=R, obj=80 + side,
            paint=grain("oldwood", 0, 7 + side, plank=4.2, across=2, extra=None if k else leaves), bump=pits(5, 0.6, 0.6))
    return sc


@prop("springboard", 68, 76, frames=3, zoom=0.86)
def springboard(k):
    """Wound down, going, sprung."""
    up = (3.4, 8.4, 13.4)[k]
    sc = scene()
    box(sc, (15.4, 0.9, 25.0), (0, 0.9, 0), "gunmetal", 0.4, paint=worn("gunmetal", 5, 0.26, 0.7, chip="rust", chip_at=0.62))
    rivets(sc, [(x, 1.9, z) for x in (-14, 14) for z in (-23.4, 23.4)], 0.8)
    turns = 3.0

    def coil(p):
        h = up - 1.6
        ang = np.arctan2(p[:, 2], p[:, 0])
        r = np.hypot(p[:, 0], p[:, 2])
        pitch = h / turns
        along = np.mod(p[:, 1] - pitch * ang / (2 * math.pi) + pitch / 2, pitch) - pitch / 2
        return np.maximum(np.hypot(r - 3.0, along) - 0.62, np.abs(p[:, 1] - h / 2) - h / 2) * 0.6

    for x in (-8.6, 8.6):
        for z in (-14.6, 14.6):
            add(sc, coil, "chrome", (x, 1.7, z))

    def chevrons(pl, n, m, mult):
        t = np.mod((pl[:, 2] + np.abs(pl[:, 0]) * 1.1) / 11.0, 1.0) < 0.5
        inner = (np.abs(pl[:, 0]) < 11.6) & (np.abs(pl[:, 2]) < 20.4)
        m[inner & t] = "hazard"
        m[inner & ~t] = "black"
        return m, mult * np.where((np.abs(np.abs(pl[:, 0]) - 12.4) < 0.35), 0.6, 1.0)

    box(sc, (14.2, 1.1, 23.4), (0, up + 1.1, 0), "steel", 0.7, paint=worn("steel", 9, 0.24, 0.7, chip="rust", chip_at=0.68, extra=chevrons))
    rivets(sc, [(x, up + 2.3, z) for x in (-13, 13) for z in (-21.6, -7.2, 7.2, 21.6)], 0.7)
    return sc


BELT_STEPS = 4


@prop("conveyor_belt", 64, 68, frames=4 * BELT_STEPS, zoom=0.82)
def conveyor_belt(k):
    """Frame k // 4 quarter turns from running right, k % 4 along."""
    turn, step = divmod(k, BELT_STEPS)
    long, wide = (15.6, 25.2) if turn % 2 == 0 else (25.2, 15.6)
    R = aim_R(turn, 4)
    sc = scene()
    period = long * 2 / 3

    def belt(pl, pw, n):
        x = pl[:, 0] - step / BELT_STEPS * period
        t = np.mod((x + np.abs(pl[:, 2]) * long / wide * 0.8) / period, 1.0)
        inner = (np.abs(pl[:, 2]) < wide * 0.62) & (n[:, 1] > 0.5)
        m = np.where(inner & (t > 0.4) & (t < 0.68), "hazard", "rubber").astype(object)
        rib = np.mod(x / (period / 4), 1.0) < 0.16
        return m, np.where(rib, 0.62, 1.0) * (0.86 + 0.28 * fbm(pl * 0.5, 2, seed=5))

    add(sc, lambda p: sd_box(p, (long - 1.6, 1.5, wide - 3.2), 1.2), "rubber", (0, 1.8, 0), R=R, paint=belt)
    for z in (-1, 1):
        add(sc, lambda p: sd_box(p, (long, 1.9, 1.5), 0.4), "steel", tuple(R @ np.array([0, 1.9, z * (wide - 1.7)])), R=R,
            paint=worn("steel", 7 + z, 0.28, 0.7, chip="rust", chip_at=0.62,
                       extra=lambda pl, n, m, mult: (np.where(np.mod(pl[:, 0] / 6.0, 1.0) < 0.14, "gunmetal", m), mult)), obj=30 + z)
    for x in (-1, 1):
        add(sc, lambda p: np.hypot(p[:, 0], p[:, 1]) * 1.0 - 1.5 + np.maximum(np.abs(p[:, 2]) - (wide - 3.4), 0), "chrome",
            tuple(R @ np.array([x * (long - 1.5), 1.7, 0])), R=R, obj=34 + x)
    return sc


@prop("sleep_gas_vent", 64, 72, frames=2, zoom=0.86)
def sleep_gas_vent(k):
    sc = scene()

    def slab(p):
        r = np.hypot(p[:, 0], p[:, 2])
        return np.maximum(sd_box(p - [0, 1.0, 0], (15.4, 1.0, 25.0), 0.4), 8.8 - np.hypot(p[:, 0], p[:, 2] * 0.62)) * 0.9

    add(sc, slab, "steel", paint=worn("steel", 4, 0.3, 0.6, chip="rust", chip_at=0.64, extra=lambda pl, n, m, mult: (
        m, mult * np.where((np.abs(pl[:, 0]) < 0.3) | (np.abs(np.abs(pl[:, 2]) - 17.4) < 0.35), 0.55, 1.0))), bump=lambda p: 0.3 * np.sin(p[:, 0] * 1.6) * np.sin(p[:, 2] * 1.0))
    box(sc, (13, 0.15, 20), (0, 0.15, 0), "lamp", 0.1)
    for i in range(-3, 4):
        reach = math.sqrt(max(1 - (i * 2.6 / 8.8) ** 2, 0)) * 14.2
        rod(sc, (i * 2.6, 1.7, -reach), (i * 2.6, 1.7, reach), 0.62, "gunmetal", obj=40 + i % 2)
    add(sc, lambda p: np.maximum(np.abs(np.hypot(p[:, 0], p[:, 2] * 0.62) - 9.2) - 0.9, np.abs(p[:, 1] - 2.0) - 0.7) * 0.7, "purple",
        paint=worn("purple", 8, 0.2, chip="steel", chip_at=0.7))
    rivets(sc, [(x, 2.1, z) for x in (-13.4, 13.4) for z in (-22.6, 22.6)], 0.8)
    # Gas bottles sunk in either end.
    for z in (-20.4, 20.4):
        rod(sc, (-7.4, 2.2, z), (5.6, 2.2, z), 2.0, "purple", obj=50 + int(z > 0), paint=worn("purple", 9, 0.2, chip="steel", chip_at=0.7,
            extra=lambda pl, n, m, mult: (np.where(np.abs(pl[:, 0] + 3) < 0.8, "enamel", m), mult)))
        rod(sc, (8.0, 2.2, z), (9.6, 2.2, z), 0.8, "brass", obj=54)
    return sc, light(sc, "lamp", GLOW_VIOLET, lambda x, y, l: 0.72 if k else 0.36, glow_at=(0, 1, 0), radius=16 if k else 10, color="#b070ff",
                     strength=0.5 if k else 0.2)


def _pool(mat, k, seed, frames=4):
    """A pool of `mat` with bubbles that swell and burst over the frames."""
    sc = scene()

    def rim(p):
        a = np.arctan2(p[:, 2] / 1.6, p[:, 0])
        r = np.hypot(p[:, 0] / 15.6, p[:, 2] / 25.2)
        square = np.maximum(np.abs(p[:, 0]) / 15.6, np.abs(p[:, 2]) / 25.2)
        wave = 0.05 * np.sin(a * 5 + seed) + 0.035 * np.sin(a * 9 + seed * 2)
        return 0.45 * r + 0.55 * square * 1.12 + wave

    # Earth banked up round it.
    def bank(p):
        e = rim(p)
        h = 2.2 * np.clip(1 - np.abs(e - 0.9) / 0.16, 0, 1) ** 0.7 + 0.9 * fbm(p * 0.5, 3, seed=seed + 4) * (e < 1.04)
        return np.maximum(np.maximum((p[:, 1] - h) * 0.45, (e - 1.03) * 9), -p[:, 1])

    add(sc, bank, "dirt", paint=lambda pl, pw, n: (np.where(cells(pl * 0.24, seed)[0] > 0.86, "stone", "dirt"),
                                                  (0.7 + 0.6 * fbm(pl * 0.5, 3, seed=seed + 2)) * np.where(rim(pl) < 0.86, 0.5, 1.0)))

    def surface(p):
        t = k / frames * 2 * math.pi
        h = 1.1 + 0.55 * np.sin(p[:, 0] * 0.42 + t) * np.cos(p[:, 2] * 0.3 - t) + 1.1 * fbm(p * 0.2 + 4, 3, seed=seed)
        return np.maximum(np.maximum((p[:, 1] - h) * 0.7, (rim(p) - 0.9) * 9), -p[:, 1])

    def skin(pl, pw, n):
        swirl = fbm(pl * np.array([0.26, 0, 0.17]) + 7, 3, seed=seed + 6)
        # Where it catches the light, in curls.
        curl = np.abs(fbm(pl * np.array([0.12, 0, 0.09]) + 2 + 0.25 * math.sin(k / frames * 2 * math.pi), 3, seed=seed + 9) - 0.5) < 0.018
        return None, (0.5 + 0.9 * swirl) * np.where(curl, 2.0, 1.0)

    add(sc, surface, mat, paint=skin)
    for i, (x, z, r) in enumerate(((-6.4, -11.0, 2.7), (5.0, -3.0, 3.3), (-3.6, 7.4, 2.4), (6.8, 13.0, 2.6), (-8.0, 0.6, 1.7), (1.2, -16.6, 1.9))):
        size = ((k + i * 1.7) % frames) / frames
        if size > 0.12:
            ball(sc, (r * size ** 0.5, r * size ** 0.5 * 0.9, r * size ** 0.5), (x, 1.3, z), mat, obj=60 + i)
    return sc


@prop("tar_pit", 64, 68, frames=4, zoom=0.84, exposure=1.35)
def tar_pit(k):
    return _pool("tar", k, 3)


@prop("goo_pool", 64, 68, frames=4, zoom=0.82, exposure=1.15)
def goo_pool(k):
    sc = _pool("goo", k, 7)

    def shine(img, buf, project):
        glow(img, *project((0, 1, 0)), 24, "#b8ff40", 0.2)
    return sc, shine


@prop("razor_grass", 68, 80, frames=4, zoom=0.8, exposure=1.8)
def razor_grass(k):
    sc = scene()
    rng = np.random.default_rng(11)
    sway = math.sin(k / 4 * 2 * math.pi)
    tufts = []
    for gz in range(5):
        for gx in range(4 - gz % 2):
            tufts.append((-11.4 + gx * 7.6 + gz % 2 * 3.8 + rng.uniform(-1, 1), -20.0 + gz * 9.8 + rng.uniform(-1.6, 1.6)))
    for i, (x, z) in enumerate(tufts):
        blades = []
        for b in range(5):
            a = b * 2 * math.pi / 5 + rng.uniform(-0.5, 0.5)
            lean = rng.uniform(3.0, 6.4)
            tall = rng.uniform(8.0, 14.0)
            tip = np.array([math.cos(a) * lean + sway * tall * 0.11, tall, math.sin(a) * lean])
            blades.append((np.array([x + math.cos(a), 0, z + math.sin(a)]), tip, rng.uniform(1.0, 1.45), a))

        def sdf(p, blades=blades, x=x, z=z):
            bound = np.maximum(np.hypot(p[:, 0] - x, p[:, 2] - z) - 9.0, p[:, 1] - 15.0)
            d = np.maximum(bound, 0.0) + 1.5
            near = bound < 0.0
            if near.any():
                q = p[near]
                best = np.full(len(q), 1e9)
                for root, tip, wide, a in blades:
                    v = q - root
                    t = np.clip(v[:, 1] / tip[1], 0, 1)
                    # Bent like grass: it leans more the higher it gets.
                    mid = np.stack([tip[0] * t * t, v[:, 1], tip[2] * t * t], -1)
                    off = v - mid
                    across = off[:, 0] * -math.sin(a) + off[:, 2] * math.cos(a)
                    out = off[:, 0] * math.cos(a) + off[:, 2] * math.sin(a)
                    w = wide * (1 - t) ** 0.6
                    e = np.maximum(np.maximum(np.abs(across) - w, np.abs(out) - 0.24), np.maximum(-v[:, 1], v[:, 1] - tip[1]))
                    best = np.minimum(best, e)
                d[near] = best * 0.6
            return d

        def paint(pl, pw, n, i=i):
            t = np.clip(pl[:, 1] / 12, 0, 1)
            return np.where(t > 0.34 + 0.2 * noise(pl * 0.6, 3), "blade", "grass").astype(object), 0.5 + 0.75 * t
        add(sc, sdf, "grass", obj=60 + i, paint=paint)

    def turf(p):
        r = np.maximum(np.abs(p[:, 0]) / 15.6, np.abs(p[:, 2]) / 25.2) * 0.6 + 0.4 * np.hypot(p[:, 0] / 15.6, p[:, 2] / 25.2)
        h = 1.7 * np.clip(1.05 - r ** 4, 0, 1) + 0.8 * fbm(p * 0.6, 3, seed=8)
        return np.maximum(np.maximum((p[:, 1] - h) * 0.5, (r - 1.0 + 0.06 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 7)) * 9), -p[:, 1])

    add(sc, turf, "dirt", paint=lambda pl, pw, n: (np.where(fbm(pl * 0.4, 3, seed=12) > 0.5, "grass", "dirt"), 0.6 + 0.5 * fbm(pl * 0.7, 3, seed=13)))
    return sc


def gas(path=None):
    """Six puffs of sleeping gas, white to be tinted: soft lumps lit from the
    top left, no outline."""
    w, h, n = 44, 38, 6
    sheet = np.zeros((h, w * n, 4), np.uint8)
    ys, xs = np.mgrid[0:h, 0:w]
    for k in range(n):
        rng = np.random.default_rng(40 + k)
        thick = np.zeros((h, w))
        for _ in range(8):
            a, far = rng.uniform(0, 2 * math.pi), rng.uniform(0.15, 1.0)
            cx, cy = w / 2 + math.cos(a) * far * 12, h / 2 + math.sin(a) * far * 9
            thick += np.clip(1 - np.hypot(xs + 0.5 - cx, ys + 0.5 - cy) / rng.uniform(6.0, 10.5), 0, 1) ** 1.2
        p = np.stack([xs * 0.17 + k * 9.0, ys * 0.2, xs * 0.0 + k], -1).reshape(-1, 3)
        wisp = fbm(p, 4, seed=5).reshape(h, w)
        body = np.clip(thick, 0, 1.6) * (0.35 + 1.2 * wisp)
        edge = np.clip(1.35 - 1.2 * np.hypot((xs - w / 2) / (w / 2), (ys - h / 2) / (h / 2)), 0, 1)
        a = np.clip((body - 0.2) * edge * 1.15, 0, 0.82)
        slope = np.roll(body, (2, 2), (0, 1)) - body
        v = np.clip(0.76 - 0.55 * slope + 0.1 * (h / 2 - ys) / h, 0.42, 1)
        # A handful of steps, so it's pixels and not a blur.
        a = np.round(a * 9) / 9
        v = np.round(v * 12) / 12
        sheet[:, k * w:(k + 1) * w, :3] = (v * 255)[..., None]
        sheet[:, k * w:(k + 1) * w, 3] = a * 255
    img = Image.fromarray(sheet, "RGBA")
    img.save(path or os.path.join(OUT, "sleep-gas.png"))
    print("sleep-gas.png: %d x %dx%d" % (n, w, h))


if __name__ == "__main__":
    gas()
