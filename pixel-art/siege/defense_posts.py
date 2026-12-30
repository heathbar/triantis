"""What stands on a plate without aiming: pylons, posts, barrels."""
from defense_common import *  # noqa: F401,F403


@prop("tesla_coil", 76, 92, frames=2, zoom=1.2, exposure=1.75)
def tesla_coil(k):
    sc = scene()
    box(sc, (8.8, 1.6, 8.8), (0, 1.6, 0), "gunmetal", 0.6, paint=worn("gunmetal", 3, 0.24, 0.7, chip="steel", chip_at=0.68))
    for x in (-7.2, 7.2):
        for z in (-7.2, 7.2):
            cyl(sc, 1.0, 0.5, (x, 3.6, z), "chrome", 0.2)
    cyl(sc, 5.4, 1.4, (0, 4.6, 0), "hazard", 0.4, paint=stripes(width=2.2, along=(0, 1), seed=5))

    # The winding: copper wire laid turn on turn round a dark core.
    def turns(pl, n, m, mult):
        return m, mult * (0.62 + 0.55 * np.abs(np.sin(pl[:, 1] * 2.6)))

    cyl(sc, 3.4, 7.6, (0, 13.4, 0), "copper", 0.3, paint=worn("copper", 6, 0.14, 0.7, extra=turns), bump=lambda p: 0.25 * np.abs(np.sin(p[:, 1] * 2.6)))
    for y in (6.2, 20.8):
        cyl(sc, 4.4, 0.7, (0, y, 0), "enamel", 0.3)
    for y, r, thick in ((23.4, 6.2, 2.1), (27.4, 4.4, 1.7)):
        add(sc, lambda p, r=r, thick=thick: sd_torus(p, r, thick), "chrome", (0, y, 0))
        cyl(sc, r, 0.6, (0, y, 0), "steel", 0.2)
    ball(sc, 2.7, (0, 32.4, 0), "lamp" if k else "chrome")
    for x, z in ((-7.4, 3.0), (7.4, 3.0)):
        rod(sc, (x, 3.4, z), (x * 0.55, 20.6, z * 0.6), 0.6, "rubber")
    lamp = light(sc, "lamp", GLOW_BLUE, lambda x, y, l: 0.92, glow_at=[(0, 32.4, 0), (0, 24, 4)], radius=16, color="#6ab8ff", strength=0.6)
    return (sc, lamp) if k else sc


@prop("gravity_well", 80, 84, frames=2, zoom=1.2, exposure=1.75)
def gravity_well(k):
    sc = scene()
    cyl(sc, 9.8, 1.4, (0, 1.4, 0), "basalt", 0.5, paint=rough("basalt", 5), bump=pits(3, 0.4, 0.8))
    add(sc, lambda p: sd_torus(p, 7.6, 0.8), "gold", (0, 3.0, 0))
    # Three arms hold up nothing but the pull itself.
    for i in range(3):
        a = math.pi / 2 + i * 2 * math.pi / 3 + 0.5
        d = np.array([math.cos(a), 0, math.sin(a)])
        rod(sc, d * 7.8 + [0, 2.8, 0], d * 11.0 + [0, 10.6, 0], 1.35, "gunmetal", obj=60 + i)
        rod(sc, d * 11.0 + [0, 10.6, 0], d * 9.4 + [0, 19.4, 0], 1.15, "gunmetal", obj=63 + i)
        spike(sc, d * 9.4 + [0, 19.2, 0], d * 6.6 + [0, 24.6, 0], 1.3, "gold", obj=66 + i)
        ball(sc, 1.5, tuple(d * 11.0 + [0, 10.6, 0]), "gold", obj=69 + i)
    ball(sc, 5.2, (0, 15.0, 0), "tar")
    tilt = rot(pitch=24, roll=-14)

    def disc(p):
        r = np.hypot(p[:, 0], p[:, 2])
        return np.maximum(np.abs(r - 7.4) - 1.5, np.abs(p[:, 1]) - 0.28) * 0.8

    add(sc, disc, "lamp", (0, 15.0, 0), R=tilt)

    def swirl(img, buf, project):
        cx, cy = project((0, 15.0, 0))
        lit = buf["light"]

        def f(x, y):
            a = math.atan2((y - cy) / 0.6, x - cx)
            return 0.42 + 0.3 * math.sin(a * 2 + k * math.pi) + 0.25 * k + 0.1 * min(lit[y, x], 1)
        emissive(img, buf, sc, "lamp", GLOW_VIOLET, f)
        glow(img, cx, cy, 15 + 5 * k, "#9a50ff", 0.42 + 0.2 * k)
    return sc, swirl


@prop("freeze_pylon", 80, 92, frames=2, zoom=1.2, exposure=1.8)
def freeze_pylon(k):
    sc = scene()
    cyl(sc, 9.4, 1.6, (0, 1.6, 0), "steel", 0.5, paint=worn("steel", 4, 0.24, 0.7, chip="ice", chip_at=0.62))
    cyl(sc, 7.0, 1.2, (0, 4.0, 0), "gunmetal", 0.4)
    for i in range(3):
        a = i * 2 * math.pi / 3 + 0.5
        cyl(sc, 1.9, 3.2, (math.cos(a) * 8.0, 5.6, math.sin(a) * 8.0), "blue", 0.8, obj=70 + i, paint=worn("blue", 6 + i, 0.2, chip="ice", chip_at=0.6))
        cyl(sc, 0.8, 0.6, (math.cos(a) * 8.0, 9.2, math.sin(a) * 8.0), "chrome", 0.2, obj=74 + i)

    def frost(pl, pw, n):
        ident, edge = cells(pl * 0.16 + 2.5, seed=6)
        return None, (0.78 + 0.5 * ident) * np.where(edge < 0.02, 1.35, 1.0)

    # One tall crystal, smaller ones leaning out of its foot.
    for i, (x, z, lean, turn, r, h) in enumerate(((0, 0, 3, 0, 4.6, 15.0), (-4.6, 2.4, 20, 200, 2.7, 9.0), (4.8, 1.6, 22, -30, 2.9, 8.4),
                                                  (0.8, 5.4, 26, 280, 2.3, 6.6), (-1.8, -4.8, 18, 100, 2.4, 9.4))):
        add(sc, lambda p, r=r, h=h: np.maximum(_hexagon(p) - r * np.clip((h * 1.35 - p[:, 1]) / (h * 0.5), 0.0, 1.0),
                                               np.maximum(-p[:, 1] - 1.0, p[:, 1] - h * 1.33)) * 0.8,
            "ice", (x, 4.4, z), R=rot(yaw=turn) @ rot(roll=-lean), paint=frost, obj=80 + i)

    def chill(img, buf, project):
        glow(img, *project((0, 15, 0)), 18 + 8 * k, "#8ae0ff", 0.28 + 0.4 * k)
    return sc, chill


def _hexagon(p):
    x, z = np.abs(p[:, 0]), np.abs(p[:, 2])
    return np.maximum(x * 0.866 + z * 0.5, z)


@prop("repair_post", 84, 88, frames=2, zoom=1.15, exposure=1.7)
def repair_post(k):
    sc = scene()
    # A bench under a jib crane, its lamp green while it works.
    box(sc, (12.4, 0.9, 8.0), (0, 9.0, 3.0), "wood", 0.3, paint=grain("wood", 0, 4, plank=4.0, across=2))
    for x in (-10.8, 10.8):
        for z in (-3.6, 9.6):
            box(sc, (0.9, 4.2, 0.9), (x, 4.2, z), "iron", 0.3, paint=rusty("iron", int(x + z) + 30, 0.35))
    box(sc, (10.6, 0.5, 6.4), (0, 2.6, 3.0), "steel", 0.2, paint=worn("steel", 9, 0.3, chip="rust", chip_at=0.66))
    # Its toolbox, a vice, a gear and a spanner laid out.
    box(sc, (4.2, 2.1, 2.4), (-6.0, 12.0, 1.2), "red", 0.5, paint=worn("red", 5, 0.2, 0.7, chip="steel", chip_at=0.7,
        extra=lambda pl, n, m, mult: (m, mult * np.where(np.abs(pl[:, 1] - 0.5) < 0.25, 0.5, 1.0))))
    rod(sc, (-8.4, 15.4, 1.2), (-3.6, 15.4, 1.2), 0.5, "chrome")
    for x in (-8.4, -3.6):
        rod(sc, (x, 13.8, 1.2), (x, 15.4, 1.2), 0.45, "chrome")
    import props_common
    add(sc, props_common.gear_sd(3.0, 4.2, 9, 0.8, 0.2, hole=1.2), "brass", (6.4, 10.9, 4.6), R=rot(pitch=8))
    rod(sc, (-7.6, 10.5, 7.8), (-0.6, 10.5, 6.8), 0.65, "chrome")
    add(sc, lambda p: np.maximum(sd_ring(p, 0.9, 2.0, 0.55, 0.2), -(sd_box(p - [1.6, 0, 0], (1.4, 2, 0.8)))), "chrome", (0.8, 10.5, 6.6), R=rot(yaw=8))
    cyl(sc, 1.5, 11.0, (7.4, 11.0, -6.6), "hazard", 0.3, paint=stripes(width=2.4, along=(1, 0), seed=7))
    box(sc, (3.0, 1.4, 3.0), (7.4, 1.4, -6.6), "gunmetal", 0.5)
    rod(sc, (7.4, 21.6, -6.6), (-5.0, 25.6, -1.4), 1.25, "hazard", paint=worn("hazard", 8, 0.2, chip="steel", chip_at=0.7))
    rod(sc, (7.4, 14.0, -6.6), (0.6, 23.6, -3.8), 0.7, "steel")
    ball(sc, 1.9, (7.4, 21.8, -6.6), "gunmetal")
    rod(sc, (-5.0, 25.0, -1.4), (-5.0, 18.6, -1.4), 0.35, "chrome")
    add(sc, lambda p: np.maximum(np.abs(np.hypot(p[:, 0], p[:, 1]) - 1.5) - 0.5, np.maximum(np.abs(p[:, 2]) - 0.5, -np.maximum(-p[:, 0], p[:, 1] - 0.4))) * 0.8,
        "chrome", (-5.0, 16.9, -1.4))
    ball(sc, (2.1, 2.3, 2.1), (7.4, 25.6, -6.6), "lamp2")
    return sc, light(sc, "lamp2", GLOW_GREEN, lambda x, y, l: (0.72 if k else 0.36) + 0.25 * min(l, 1.0), glow_at=(7.4, 25.6, -6.6),
                     radius=13 if k else 7, color="#50ff80", strength=0.6 if k else 0.3)


@prop("lure_totem", 76, 104, frames=2, zoom=1.2, exposure=1.7)
def lure_totem(k):
    sc = scene()
    for i in range(7):
        a = i / 7 * 2 * math.pi
        ball(sc, (2.6 + 0.6 * math.sin(i * 5), 1.8, 2.4), (math.cos(a) * 7.4, 1.0, math.sin(a) * 7.4), "stone", paint=rough("stone", i + 4), obj=40 + i)

    # Two carved heads, one on the other.
    def head(p, r, h):
        body = sd_cyl(p, r, h, 0.8)
        brow = sd_box(p - [0, h * 0.42, r * 0.84], (r * 0.82, h * 0.13, r * 0.42), 0.5)
        nose = sd_box(p - [0, -h * 0.02, r * 0.98], (r * 0.2, h * 0.3, r * 0.3), 0.5)
        eyes = np.minimum(np.linalg.norm((p - [-r * 0.44, h * 0.14, r * 0.94]) / [1, 1, 0.8], axis=-1),
                          np.linalg.norm((p - [r * 0.44, h * 0.14, r * 0.94]) / [1, 1, 0.8], axis=-1)) - r * 0.25
        mouth = sd_box(p - [0, -h * 0.58, r * 0.95], (r * 0.62, h * 0.16, r * 0.4), 0.3)
        return np.maximum(np.maximum(np.minimum(np.minimum(body, brow), nose), -eyes), -mouth) * 0.85

    def carved(r, h, seed, face):
        base = grain("wood", 1, seed)

        def paint(pl, pw, n):
            m, mult = base(pl, pw, n)
            front = pl[:, 2] > 0
            m[front & (pl[:, 1] > h * 0.3) & (pl[:, 1] < h * 0.56)] = face
            m[np.abs(np.abs(pl[:, 1]) - h * 0.9) < h * 0.07] = face
            cheek = front & (np.abs(np.abs(pl[:, 0]) - r * 0.68) < r * 0.13) & (np.abs(pl[:, 1] + h * 0.18) < h * 0.2)
            m[cheek] = "enamel"
            inner = front & (np.abs(pl[:, 0]) < r * 0.6) & (np.abs(pl[:, 1] + h * 0.58) < h * 0.15) & (pl[:, 2] < r * 0.9)
            return m, mult * np.where(inner, 0.3, 1.0)
        return paint

    add(sc, lambda p: head(p, 6.2, 7.6), "wood", (0, 8.6, 0), paint=carved(6.2, 7.6, 3, "teal"))
    add(sc, lambda p: head(p, 5.6, 7.0), "wood", (0, 23.0, 0), paint=carved(5.6, 7.0, 6, "red"))
    for y, r, h in ((8.6, 6.2, 7.6), (23.0, 5.6, 7.0)):
        for s in (-1, 1):
            ball(sc, r * 0.2, (s * r * 0.44, y + h * 0.14, r * 0.86), "lamp")
        for i in range(4):
            spike(sc, (-r * 0.42 + i * r * 0.28, y - h * 0.46, r * 0.96), (-r * 0.42 + i * r * 0.28, y - h * 0.72, r * 1.0), r * 0.12, "enamel")
    # Wings, and a crest of feathers.
    for s in (-1, 1):
        box(sc, (5.6, 2.2, 0.8), (s * 9.4, 24.6, 0), "hazard", 0.5, R=rot(roll=s * 16), paint=worn("hazard", 4, 0.24, 0.7, chip="wood", chip_at=0.62,
            extra=lambda pl, n, m, mult: (np.where(np.mod(pl[:, 0], 3.6) < 0.8, "red", m), mult)))
    for i in range(5):
        a = math.radians(90 + (i - 2) * 26)
        tip = (math.cos(a) * 9.5, 29.4 + math.sin(a) * 9.0, 0)
        add(sc, lambda p, tip=np.array(tip) - [0, 29.4, 0]: _feather(p, tip), ("red", "hazard", "teal", "hazard", "red")[i], (0, 29.4, 0), obj=90 + i)
    return sc, light(sc, "lamp", GLOW_RED, lambda x, y, l: 0.86 if k else 0.5, glow_at=[(0, 24, 5.4), (0, 9.6, 6)], radius=11 if k else 7,
                     color="#ff4020", strength=0.5 if k else 0.22)


def _feather(p, tip):
    long = np.linalg.norm(tip)
    d = tip / long
    t = np.clip((p @ d) / long, 0, 1)
    off = p - t[:, None] * tip
    wide = 0.45 + 1.7 * np.sin(np.clip(t, 0, 1) * math.pi * 0.9) ** 0.8
    return np.maximum(np.hypot(off[:, 0], off[:, 1]) - wide, np.abs(p[:, 2]) - 0.4) * 0.7


@prop("flashbang_post", 88, 92, frames=2, zoom=1.4, exposure=1.75)
def flashbang_post(k):
    sc = scene()
    cyl(sc, 8.6, 1.4, (0, 1.4, 0), "gunmetal", 0.5, paint=worn("gunmetal", 3, 0.24, chip="steel", chip_at=0.68))
    cyl(sc, 2.4, 6.6, (0, 9.0, 0), "hazard", 0.3, paint=stripes(width=2.4, along=(1, 0), seed=3))
    # Flash canisters in clips round the pole.
    for i in range(5):
        a = i * 2 * math.pi / 5 + 0.3
        x, z = math.cos(a) * 5.8, math.sin(a) * 5.8
        cyl(sc, 1.55, 3.5, (x, 6.4, z), "steel", 0.4, obj=60 + i, paint=lambda pl, pw, n: (
            np.where(np.abs(pl[:, 1] - 1.0) < 0.6, "blue", "steel"), np.where(np.abs(np.mod(pl[:, 1], 1.8) - 0.9) < 0.2, 0.55, 1.0)))
        cyl(sc, 0.8, 0.7, (x, 10.5, z), "gunmetal", 0.2, obj=66 + i)
        rod(sc, (x, 10.9, z), (x + 1.4, 9.0, z + 0.6), 0.3, "chrome", obj=72 + i)
    cyl(sc, 5.8, 1.0, (0, 16.4, 0), "gunmetal", 0.4)
    # The lamp: a glass dome over mirrors.
    add(sc, lambda p: np.maximum(sd_ellipsoid(p, (5.0, 6.4, 5.0)) * 0.9, -p[:, 1]), "lamp" if k else "glass", (0, 17.4, 0),
        paint=None if k else (lambda pl, pw, n: (np.where(np.mod(np.arctan2(pl[:, 2], pl[:, 0]) + 0.2, math.pi / 4) < 0.16, "chrome", "enamel"),
                                                 0.8 + 0.3 * np.sin(pl[:, 1] * 2.2))))
    for i in range(4):
        a = i * math.pi / 2 + 0.7
        rod(sc, (math.cos(a) * 5.5, 17, math.sin(a) * 5.5), (math.cos(a) * 3.2, 23.0, math.sin(a) * 3.2), 0.4, "black", obj=80 + i)
    cyl(sc, 2.2, 0.6, (0, 24.0, 0), "gunmetal", 0.3)
    if not k:
        return sc

    def flash(img, buf, project):
        light(sc, "lamp", GLOW_WHITE, lambda x, y, l: 1.0)(img, buf, project)
        glow(img, *project((0, 20, 0)), 30, "#fffbe8", 0.95)
    return sc, flash


@prop("ammo_depot", 80, 84, zoom=0.86, exposure=1.7)
def ammo_depot(k):
    sc = scene()

    def crate(half, at, seed, yaw=0.0, label="hazard"):
        def mark(pl, n, m, mult):
            front = n[:, 2] > 0.7
            m[front & (np.abs(pl[:, 0]) < half[0] * 0.5) & (np.abs(pl[:, 1]) < half[1] * 0.42)] = label
            m[front & (np.abs(pl[:, 0]) < half[0] * 0.38) & (np.abs(pl[:, 1]) < half[1] * 0.2) & (np.mod(pl[:, 0], 1.6) < 0.9)] = "black"
            return m, mult
        box(sc, half, at, "olive", 0.4, R=rot(yaw=yaw), paint=grain("olive", 0, seed, plank=3.2, across=1, extra=mark))
        for x in (-half[0] * 0.8, half[0] * 0.8):
            spot = np.array(at) + rot(yaw=yaw) @ np.array([x, 0, 0])
            box(sc, (0.8, half[1] + 0.35, half[2] + 0.35), tuple(spot), "steel", 0.2, R=rot(yaw=yaw), paint=worn("steel", seed + 5, 0.3, chip="rust", chip_at=0.64))

    crate((14.8, 5.0, 10.6), (0, 5.0, -13.4), 3)
    crate((10.0, 4.4, 7.0), (-3.2, 14.6, -14.0), 5, 6)
    # The open one in front, shells standing in rows.
    def bin_(p):
        return np.maximum(sd_box(p, (14.4, 4.6, 9.6), 0.4), -sd_box(p - [0, 3.0, 0], (13.0, 4.6, 8.2))) * 0.95

    add(sc, bin_, "olive", (0, 4.6, 12.6), paint=grain("olive", 0, 9, plank=3.1, across=1))
    for i in range(7):
        for j in range(3):
            x, z = -10.8 + i * 3.6, 7.6 + j * 4.8
            cyl(sc, 1.35, 2.6, (x, 6.2, z), "brass", 0.2, obj=60 + (i + j) % 2)
            ball(sc, (1.2, 2.4, 1.2), (x, 9.0, z), ("copper", "red", "copper")[j], obj=62 + (i + j) % 2)
    # A belt hung over the crates, a can beside them.
    for i in range(12):
        t = i / 11
        x = 8.8 + 2.4 * t
        y = 11.0 + 7.6 * math.sin((1 - t) * 1.4) - 1.2 if i < 5 else 14.2 - (i - 5) * 1.75
        z = -14.0 + min(i, 5) * 2.4 + max(i - 5, 0) * 0.25
        rod(sc, (x - 1.7, max(y, 1.2), z), (x + 1.7, max(y, 1.2), z), 0.7, "brass", obj=70 + i % 2)
    return sc


@prop("explosive_barrel", 76, 84, frames=2, zoom=0.86, exposure=1.7)
def explosive_barrel(k):
    sc = scene()
    # A pallet to stand on.
    for z in (-15.6, -7.8, 0.0, 7.8, 15.6):
        box(sc, (13.6, 0.7, 3.2), (0, 3.4, z), "oldwood", 0.2, paint=grain("oldwood", 0, int(z) + 30) if not k else _charred(int(z) + 30))
    for x in (-11.4, 0, 11.4):
        box(sc, (1.5, 1.4, 18.6), (x, 1.4, 0), "oldwood", 0.2, paint=grain("oldwood", 2, int(x) + 12, across=0))

    def drum(at, seed, R=None, face=0.0):
        def sdf(p):
            r = np.hypot(p[:, 0], p[:, 2])
            body = sd_cyl(p, 6.6, 9.6, 0.5)
            for y in (-3.3, 3.3):
                body = np.minimum(body, np.maximum(r - 7.1, np.abs(p[:, 1] - y) - 0.5))
            rim = np.maximum(np.abs(r - 6.5) - 0.5, np.abs(p[:, 1] - 9.7) - 0.6)
            return np.minimum(body, rim) * 0.95

        def paint(pl, pw, n):
            m, mult = worn("red", seed, 0.2, 0.6, chip="rust", chip_at=0.63)(pl, pw, n)
            a = np.arctan2(pl[:, 0], pl[:, 2]) - face
            u = a * 6.6
            side = np.abs(n[:, 1]) < 0.6
            sign = np.abs(u) + np.abs(pl[:, 1])
            m[side & (sign < 5.0)] = "hazard"
            flame = (np.abs(u) < 1.7 - 0.5 * np.abs(pl[:, 1] + 0.8)) & (pl[:, 1] > -2.6) & (pl[:, 1] < 2.6)
            m[side & (sign < 4.6) & flame] = "black"
            top = n[:, 1] > 0.6
            m[top & (np.hypot(pl[:, 0] - 2.8, pl[:, 2]) < 1.3)] = "steel"
            return m, mult * np.where(top & (np.hypot(pl[:, 0], pl[:, 2]) > 5.6), 0.8, 1.0)
        add(sc, sdf, "red", at, R=R, paint=paint)

    if not k:
        drum((-6.9, 13.8, -9.6), 3, face=0.2)
        drum((7.0, 13.8, -7.6), 5, face=-0.25)
        drum((0.4, 13.8, 7.2), 8, face=0.05)
        rod(sc, (0.4, 23.6, 7.2), (3.2, 27.0, 9.0), 0.4, "rope")
        ball(sc, 0.9, (3.4, 27.4, 9.2), "lamp")
        return sc, light(sc, "lamp", GLOW_AMBER, lambda x, y, l: 0.9, glow_at=(3.4, 27.4, 9.2), radius=5, color="#ffb040", strength=0.5)

    # Burst open: torn stumps, black inside.
    for i, (x, z, tall) in enumerate(((-6.9, -9.6, 4.6), (7.0, -7.6, 6.4), (0.4, 7.2, 3.4))):
        def stump(p, tall=tall, i=i):
            r = np.hypot(p[:, 0], p[:, 2])
            a = np.arctan2(p[:, 2], p[:, 0])
            top = tall + 1.8 * np.sin(a * 3 + i * 2) + 1.2 * np.sin(a * 7 + i)
            flare = 6.5 + 0.12 * np.maximum(p[:, 1], 0) ** 1.4
            return np.maximum(np.maximum(np.abs(r - flare) - 0.45, p[:, 1] - top), -p[:, 1]) * 0.6

        def burnt(pl, pw, n):
            m, mult = worn("rust", 30, 0.4, 0.7, chip="red", chip_at=0.66)(pl, pw, n)
            m[np.hypot(pl[:, 0], pl[:, 2]) < 6.4] = "black"
            return m, mult
        add(sc, stump, "rust", (x, 4.1, z), paint=burnt)
        cyl(sc, 6.2, 0.3, (x, 4.2, z), "black", 0.1)
    return sc


def _charred(seed):
    return grain("oldwood", 0, seed, extra=lambda pl, n, m, mult: (np.where(fbm(pl * 0.2 + seed, 3, seed=2) > 0.44, "black", m), mult))
