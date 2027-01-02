from defense_common import *  # noqa: F401,F403
from defense_towers import cyl_x


@prop("drone_perch", 80, 88, zoom=1.2, exposure=1.75)
def drone_perch(k):
    """drone_perch.gd relies on its pad being DRONE_HEIGHT px up."""
    sc = scene()
    for i, deg in enumerate((35, 155, 275)):
        a = math.radians(deg)
        d = np.array([math.cos(a), 0.0, math.sin(a)])
        rod(sc, d * 1.6 + [0, 9.0, 0], d * 9.6 + [0, 1.0, 0], 1.0, "olive", obj=90 + i)
        cyl(sc, 1.8, 0.5, tuple(d * 9.6 + [0, 0.5, 0]), "rubber", obj=94 + i)
    cyl(sc, 1.5, 10.0, (0, 13.0, 0), "gunmetal", 0.3)
    cyl(sc, 2.3, 0.8, (0, 9.4, 0), "steel", 0.3)
    box(sc, (3.2, 2.4, 2.2), (5.6, 2.4, 6.6), "olive", 0.4, paint=worn("olive", 5, 0.24, chip="steel", chip_at=0.68))
    box(sc, (1.6, 0.3, 1.0), (5.6, 4.9, 6.6), "lamp2", 0.1)
    rod(sc, (4.0, 4.4, 5.8), (0.8, 12.0, 1.4), 0.4, "rubber")
    rod(sc, (0.8, 12.0, 1.4), (1.2, 22.0, 1.2), 0.4, "rubber")

    def deck(pl, n, m, mult):
        r = np.hypot(pl[:, 0], pl[:, 2])
        up = n[:, 1] > 0.6
        ring = up & (np.abs(r - 6.6) < 0.7)
        letter = up & (np.abs(pl[:, 2]) < 3.6) & ((np.abs(np.abs(pl[:, 0]) - 2.4) < 0.75) | ((np.abs(pl[:, 0]) < 2.4) & (np.abs(pl[:, 2]) < 0.75)))
        m[ring] = "hazard"
        m[letter] = "enamel"
        return m, mult

    cyl(sc, 8.6, 0.9, (0, 23.6, 0), "gunmetal", 0.4, paint=worn("gunmetal", 7, 0.24, chip="steel", chip_at=0.7, extra=deck))
    for i in range(3):
        a = math.radians(90 + i * 120)
        rod(sc, (0, 17.6, 0), (math.cos(a) * 6.6, 22.6, math.sin(a) * 6.6), 0.6, "steel", obj=60 + i)
    lamps = [(math.cos(math.radians(a)) * 8.4, 24.4, math.sin(math.radians(a)) * 8.4) for a in (45, 135, 225, 315)]
    for i, at in enumerate(lamps):
        ball(sc, 0.95, at, "lamp", obj=64 + i)
    rod(sc, (-7.0, 23.4, -4.0), (-7.4, 34.0, -4.2), 0.3, "steel")
    ball(sc, 0.7, (-7.4, 34.2, -4.2), "lamp")
    return sc, together(light(sc, "lamp", GLOW_AMBER, lambda x, y, l: 0.75, glow_at=lamps, radius=4, color="#ffb040", strength=0.35),
                        light(sc, "lamp2", GLOW_GREEN, lambda x, y, l: 0.7))


@prop("drone", 48, 60, frames=16, zoom=1.15, exposure=1.8)
def drone(k):
    sc = scene()
    way, spin = divmod(k, 2)
    R = aim_R(way, 8)
    kw = dict(R=R)
    add(sc, lambda p: sd_ellipsoid(p, (6.2, 3.2, 3.4)) * 0.85, "enamel", **kw, paint=worn("enamel", 3, 0.16, chip="steel", chip_at=0.7, extra=lambda pl, n, m, mult: (
        np.where(np.abs(pl[:, 2]) < 0.7, "teal", m), mult)))
    add(sc, lambda p: sd_box(p - [-2.0, 2.5, 0], (2.0, 0.8, 1.6), 0.3), "gunmetal", **kw)
    for i, (sx, sz) in enumerate(((1, 1), (1, -1), (-1, 1), (-1, -1))):
        hub = np.array([sx * 5.2, 0.4, sz * 6.4])
        rod(sc, R @ np.array([sx * 1.4, 0.4, sz * 1.2]), R @ hub, 0.7, "gunmetal", obj=40 + i)
        cyl(sc, 0.9, 0.8, tuple(R @ hub), "steel", 0.2, obj=44 + i)
        # A guard round each rotor, or at this size they are only scribbles.
        add(sc, lambda p: sd_ring(p, 2.8, 3.4, 0.5, 0.2), "gunmetal", tuple(R @ hub), obj=48 + i)
        turn = rot(yaw=(35 if i % 2 else -20) + spin * 90)
        add(sc, lambda p: sd_box(p, (2.9, 0.2, 0.6), 0.1), "steel", tuple(R @ (hub + [0, 0.9, 0])), R=turn, obj=52 + i)
    add(sc, lambda p: cyl_x(p - [5.6, -1.9, 0], 0.7, 3.0, 0.1), "black", **kw)
    add(sc, lambda p: sd_ellipsoid(p - [5.2, 0.9, 0], (1.1, 1.1, 1.3)), "lamp", **kw)
    for s in (-1, 1):
        add(sc, lambda p, s=s: sd_capsule(p, (-2.8, -3.6, s * 2.2), (2.6, -3.6, s * 2.2), 0.35), "steel", obj=56 + s, **kw)
    return sc, light(sc, "lamp", GLOW_RED, lambda x, y, l: 0.85, glow_at=tuple(R @ np.array([5.8, 0.9, 0])), radius=4, color="#ff4030", strength=0.4)


def _tint(sc, mat, colour):
    def overlay(img, buf, project):
        lit = buf["light"]
        ys, xs = np.nonzero(buf["alpha"] & (buf["mat"] == sc.names.index(mat)))
        for y, x in zip(ys, xs):
            img[y, x, :3] = np.clip(colour(x, y, lit[y, x]), 0, 255)
    return overlay


RAINBOW = np.array([(255, 90, 110), (255, 170, 80), (250, 240, 120), (110, 240, 150), (90, 200, 255), (170, 120, 255), (255, 120, 220)], float)


@prop("prism", 80, 100, frames=4, zoom=1.2, exposure=1.75)
def prism(k):
    sc = scene()
    cyl(sc, 9.2, 1.2, (0, 1.2, 0), "basalt", 0.5, paint=rough("basalt", 5), bump=pits(3, 0.4, 0.8))
    cyl(sc, 7.0, 0.7, (0, 3.0, 0), "gold", 0.3)
    cyl(sc, 2.6, 3.6, (0, 7.0, 0), "basalt", 0.4, paint=rough("basalt", 9))
    add(sc, lambda p: sd_torus(p, 2.9, 0.6), "gold", (0, 10.2, 0))
    for i in range(3):
        a = math.radians(90 + 60 + i * 120)
        d = np.array([math.cos(a), 0, math.sin(a)])
        rod(sc, d * 2.4 + [0, 10.4, 0], d * 7.2 + [0, 15.6, 0], 0.95, "gold", obj=60 + i)
        rod(sc, d * 7.2 + [0, 15.6, 0], d * 7.0 + [0, 22.6, 0], 0.8, "gold", obj=63 + i)
        spike(sc, d * 7.0 + [0, 22.4, 0], d * 4.2 + [0, 27.0, 0], 0.85, "gold", obj=66 + i)

    def crystal(p):
        side = np.max([p[:, 0] * math.cos(a) + p[:, 2] * math.sin(a) for a in (math.pi / 2, math.pi / 2 + 2.0944, math.pi / 2 - 2.0944)], axis=0)
        return np.maximum(side - 2.9, (side * 1.5 + np.abs(p[:, 1]) - 10.8) / 1.8) * 0.9

    add(sc, crystal, "ice", (0, 21.6, 0), R=rot(yaw=22 + k * 6, roll=5))

    def shine(x, y, l):
        band = (x * 0.55 - y * 0.35 + k * 1.75) % 7.0
        i = int(band)
        c = RAINBOW[i] + (RAINBOW[(i + 1) % 7] - RAINBOW[i]) * (band - i)
        white = max(0.0, min((l - 0.62) * 2.2, 0.85))
        clear = np.array((150, 205, 232)) * (0.4 + 0.8 * min(l, 1.0))
        c = clear + (c * (0.45 + 0.75 * min(l, 1.0)) - clear) * (0.75 if band % 7.0 < 5.0 and (x + y) % 11 < 6 else 0.28)
        return c * (1 - white) + 255.0 * white

    def halo(img, buf, project):
        glow(img, *project((0, 21.6, 0)), 15, "#cfe0ff", 0.42 + 0.08 * math.sin(k * math.pi / 2))
    return sc, together(_tint(sc, "ice", shine), halo)


@prop("leech_coil", 76, 92, frames=2, zoom=1.2, exposure=1.75)
def leech_coil(k):
    sc = scene()
    cyl(sc, 8.8, 1.5, (0, 1.5, 0), "enamel", 0.5, paint=worn("enamel", 3, 0.16, 0.7, chip="steel", chip_at=0.7))
    cyl(sc, 5.4, 1.0, (0, 3.8, 0), "gunmetal", 0.3)
    add(sc, lambda p: sd_cyl(p, 3.4, 8.4, 2.2), "lamp", (0, 13.2, 0))

    def winding(p):
        a = np.arctan2(p[:, 2], p[:, 0])
        r = np.hypot(p[:, 0], p[:, 2])
        pitch = 4.2
        along = np.mod(p[:, 1] - pitch * a / (2 * math.pi) + pitch / 2, pitch) - pitch / 2
        return np.maximum(np.hypot(r - 4.1, along) - 0.62, np.abs(p[:, 1]) - 7.6) * 0.6

    add(sc, winding, "copper", (0, 13.2, 0))
    for y in (4.8, 22.0):
        cyl(sc, 4.6, 0.9, (0, y, 0), "gunmetal", 0.4)
    cyl(sc, 2.0, 1.4, (0, 24.0, 0), "chrome", 0.3)
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        d = np.array([math.cos(a), 0, math.sin(a)])
        elbow = d * 8.0 + [0, 23.0, 0]
        rod(sc, d * 1.8 + [0, 24.4, 0], elbow, 0.75, "steel", obj=60 + i)
        ball(sc, 1.05, tuple(elbow), "enamel", obj=64 + i)
        spike(sc, elbow, d * 9.8 + [0, 15.4 + (1.8 if k else 0.0), 0], 0.8, "blade", obj=68 + i)
    ball(sc, 2.4, (0, 27.2, 0), "lamp")
    for x, z in ((-6.4, 4.4), (6.4, 4.4)):
        rod(sc, (x, 3.0, z), (x * 0.5, 8.0, z * 0.62), 0.65, "lacquer")
    return sc, light(sc, "lamp", GLOW_RED, lambda x, y, l: (0.62 if k else 0.36) + 0.36 * min(l, 1.0), glow_at=[(0, 27.2, 0), (0, 13, 4)],
                     radius=14 if k else 9, color="#ff3050", strength=0.55 if k else 0.3)


@prop("arc_fence", 64, 88, frames=2, zoom=1.2, exposure=1.75)
def arc_fence(k):
    sc = scene()
    box(sc, (7.4, 1.4, 7.4), (0, 1.4, 0), "concrete", 0.5, paint=rough("concrete", 4), bump=pits(5, 0.5, 0.8))
    for x in (-5.6, 5.6):
        for z in (-5.6, 5.6):
            cyl(sc, 0.8, 0.5, (x, 3.0, z), "steel", 0.2)
    cyl(sc, 3.0, 1.2, (0, 3.8, 0), "hazard", 0.3, paint=stripes(width=1.7, along=(0, 1), seed=5))
    cyl(sc, 1.5, 9.6, (0, 13.6, 0), "gunmetal", 0.3)
    for i, y in enumerate((8.4, 12.4, 16.4, 20.4)):
        add(sc, lambda p: sd_ellipsoid(p, (3.6 - 0.22 * i, 1.5, 3.6 - 0.22 * i)) * 0.85, "enamel", (0, y, 0), obj=60 + i)
        cyl(sc, 2.2, 0.5, (0, y + 2.0, 0), "copper", 0.2, obj=64 + i)
    for s in (-1, 1):
        rod(sc, (0, 23.4, 0), (s * 3.6, 27.0, 0), 0.6, "copper", obj=70 + s)
        ball(sc, 1.0, (s * 3.6, 27.2, 0), "copper", obj=73 + s)
    ball(sc, 2.1, (0, 25.8, 0), "lamp" if k else "chrome")
    box(sc, (2.8, 2.3, 0.4), (0, 5.2, 7.8), "hazard", 0.2, R=rot(pitch=-10), paint=worn("hazard", 6, 0.14, extra=lambda pl, n, m, mult: (
        np.where(np.abs(pl[:, 0] - 0.45 * np.sign(pl[:, 1]) * (1.6 - np.abs(pl[:, 1])) + 0.0) < 0.42, "black", m), mult)))
    if not k:
        return sc
    return sc, light(sc, "lamp", GLOW_BLUE, lambda x, y, l: 0.92, glow_at=(0, 25.8, 0), radius=15, color="#6ab8ff", strength=0.65)


@prop("wrecking_ball", 80, 96, zoom=1.2)
def wrecking_ball(k):
    """The mast head has to be 30 px up: MAST in wrecking_ball.gd."""
    sc = scene()
    box(sc, (10.0, 1.2, 10.0), (0, 1.2, 0), "concrete", 0.5, paint=rough("concrete", 6), bump=pits(5, 0.5, 0.8))
    cyl(sc, 6.4, 1.2, (0, 3.4, 0), "gunmetal", 0.4, paint=worn("gunmetal", 4, 0.24, chip="rust", chip_at=0.62))

    def lattice(p):
        r = 4.6 - 0.085 * p[:, 1]
        posts = np.hypot(np.abs(p[:, 0]) - r, np.abs(p[:, 2]) - r) - 0.75
        t = np.abs(np.mod(p[:, 1], 7.0) - 3.5) / 3.5
        zig = (2 * t - 1) * r
        a = np.hypot(np.abs(p[:, 2]) - r, (p[:, 0] - zig) * 0.62) - 0.5
        b = np.hypot(np.abs(p[:, 0]) - r, (p[:, 2] - zig) * 0.62) - 0.5
        body = np.minimum(posts, np.minimum(np.maximum(a, np.abs(p[:, 0]) - r), np.maximum(b, np.abs(p[:, 2]) - r)))
        return np.maximum(body, np.maximum(-p[:, 1], p[:, 1] - 24.0)) * 0.6

    add(sc, lattice, "hazard", (0, 4.4, 0), paint=worn("hazard", 7, 0.24, 0.7, chip="rust", chip_at=0.6))
    cyl(sc, 3.8, 1.0, (0, 28.8, 0), "gunmetal", 0.4)
    rod(sc, (-2.4, 31.2, 0), (2.4, 31.2, 0), 2.0, "red", paint=worn("red", 9, 0.24, chip="iron", chip_at=0.62))
    for x in (-3.0, 3.0):
        cyl(sc, 2.7, 0.4, (x, 31.2, 0), "iron", 0.2, R=rot(roll=90), obj=60 + int(x))
    cyl(sc, 1.6, 0.7, (0, 34.0, 0), "gunmetal", 0.3)
    box(sc, (3.0, 3.4, 2.6), (6.6, 5.8, 6.2), "hazard", 0.6, paint=worn("hazard", 12, 0.24, chip="rust", chip_at=0.62, extra=lambda pl, n, m, mult: (
        np.where((pl[:, 1] > 0.2) & (np.abs(n[:, 1]) < 0.6) & (np.maximum(np.abs(pl[:, 0]) - 2.1, np.abs(pl[:, 1] - 1.4) - 1.0) < 0) , "glass", m), mult)))
    return sc


@prop("wrecking_ball_ball", 48, 56, zoom=1.0, exposure=1.7)
def wrecking_ball_ball(k):
    sc = scene()
    add(sc, lambda p: np.linalg.norm(p, axis=-1) - 7.2, "iron", paint=rusty("iron", 5, 0.42, extra=lambda pl, n, m, mult: (
        m, mult * np.where(cells(pl * 0.24 + 3, 7)[0] > 0.8, 0.66, 1.0))), bump=pits(6, 0.9, 0.5))
    cyl(sc, 2.2, 1.0, (0, 7.2, 0), "gunmetal", 0.3)
    add(sc, lambda p: np.maximum(np.abs(np.hypot(p[:, 0], p[:, 1]) - 1.7) - 0.5, np.abs(p[:, 2]) - 0.5), "steel", (0, 9.4, 0))
    return sc


def _stone(sc, at, r, R=None, obj=None):
    def sdf(p):
        n = np.linalg.norm(p, axis=-1)
        d = p / np.maximum(n, 1e-6)[:, None]
        return (n - r * (0.94 + 0.16 * (fbm(d * 1.5 + 4.2, 3, seed=5) - 0.5) * 2)) * 0.8

    def paint(pl, pw, n):
        m, mult = rough("stone", 9)(pl, pl + [0, 40, 0], n)
        m[fbm(pl * 0.22 + 9, 3, seed=8) > 0.58] = "grass"
        ident, edge = cells(pl * 0.13 + 4, seed=3)
        return m, mult * np.where(edge < 0.03, 0.55, 1.0) * (0.86 + 0.28 * ident) * np.where(m == "grass", 0.72, 1.0)
    add(sc, sdf, "stone", at, R=R, paint=paint, bump=pits(6, 1.0, 0.6), obj=obj)


@prop("boulder_chute", 84, 92, frames=2, zoom=0.95)
def boulder_chute(k):
    sc = scene()
    for i, (x, z) in enumerate(((-12.6, -13.0), (12.6, -13.0), (-12.6, 12.6), (12.6, 12.6))):
        log(sc, (x, 0, z), (x * 0.94, 26.0 if z < 0 else 17.0, z), 1.8, seed=i + 3, mat="bark", obj=90 + i)
    for z, y in ((-13.0, 13.0), (12.6, 11.0)):
        log(sc, (-15.4, y, z), (15.4, y + 0.4, z), 1.5, seed=int(z) + 40, mat="wood")
    log(sc, (-14.6, 24.0, -13.0), (14.6, 24.4, -13.0), 1.5, seed=50, mat="wood")
    for i, x in enumerate((-9.0, -4.6, 4.6, 9.0)):
        drop = 5.4 if k and abs(x) < 6 else 0.0
        log(sc, (x, 14.0, -14.4), (x, 12.4 - drop, 13.6), 1.4, seed=60 + i, mat="wood", obj=70 + i)
    for x in (-12.4, 12.4):
        rod(sc, (x, 5.0, -12.6), (x, 12.0, 12.4), 0.8, "wood")
    for i, (x, z) in enumerate(((-12.4, -13.0), (12.4, -13.0), (-12.2, 12.6), (12.2, 12.6))):
        add(sc, lambda p: sd_cyl(p, 2.2, 1.4, 0.3), "rope", (x, 12.6 if z < 0 else 11.4, z), obj=80 + i,
            paint=lambda pl, pw, n: (None, 0.66 + 0.5 * np.abs(np.sin(pl[:, 1] * 3.6))))
    cyl(sc, 1.5, 5.0, (0, 24.6, -11.0), "rope", 0.2, R=rot(roll=90), paint=lambda pl, pw, n: (None, 0.66 + 0.5 * np.abs(np.sin(pl[:, 1] * 3.0))))
    if k:
        rod(sc, (0, 24.0, -9.8), (0.6, 13.0, -7.4), 0.5, "rope")
        for i, (x, z, r) in enumerate(((-3.4, 6.0, 1.5), (4.6, 8.4, 1.1), (0.8, 2.0, 1.3))):
            ball(sc, (r, r * 0.8, r), (x, r * 0.6, z), "stone", obj=84 + i)
    else:
        _stone(sc, (0, 22.4, 1.0), 9.6)
        rod(sc, (-6.4, 24.6, -9.8), (-7.0, 26.0, 7.6), 0.55, "rope")
        rod(sc, (6.4, 24.6, -9.8), (7.0, 26.0, 7.6), 0.55, "rope")
    return sc


@prop("boulder", 56, 68, frames=32, zoom=1.0, exposure=1.7)
def boulder(k):
    sc = scene()
    way, step = divmod(k, 8)
    a = step * 45
    turn = (rot(roll=-a), rot(pitch=a), rot(roll=a), rot(pitch=-a))[way]
    _stone(sc, (0, 10.6, 0), 11.0, R=turn @ rot(yaw=30, roll=12))
    return sc


def _katana(sc, a, b, bow, mat="blade", obj=70, wide=1.05):
    a, b = np.asarray(a, float), np.asarray(b, float)
    mid = (a + b) / 2 + np.asarray(bow, float)
    pts = [(1 - t) ** 2 * a + 2 * t * (1 - t) * mid + t * t * b for t in np.linspace(0, 1, 7)]
    add(sc, lambda p: np.min([sd_capsule(p, p0, p1, wide - 0.09 * i) for i, (p0, p1) in enumerate(zip(pts, pts[1:]))], axis=0), mat, obj=obj)
    back = (a - pts[1]) / np.linalg.norm(a - pts[1])
    ball(sc, 1.6, tuple(a), "gold", obj=obj + 1)
    rod(sc, a, a + back * 6.0, 0.85, "black", obj=obj + 2, paint=lambda pl, pw, n: (np.where(np.mod(pl[:, 0] + pl[:, 1] + pl[:, 2], 1.8) < 0.8, "lacquer", "black"), None))
    return a + back * 3.0


@prop("executioner", 112, 108, frames=4, zoom=1.2, exposure=1.75)
def executioner(k):
    sc = scene()
    box(sc, (8.8, 1.2, 8.8), (0, 1.2, 0), "black", 0.4, paint=worn("black", 3, 0.3, 0.6))
    box(sc, (7.4, 0.7, 7.4), (0, 3.0, 0), "gold", 0.3, paint=worn("gold", 4, 0.2))

    def lames(pl, n, m, mult, row_h=1.9):
        row = np.mod(pl[:, 1], row_h) / row_h
        a = np.arctan2(pl[:, 2], pl[:, 0])
        m[(row > 0.55) & (row < 0.85) & (np.mod(a * 5.0, 1.0) < 0.3)] = "gold"
        return m, mult * (0.62 + 0.55 * row) * np.where(row < 0.14, 0.55, 1.0)

    def skirt(p):
        r = np.hypot(p[:, 0], p[:, 2] * 1.15)
        return np.maximum(r - (6.6 - 0.26 * (p[:, 1] + 5.0)), np.abs(p[:, 1]) - 5.0) * 0.8

    add(sc, skirt, "lacquer", (0, 8.6, 0), paint=worn("lacquer", 5, 0.2, extra=lames))
    add(sc, lambda p: sd_box(p, (4.9, 4.4, 3.5), 1.6), "black", (0, 17.0, 0), paint=worn("black", 6, 0.24, extra=lambda pl, n, m, mult: (
        np.where((np.hypot(pl[:, 0], pl[:, 1] - 0.4) < 1.7) & (pl[:, 2] > 2.0), "gold", np.where(np.abs(np.abs(pl[:, 0]) - 3.4) < 0.5, "lacquer", m)), mult)))
    cyl(sc, 4.6, 0.7, (0, 13.2, 0), "gold", 0.3)
    for s in (-1, 1):
        box(sc, (1.0, 4.6, 3.3), (s * 7.2, 17.6, 0.2), "lacquer", 0.5, R=rot(roll=s * 20), obj=40 + s, paint=worn("lacquer", 8 + s, 0.2, extra=lames))
        ball(sc, (2.1, 1.6, 2.2), (s * 5.6, 20.8, 0), "black", obj=43 + s)
    add(sc, lambda p: np.maximum(sd_ellipsoid(p, (3.9, 4.0, 4.2)) * 0.9, -p[:, 1] - 0.6), "black", (0, 25.2, 0), paint=worn("black", 9, 0.2, extra=lambda pl, n, m, mult: (
        m, mult * np.where(np.mod(np.arctan2(pl[:, 2], pl[:, 0]) * 2.4, 1.0) < 0.16, 0.5, 1.25))))
    add(sc, lambda p: np.maximum(np.maximum(np.abs(np.hypot(p[:, 0], p[:, 2]) - (4.4 - 0.55 * p[:, 1])) - 0.5, np.abs(p[:, 1]) - 1.9), p[:, 2] - 2.0) * 0.7, "lacquer", (0, 23.6, 0),
        paint=worn("lacquer", 11, 0.2, extra=lames))
    add(sc, lambda p: sd_box(p, (2.4, 2.2, 1.8), 0.9), "black", (0, 22.8, 1.6))
    for s in (-1, 1):
        ball(sc, (0.95, 0.6, 0.6), (s * 1.15, 23.5, 3.5), "lamp", obj=50 + s)
        rod(sc, (s * 1.4, 27.2, 3.6), (s * 4.4, 30.4, 3.2), 0.7, "gold", obj=53 + s)
        spike(sc, (s * 4.4, 30.2, 3.2), (s * 4.0, 35.0, 2.6), 0.75, "gold", obj=56 + s)
    ball(sc, 1.2, (0, 27.6, 4.2), "gold")
    guard, tip, bow = (((7.6, 13.0, 5.2), (12.6, 36.0, -2.0), (2.4, 0, -1.0)),
                       ((3.6, 27.6, 5.0), (15.0, 44.0, -8.0), (-1.4, 4.4, 0)),
                       ((-1.0, 18.8, 9.2), (-14.8, 24.6, 17.0), (-1.0, 5.0, 2.0)),
                       ((-1.8, 11.0, 9.6), (-15.4, 3.4, 20.0), (-2.0, 4.4, 1.6)))[k]
    grip = _katana(sc, guard, tip, bow, "lamp2" if k == 2 else "blade", wide=1.25)
    for s in (-1, 1):
        shoulder = np.array([s * 6.0, 18.6, 1.0])
        elbow = (shoulder + grip) / 2 + [s * 2.2, -1.6, 0.6]
        rod(sc, shoulder, elbow, 1.4, "black", obj=60 + s)
        rod(sc, elbow, grip + [0, 0.5 * s, 0], 1.25, "lacquer", obj=63 + s)
        ball(sc, 1.5, tuple(grip + [0, 0.8 * s, 0]), "gold", obj=66 + s)
    eyes = light(sc, "lamp", GLOW_RED, lambda x, y, l: 0.8, glow_at=(0, 23.5, 4.0), radius=5, color="#ff3020", strength=0.5 if k else 0.3)
    if k != 2:
        return sc, eyes
    return sc, together(eyes, light(sc, "lamp2", GLOW_WHITE, lambda x, y, l: 0.7 + 0.3 * min(l, 1.0), glow_at=(-8, 23, 13), radius=11, color="#fff0e0", strength=0.4))


@prop("shadow_double", 80, 76, frames=4, zoom=1.1, exposure=1.75)
def shadow_double(k):
    """Empty: the game draws the ghost on it."""
    sc = scene()
    cyl(sc, 10.6, 1.5, (0, 1.5, 0), "basalt", 0.5, paint=rough("basalt", 5), bump=pits(3, 0.5, 0.8))

    def rune(pl, n, m, mult):
        r = np.hypot(pl[:, 0], pl[:, 2])
        a = np.arctan2(pl[:, 2], pl[:, 0])
        up = n[:, 1] > 0.6
        ring = np.abs(r - 6.6) < 0.45
        petals = np.abs(r - 3.0 - 1.7 * np.abs(np.cos(a * 3))) < 0.4
        m[up & (ring | petals)] = "lamp"
        side = ~up & (np.mod(a * 3.2, 1.0) < 0.35) & (np.abs(pl[:, 1]) < 0.8)
        m[side] = "lamp"
        return m, mult

    cyl(sc, 8.4, 1.3, (0, 4.2, 0), "basalt", 0.4, paint=rough("basalt", 9, extra=rune), bump=pits(4, 0.4, 0.8))
    for i in range(9):
        a = i / 9 * 2 * math.pi + 0.2
        tall = 5.0 + 3.2 * math.sin(k * math.pi / 2 + i * 2.1)
        lean = 1.2 * math.sin(k * math.pi / 2 + i * 1.3)
        at = np.array([math.cos(a) * 9.4, 2.6, math.sin(a) * 9.4])
        spike(sc, at, at + [lean, tall, 0.4], 1.5, "violet", obj=60 + i, paint=lambda pl, pw, n: (None, 0.45 + 0.2 * pl[:, 1]))
    return sc, light(sc, "lamp", GLOW_VIOLET, lambda x, y, l: 0.62 + 0.16 * math.sin(k * math.pi / 2), glow_at=(0, 5.6, 0), radius=15, color="#8a50ff",
                     strength=0.45 + 0.08 * math.sin(k * math.pi / 2))
