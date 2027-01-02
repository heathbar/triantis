from defense_common import *  # noqa: F401,F403
from defense_ground import _pool
from defense_supports import frog


@prop("claymore", 72, 76, frames=8, zoom=1.0)
def claymore(k):
    way, spent = divmod(k, 2)
    sc = scene()
    R = aim_R(way, 4)
    kw = dict(R=R)

    def scrape(p):
        r = np.hypot(p[:, 0], p[:, 2]) / 12.4
        h = 1.7 * np.clip(1.05 - r ** 3, 0, 1) + 0.8 * fbm(p * 0.5, 3, seed=5)
        return np.maximum(np.maximum((p[:, 1] - h) * 0.5, (r - 1.0 + 0.07 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 5)) * 10), -p[:, 1])

    add(sc, scrape, "dirt", paint=lambda pl, pw, n: (
        np.where(spent & (np.hypot((pl @ R)[:, 0] - 5, (pl @ R)[:, 2]) < 7.5 * (0.7 + 0.6 * fbm(pl * 0.4, 2, seed=9))), "black", np.where(cells(pl * 0.3, 5)[0] > 0.88, "stone", "dirt")),
        0.7 + 0.6 * fbm(pl * 0.5, 3, seed=6)))
    for i, z in enumerate((-6.4, 0.2, 6.6)):
        at = R @ np.array([-7.6 + 0.9 * abs(i - 1), 3.2, z])
        bag(sc, tuple(at), (4.0, 2.2, 2.7), -way * 90 + 90 + 5 * math.sin(i * 2.2), seed=i + 3, tint=0.92 + 0.06 * i, obj=40 + i)

    def plate(p):
        q = p - [1.6, 6.6, 0]
        bow = q[:, 0] + 0.045 * q[:, 2] ** 2 - 0.12 * q[:, 1]
        return np.maximum(np.maximum(np.abs(bow) - 1.1, np.abs(q[:, 1]) - 3.6), np.abs(q[:, 2]) - 7.0) * 0.85 - 0.2

    def lettered(pl, n, m, mult):
        q = pl - [1.6, 6.6, 0]
        front = q[:, 0] + 0.045 * q[:, 2] ** 2 - 0.12 * q[:, 1] > 0.8
        text = front & (np.abs(np.abs(q[:, 1]) - 1.2) < 0.62) & (np.mod(q[:, 2], 2.0) < 1.35) & (np.abs(q[:, 2]) < 5.4)
        m[text] = "straw"
        if spent:
            m[fbm(pl * 0.5 + 3, 3, seed=4) > 0.42] = "black"
        return m, mult

    if spent:
        add(sc, lambda p: np.maximum(plate(p), 1.2 * np.sin(p[:, 2] * 1.1) + p[:, 1] - 6.4), "olive", **kw, paint=worn("olive", 5, 0.3, extra=lettered))
    else:
        add(sc, plate, "olive", **kw, paint=worn("olive", 5, 0.2, chip="steel", chip_at=0.72, extra=lettered))
        for z in (-3.6, 3.6):
            add(sc, lambda p, z=z: np.minimum(sd_cyl(p - [1.0, 10.8, z], 0.8, 0.9, 0.2), np.linalg.norm(p - [1.0, 12.4, z], axis=-1) - 0.9), "lamp" if z > 0 else "brass",
                obj=50 + int(z), **kw)
    for z in (-4.4, 4.4):
        for x in (3.8, -1.6):
            add(sc, lambda p, z=z, x=x: sd_capsule(p, (1.2, 4.4, z), (x, 1.0, z * 1.15), 0.5), "steel", obj=56 + int(z), **kw)
    add(sc, lambda p: sd_capsule(p, (0.8, 9.0, -3.6), (-5.4, 1.8, -10.4), 0.35), "rubber", **kw)
    if spent:
        return sc

    def armed(img, buf, project):
        light(sc, "lamp", GLOW_RED, lambda x, y, l: 0.85, glow_at=tuple(R @ np.array([1.0, 12.4, 3.6])), radius=5, color="#ff3020", strength=0.5)(img, buf, project)
    return sc, armed


@prop("bear_trap", 72, 84, frames=4, zoom=0.95, exposure=1.8)
def bear_trap(k):
    lift = (6, 58, 86, 40)[k]
    sc = scene()
    box(sc, (13.8, 0.8, 1.5), (0, 0.9, 0), "iron", 0.3, paint=rusty("iron", 3, 0.44))
    box(sc, (1.5, 0.7, 11.0), (0, 0.8, 0), "iron", 0.3, paint=rusty("iron", 4, 0.44))
    cyl(sc, 3.6, 0.5, (0, 2.0 if not k else 1.5, 0), "steel", 0.2, paint=worn("steel", 5, 0.3, chip="rust", chip_at=0.6))
    for s in (-1, 1):
        for i in range(3):
            add(sc, lambda p, i=i: sd_box(p, (3.6 - 0.3 * i, 0.32, 1.8), 0.2), "steel", (s * 12.0, 1.8 + i * (0.9 if not k else 0.6), 0), R=rot(roll=s * (6 - 6 * i)), obj=40 + i + s * 4,
                paint=worn("steel", 6 + i, 0.26, chip="rust", chip_at=0.62))
    chain = [(9.4, 0.7, 6.0), (11.6, 0.7, 9.4), (12.0, 0.7, 13.4), (10.4, 0.7, 17.0), (8.0, 0.7, 19.6)]
    for i, (a, b) in enumerate(zip(chain, chain[1:])):
        for t in (0.2, 0.7):
            at = tuple(np.array(a) + (np.array(b) - np.array(a)) * t)
            add(sc, lambda p: sd_torus(p, 1.1, 0.42), "gunmetal", at, R=rot(roll=90 * ((i * 2 + int(t > 0.5)) % 2), yaw=i * 20), obj=50 + i)
    cyl(sc, 1.2, 1.8, (7.4, 1.6, 20.6), "iron", 0.2, paint=rusty("iron", 8, 0.5))

    def jaw(p):
        r = np.hypot(p[:, 0], p[:, 2] * 0.86)
        a = np.arctan2(p[:, 2] * 0.86, p[:, 0])
        arc = np.hypot(r - 11.0, p[:, 1]) - 0.95
        step = math.pi / 9
        near = np.mod(a, step) - step / 2
        high = 3.6 * np.clip(1 - np.abs(near) / (step * 0.42), 0, 1)
        teeth = np.maximum(np.maximum(np.abs(r - 11.0) - 0.7, p[:, 1] - high), -p[:, 1])
        return np.maximum(np.minimum(arc, teeth * 0.6), -p[:, 2]) * 0.8

    def paint(pl, pw, n):
        m = np.where(pl[:, 1] > 1.0, "blade", "iron").astype(object)
        rust = fbm(pl * 0.5 + 6, 3, seed=11) > 0.55
        m[rust & (pl[:, 1] < 1.6)] = "rust"
        m[(pl[:, 1] > 2.4) & (fbm(pw * 0.6, 2, seed=4) > 0.6) & (k > 0)] = "red"
        return m, None

    for s in (-1, 1):
        R = rot(yaw=0 if s > 0 else 180) @ rot(pitch=-lift)
        add(sc, jaw, "iron", (0, 1.8, s * 0.7), R=R, paint=paint, obj=60 + s)
    return sc


def _saw(p, r, teeth, turn, thick=0.45):
    a = np.arctan2(p[:, 1], p[:, 0]) + turn
    out = np.hypot(p[:, 0], p[:, 1])
    tooth = np.mod(a / (2 * math.pi) * teeth, 1.0)
    return np.maximum(out - r + 1.3 * tooth, np.abs(p[:, 2]) - thick) * 0.7


def _saw_paint(r, turn, blood=0.62):
    def paint(pl, pw, n):
        out = np.hypot(pl[:, 0], pl[:, 1])
        a = np.arctan2(pl[:, 1], pl[:, 0]) + turn
        m = np.where(out > r - 2.2, "blade", "steel").astype(object)
        m[out < r * 0.24] = "gunmetal"
        holes = (np.abs(out - r * 0.52) < r * 0.1) & (np.mod(a / (2 * math.pi) * 5, 1.0) < 0.45)
        if blood:
            m[(out > r - 2.6) & (fbm(np.stack([a * 2, out * 0.3, out * 0], -1), 2, seed=6) > blood)] = "red"
        return m, np.where(holes, 0.35, 0.92 + 0.14 * np.sin(a * 2 + out))
    return paint


@prop("shredder", 68, 80, frames=4, zoom=0.86)
def shredder(k):
    sc = scene()

    def slots(p):
        d = np.full(len(p), 9.0)
        for z in (-14.6, 0.0, 14.6):
            d = np.minimum(d, np.maximum(np.abs(p[:, 0]) - 12.6, np.abs(p[:, 2] - z) - 1.9))
        return d

    add(sc, lambda p: np.maximum(sd_box(p - [0, 1.1, 0], (15.4, 1.1, 25.0), 0.4), -slots(p)) * 0.9, "gunmetal", paint=worn("gunmetal", 5, 0.24, 0.6, chip="rust", chip_at=0.66,
        extra=lambda pl, n, m, mult: (np.where((slots(pl) < 1.3) & (n[:, 1] > 0.6), "hazard", m), mult * np.where((slots(pl) < 1.3) & (np.mod(pl[:, 0] / 3.6, 1.0) < 0.5), 0.3, 1.0))))
    box(sc, (14.6, 0.2, 24.4), (0, 0.1, 0), "black", 0.1)
    rivets(sc, [(x, 2.3, z) for x in (-14.2, 14.2) for z in (-23.4, -7.3, 7.3, 23.4)], 0.7)
    n = 0
    for z, xs, r in ((-14.6, (-6.6, 6.6), 7.0), (0.0, (0.0,), 8.4), (14.6, (-6.6, 6.6), 7.0)):
        for x in xs:
            n += 1
            turn = (k / 4) * 2 * math.pi / 9 * (1 if n % 2 else -1) + n
            add(sc, lambda p, r=r, turn=turn: _saw(p, r, 9, turn, 0.6), "blade", (x, 1.4, z), paint=_saw_paint(r, turn, 0.66), obj=60 + n)
    return sc


@prop("saw_rail", 72, 76, frames=2, zoom=0.86)
def saw_rail(k):
    sc = scene()
    long, wide = (15.4, 25.0) if not k else (25.0, 15.4)
    R = rot(yaw=0 if not k else 90)
    groove = lambda p: np.maximum(np.abs(p[:, 2]) - 2.0, -p[:, 1] + 1.0)

    def deck(pl, n, m, mult):
        up = n[:, 1] > 0.6
        edge = up & (np.abs(np.abs(pl[:, 2]) - 3.6) < 0.9)
        m[edge] = "hazard"
        m[edge & (np.mod((pl[:, 0] + pl[:, 2]) / 3.6, 1.0) < 0.5)] = "black"
        seam = up & (np.abs(np.abs(pl[:, 0]) - long * 0.6) < 0.3)
        return m, mult * np.where(seam, 0.55, 1.0) * np.where(np.abs(pl[:, 2]) < 2.0, 0.3, 1.0)

    add(sc, lambda p: np.maximum(sd_box(p - [0, 1.1, 0], (long, 1.1, wide), 0.4), -groove(p)) * 0.95, "gunmetal", R=R, paint=worn("gunmetal", 5, 0.26, 0.6, chip="rust", chip_at=0.62, extra=deck))
    far = -wide * 0.62
    add(sc, lambda p: sd_box(p - [-long * 0.3, 4.4, far], (4.4, 2.6, 3.0), 0.7), "red", R=R, paint=worn("red", 7, 0.24, chip="iron", chip_at=0.62, extra=lambda pl, n, m, mult: (
        m, mult * np.where(np.mod(pl[:, 0], 1.7) < 0.55, 0.6, 1.0))))
    add(sc, lambda p: sd_box(p - [long * 0.34, 3.6, far], (3.4, 1.7, 2.4), 0.5), "steel", R=R, paint=worn("steel", 9, 0.26, chip="rust", chip_at=0.6))
    add(sc, lambda p: sd_capsule(p, (-long * 0.02, 4.0, far), (long * 0.24, 4.0, far), 0.9), "rubber", R=R)
    rivets(sc, [tuple(R @ np.array([x, 2.3, z])) for x in (-long + 1.4, long - 1.4) for z in (-wide + 1.6, wide - 1.6)], 0.7)
    return sc


@prop("saw_blade", 56, 60, frames=8, zoom=1.0, exposure=1.8)
def saw_blade(k):
    way, spin = divmod(k, 4)
    sc = scene()
    # Upright it would be seen edge on: leaning over, it's a saw either way.
    R = rot(pitch=-34) if not way else rot(yaw=58) @ rot(pitch=-34)
    turn = -spin / 4 * 2 * math.pi / 11
    add(sc, lambda p: _saw(p, 9.6, 11, turn, 0.6), "blade", (0, 6.4, 0), R=R, paint=_saw_paint(9.6, turn, 0.66))
    cyl(sc, 2.2, 0.8, tuple(np.array([0, 6.4, 0]) + R @ np.array([0, 0, 0.8])), "red", 0.3, R=R @ rot(pitch=90))
    base = rot(yaw=0 if not way else 90)
    add(sc, lambda p: sd_box(p - [0, 1.4, 0], (6.0, 1.3, 2.8), 0.6), "gunmetal", R=base, paint=worn("gunmetal", 5, 0.24, chip="rust", chip_at=0.64))
    return sc


@prop("breaching_charge", 72, 80, frames=3, zoom=1.0)
def breaching_charge(k):
    sc = scene()
    if k == 2:
        def crater(p):
            r = np.hypot(p[:, 0] / 13.0, p[:, 2] / 15.0)
            a = np.arctan2(p[:, 2], p[:, 0])
            h = 2.4 * np.exp(-((r - 0.78) / 0.16) ** 2) + 0.7 * fbm(p * 0.5, 3, seed=5)
            return np.maximum(np.maximum((p[:, 1] - h) * 0.42, (r - 1.0 + 0.08 * np.sin(a * 7)) * 10), -p[:, 1])

        add(sc, crater, "dirt", paint=lambda pl, pw, n: (
            np.where(np.hypot(pl[:, 0] / 13.0, pl[:, 2] / 15.0) < 0.55 + 0.4 * fbm(pl * 0.4, 3, seed=8), "black", "dirt"), 0.6 + 0.6 * fbm(pl * 0.6, 3, seed=6)))
        for i, (x, z, yaw, mat) in enumerate(((-8.4, 5.4, 30, "oldwood"), (7.0, -7.0, -40, "oldwood"), (8.6, 6.4, 10, "red"), (-5.4, -9.0, 70, "rubber"))):
            box(sc, (2.6, 0.5, 1.1), (x, 2.6, z), mat, 0.2, R=rot(yaw=yaw, roll=14), obj=40 + i)
        return sc
    for z in (-10.0, 0.0, 10.0):
        box(sc, (11.4, 0.6, 3.2), (0, 2.4, z), "oldwood", 0.2, paint=grain("oldwood", 0, int(z) + 20))
    for x in (-8.0, 8.0):
        box(sc, (1.2, 0.9, 13.0), (x, 0.9, 0), "oldwood", 0.2, paint=grain("oldwood", 2, int(x) + 20, across=0))
    n = 0
    for x in (-5.4, 0.0, 5.4):
        for z in (-6.0, 5.6):
            n += 1
            box(sc, (2.5, 2.1, 5.2), (x, 5.2, z), "jute", 0.6, R=rot(yaw=3 * math.sin(n * 2.0)), obj=40 + n, paint=worn("jute", n, 0.24, 0.8, extra=lambda pl, n_, m, mult: (
                np.where(np.abs(pl[:, 2] - 1.0) < 1.3, "orange", m), mult * np.where(np.abs(np.abs(pl[:, 2] - 1.0) - 1.3) < 0.25, 0.6, 1.0))))
    for z in (-8.4, 8.0):
        box(sc, (8.8, 2.4, 0.7), (0, 5.3, z), "black", 0.3, paint=worn("black", 6, 0.3))
    box(sc, (3.4, 1.4, 2.7), (0, 8.6, 0.2), "gunmetal", 0.4, paint=worn("gunmetal", 8, 0.2, extra=lambda pl, n_, m, mult: (
        np.where((n_[:, 1] > 0.6) & (np.abs(pl[:, 0]) < 2.5) & (np.abs(pl[:, 2] + 0.4) < 1.1), "lamp", m), mult)))
    ball(sc, 1.0, (0, 10.4, 2.0), "lamp")
    for i, (x, z) in enumerate(((-5.4, -4.0), (5.4, -4.0), (-5.4, 4.0), (5.4, 4.0))):
        rod(sc, (x * 0.5, 9.4, z * 0.4), (x, 7.4, z), 0.35, ("red", "hazard", "blue", "red")[i], obj=60 + i)
    return sc, light(sc, "lamp", GLOW_RED, lambda x, y, l: 0.95 if k else 0.36, glow_at=(0, 10.4, 1.4), radius=13 if k else 5, color="#ff3020", strength=0.6 if k else 0.2)


def _slab(seed, mat, runes, frame_mat="stone"):
    sc = scene()
    box(sc, (15.0, 0.9, 24.4), (0, 0.9, 0), frame_mat, 0.5, paint=rough(frame_mat, seed), bump=pits(seed, 0.5, 0.8))
    add(sc, lambda p: np.maximum(np.hypot(p[:, 0], p[:, 2] * SQUASH) - 13.4, np.abs(p[:, 1] - 1.4) - 0.9) * 0.9, mat, paint=rough(mat, seed + 1, extra=runes), bump=pits(seed + 2, 0.4, 0.8))
    return sc


@prop("frost_rune", 68, 76, frames=4, zoom=0.86, exposure=1.75)
def frost_rune(k):
    def flake(pl, n, m, mult):
        x, z = pl[:, 0], pl[:, 2] * SQUASH
        r, a = np.hypot(x, z), np.arctan2(z, x)
        arm = np.mod(a + math.pi / 6, math.pi / 3) - math.pi / 6
        u, v = r * np.cos(arm), np.abs(r * np.sin(arm))
        lines = (v < 0.6) & (u < 11.0)
        for at in (4.4, 7.6):
            lines |= (np.abs(v - (u - at) * 1.0) < 0.62) & (u > at) & (u < at + 2.6)
        ring = np.abs(r - 12.2) < 0.55
        up = n[:, 1] > 0.6
        m[up & (lines | ring)] = "lamp"
        rime = up & (fbm(pl * 0.3 + 4, 3, seed=8) > 0.66 - 0.09 * k)
        m[rime & ~(lines | ring)] = "ice"
        return m, mult

    sc = _slab(4, "basalt", flake)
    rng = np.random.default_rng(7)
    for i, (sx, sz) in enumerate(((-1, -1), (1, -1), (-1, 1), (1, 1))):
        for j in range(3):
            tall = rng.uniform(2.0, 4.0) + 2.1 * k
            at = np.array([sx * rng.uniform(9.4, 13.8), 1.6, sz * rng.uniform(16.4, 22.6)])
            spike(sc, at, at + [sx * rng.uniform(-1.0, 1.4), tall, rng.uniform(-1.0, 1.0)], rng.uniform(1.0, 1.7), "ice", obj=60 + i * 3 + j)

    def cold(img, buf, project):
        light(sc, "lamp", GLOW_ICE, lambda x, y, l: 0.44 + 0.18 * k)(img, buf, project)
        glow(img, *project((0, 1.4, 0)), 15 + k, "#80e0ff", 0.12 + 0.13 * k)
    return sc, cold


@prop("blink_gate", 68, 76, frames=6, zoom=0.86, exposure=1.75)
def blink_gate(k):
    def way(pl, n, m, mult):
        x, z = pl[:, 0], pl[:, 2] * SQUASH
        r, a = np.hypot(x, z), np.arctan2(z, x)
        up = n[:, 1] > 0.6
        m[up & (r < 9.6)] = "lamp2"
        ring = up & (np.abs(r - 10.6) < 0.62)
        m[ring] = "gold"
        marks = up & (np.abs(r - 12.2) < 0.75) & (np.mod(a / (2 * math.pi) * 14, 1.0) < 0.5)
        m[marks] = "lamp"
        return m, mult

    sc = _slab(9, "basalt", way, "basalt")
    for sx in (-1, 1):
        for sz in (-1, 1):
            spike(sc, (sx * 12.6, 1.6, sz * 20.6), (sx * 13.0, 8.0, sz * 21.4), 1.7, "violet", obj=60 + sx + sz * 2)

    def swirl(img, buf, project):
        cx, cy = project((0, 2.2, 0))
        rests, flash = k == 4, k == 5

        def f(x, y):
            dx, dy = x - cx, y - cy
            r, a = math.hypot(dx, dy), math.atan2(dy, dx)
            wave = math.sin(a * 3 + r * 0.95 - (0 if k > 3 else k) * math.pi / 2)
            deep = 0.2 + 0.05 * r
            if flash:
                return 0.7 + 0.3 * wave
            return (0.1 + 0.02 * r + 0.06 * wave) if rests else min(deep + 0.3 * wave, 1.0)
        emissive(img, buf, sc, "lamp2", GLOW_VIOLET, f)
        light(sc, "lamp", GLOW_VIOLET, lambda x, y, l: 0.24 if rests else 0.8)(img, buf, project)
        glow(img, cx, cy, 22 if flash else 14, "#f0d8ff" if flash else "#a060ff", 0.85 if flash else (0.04 if rests else 0.28))
    return sc, swirl


@prop("plague_pit", 64, 72, frames=4, zoom=0.82, exposure=1.3)
def plague_pit(k):
    sc = _pool("muck", k, 11)
    for i in range(4):
        x = -8.4 + i * 2.5
        pts = [(x, 0.6, -15.4), (x - 0.4, 5.4 - 0.3 * i, -13.0), (x, 5.8 - 0.3 * i, -9.4), (x + 0.6, 1.4, -6.6)]
        for a, b in zip(pts, pts[1:]):
            rod(sc, a, b, 0.62, "enamel", obj=80 + i, paint=worn("enamel", 5 + i, 0.3, chip="muck", chip_at=0.6))

    def skull(p):
        dome = sd_ellipsoid(p, (3.2, 2.9, 3.4)) * 0.9
        jaw = sd_box(p - [0, -1.7, 2.0], (1.8, 1.2, 1.4), 0.6)
        eyes = np.minimum(np.linalg.norm(p - [-1.3, 0.2, 3.0], axis=-1), np.linalg.norm(p - [1.3, 0.2, 3.0], axis=-1)) - 0.95
        return np.maximum(np.minimum(dome, jaw), -eyes)

    add(sc, skull, "enamel", (5.6, 3.6, 13.4), R=rot(yaw=-16, pitch=8, roll=9), paint=worn("enamel", 9, 0.3, chip="muck", chip_at=0.62))
    rod(sc, (-9.4, 1.6, 12.4), (-3.4, 2.2, 16.4), 0.8, "enamel")
    for at in ((-9.6, 1.7, 11.8), (-9.0, 1.5, 13.4), (-3.4, 2.3, 17.2), (-2.8, 2.1, 15.8)):
        ball(sc, 1.05, at, "enamel")

    def reek(img, buf, project):
        for i, (x, z) in enumerate(((-5.0, 2.0), (6.0, -6.0), (2.0, 10.0))):
            t = ((k + i * 1.4) % 4) / 4
            px, py = project((x, 2.0 + 7.0 * t, z))
            glow(img, px, py, 4 + 3 * t, "#c0d838", 0.34 * (1 - t))
    return sc, reek


@prop("minefield", 72, 84, zoom=0.86)
def minefield(k):
    sc = scene()

    def field(p):
        r = np.maximum(np.abs(p[:, 0]) / 14.2, np.abs(p[:, 2]) / 23.0)
        h = 1.6 * np.clip(1.06 - r ** 4, 0, 1) + 0.35 * np.sin(p[:, 0] * 1.1 + 0.4 * np.sin(p[:, 2] * 0.3)) + 0.8 * fbm(p * 0.5, 3, seed=8)
        return np.maximum(np.maximum((p[:, 1] - h) * 0.5, (r - 1.0 + 0.04 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 9)) * 11), -p[:, 1])

    add(sc, field, "dirt", paint=lambda pl, pw, n: (np.where(cells(pl * 0.28, 5)[0] > 0.9, "stone", "dirt"),
                                                   (0.72 + 0.6 * fbm(pl * 0.5, 3, seed=6)) * (0.85 + 0.2 * np.sin(pl[:, 0] * 1.1 + 0.4 * np.sin(pl[:, 2] * 0.3)))))
    rod(sc, (8.4, 0, -18.0), (8.4, 15.0, -18.4), 0.8, "wood", paint=grain("wood", 1, 4))

    def warning(pl, n, m, mult):
        front = n[:, 2] > 0.6
        u, v = pl[:, 0], pl[:, 1]
        skull = (np.hypot(u, v - 0.7) < 1.9) | (np.maximum(np.abs(u) - 1.1, np.abs(v + 1.4)) < 0.8)
        eyes = np.hypot(np.abs(u) - 0.85, v - 0.7) < 0.55
        m[front & skull & ~eyes] = "enamel"
        return m, mult

    box(sc, (4.6, 3.4, 0.5), (8.4, 14.0, -17.4), "red", 0.3, R=rot(pitch=-18, roll=6), paint=worn("red", 6, 0.2, chip="wood", chip_at=0.68, extra=warning))
    rod(sc, (-9.0, 1.6, -15.0), (-10.8, 15.4, -17.4), 0.65, "wood", paint=grain("wood", 1, 6))
    rod(sc, (-12.4, 15.6, -17.4), (-9.2, 15.4, -17.4), 0.7, "wood")
    add(sc, lambda p: np.maximum(sd_ellipsoid(p, (2.4, 3.2, 1.0)), p[:, 1] - 1.6) * 0.8, "steel", (-8.8, 1.8, -14.8), R=rot(roll=8, pitch=-8))
    return sc


@prop("mine", 40, 48, frames=2, zoom=1.0, exposure=1.8)
def mine(k):
    sc = scene()
    cyl(sc, 4.4, 1.0, (0, 1.1, 0), "olive", 0.6, paint=worn("olive", 4, 0.24, chip="rust", chip_at=0.64))
    cyl(sc, 2.7, 0.5, (0, 2.5, 0), "gunmetal", 0.3)
    for i in range(3):
        a = math.radians(30 + i * 120)
        rod(sc, (math.cos(a) * 1.0, 3.0, math.sin(a) * 1.0), (math.cos(a) * 2.6, 5.0, math.sin(a) * 2.6), 0.42, "steel", obj=40 + i)
    ball(sc, 1.2, (0, 3.4, 0), "lamp")
    return sc, light(sc, "lamp", GLOW_RED, lambda x, y, l: 0.92 if k else 0.4, glow_at=(0, 3.4, 0), radius=6 if k else 3, color="#ff3020", strength=0.6 if k else 0.2)


def _coals(k):
    def paint(pl, pw, n):
        ident, edge = cells(pl * 0.3 + 2, seed=6)
        cold = ident + 0.12 * math.sin(k * math.pi / 2) * np.sin(ident * 40) > 0.62
        return np.where(cold & (edge > 0.05), "black", "lamp").astype(object), None
    return paint


@prop("furnace_grate", 72, 84, frames=4, zoom=0.86)
def furnace_grate(k):
    sc = scene()
    outer, inner = (15.4, 1.3, 25.0), (11.4, 20.6)
    add(sc, lambda p: np.maximum(sd_box(p, outer, 0.5), -sd_box(p, (inner[0], 9, inner[1]))) * 0.95, "iron", (0, 1.3, 0), paint=rusty("iron", 5, 0.4))
    rivets(sc, [(x, 2.8, z) for x in (-13.4, 13.4) for z in (-22, -11, 0, 11, 22)] + [(0, 2.8, z) for z in (-22.8, 22.8)], 0.8)
    add(sc, lambda p: np.maximum(p[:, 1] - 0.5 - 0.9 * cells(p * 0.3 + 2, 6)[1] * 3, sd_box(p, (inner[0] + 0.4, 3, inner[1] + 0.4))) * 0.6, "lamp", paint=_coals(k))
    for i in range(-2, 3):
        rod(sc, (i * 4.4, 2.1, -inner[1]), (i * 4.4, 2.1, inner[1]), 0.85, "black", obj=40 + i % 2)
    for z in (-10.4, 0.0, 10.4):
        rod(sc, (-inner[0], 1.8, z), (inner[0], 1.8, z), 0.7, "black", obj=44)
    for i, (x, z) in enumerate(((-6.4, -13.0), (2.2, -6.0), (-2.4, 4.4), (6.8, 1.0), (-7.0, 13.4), (4.0, 14.6), (6.6, -15.6))):
        t = k * math.pi / 2 + i * 1.9
        tall = 5.4 + 3.0 * math.sin(t)
        spike(sc, (x, 1.0, z), (x + 1.3 * math.sin(t * 1.3 + 1), 1.0 + tall, z), 1.7, "lamp2", obj=60 + i)

    def blaze(img, buf, project):
        lit = buf["light"]
        emissive(img, buf, sc, "lamp", GLOW_AMBER, lambda x, y: 0.2 + 0.42 * min(lit[y, x], 1.0) + 0.12 * math.sin(x * 0.9 + y * 0.7 + k * 1.6))
        emissive(img, buf, sc, "lamp2", GLOW_AMBER, lambda x, y: 0.56 + 0.4 * min(lit[y, x], 1.0))
        glow(img, *project((0, 3, 0)), 20 + k % 2, "#ff7a20", 0.22)
    return sc, blaze


@prop("smoke_vent", 68, 76, frames=2, zoom=0.86)
def smoke_vent(k):
    sc = scene()

    def plate(pl, n, m, mult):
        seam = (np.abs(np.abs(pl[:, 0]) - 13.2) < 0.3) | (np.abs(np.abs(pl[:, 2]) - 22.6) < 0.4) | (np.abs(np.abs(pl[:, 2]) - 7.4) < 0.3)
        return m, mult * np.where(seam, 0.5, 1.0)

    box(sc, (15.0, 1.0, 24.6), (0, 1.0, 0), "iron", 0.4, paint=worn("iron", 4, 0.24, 0.6, chip="rust", chip_at=0.7, extra=plate))
    rivets(sc, [(x, 2.0, z) for x in (-14.0, 14.0) for z in (-23.4, -7.8, 7.8, 23.4)], 0.6)
    STACKS = ((0, 0, 6.6, 2.6), (-9.0, -15.4, 3.4, 2.4), (9.0, -15.4, 3.4, 2.4), (-9.0, 15.4, 3.4, 2.4), (9.0, 15.4, 3.4, 2.4))
    for i, (x, z, r, h) in enumerate(STACKS):
        add(sc, lambda p, r=r, h=h: sd_ring(p, r * 0.7, r, h, 0.5), "steel", (x, 1.8 + h, z), obj=40 + i, paint=worn("steel", 9 + i, 0.2, chip="rust", chip_at=0.68,
            extra=lambda pl, n, m, mult: (m, mult * np.where((np.abs(n[:, 1]) < 0.5) & (np.mod(np.arctan2(pl[:, 2], pl[:, 0]) * 2.6, 1.0) < 0.45) & (np.abs(pl[:, 1]) < 1.5), 0.25, 1.0))))
        cyl(sc, r * 0.74, 0.3, (x, 2.6 + h, z), "lamp", 0.1, obj=46 + i)
        for j in ((-0.42, 0.0, 0.42) if i else (-0.52, -0.18, 0.18, 0.52)):
            add(sc, lambda p, r=r, j=j: np.maximum(sd_box(p - [0, 0, j * r], (r, 0.35, 0.5), 0.2), np.hypot(p[:, 0], p[:, 2]) - r * 0.74), "black", (x, 1.6 + 2 * h, z), obj=52 + i)

    def wisps(img, buf, project):
        light(sc, "lamp", GLOW_AMBER, lambda x, y, l: 0.5 if k else 0.16)(img, buf, project)
        for x, z, r, h in STACKS:
            px, py = project((x, 9.0, z))
            glow(img, px, py - 2, r, "#c0c4cc", 0.5 if k else 0.16)
    return sc, wisps


@prop("hex_frog", 48, 56, frames=4, zoom=1.15, exposure=1.8)
def hex_frog(k):
    sc = scene()
    frog(sc, (0, (0.0, -0.7, 0.8, 0.0)[k], 0), 1.0, leap=(0.0, 0.0, 1.0, 0.0)[k], eyes="frog" if k == 3 else "lamp")
    if k == 3:
        return sc
    return sc, light(sc, "lamp", GLOW_AMBER, lambda x, y, l: 0.84)
