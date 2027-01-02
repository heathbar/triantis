"""Each fills its whole plate, since that's what blocks the way."""
from defense_common import *  # noqa: F401,F403


@prop("wall", 72, 72, zoom=0.79)
def wall(k):
    sc = scene()
    n = 0
    for row, (y, zs, xs) in enumerate([
            (2.7, (-20.5, -11.4, -2.3, 6.8, 15.9, 20.6), (-8.2, 8.2)),
            (7.6, (-18.0, -8.9, 0.2, 9.3, 17.6), (-11.5, 0.6, 11.6)),
            (12.3, (-15.0, -5.6, 3.8, 13.2), (-7.6, 7.6))]):
        for i, z in enumerate(zs):
            for j, x in enumerate(xs):
                n += 1
                w = 7.7 if len(xs) == 2 else (5.6 if j == 1 else 4.2)
                bag(sc, (x + 0.7 * math.sin(n * 2.3), y, z), (w, 2.7, 4.5), 5 * math.sin(n * 1.7), seed=n,
                    tint=0.86 + 0.24 * ((n * 37) % 11) / 10)
    for x, z in ((-14.6, 23.4), (14.6, 23.4), (-14.6, -21.5), (14.6, -21.5)):
        log(sc, (x, 0, z), (x, 14.5, z), 1.5, seed=int(x + z) + 60, mat="wood")
    return sc


@prop("spike_wall", 80, 76, zoom=0.85)
def spike_wall(k):
    sc = scene()
    box(sc, (12.6, 5.4, 20.5), (0, 5.4, 0), "wood", 0.6, paint=grain("wood", 0, 3, plank=5.2, across=2))
    box(sc, (13.2, 1.55, 0.7), (0, 2.0, 21.0), "wood", 0.4, paint=grain("wood", 0, 12))
    box(sc, (13.2, 1.55, 0.7), (0, 5.4, 21.1), "wood", 0.4, paint=grain("wood", 0, 13))
    box(sc, (13.2, 1.55, 0.7), (0, 8.8, 21.0), "wood", 0.4, paint=grain("wood", 0, 14))
    for x in (-9.6, 9.6):
        box(sc, (1.1, 5.7, 21.9), (x, 5.6, 0), "iron", 0.3, paint=rusty("iron", 5, 0.42))
    rivets(sc, [(x, 11.5, z) for x in (-9.6, 9.6) for z in (-17, -8.5, 0, 8.5, 17)]
           + [(x, y, 22.1) for x in (-9.6, 9.6) for y in (2.2, 8.8)], 0.7)
    for x in (-5.8, 0.0, 5.8):
        for y, up in ((3.6, 0.5), (8.4, 2.6)):
            spike(sc, (x, y, 21.2), (x * 1.08, y + up, 28.0), 1.25)
    for side in (-1, 1):
        for i, z in enumerate((-16, -7.5, 1, 9.5, 17)):
            spike(sc, (side * 12.4, 5.5 + (i % 2) * 2.6, z), (side * 18.2, 7.6 + (i % 2) * 2.8, z + 0.6), 1.35)
    for i, z in enumerate((-15.5, -7.2, 1.1, 9.4, 16.4)):
        for x in ((-5.0, 5.0) if i % 2 else (0.0,)):
            spike(sc, (x, 10.6, z), (x * 1.1, 18.4, z), 1.5)
    return sc


def _tyre(sc, at, R=None, r=6.6, seed=1):
    add(sc, lambda p: sd_ring(p, r * 0.5, r, 1.9, 0.9), "rubber", at, R=R, paint=worn("rubber", seed, 0.3, 1.2),
        bump=lambda p: 0.35 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 22) * (np.hypot(p[:, 0], p[:, 2]) > r * 0.8))
    add(sc, lambda p: sd_ring(p, r * 0.18, r * 0.52, 1.1, 0.3), "rust", at, R=R, paint=rusty("iron", seed + 3, 0.6))


def _heap(stage):
    sc = scene()

    def mound(p):
        r = np.hypot(p[:, 0] / 15.0, p[:, 2] / 24.0)
        lumps = 2.4 * fbm(p * 0.22 + 9, 3, seed=6)
        return (p[:, 1] - 8.6 * np.sqrt(np.clip(1.12 - r * r, 0, 1)) - lumps + 1.6) * 0.55

    def junk(pl, n, m, mult):
        ident, edge = cells(pl * 0.34, seed=12)
        m[ident < 0.24] = "gunmetal"
        m[(ident >= 0.24) & (ident < 0.36)] = "olive"
        m[(ident >= 0.36) & (ident < 0.46)] = "steel"
        return m, mult * (0.62 + 0.6 * np.mod(ident * 7.3, 1.0)) * np.where(edge < 0.06, 0.5, 1.0)

    add(sc, lambda p: np.maximum(np.maximum(mound(p), sd_box(p, (15.0, 14.0, 24.5), 2.0)), -p[:, 1]), "rust", paint=worn("rust", 8, 0.3, extra=junk),
        bump=pits(4, 1.2, 0.7))
    _tyre(sc, (-7.8, 7.4, 16.6), rot(pitch=52, roll=12), 6.8, seed=4)
    box(sc, (6.4, 4.4, 0.7), (7.6, 6.0, 19.8), "teal", 0.5, R=rot(yaw=-14, pitch=-24, roll=8),
        paint=worn("teal", 5, 0.34, 0.6, chip="rust", chip_at=0.63))
    box(sc, (5.0, 3.8, 5.6), (7.6, 10.4, -13.6), "enamel", 0.7, R=rot(yaw=18, roll=-12, pitch=6),
        paint=worn("enamel", 6, 0.25, 0.6, chip="rust", chip_at=0.64,
                   extra=lambda pl, n, m, mult: (np.where((np.hypot(pl[:, 0], pl[:, 2] + 0.4) < 2.9) & (n[:, 1] > 0.5), "black", m), mult)))
    cyl(sc, 4.4, 6.0, (-7.2, 10.4, -12.4), "blue", 0.5, R=rot(yaw=24, pitch=74),
        paint=worn("blue", 7, 0.3, 0.7, chip="rust", chip_at=0.6,
                   extra=lambda pl, n, m, mult: (m, mult * np.where(np.abs(np.abs(pl[:, 1]) - 2.2) < 0.4, 0.6, 1.0))))
    rod(sc, (-14.0, 6.0, 5.0), (1.0, 12.4, 8.6), 0.95, "copper")
    rod(sc, (14.4, 5.0, 9.0), (3.4, 12.4, -1.0), 1.1, "iron", paint=rusty("iron", 3, 0.5))
    box(sc, (8.0, 0.5, 5.6), (3.6, 11.0, 5.6), "iron", 0.3, R=rot(yaw=-24, pitch=16, roll=-9), paint=rusty("iron", 9, 0.5),
        bump=lambda p: 0.55 * np.sin(p[:, 0] * 2.2))
    if stage >= 1:
        _tyre(sc, (5.4, 14.4, -4.0), rot(pitch=12, roll=-13), 6.2, seed=14)
        box(sc, (4.4, 3.3, 4.0), (-7.4, 14.4, 2.4), "hazard", 0.6, R=rot(yaw=34, pitch=-8, roll=12),
            paint=worn("hazard", 15, 0.3, 0.6, chip="rust", chip_at=0.62))
        rod(sc, (-13.0, 11.0, -18.0), (-1.0, 18.4, -9.0), 0.9, "steel")
        rod(sc, (12.4, 11.0, 14.0), (8.0, 18.0, 2.6), 0.8, "iron", paint=rusty("iron", 33, 0.4))
    if stage >= 2:
        import props_common
        box(sc, (4.6, 4.0, 3.8), (3.0, 20.4, -8.8), "red", 0.6, R=rot(yaw=-20, pitch=9, roll=-11),
            paint=worn("red", 25, 0.3, 0.6, chip="rust", chip_at=0.62))
        gear = props_common.gear_sd(4.6, 6.2, 10, 0.9, 0.2, hole=1.6)
        add(sc, gear, "rust", (-3.6, 20.0, 4.0), R=rot(pitch=58, roll=16), paint=rusty("iron", 26, 0.6))
        rod(sc, (9.0, 16.0, 6.0), (11.4, 24.6, 1.0), 0.9, "copper")
        _tyre(sc, (-8.0, 20.0, -9.0), rot(pitch=16, roll=14), 5.4, seed=24)
    return sc


@prop("scrap_heap", 76, 80, frames=3, zoom=0.85)
def scrap_heap(k):
    return _heap(k)


@prop("stake_wall", 80, 84, zoom=0.82)
def stake_wall(k):
    sc = scene()

    def sharpened(at, h, r, seed, lean=(0.0, 0.0)):
        x, z = at
        tip = np.array([x + lean[0], h, z + lean[1]])
        foot = np.array([x, 0.0, z])
        neck = foot + (tip - foot) * (1 - 5.6 / h)
        log(sc, foot, neck, r, seed)
        spike(sc, neck, tip, r * 0.98, "cutwood", paint=grain("cutwood", 1, seed))

    n = 0
    for row, z in enumerate((-20.0, -8.6, 2.8, 13.6)):
        for i in range(5):
            n += 1
            x = -12.6 + i * 6.3 + (0.6 if row % 2 else -0.4)
            sharpened((x, z + 0.8 * math.sin(n * 2.1)), 17.0 + 1.9 * math.sin(n * 1.9), 2.95, n)
    for i, x in enumerate((-11.6, -4.0, 3.8, 11.4)):
        sharpened((x, 18.6), 12.2 + (i % 2) * 1.2, 1.9, 40 + i, (x * 0.12, 8.6))
    for z in (16.9, -23.2):
        for y in (4.6, 5.9):
            rod(sc, (-15.8, y, z), (15.8, y + 0.2, z), 0.72, "rope",
                paint=worn("rope", 3, 0.3, 1.4, extra=lambda pl, n_, m, mult: (
                    m, mult * np.where(np.mod(pl[:, 0] * 0.9 + pl[:, 1], 1.0) < 0.35, 0.66, 1.0))))
    return sc


@prop("piston_wall", 92, 88, frames=4, zoom=0.87)
def piston_wall(k):
    out = (0.0, 3.0, 6.0, 8.0)[k]
    sc = scene()

    def housing(pl, n, m, mult):
        top = n[:, 1] > 0.6
        seam = top & ((np.abs(pl[:, 0]) < 0.24) | (np.abs(np.abs(pl[:, 2]) - 8.0) < 0.3))
        vent = top & (np.abs(np.abs(pl[:, 0]) - 6.6) < 2.8) & (np.abs(pl[:, 2]) < 6.0) & (np.mod(pl[:, 2], 2.0) < 0.9)
        return m, mult * np.where(seam, 0.55, 1.0) * np.where(vent, 0.35, 1.0)

    box(sc, (12.6, 6.6, 20.6), (0, 7.2, 0), "gunmetal", 1.2, paint=worn("gunmetal", 4, 0.24, 0.6, chip="steel", chip_at=0.78,
                                                                      extra=housing))
    box(sc, (13.0, 1.2, 21.2), (0, 1.2, 0), "iron", 0.4, paint=rusty("iron", 6, 0.3))
    for z in (-14.0, 14.0):
        add(sc, lambda p: sd_capsule(p, (-6.0, 0, 0), (6.0, 0, 0), 2.6), "steel", (0, 14.6, z),
            paint=worn("steel", 9, 0.2, 0.8, extra=lambda pl, n, m, mult: (
                np.where(np.abs(np.abs(pl[:, 0]) - 4.0) < 0.6, "black", m), mult)))
    cyl(sc, 2.6, 0.9, (0, 14.4, 0), "brass", 0.3)
    cyl(sc, 1.9, 1.05, (0, 14.4, 0), "lamp2", 0.2)
    plates = [((0, 6.6, 22.0 + out / SQUASH * 0.7), (10.6, 4.9, 1.3), 0), ((0, 6.6, -22.0 - out / SQUASH * 0.7), (10.6, 4.9, 1.3), 0),
              ((-13.9 - out, 6.6, 0), (1.2, 4.9, 16.6), 1), ((13.9 + out, 6.6, 0), (1.2, 4.9, 16.6), 1)]
    for at, half, side in plates:
        along = (2, 1) if side else (0, 1)
        box(sc, half, at, "hazard", 0.5, paint=stripes("hazard", "black", 3.0, along, 12))
        at = np.array(at, float)
        for s in (-1, 1):
            off = np.array([0, 0, s * 9.0]) if side else np.array([s * 6.0, 0, 0])
            inner = np.array([np.sign(at[0]) * 10.0, 6.6, 0]) if side else np.array([0, 6.6, np.sign(at[2]) * 18.0])
            rod(sc, inner + off, at + off, 1.5, "chrome")
    return sc, light(sc, "lamp2", GLOW_GREEN if k == 0 else GLOW_AMBER, glow_at=(0, 15.5, 0), radius=5,
                     color="#58ff80" if k == 0 else "#ffb040", strength=0.35)


CRYSTALS = [
    (0.5, -4.0, 5.0, 15.0, 7.0, 0, 0), (-8.6, -12.0, 4.2, 11.0, 5.6, -8, 8), (8.8, -14.0, 4.3, 12.4, 6.0, -8, -9),
    (-9.6, 2.6, 4.0, 10.4, 5.4, 4, 12), (9.4, 1.0, 4.2, 9.6, 5.6, 4, -13), (0.4, 9.6, 4.4, 9.6, 5.4, 12, 2),
    (-8.4, 15.2, 3.5, 6.4, 4.6, 20, 12), (8.8, 14.6, 3.6, 6.8, 4.4, 18, -12), (0.0, -19.0, 3.8, 10.0, 5.0, -14, 0),
    (0.6, 19.6, 2.8, 4.2, 3.8, 26, 0), (-13.4, 9.2, 2.2, 4.4, 3.2, 8, 24), (13.6, 8.0, 2.3, 4.0, 3.2, 8, -26),
    (13.2, -8.0, 2.4, 6.6, 3.6, -4, -22), (-13.4, -6.4, 2.4, 6.4, 3.6, -4, 22)]


@prop("crystal_wall", 76, 80, zoom=0.8, exposure=1.75)
def crystal_wall(k):
    sc = scene()
    sc.materials["violet"].albedo_at = 0.62

    def runes(pl, n, m, mult):
        face = (pl[:, 2] > 23.0) | (np.abs(pl[:, 0]) > 14.2)
        u = np.where(pl[:, 2] > 23.0, pl[:, 0], pl[:, 2])
        cell = np.floor(u / 4.4)
        x, y = np.mod(u / 4.4, 1.0) - 0.5, pl[:, 1]
        kind = np.mod(cell, 3)
        mark = np.where(kind == 0, (np.abs(x) < 0.09) | (np.abs(np.abs(x) - 0.07 * (y + 1.2)) < 0.06),
                        np.where(kind == 1, np.abs(np.hypot(x * 4.4, y) - 1.0) < 0.28, np.abs(np.abs(x) * 4.4 + np.abs(y) - 1.2) < 0.3))
        m[face & mark & (np.abs(y) < 1.3)] = "lamp"
        return m, mult

    box(sc, (14.8, 2.2, 23.6), (0, 2.2, 0), "basalt", 0.6, paint=rough("basalt", 5, extra=runes), bump=pits(3, 0.6, 0.6))
    for i, (x, z, r, h, tip, lx, lz) in enumerate(CRYSTALS):
        R = rot(pitch=lx, roll=lz) @ rot(yaw=17 * i)

        def paint(pl, pw, n, h=h, i=i):
            deep = np.clip(pl[:, 1] / h, 0, 1)
            mult = 0.62 + 0.55 * deep + 0.35 * (fbm(pl * 0.7 + i, 3, seed=30 + i) - 0.5)
            mult *= np.where(np.abs(np.mod(pl[:, 1] * 0.23 + pl[:, 0] * 0.31 + i * 0.3, 1.0) - 0.5) < 0.05, 1.35, 1.0)
            return None, mult
        add(sc, lambda p, r=r, h=h, tip=tip: sd_crystal(p, r, h, tip) - 0.1, "violet", (x, 3.0, z), R=R, paint=paint)

    def shine(img, buf, project):
        solid = buf["alpha"] & (buf["mat"] == sc.names.index("violet"))
        img[..., :3][solid] = np.clip(img[..., :3][solid] * [1.0, 1.02, 1.04] + [14, 6, 26], 0, 255)
    return sc, together(shine, light(sc, "lamp", GLOW_VIOLET, lambda x, y, l: 0.72, glow_at=[(0, 2, 24), (-9, 2, 24), (9, 2, 24)],
                                     radius=7, color="#b070ff", strength=0.3))


@prop("hazard_wall", 76, 76, zoom=0.86)
def hazard_wall(k):
    sc = scene()

    def body(pl, n, m, mult):
        band = (pl[:, 1] > 3.4) & (n[:, 1] < 0.6)
        k_ = np.mod((pl[:, 0] + pl[:, 2] + pl[:, 1]) / 6.4, 1.0) < 0.5
        wear = fbm(pl * 0.9 + 2.0, 3, seed=9) > 0.36
        m[band & wear] = "hazard"
        m[band & wear & k_] = "black"
        run = (n[:, 1] < 0.6) & (fbm(np.stack([pl[:, 0] * 0.7, pl[:, 1] * 0.06, pl[:, 2] * 0.7], -1), 3, seed=17) > 0.60)
        m[run & (pl[:, 1] < 4.6) & (pl[:, 2] > 21.0)] = "lamp2"
        return m, mult

    def profile(p):
        flare = np.interp(p[:, 1], [-7.0, -4.6, -2.0, 7.0], [2.4, 2.4, 0.5, 0.0])
        q = p.copy()
        q[:, 0] = np.sign(p[:, 0]) * np.maximum(np.abs(p[:, 0]) - flare, 0)
        q[:, 2] = np.sign(p[:, 2]) * np.maximum(np.abs(p[:, 2]) - flare, 0)
        return sd_box(q, (12.4, 7.0, 21.4), 0.7) * 0.8

    add(sc, profile, "concrete", (0, 7.0, 0), paint=rough("concrete", 4, extra=body), bump=pits(6, 0.5, 0.9))
    for i, (x, z) in enumerate(((-5.6, -11.5), (5.6, -11.5), (-5.6, 3.6), (5.6, 3.6))):
        cyl(sc, 4.5, 1.1, (x, 14.2, z), "iron", 0.3, paint=rusty("iron", 20 + i, 0.35))
        cyl(sc, 3.6, 3.2, (x, 16.4, z), "lamp2", 0.8)
        cyl(sc, 4.2, 0.8, (x, 20.2, z), "steel", 0.3)
        cyl(sc, 1.2, 0.7, (x, 21.4, z), "rubber", 0.3)
    rod(sc, (-5.6, 21.6, -11.5), (-5.6, 21.6, 3.6), 0.8, "rubber")
    rod(sc, (5.6, 21.6, -11.5), (5.6, 21.6, 3.6), 0.8, "rubber")
    cyl(sc, 4.6, 0.5, (0, 8.4, 22.0), "hazard", 0.2, R=rot(pitch=90), paint=worn("hazard", 3, 0.1, extra=_trefoil))
    return sc, light(sc, "lamp2", GLOW_TOXIC, lambda x, y, l: 0.34 + 0.5 * min(l, 1.0),
                     glow_at=[(-5.6, 17, -11), (5.6, 17, -11), (-5.6, 17, 4), (5.6, 17, 4)], radius=9, color="#b4ff30", strength=0.4)


def _trefoil(pl, n, m, mult):
    r = np.hypot(pl[:, 0], pl[:, 2])
    a = np.arctan2(pl[:, 2], pl[:, 0]) + math.pi / 2
    blade = (r > 1.3) & (r < 3.7) & (np.mod(a / (2 * math.pi) * 3 + 0.25, 1.0) < 0.5)
    m[blade | (r < 0.75) | (r > 4.15)] = "black"
    return m, mult


@prop("gun_slit_wall", 76, 76, zoom=0.9)
def gun_slit_wall(k):
    sc = scene()

    def bunker(p):
        body = sd_box(p, (13.8, 7.2, 22.4), 1.4)
        across = np.maximum(np.abs(p[:, 1] - 2.0) - (1.5 + 0.10 * np.maximum(np.abs(p[:, 0]) - 8.0, 0)), np.abs(p[:, 2]) - 15.5)
        along = np.maximum(np.abs(p[:, 1] - 2.0) - (1.5 + 0.10 * np.maximum(np.abs(p[:, 2]) - 14.0, 0)), np.abs(p[:, 0]) - 9.6)
        return np.maximum(body, -np.minimum(across, along)) * 0.9

    def inside(pl, n, m, mult):
        dark = (np.abs(pl[:, 0]) < 12.6) & (np.abs(pl[:, 2]) < 21.0) & (np.abs(pl[:, 1] - 2.0) < 2.4)
        joints = (np.abs(pl[:, 1] + 3.4) < 0.2) & (n[:, 1] < 0.5)
        return m, mult * np.where(dark, 0.12, 1.0) * np.where(joints, 0.6, 1.0)

    add(sc, bunker, "concrete", (0, 7.2, 0), paint=rough("concrete", 14, extra=inside), bump=pits(16, 0.6, 0.8))
    for y in (7.0, 11.4):
        box(sc, (10.6, 0.5, 0.6), (0, y, 22.6), "iron", 0.2, paint=rusty("iron", 31, 0.4))
    rivets(sc, [(x, y, 23.2) for x in (-9.6, -3.2, 3.2, 9.6) for y in (7.0, 11.4)], 0.45)
    n = 0
    for z, xs in ((-17.6, (-7.4, 7.4)), (-8.6, (-7.6, 7.2)), (0.6, (-7.2, 7.6)), (9.8, (-7.6, 7.4)), (17.4, (-7.3, 7.5))):
        for x in xs:
            n += 1
            bag(sc, (x + 0.5 * math.sin(n * 2.9), 16.6, z), (6.9, 2.5, 4.3), 5 * math.sin(n * 1.3), seed=60 + n,
                tint=0.9 + 0.2 * ((n * 29) % 7) / 6)
    for i in range(7):
        x, z = -9 + i * 3.1, 21.0 + 0.5 * math.sin(i * 3.3)
        rod(sc, (x, 14.9, z), (x + 1.2 * math.cos(i * 2.1), 14.9, z + 0.8 * math.sin(i * 2.1)), 0.42, "brass")
    return sc


@prop("iron_bulwark", 80, 84, zoom=0.85)
def iron_bulwark(k):
    sc = scene()

    def plates(pl, n, m, mult):
        u = np.where(np.abs(n[:, 0]) > 0.6, pl[:, 2], pl[:, 0])
        seam = (np.abs(np.mod(u + 7.4, 14.8) - 7.4) > 7.1) | (np.abs(pl[:, 1] - 1.0) < 0.3)
        dent = 1 - 0.25 * (fbm(pl * 0.28 + 4, 2, seed=8) > 0.66)
        return m, mult * np.where(seam, 0.5, 1.0) * dent

    box(sc, (13.4, 9.6, 21.6), (0, 9.6, 0), "iron", 0.9, paint=rusty("iron", 21, 0.26, extra=plates), bump=pits(9, 0.4, 0.5))
    box(sc, (14.6, 1.7, 23.0), (0, 1.7, 0), "gunmetal", 0.5, paint=rusty("gunmetal", 22, 0.3))
    box(sc, (14.6, 1.5, 23.0), (0, 19.2, 0), "iron", 0.6, paint=rusty("gunmetal", 23, 0.3, extra=lambda pl, n, m, mult: (
        m, mult * np.where((np.abs(np.mod(pl[:, 2] + 7.6, 15.2) - 7.6) < 0.35) | (np.abs(pl[:, 0]) < 0.3), 0.45, 1.0))), bump=pits(9, 0.5, 0.5))
    for z in (-20.6, 20.6):
        for x in (-11.4, 0.0, 11.4):
            box(sc, (3.0, 2.0, 2.0), (x, 22.4, z), "iron", 0.5, paint=rusty("iron", int(x) + 40, 0.24))
    for x in (-11.8, 11.8):
        for z in (-10.2, 0.0, 10.2):
            box(sc, (2.0, 1.7, 2.9), (x, 22.0, z), "iron", 0.5, paint=rusty("iron", int(x + z) + 60, 0.24))
    for x in (-11.6, 11.6):
        add(sc, lambda p: np.maximum(sd_box(p, (1.7, 9.0, 4.0), 0.4), (p[:, 1] * 0.42 + p[:, 2] - 1.6) / 1.085), "steel",
            (x, 9.0, 23.0), paint=worn("steel", int(x) + 30, 0.3, 0.7, chip="rust", chip_at=0.68))

    def crest(p):
        half = np.interp(p[:, 1], [-6.6, -2.0, 2.0, 5.4], [0.1, 3.9, 5.4, 5.4])
        return np.maximum(np.maximum(np.abs(p[:, 0]) - half, np.abs(p[:, 1]) - 5.6) * 0.75, np.abs(p[:, 2]) - 0.9)

    def heraldry(pl, n, m, mult):
        half = np.interp(pl[:, 1], [-6.6, -2.0, 2.0, 5.4], [0.1, 3.9, 5.4, 5.4])
        rim = (np.abs(pl[:, 0]) > half - 1.0) | (pl[:, 1] > 4.6)
        cross = (np.abs(pl[:, 0]) < 0.7) | (np.abs(pl[:, 1] - 1.4) < 0.7)
        m[rim | cross] = "gold"
        return m, mult

    add(sc, crest, "lacquer", (0, 9.6, 22.8), paint=worn("lacquer", 2, 0.2, extra=heraldry))
    rivets(sc, [(x, y, 21.9) for x in (-8.0, 8.0) for y in (4.6, 9.4, 14.6)]
           + [(x, 20.9, z) for x in (-6, 0, 6) for z in (-14, -7, 0, 7, 14)], 0.7)
    return sc


@prop("riposte_wall", 80, 80, frames=2, zoom=0.83)
def riposte_wall(k):
    hot = k == 1
    sc = scene()

    def lames(pl, n, m, mult):
        side = n[:, 1] < 0.6
        u = np.where(np.abs(n[:, 0]) > 0.6, pl[:, 2], pl[:, 0])
        row = np.floor((pl[:, 1] + 8) / 3.2)
        x = np.mod(u / 2.9 + 0.5 * np.mod(row, 2), 1.0)
        y = np.mod((pl[:, 1] + 8) / 3.2, 1.0)
        mult = mult * np.where(side, 0.72 + 0.5 * y, 1.0)
        mult = np.where(side & (np.abs(x - 0.5) > 0.44), mult * 0.5, mult)
        m[side & (y > 0.42) & (y < 0.62) & (np.abs(x - 0.5) < 0.14)] = "gold"
        top = ~side
        m[top] = "black"
        plank = top & (np.abs(np.mod(pl[:, 2] / 7.0, 1.0) - 0.5) > 0.46)
        return m, np.where(plank, mult * 0.45, mult)

    box(sc, (13.4, 8.0, 21.8), (0, 8.0, 0), "lacquer", 0.7, paint=worn("lacquer", 6, 0.22, 0.7, extra=lames))
    box(sc, (14.6, 1.0, 23.2), (0, 16.6, 0), "black", 0.4, paint=worn("black", 7, 0.3, 0.6))
    box(sc, (14.4, 1.2, 23.0), (0, 1.2, 0), "black", 0.4, paint=worn("black", 8, 0.3, 0.6))
    for x in (-14.0, 14.0):
        for z in (-22.4, 22.4):
            cyl(sc, 1.5, 9.4, (x, 9.4, z), "black", 0.4)
            ball(sc, 1.7, (x, 19.4, z), "gold")

    def katana(a, b, bow, seed):
        a, b = np.asarray(a, float), np.asarray(b, float)
        mid = (a + b) / 2 + np.asarray(bow, float)
        pts = [(1 - t) ** 2 * a + 2 * t * (1 - t) * mid + t * t * b for t in np.linspace(0, 1, 7)]

        def sdf(p):
            d = np.full(len(p), 1e9)
            for i, (p0, p1) in enumerate(zip(pts, pts[1:])):
                d = np.minimum(d, sd_capsule(p, p0, p1, 0.95 - 0.09 * i))
            return d
        add(sc, sdf, "lamp" if hot else "blade", obj=70 + seed)
        back = (a - pts[1]) / np.linalg.norm(a - pts[1])
        ball(sc, (1.7, 1.7, 1.7), a, "gold", obj=74 + seed)
        rod(sc, a, a + back * 5.6, 0.95, "rope", obj=78 + seed)

    katana((-8.4, 4.2, 24.0), (9.0, 14.6, 24.0), (0.6, -2.4, 0), 1)
    katana((8.4, 4.2, 24.8), (-9.0, 14.6, 24.8), (-0.6, -2.4, 0), 2)
    for i, z in enumerate((-15.5, -6.0, 3.5, 13.0)):
        katana((-7.6, 18.8, z), (12.4, 18.8, z - 1.0), (0, 1.4, 1.2), 3 + i)
    if not hot:
        return sc
    return sc, light(sc, "lamp", GLOW_AMBER, lambda x, y, l: 0.62 + 0.38 * min(l, 1.0),
                     glow_at=[(0, 9, 24)] + [(2, 19, z) for z in (-15, -6, 3, 13)], radius=11, color="#ffb040", strength=0.35)


@prop("powder_wall", 80, 84, frames=3, zoom=0.84)
def powder_wall(k):
    sc = scene()

    def keg(at, r, h, R=None, seed=1, mark=False):
        def sdf(p):
            y = p[:, 1] / h
            return np.maximum(np.hypot(p[:, 0], p[:, 2]) - r * (1.0 - 0.17 * y * y), np.abs(p[:, 1]) - h) * 0.85

        def staves(pl, pw, n):
            m, mult = grain("wood", 1, seed)(pl, pw, n)
            a = np.arctan2(pl[:, 2], pl[:, 0])
            y = pl[:, 1] / h
            m[(np.abs(np.abs(y) - 0.52) < 0.09) | (np.abs(y) > 0.9) & (np.abs(n[:, 1]) < 0.7)] = "iron"
            mult = mult * np.where(np.mod(a / (2 * math.pi) * 12, 1.0) < 0.1, 0.55, 1.0)
            u, v = np.arctan2(pl[:, 0], pl[:, 2]) * r, pl[:, 1]
            if mark:
                face = (np.hypot(u, v) < 2.5) & (pl[:, 2] > 0)
                m[face] = "red"
                m[face & (np.hypot(u, v - 0.4) < 1.3)] = "enamel"
            return m, mult
        add(sc, sdf, "wood", at, R=R, paint=staves)

    n = 0
    for z in (-15.0, -1.6, 11.8):
        for x in (-7.2, 7.2):
            n += 1
            keg((x, 7.4, z), 6.3, 7.4, seed=n, mark=z > 10)
    for i, z in enumerate((-11.6, 3.0)):
        keg((0.6 * (-1) ** i, 18.4, z), 4.8, 8.4, R=rot(roll=90, yaw=0) @ rot(pitch=12 * i), seed=n + 3 + i)
    for y in (3.0, 10.8):
        box(sc, (14.6, 1.2, 0.6), (0, y, 19.4), "oldwood", 0.2, paint=grain("oldwood", 0, int(y) + 3))
    for x in (-13.8, 13.8):
        box(sc, (0.9, 7.4, 1.0), (x, 7.4, 19.0), "oldwood", 0.3, paint=grain("oldwood", 1, int(x) + 30))
    path = [(-7.2, 15.0, 11.6), (-3.4, 17.0, 14.4), (1.0, 17.6, 14.0), (4.4, 15.6, 16.4), (5.2, 11.0, 20.8), (3.4, 6.6, 21.2)]
    for i, (a, b) in enumerate(zip(path, path[1:])):
        rod(sc, a, b, 0.6, "rope", obj=60 + i)
    tip = path[-1]
    ball(sc, 0.8, tip, "lamp" if k else "black")
    if not k:
        return sc

    def fizz(img, buf, project):
        x, y = project(tip)
        light(sc, "lamp", GLOW_AMBER, lambda x, y, l: 1.0)(img, buf, project)
        glow(img, x, y, 11 + k, "#ffb040", 0.85)
        rng = np.random.default_rng(k)
        for i in range(9):
            a, far = rng.uniform(0, 2 * math.pi), rng.uniform(2, 8)
            px, py = int(x + math.cos(a) * far), int(y + math.sin(a) * far)
            if 0 <= py < img.shape[0] and 0 <= px < img.shape[1]:
                img[py, px] = (255, 236, 170, 255)
    return sc, fizz


@prop("riot_screen", 80, 88, frames=2, zoom=0.86, exposure=1.75)
def riot_screen(k):
    sc = scene()
    box(sc, (14.0, 1.4, 21.4), (0, 1.4, 0), "gunmetal", 0.5, paint=worn("gunmetal", 5, 0.26, chip="rust", chip_at=0.63))

    def shield(at, wide, yaw, seed, text=False):
        R = rot(yaw=yaw) @ rot(pitch=-5)

        def pane(pl, pw, n):
            u, v = np.abs(pl[:, 0]) / wide, pl[:, 1] / 9.4
            m = np.array(["glass"] * len(pl), object)
            edge = (u > 0.86) | (np.abs(v) > 0.93)
            m[edge] = "black"
            bar = np.abs(v - 0.34) < 0.14
            m[bar & ~edge] = "blue"
            if text:
                m[bar & ~edge & (np.abs(v - 0.34) < 0.075) & (np.mod(pl[:, 0], 1.9) < 1.3) & (u < 0.72)] = "enamel"
            glint = np.abs(np.mod((pl[:, 0] + pl[:, 1] * 0.8) / 11.0 + 0.2 + 0.34 * k, 1.0) - 0.5) < (0.08 + 0.1 * k)
            streak = fbm(pl * np.array([0.7, 0.12, 0.7]) + seed, 3, seed=seed) > 0.62
            mult = np.where(glint & (m == "glass"), 1.9 + 0.5 * k, 1.0) * np.where(streak, 0.82, 1.0)
            return m, mult
        add(sc, lambda p: sd_box(p, (wide, 9.4, 0.5), 0.4), "glass", at, R=R, paint=pane, obj=40 + seed)

    shield((-6.9, 11.8, 20.4), 6.6, 0, 1, True)
    shield((6.9, 11.8, 20.4), 6.6, 0, 2, True)
    shield((-6.9, 11.8, -20.0), 6.6, 180, 3)
    shield((6.9, 11.8, -20.0), 6.6, 180, 4)
    for i, z in enumerate((-13.0, 0.0, 13.0)):
        shield((-13.6, 11.8, z), 6.2, -90, 5 + i)
        shield((13.6, 11.8, z), 6.2, 90, 8 + i)
    for x in (-13.8, 0.0, 13.8):
        for z in (-20.4, 20.4):
            cyl(sc, 1.2, 10.8, (x, 10.8, z), "gunmetal", 0.3, paint=worn("gunmetal", int(x + z) + 60, 0.24, chip="steel", chip_at=0.66))
    for z in (-10.0, 10.0):
        rod(sc, (-12.8, 18.0, z), (12.8, 18.0, z), 0.8, "steel")
        rod(sc, (-12.8, 17.0, z), (0, 2.6, z), 0.7, "steel")
        rod(sc, (12.8, 17.0, z), (0, 2.6, z), 0.7, "steel")
    n = 0
    for z in (-13.0, -4.4, 4.2, 12.8):
        for x in (-6.0, 6.0):
            n += 1
            bag(sc, (x, 4.6, z), (5.4, 2.2, 3.8), 4 * math.sin(n * 2.3), seed=n + 9, tint=0.86 + 0.05 * (n % 4))
    if not k:
        return sc

    def flash(img, buf, project):
        glow(img, *project((3, 14, 21)), 12, "#d8f4ff", 0.5)
    return sc, flash


@prop("rubble", 72, 60)
def rubble(k):
    sc = scene()
    spots = [(-8, 10, 5.4), (7, 13, 4.6), (1, -3, 6.2), (-10, -10, 4.4), (10, -8, 5.0), (0, 17, 3.4), (-3, 5, 3.0), (12, 4, 2.6),
             (-13, 2, 2.6), (4, -16, 3.2), (-5, 19, 2.0), (13, 18, 1.8), (-13, 18, 2.0)]
    for i, (x, z, r) in enumerate(spots):
        mat = ("concrete", "stone", "concrete")[i % 3]
        box(sc, (r, r * 0.55, r * 0.9), (x, r * 0.42, z), mat, r * 0.16, R=rot(yaw=i * 47, pitch=12 * math.sin(i), roll=14 * math.cos(i * 2)),
            paint=rough(mat, 70 + i), bump=pits(70 + i, 0.8, 0.5))
    for a, b in (((-12, 1.4, 14), (4, 6.4, 2)), ((12, 1.2, 12), (0, 5.6, -6)), ((-6, 3.0, -16), (-2, 7.0, -4))):
        rod(sc, a, b, 1.0, "wood", paint=grain("wood", 0, 77))
    rod(sc, (6, 2.0, 6), (12.4, 9.0, -2), 0.6, "rust")
    rod(sc, (-7, 2.0, -2), (-11, 8.0, -7), 0.6, "rust")
    bag(sc, (3.0, 2.2, 9.0), (4.6, 1.7, 3.2), 24, seed=9, tint=0.7)
    return sc
