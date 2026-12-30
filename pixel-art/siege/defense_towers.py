"""The towers that turn to aim (AIMS frames, frame k aimed at screen angle
k * 360 / AIMS, as scripts/equipment/turret_art.gd reads them) and the ones
that don't."""
from defense_common import *  # noqa: F401,F403

AIMS = sentry.FRAMES
ZOOM = 1.4


def tripod(sc, hub=8.0, foot=10.5, spin=0.0, mat="gunmetal"):
    for i, deg in enumerate(sentry.LEGS):
        a = math.radians(deg + spin)
        d = np.array([math.cos(a), 0.0, math.sin(a)])
        rod(sc, np.array([0, hub, 0]) + d * 1.6, d * foot + [0, 1.0, 0], 0.95, mat, obj=100 + i)
        cyl(sc, 1.7, 0.55, tuple(d * foot + [0, 0.55, 0]), "rubber", obj=110 + i)
        ball(sc, 1.3, tuple(np.array([0, hub, 0]) + d * 2.2), "steel", obj=120 + i)
    cyl(sc, 2.6, 1.1, (0, hub, 0), mat, 0.5, obj=130)


def aimed(name, w, h, head_y, tip, frames=AIMS, zoom=ZOOM, exposure=1.75):
    """draw(sc, R, at) adds the head, facing local +x, its pivot head_y up.
    Prints what the game needs to start shots at the muzzle."""
    def register(draw):
        def one(k):
            sc = scene()
            overlay = draw(sc, aim_R(k, frames), (0.0, head_y, 0.0))
            return (sc, overlay) if overlay else sc
        prop(name, w, h, frames=frames, zoom=zoom, exposure=exposure)(one)
        MUZZLES[name] = (round(head_y * LEAN * zoom, 1), round(tip * zoom, 1))
        return draw
    return register


MUZZLES = {}
cyl_x, ring_x = sentry.cyl_x, sentry.ring_x


@aimed("grenade_launcher", 84, 84, 14.0, 14.4)
def grenade_launcher(sc, R, at):
    tripod(sc)
    cyl(sc, 1.6, 3.2, (0, 10.0, 0), "chrome")
    kw = dict(at=at, R=R)
    add(sc, lambda p: sd_box(p - [-3.4, 0, 0], (3.6, 2.6, 3.0), 1.0), "olive", **kw,
        paint=worn("olive", 3, 0.2, 0.7, chip="steel", chip_at=0.7))
    # The drum, its chambers showing at the front.

    def drum(p):
        q = p - [2.6, 0, 0]
        body = cyl_x(q, 4.6, 2.7, 0.5)
        for i in range(6):
            a = i * math.pi / 3
            body = np.maximum(body, -np.maximum(np.hypot(q[:, 1] - 2.9 * math.cos(a), q[:, 2] - 2.9 * math.sin(a)) - 1.05, 1.6 - q[:, 0]))
            a += math.pi / 6
            body = np.maximum(body, -(np.hypot(q[:, 1] - 5.2 * math.cos(a), q[:, 2] - 5.2 * math.sin(a)) - 0.9))
        return body * 0.9

    add(sc, drum, "gunmetal", **kw, paint=worn("gunmetal", 5, 0.2, 0.8, chip="steel", chip_at=0.7))
    add(sc, lambda p: cyl_x(p - [9.6, 1.6, 0], 2.1, 4.6, 0.3), "gunmetal", **kw)
    add(sc, lambda p: ring_x(p - [13.6, 1.6, 0], 1.4, 2.7, 0.9, 0.3), "orange", **kw)
    add(sc, lambda p: ring_x(p - [7.0, 1.6, 0], 1.6, 2.6, 0.5, 0.2), "steel", **kw)
    add(sc, lambda p: sd_box(p - [0.6, 5.0, 0], (4.2, 0.45, 0.8), 0.2), "steel", **kw)
    add(sc, lambda p: sd_box(p - [-2.0, 6.0, 0], (0.6, 1.2, 1.1), 0.3), "olive", **kw)
    # A crate of grenades hung at its left.
    add(sc, lambda p: sd_box(p - [-3.4, -0.6, -4.8], (2.8, 2.0, 1.7), 0.4), "olive", **kw, paint=worn("olive", 8, 0.24))
    for i in range(3):
        add(sc, lambda p, i=i: sd_ellipsoid(p - [-5.2 + i * 1.9, 1.8, -4.8], (0.85, 1.1, 0.85)), "hazard", obj=60 + i, **kw)


@aimed("scrap_slinger", 84, 88, 13.6, 13.4)
def scrap_slinger(sc, R, at):
    # It stands on an old wheel.
    add(sc, lambda p: sd_ring(p, 4.2, 9.6, 2.0, 1.0), "rubber", (0, 2.0, 0), paint=worn("rubber", 4, 0.3, 1.1),
        bump=lambda p: 0.4 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 26) * (np.hypot(p[:, 0], p[:, 2]) > 7.6))
    cyl(sc, 4.4, 1.5, (0, 2.2, 0), "rust", paint=rusty("iron", 6, 0.7))
    cyl(sc, 1.9, 5.0, (0, 7.6, 0), "iron", paint=rusty("iron", 7, 0.5))
    kw = dict(at=at, R=R)
    add(sc, lambda p: sd_box(p - [-1.4, 0, 0], (4.6, 2.9, 3.4), 0.6), "teal", **kw,
        paint=worn("teal", 9, 0.3, 0.7, chip="rust", chip_at=0.56))
    # Three odd lengths of pipe for barrels, strapped together.
    for i, (y, z, end, r, mat) in enumerate(((1.0, -1.3, 13.4, 1.25, "iron"), (0.9, 1.5, 11.8, 1.4, "copper"), (-1.4, 0.1, 12.6, 1.3, "rust"))):
        add(sc, lambda p, y=y, z=z, end=end, r=r: np.maximum(cyl_x(p - [end / 2 + 1, y, z], r, end / 2 - 1, 0.2),
                                                           -np.maximum(np.hypot(p[:, 1] - y, p[:, 2] - z) - r * 0.6, end - 2.4 - p[:, 0])),
            mat, obj=60 + i, **kw, paint=rusty("iron", 12 + i, 0.5) if mat != "copper" else worn("copper", 13, 0.3))
    for x in (5.4, 9.2):
        add(sc, lambda p, x=x: ring_x(p - [x, 0.2, 0.1], 2.6, 3.4, 0.5, 0.2), "steel", **kw, paint=worn("steel", 15, 0.3, chip="rust", chip_at=0.6))

    # A funnel heaped with nuts, bolts and nails.
    def funnel(p):
        q = p - [-1.6, 3.0, 0]
        r = np.hypot(q[:, 0], q[:, 2])
        rim = 2.0 + np.clip(q[:, 1], 0, 5.4) * 0.62
        return np.maximum(np.abs(r - rim) - 0.4, np.abs(q[:, 1] - 2.7) - 2.7) * 0.8

    add(sc, funnel, "steel", **kw, paint=worn("steel", 17, 0.3, chip="rust", chip_at=0.58))
    add(sc, lambda p: sd_ellipsoid(p - [-1.6, 7.6, 0], (4.4, 1.9, 4.4)) * 0.8, "iron", **kw,
        paint=lambda pl, pw, n: (np.array(["rust", "steel", "brass", "iron"], object)[(cells(pl * 0.8, 5)[0] * 3.99).astype(int)],
                                 np.where(cells(pl * 0.8, 5)[1] < 0.1, 0.5, 1.1)),
        bump=lambda p: 1.2 * cells(p * 0.8, 5)[1])
    # The flywheel that throws it all.
    add(sc, lambda p: sd_ring((p - [-3.0, 0.2, 4.4])[:, [0, 2, 1]], 1.2, 3.6, 0.8, 0.3), "red", **kw,
        paint=worn("red", 19, 0.3, chip="rust", chip_at=0.6))


@aimed("marksman_tower", 132, 124, 21.0, 26.0)
def marksman_tower(sc, R, at):
    # A tall stand of lashed poles, a plank deck under the gun.
    for i, deg in enumerate((45, 135, 225, 315)):
        a = math.radians(deg)
        log(sc, (math.cos(a) * 10.4, 0, math.sin(a) * 11.0), (math.cos(a) * 4.6, 16.6, math.sin(a) * 5.0), 1.0, seed=i + 3, mat="wood", obj=90 + i)
    for y, s in ((5.6, 8.4), (11.0, 6.5)):
        for a, b in (((-s, y, s), (s, y + 0.6, s)), ((s, y, -s), (s, y + 0.6, s)), ((-s, y, -s), (-s, y + 0.6, s))):
            rod(sc, np.array(a) * [0.74, 1, 0.78], np.array(b) * [0.74, 1, 0.78], 0.6, "wood", paint=grain("wood", 0, int(y)))
    box(sc, (6.6, 0.7, 7.4), (0, 16.8, 0), "oldwood", 0.2, paint=grain("oldwood", 0, 8, plank=2.6, across=2))
    cyl(sc, 1.3, 1.6, (0, 18.6, 0), "gunmetal")
    kw = dict(at=at, R=R)
    # Stock, receiver, long barrel, scope.
    add(sc, lambda p: sd_box(p - [-7.6, -0.6 - 0.0, 0], (3.6, 1.7, 0.9), 0.6), "wood", **kw, paint=grain("wood", 0, 5))
    add(sc, lambda p: sd_box(p - [-0.6, 0, 0], (4.6, 1.3, 1.1), 0.4), "gunmetal", **kw)
    add(sc, lambda p: sd_box(p - [4.6, -0.7, 0], (4.0, 0.9, 1.0), 0.4), "wood", **kw, paint=grain("wood", 0, 6))
    add(sc, lambda p: cyl_x(p - [13.6, 0.4, 0], 0.72, 10.4, 0.2), "black", **kw)
    add(sc, lambda p: cyl_x(p - [24.4, 0.4, 0], 1.15, 1.7, 0.3), "gunmetal", **kw)
    add(sc, lambda p: cyl_x(p - [-0.2, 3.0, 0], 1.05, 3.4, 0.3), "black", **kw)
    add(sc, lambda p: cyl_x(p - [4.0, 3.0, 0], 1.5, 1.0, 0.3), "gunmetal", **kw)
    add(sc, lambda p: cyl_x(p - [5.05, 3.0, 0], 1.1, 0.16, 0.05), "lamp", **kw)
    for x in (-2.0, 2.0):
        add(sc, lambda p, x=x: sd_box(p - [x, 1.8, 0], (0.5, 0.8, 0.6), 0.2), "steel", **kw)
    add(sc, lambda p: sd_capsule(p - [-2.6, 0.4, 1.4], (0, 0, 0), (-1.0, -0.6, 1.4), 0.45), "chrome", **kw)
    # Camouflage netting rolled over the receiver.
    add(sc, lambda p: np.maximum(sd_ellipsoid(p - [-4.4, 1.2, 0], (3.0, 2.3, 2.2)), -(p[:, 1] - 0.4)) * 0.8, "olive", **kw,
        paint=worn("olive", 9, 0.7, 1.2, extra=lambda pl, n, m, mult: (np.where(fbm(pl * 0.8, 2, seed=4) > 0.55, "bark", m), mult)),
        bump=pits(5, 1.6, 1.8))
    lens = np.array(at) + R @ np.array([5.2, 3.0, 0])
    return light(sc, "lamp", GLOW_RED, lambda x, y, l: 0.75, glow_at=tuple(lens), radius=3.5, color="#ff4030", strength=0.3)


@aimed("scattergun", 84, 84, 13.4, 12.6)
def scattergun(sc, R, at):
    tripod(sc, foot=11.0)
    cyl(sc, 1.9, 3.0, (0, 9.6, 0), "chrome")
    kw = dict(at=at, R=R)

    def body(pl, n, m, mult):
        k = np.mod((pl[:, 0] + pl[:, 2] * 0.6) / 3.4, 1.0) < 0.5
        m[(pl[:, 0] < -3.4) & k & (m == "orange")] = "black"
        return m, mult

    add(sc, lambda p: sd_box(p - [-2.4, 0.2, 0], (4.2, 3.0, 4.2), 1.1), "orange", **kw,
        paint=worn("orange", 6, 0.2, 0.7, chip="gunmetal", chip_at=0.66, extra=body))
    # Four fat barrels, two over two, flared at the ends.
    for i, (y, z) in enumerate(((1.7, -1.8), (1.7, 1.8), (-1.6, -1.8), (-1.6, 1.8))):
        def barrel(p, y=y, z=z):
            q = p - [6.8, y, z]
            r = np.hypot(q[:, 1], q[:, 2])
            flare = 1.5 + 0.35 * np.clip((q[:, 0] - 3.4) / 2.0, 0, 1)
            return np.maximum(np.maximum(r - flare, np.abs(q[:, 0]) - 5.6), -np.maximum(r - flare * 0.62, 2.0 - q[:, 0])) * 0.9
        add(sc, barrel, "gunmetal", obj=60 + i, **kw)
    add(sc, lambda p: sd_box(p - [5.0, 0, 0], (0.9, 3.7, 3.9), 0.5), "steel", **kw)
    # Shells racked along both sides.
    for side in (-1, 1):
        for i in range(4):
            add(sc, lambda p, i=i, s=side: sd_cyl(p - [-5.4 + i * 1.9, 0.4, s * 4.9], 0.8, 1.7, 0.2), "red", obj=70 + i + side * 5, **kw,
                paint=lambda pl, pw, n: (np.where(pl[:, 1] < -0.6, "brass", "red"), None))
    add(sc, lambda p: sd_box(p - [-2.0, 3.9, 0], (2.4, 0.7, 1.4), 0.4), "gunmetal", **kw)


@aimed("dart_turret", 84, 88, 14.6, 15.0)
def dart_turret(sc, R, at):
    tripod(sc, mat="enamel")
    cyl(sc, 1.5, 3.4, (0, 10.6, 0), "chrome")
    kw = dict(at=at, R=R)

    def cross(pl, n, m, mult):
        q = pl - [-1.0, 0, 0]
        face = (np.abs(n[:, 1]) < 0.7) & (np.abs(pl[:, 2]) > 2.4)
        plus = ((np.abs(q[:, 0]) < 0.75) & (np.abs(q[:, 1]) < 2.0)) | ((np.abs(q[:, 1]) < 0.75) & (np.abs(q[:, 0]) < 2.0))
        top = (n[:, 1] > 0.6) & (((np.abs(q[:, 0]) < 0.75) & (np.abs(pl[:, 2]) < 2.0)) | ((np.abs(pl[:, 2]) < 0.75) & (np.abs(q[:, 0]) < 2.0)))
        m[(face & plus) | top] = "red"
        return m, mult

    add(sc, lambda p: sd_box(p - [-1.0, 0, 0], (4.4, 2.7, 3.0), 1.3), "enamel", **kw, paint=worn("enamel", 4, 0.12, 0.7, extra=cross))
    # The blowpipe and its collars.
    add(sc, lambda p: cyl_x(p - [8.6, 0.1, 0], 0.85, 6.0, 0.2), "chrome", **kw)
    add(sc, lambda p: ring_x(p - [14.4, 0.1, 0], 0.5, 1.35, 0.6, 0.2), "steel", **kw)
    add(sc, lambda p: cyl_x(p - [4.0, 0.1, 0], 1.8, 1.0, 0.4), "steel", **kw)
    # Vials of the stuff standing in the back.
    for i, z in enumerate((-2.2, 0.0, 2.2)):
        add(sc, lambda p, z=z: sd_cyl(p - [-4.4, 3.6, z], 1.0, 2.4, 0.5), "lamp2", obj=60 + i, **kw)
        add(sc, lambda p, z=z: sd_cyl(p - [-4.4, 6.4, z], 1.1, 0.5, 0.2), "chrome", obj=64 + i, **kw)
    add(sc, lambda p: sd_capsule(p, (-3.4, 5.4, 0), (2.4, 2.6, 0), 0.4), "rubber", **kw)
    vials = np.array(at) + R @ np.array([-4.4, 3.8, 0])
    return light(sc, "lamp2", GLOW_TOXIC, lambda x, y, l: 0.35 + 0.5 * min(l, 1.0), glow_at=tuple(vials), radius=7, color="#a8ff30", strength=0.4)


@aimed("minigun_nest", 96, 92, 13.0, 18.6, zoom=1.2)
def minigun_nest(sc, R, at):
    # Sandbags all round, the gun on a post in the middle.
    n = 0
    for y, r, count, off in ((2.0, 10.4, 9, 0.0), (5.4, 9.9, 8, 0.4)):
        for i in range(count):
            a = (i + off) / count * 2 * math.pi
            n += 1
            bag(sc, (math.cos(a) * r * 1.0, y, math.sin(a) * r), (3.6, 1.8, 2.2), -math.degrees(a) + 90, seed=n, tint=0.88 + 0.2 * ((n * 31) % 7) / 6, obj=200 + n)
    cyl(sc, 7.6, 0.8, (0, 0.8, 0), "wood", paint=grain("wood", 0, 3, plank=2.4))
    cyl(sc, 2.0, 5.4, (0, 5.4, 0), "gunmetal")
    kw = dict(at=at, R=R)
    add(sc, lambda p: sd_box(p - [-3.0, 0, 0], (4.4, 2.6, 2.8), 0.9), "gunmetal", **kw, paint=worn("gunmetal", 4, 0.2, 0.7, chip="steel", chip_at=0.7))
    add(sc, lambda p: cyl_x(p - [2.4, 0, 0], 3.1, 1.7, 0.5), "steel", **kw)

    def barrels(p):
        d = np.full(len(p), 1e9)
        for i in range(6):
            a = i * math.pi / 3 + 0.26
            d = np.minimum(d, sd_capsule(p, (3.0, 1.75 * math.cos(a), 1.75 * math.sin(a)), (17.8, 1.75 * math.cos(a), 1.75 * math.sin(a)), 0.72))
        return d

    add(sc, barrels, "black", **kw)
    for x, out in ((9.4, 2.9), (17.0, 3.0)):
        add(sc, lambda p, x=x, out=out: ring_x(p - [x, 0, 0], 1.0, out, 0.65, 0.2), "chrome", **kw)
    # Its ammunition: a big can and a fat belt.
    add(sc, lambda p: sd_box(p - [-3.4, 1.0, -5.6], (3.2, 3.4, 2.1), 0.5), "olive", **kw, paint=worn("olive", 9, 0.24, 0.7, chip="steel", chip_at=0.7))
    for i in range(6):
        t = i / 5.0
        add(sc, lambda p, t=t: sd_capsule(p - [-1.4 + 1.2 * t, 4.4 + 0.8 * math.sin(t * math.pi) - 1.9 * t, -4.8 + 3.0 * t], (-1.0, 0, 0), (1.0, 0, 0), 0.6),
            "brass", obj=70 + i, **kw)
    # Spade grips and a shield plate.
    add(sc, lambda p: np.maximum(sd_box(p - [0.6, 2.2, 0], (0.5, 4.0, 5.2), 0.4), -(np.hypot(p[:, 1], p[:, 2]) - 3.2)), "olive", **kw,
        paint=worn("olive", 12, 0.2, 0.7, chip="steel", chip_at=0.68))


@aimed("spotter_post", 92, 96, 17.0, 6.0)
def spotter_post(sc, R, at):
    tripod(sc, hub=9.0, foot=10.0, mat="olive")
    cyl(sc, 1.4, 5.6, (0, 11.4, 0), "steel")
    box(sc, (3.4, 1.9, 2.4), (5.4, 2.0, 8.0), "olive", 0.4, paint=worn("olive", 6, 0.3))
    rod(sc, (7.8, 3.6, 7.6), (8.6, 15.0, 7.2), 0.32, "black")
    kw = dict(at=at, R=R)
    add(sc, lambda p: sd_box(p - [-1.0, 0, 0], (2.6, 1.5, 3.6), 0.6), "olive", **kw, paint=worn("olive", 3, 0.2, chip="steel", chip_at=0.68))
    for i, z in enumerate((-2.2, 2.2)):
        add(sc, lambda p, z=z: cyl_x(p - [2.2, 0.4, z], 1.55, 3.6, 0.3), "gunmetal", obj=60 + i, **kw)
        add(sc, lambda p, z=z: cyl_x(p - [5.4, 0.4, z], 2.0, 1.0, 0.3), "olive", obj=62 + i, **kw)
        add(sc, lambda p, z=z: cyl_x(p - [6.35, 0.4, z], 1.55, 0.2, 0.05), "lamp", obj=64 + i, **kw)
        add(sc, lambda p, z=z: cyl_x(p - [-4.4, 0.4, z], 1.1, 1.3, 0.3), "rubber", obj=66 + i, **kw)
    # A dish on top that listens where it looks.

    def dish(p):
        q = p - [0.4, 5.0, 0]
        r = np.hypot(q[:, 1], q[:, 2])
        return np.maximum(np.abs(q[:, 0] - 0.10 * r * r) - 0.4, r - 3.9) * 0.6

    add(sc, dish, "enamel", **kw, paint=worn("enamel", 8, 0.2))
    add(sc, lambda p: sd_capsule(p, (0.4, 5.0, 0), (3.2, 5.0, 0), 0.35), "steel", **kw)
    add(sc, lambda p: sd_ellipsoid(p - [3.4, 5.0, 0], (0.7, 0.7, 0.7)), "lamp", **kw)
    eyes = [tuple(np.array(at) + R @ np.array([6.6, 0.4, z])) for z in (-2.2, 2.2)]
    return light(sc, "lamp", GLOW_RED, lambda x, y, l: 0.6 + 0.3 * min(l, 1.0), glow_at=eyes, radius=5, color="#ff3a2a", strength=0.3)


@aimed("mortar", 80, 80, 9.0, 11.0, frames=16)
def mortar(sc, R, at):
    n = 0
    for i in range(10):
        a = i / 10 * 2 * math.pi
        n += 1
        bag(sc, (math.cos(a) * 9.8, 1.9, math.sin(a) * 9.8), (3.5, 1.9, 2.2), -math.degrees(a) + 90, seed=n, tint=0.86 + 0.24 * ((n * 31) % 7) / 6, obj=200 + n)
    cyl(sc, 7.0, 0.8, (0, 0.8, 0), "gunmetal", paint=worn("gunmetal", 3, 0.3, chip="rust", chip_at=0.6))
    base = np.array([at[0], 0.0, at[2]])
    # The tube leans the way it fires.
    up = R @ np.array([math.cos(math.radians(62)), math.sin(math.radians(62)), 0.0])
    foot = base + [0, 1.6, 0] - R @ np.array([3.0, 0, 0])
    side = np.cross(up, [0.0, 1.0, 0.0])
    side /= np.linalg.norm(side)
    T = np.stack([side, up, np.cross(side, up)], -1)

    def tube(p):
        r = np.hypot(p[:, 0], p[:, 2])
        return np.maximum(np.maximum(r - 3.0, np.abs(p[:, 1] - 8.0) - 8.0), -np.maximum(r - 2.2, 8.0 - p[:, 1])) * 0.95

    add(sc, tube, "olive", tuple(foot), R=T, paint=worn("olive", 5, 0.22, 0.7, chip="steel", chip_at=0.68,
                                                       extra=lambda pl, n_, m, mult: (np.where(np.hypot(pl[:, 0], pl[:, 2]) < 2.4, "black", m),
                                                                                      mult * np.where(np.hypot(pl[:, 0], pl[:, 2]) < 2.4, 0.4, 1.0))))
    for y in (6.0, 15.2):
        add(sc, lambda p, y=y: sd_ring(p - [0, y, 0], 2.4, 3.6, 0.7, 0.3), "gunmetal", tuple(foot), R=T)
    ball(sc, 2.6, tuple(foot), "steel")
    for z in (-1, 1):
        rod(sc, foot + up * 9.0, base + R @ np.array([6.0, 1.0, z * 4.4]), 0.75, "steel", obj=60 + z)
    # A few shells stacked ready behind it.
    for i, (x, z) in enumerate(((-6.2, 2.0), (-6.4, -0.6), (-5.2, -2.9))):
        spot = base + R @ np.array([x, 0, z])
        cyl(sc, 1.0, 2.0, tuple(spot + [0, 3.4, 0]), "olive", obj=70 + i)
        ball(sc, (1.0, 1.6, 1.0), tuple(spot + [0, 5.4, 0]), "hazard", obj=74 + i)


def _flying(k, frames):
    """Local +x along screen angle k * 360 / frames, in the picture's plane."""
    a = 2 * math.pi * k / frames
    x = math.cos(a) * RIGHT - math.sin(a) * UP
    side = np.cross(x, pixr.VIEW)
    return np.stack([x, pixr.VIEW, side], -1)


@prop("mortar_round", 40, 44, frames=16, zoom=1.0, exposure=1.8)
def mortar_round(k):
    sc = scene()
    kw = dict(R=_flying(k, 16))
    add(sc, lambda p: np.maximum(sd_ellipsoid(p, (5.6, 2.7, 2.7)) * 0.9, -p[:, 0] - 3.4), "olive", **kw,
        paint=lambda pl, pw, n: (np.where(np.abs(pl[:, 0] - 1.6) < 0.7, "hazard", "olive"), None))
    add(sc, lambda p: cyl_x(p - [5.2, 0, 0], 0.9, 1.0, 0.3), "brass", **kw)
    add(sc, lambda p: cyl_x(p - [-4.6, 0, 0], 1.1, 1.8, 0.2), "gunmetal", **kw)
    for i in range(4):
        fin = rot(pitch=45 + i * 90)
        add(sc, lambda p, fin=fin: sd_box((p - [-5.4, 0, 0]) @ fin - [0, 1.7, 0], (1.3, 1.5, 0.3), 0.1), "steel", obj=40 + i, **kw)
    return sc


@prop("grenade_round", 40, 44, frames=16, zoom=1.0, exposure=1.8)
def grenade_round(k):
    sc = scene()
    kw = dict(R=_flying(k, 16))
    add(sc, lambda p: sd_ellipsoid(p - [0.8, 0, 0], (2.7, 2.0, 2.0)) * 0.9, "hazard", **kw)
    add(sc, lambda p: cyl_x(p - [-1.4, 0, 0], 2.0, 1.5, 0.4), "olive", **kw)
    return sc


# --- towers that don't turn -----------------------------------------------------------

@prop("orb_spire", 100, 96, zoom=1.2, exposure=1.75)
def orb_spire(k):
    sc = scene()
    cyl(sc, 9.4, 1.2, (0, 1.2, 0), "stone", 0.5, paint=rough("stone", 4))
    cyl(sc, 7.0, 1.2, (0, 3.4, 0), "stone", 0.5, paint=rough("stone", 5))

    def shaft(p):
        t = np.clip((p[:, 1] + 11) / 22, 0, 1)
        a = p[:, 1] * 0.16
        x = p[:, 0] * np.cos(a) - p[:, 2] * np.sin(a)
        z = p[:, 0] * np.sin(a) + p[:, 2] * np.cos(a)
        r = 5.6 - 2.5 * t
        d = np.maximum(np.abs(x), np.abs(z)) - r
        d = np.maximum(d, (np.abs(x) + np.abs(z)) * 0.7071 - r * 1.12)
        return np.maximum(d, np.abs(p[:, 1]) - 11) * 0.6

    def carved(pl, n, m, mult):
        a = np.arctan2(pl[:, 2], pl[:, 0]) - pl[:, 1] * 0.16
        line = np.abs(np.mod(a / (math.pi / 2) + 0.5, 1.0) - 0.5) < 0.07
        m[line & (np.mod(pl[:, 1], 3.4) < 2.2)] = "lamp"
        return m, mult

    add(sc, shaft, "stone", (0, 15.0, 0), paint=rough("stone", 6, extra=carved), bump=pits(7, 0.4, 0.8))
    cyl(sc, 4.2, 0.9, (0, 26.0, 0), "gold")
    # Four claws round where the orb floats.
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        d = np.array([math.cos(a), 0, math.sin(a)])
        rod(sc, d * 3.2 + [0, 26.4, 0], d * 6.8 + [0, 30.0, 0], 1.05, "gold", obj=60 + i)
        spike(sc, d * 6.8 + [0, 29.8, 0], d * 4.8 + [0, 36.6, 0], 1.1, "gold", obj=64 + i)
    for i in range(4):
        a = i * math.pi / 2
        spike(sc, (math.cos(a) * 7.8, 2.2, math.sin(a) * 7.8), (math.cos(a) * 8.6, 7.2, math.sin(a) * 8.6), 1.3, "violet", obj=68 + i)
    return sc, light(sc, "lamp", GLOW_VIOLET, lambda x, y, l: 0.8, glow_at=(0, 31.5, 0), radius=12, color="#a060ff", strength=0.45)


@prop("storm_obelisk", 72, 100, frames=2, zoom=1.2, exposure=1.75)
def storm_obelisk(k):
    sc = scene()
    for y, r in ((1.2, 8.6), (3.4, 6.6)):
        box(sc, (r, 1.2, r), (0, y, 0), "basalt", 0.4, paint=rough("basalt", int(r)), bump=pits(3, 0.5, 0.7))

    def stone(p):
        t = np.clip((p[:, 1] + 13) / 26, 0, 1)
        r = 5.9 - 2.1 * t
        body = np.maximum(np.maximum(np.abs(p[:, 0]), np.abs(p[:, 2])) - r, np.abs(p[:, 1]) - 13)
        return body * 0.95

    def runes(pl, n, m, mult):
        u = np.where(np.abs(n[:, 2]) > np.abs(n[:, 0]), pl[:, 0], pl[:, 2])
        row = np.floor((pl[:, 1] + 13) / 4.6)
        y = np.mod(pl[:, 1] + 13, 4.6) - 2.3
        kind = np.mod(row, 3)
        zig = np.abs(u - (np.abs(np.mod(y + 1.2, 2.4) - 1.2) - 0.6) * 1.8) < 0.42
        bar = (np.abs(np.abs(u) - 1.3) < 0.36) | (np.abs(y) < 0.36)
        ring = np.abs(np.hypot(u, y) - 1.5) < 0.45
        mark = np.where(kind == 0, zig, np.where(kind == 1, ring, bar & (np.abs(u) < 1.7)))
        m[mark & (np.abs(y) < 1.8) & (np.abs(n[:, 1]) < 0.6)] = "lamp"
        return m, mult

    add(sc, stone, "basalt", (0, 17.4, 0), paint=rough("basalt", 11, extra=runes), bump=pits(12, 0.4, 0.8))
    # A copper cap, and the rod the lightning loves.
    add(sc, lambda p: np.maximum(np.maximum(np.abs(p[:, 0]), np.abs(p[:, 2])) + p[:, 1] * 0.62 - 4.0, -p[:, 1]) * 0.8, "copper", (0, 30.4, 0),
        paint=worn("copper", 5, 0.3, chip="teal", chip_at=0.6))
    rod(sc, (0, 34.0, 0), (0, 41.0, 0), 0.6, "chrome")
    ball(sc, 1.5, (0, 41.6, 0), "lamp" if k else "chrome")
    for i, a in enumerate((0.7, 2.4, 3.9, 5.5)):
        rod(sc, (math.cos(a) * 7.6, 3.6, math.sin(a) * 7.6), (math.cos(a) * 8.0, 8.4, math.sin(a) * 8.0), 0.8, "copper", obj=60 + i)
        ball(sc, 1.2, (math.cos(a) * 8.0, 9.0, math.sin(a) * 8.0), "lamp", obj=64 + i)
    glows = [(0, 41.6, 0), (0, 18, 4)] if k else [(0, 18, 4)]
    return sc, light(sc, "lamp", GLOW_BLUE, lambda x, y, l: 0.95 if k else 0.62, glow_at=glows, radius=17 if k else 10, color="#5ab0ff",
                     strength=0.6 if k else 0.3)


@prop("pounder", 84, 96, frames=4, zoom=1.2)
def pounder(k):
    y = (24.0, 15.0, 6.6, 15.0)[k]
    sc = scene()
    cyl(sc, 12.0, 1.4, (0, 1.4, 0), "iron", 0.5, paint=rusty("iron", 4, 0.3, extra=lambda pl, n, m, mult: (
        m, mult * np.where(np.abs(np.hypot(pl[:, 0], pl[:, 2]) - 9.0) < 0.35, 0.5, 1.0))))
    cyl(sc, 6.4, 1.0, (0, 3.2, 0), "steel", 0.4, paint=worn("steel", 5, 0.3, chip="iron", chip_at=0.6))
    for x in (-9.0, 9.0):
        cyl(sc, 1.9, 15.0, (x, 16.4, 0), "steel", 0.3, paint=worn("steel", 6, 0.2, extra=lambda pl, n, m, mult: (
            m, mult * np.where(np.abs(np.mod(pl[:, 1], 5.0) - 2.5) < 0.3, 0.65, 1.0))))
        cyl(sc, 2.7, 1.6, (x, 3.6, 0), "gunmetal", 0.4)
    box(sc, (12.0, 2.3, 3.4), (0, 32.4, 0), "red", 0.8, paint=worn("red", 7, 0.2, 0.7, chip="iron", chip_at=0.66))
    cyl(sc, 3.0, 2.6, (0, 36.4, 0), "gunmetal", 0.6)
    cyl(sc, 1.2, 1.0, (0, 39.6, 0), "brass", 0.3)
    rod(sc, (0, y + 3, 0), (0, 32.0, 0), 1.5, "chrome")
    # The hammer rides the two columns.
    box(sc, (6.6, 4.4, 5.6), (0, y + 3.6, 0), "gunmetal", 1.0, paint=worn("gunmetal", 8, 0.24, 0.7, chip="steel", chip_at=0.68, extra=_band))
    for x in (-9.0, 9.0):
        cyl(sc, 2.7, 1.9, (x, y + 4.4, 0), "gunmetal", 0.4)
    return sc


def _band(pl, n, m, mult):
    low = pl[:, 1] < -1.4
    m[low] = "hazard"
    m[low & (np.mod((pl[:, 0] + pl[:, 2] + pl[:, 1]) / 4.4, 1.0) < 0.5)] = "black"
    return m, mult


@prop("blade_spinner", 96, 84, frames=8, zoom=1.2)
def blade_spinner(k):
    sc = scene()
    cyl(sc, 8.8, 1.4, (0, 1.4, 0), "stone", 0.5, paint=rough("stone", 4))
    cyl(sc, 5.0, 0.9, (0, 3.4, 0), "gold", 0.3)
    cyl(sc, 2.2, 7.0, (0, 9.8, 0), "lacquer", 0.4, paint=worn("lacquer", 5, 0.2, extra=lambda pl, n, m, mult: (
        np.where(np.mod(pl[:, 1], 4.6) < 0.8, "gold", m), mult)))
    turn = k / 8 * 90
    for level, (y, off) in enumerate(((11.0, 0.0), (16.4, 45.0))):
        R0 = rot(yaw=(turn if level == 0 else -2 * turn) + off)
        cyl(sc, 3.8, 1.3, (0, y, 0), "black", 0.4)
        for i in range(4 if level == 0 else 2):
            R = R0 @ rot(yaw=i * (90 if level == 0 else 180))

            def blade(p, long=19.0 if level == 0 else 14.5, bend=1 if level == 0 else -1):
                t = np.clip(p[:, 0] / long, 0, 1)
                z = p[:, 2] - bend * 4.2 * t * t
                wide = 1.9 * np.sqrt(np.clip(1.02 - t, 0, 1)) + 0.12
                d = np.maximum(np.abs(z) - wide, np.abs(p[:, 0] - long / 2) - long / 2)
                return np.maximum(d, np.abs(p[:, 1]) - 0.42) * 0.7

            def edge(pl, pw, n, bend=1 if level == 0 else -1, long=19.0 if level == 0 else 14.5):
                t = np.clip(pl[:, 0] / long, 0, 1)
                z = (pl[:, 2] - bend * 4.2 * t * t) * bend
                return None, np.where(z > 0.5, 1.25, 0.82) * (0.92 + 0.16 * noise(pl * 0.8, 3))
            add(sc, blade, "blade", (0, y, 0), R=R, paint=edge, obj=60 + level * 5 + i)
    ball(sc, (2.6, 2.2, 2.6), (0, 18.6, 0), "gold")
    spike(sc, (0, 19.6, 0), (0, 24.6, 0), 1.1, "gold")
    return sc


@prop("wind_tower", 108, 104, frames=8, zoom=1.2)
def wind_tower(k):
    sc = scene()
    cyl(sc, 9.2, 1.4, (0, 1.4, 0), "stone", 0.5, paint=rough("stone", 24))
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        log(sc, (math.cos(a) * 7.6, 2.0, math.sin(a) * 7.6), (math.cos(a) * 4.0, 17.4, math.sin(a) * 4.0), 1.15, seed=i + 5, mat="lacquer", ends="lacquer", obj=60 + i)
    for y, s in ((7.6, 6.3), (13.0, 5.0)):
        for a, b in (((-s, y, s), (s, y, s)), ((s, y, -s), (s, y, s)), ((-s, y, -s), (-s, y, s))):
            rod(sc, np.array(a) * [0.82, 1, 0.82], np.array(b) * [0.82, 1, 0.82], 0.62, "wood")

    # A small tiled roof under the rotor.
    def roof(p):
        r = np.maximum(np.abs(p[:, 0]), np.abs(p[:, 2]))
        curve = 4.8 * np.exp(-r / 4.2) - 0.35 + 0.05 * np.maximum(r - 6, 0) ** 2
        return np.maximum(np.abs(p[:, 1] - curve) - 0.55, r - 9.2) * 0.55

    def tiles(pl, pw, n):
        u = np.where(np.abs(pl[:, 0]) > np.abs(pl[:, 2]), pl[:, 2], pl[:, 0])
        r = np.maximum(np.abs(pl[:, 0]), np.abs(pl[:, 2]))
        m = np.where(r > 8.5, "gold", "teal").astype(object)
        return m, (0.72 + 0.5 * np.abs(np.sin(u * 1.5))) * np.where(np.mod(r, 2.4) < 0.4, 0.6, 1.0)

    add(sc, roof, "teal", (0, 18.6, 0), paint=tiles)
    cyl(sc, 0.9, 8.4, (0, 30.0, 0), "chrome", 0.2)
    # Four sails scooping the wind round the mast.
    R0 = rot(yaw=k / 8 * 90)
    for i in range(4):
        def sail(p):
            # A curved sheet standing on edge, twisted a little as it rises.
            a = p[:, 1] * 0.05
            x = p[:, 0] * np.cos(a) - p[:, 2] * np.sin(a)
            z = p[:, 0] * np.sin(a) + p[:, 2] * np.cos(a)
            reach = 9.4 - 0.05 * p[:, 1] ** 2
            d = np.abs(z - 0.055 * (x - 1.0) ** 2) - 0.4
            return np.maximum(np.maximum(d, np.maximum(1.0 - x, x - reach)), np.abs(p[:, 1]) - 6.4) * 0.6

        def cloth(pl, pw, n):
            rib = (np.abs(np.mod(pl[:, 1] + 6.4, 4.2) - 2.1) > 1.8)
            edge = np.abs(pl[:, 1]) > 5.8
            return np.where(edge, "gold", "enamel").astype(object), np.where(rib, 0.66, 1.0) * (0.9 + 0.2 * fbm(pl * 0.5, 2, seed=5))
        add(sc, sail, "enamel", (0, 31.0, 0), R=R0 @ rot(yaw=i * 90), paint=cloth, obj=70 + i)
    ball(sc, 1.7, (0, 39.0, 0), "gold")
    return sc


@prop("dog_kennel", 84, 80, zoom=1.0)
def dog_kennel(k):
    sc = scene()

    def hut(p):
        walls = sd_box(p - [0, 7.0, 0], (10.4, 7.0, 13.0), 0.5)
        door = np.maximum(np.maximum(np.abs(p[:, 0]) - 4.8, np.where(p[:, 1] > 6.6, np.hypot(p[:, 0], p[:, 1] - 6.6) - 4.8, -1.0)), 4.0 - p[:, 2])
        return np.maximum(walls, -door) * 0.9

    def sheets(pl, n, m, mult):
        inside = (pl[:, 2] < 12.3) & (np.abs(pl[:, 0]) < 9.4) & (n[:, 1] < 0.7) & (pl[:, 1] < 12)
        return m, mult * np.where(inside & (np.abs(pl[:, 0]) < 5.2), 0.16, 1.0)

    add(sc, hut, "teal", paint=worn("teal", 5, 0.3, 0.6, chip="rust", chip_at=0.58, extra=sheets), bump=lambda p: 0.4 * np.sin(p[:, 0] * 2.0))
    for side in (-1, 1):
        box(sc, (7.6, 0.6, 15.0), (side * 6.2, 16.6, 0.6), "iron", 0.3, R=rot(roll=-side * 30), paint=rusty("iron", 8 + side, 0.55),
            bump=lambda p: 0.6 * np.sin(p[:, 2] * 1.7))
    rod(sc, (0, 20.4, -14.6), (0, 20.4, 15.8), 0.9, "steel")
    # A bone over the door, a bowl, the chain's ring.
    rod(sc, (-2.8, 14.6, 14.6), (2.8, 14.6, 14.6), 0.75, "enamel")
    for x in (-3.0, 3.0):
        for y in (13.9, 15.3):
            ball(sc, 1.05, (x, y, 14.6), "enamel")
    add(sc, lambda p: np.maximum(sd_cyl(p, 3.0, 1.0, 0.4), -np.maximum(np.hypot(p[:, 0], p[:, 2]) - 2.2, 0.1 - p[:, 1])), "red", (10.4, 1.0, 19.6))
    add(sc, lambda p: sd_torus(p, 1.3, 0.4), "chrome", (-10.6, 0.6, 18.4))
    return sc


DOG_FACES = 8


@prop("junkyard_dog", 60, 56, frames=DOG_FACES * 4, zoom=1.0)
def junkyard_dog(k):
    """Facing k // 4 eighths of a turn round, k % 4 through its gallop."""
    sc = scene()
    R = aim_R(k // 4, DOG_FACES)
    step = (k % 4) / 4 * 2 * math.pi
    lift = 0.9 * math.sin(step)
    pitch = 5 * math.cos(step)
    at = np.array([0, 9.4 + lift, 0])
    B = R @ rot(roll=pitch)
    kw = dict(at=tuple(at), R=B)
    add(sc, lambda p: sd_box(p, (6.6, 2.9, 2.9), 1.3), "rust", **kw, paint=worn("rust", 4, 0.3, 0.8, chip="iron", chip_at=0.56))
    add(sc, lambda p: sd_box(p - [3.6, 0.6, 0], (3.0, 3.2, 3.3), 1.2), "iron", **kw, paint=rusty("iron", 6, 0.35))
    for x in (-4.4, -2.0, 0.4):
        add(sc, lambda p, x=x: np.maximum(sd_box(p - [x, 0.2, 0], (0.55, 3.1, 3.1), 0.4), -(p[:, 1] - 0.2)), "steel", obj=60 + int(x * 2), **kw)
    # Head: a jaw full of teeth, and eyes.
    add(sc, lambda p: sd_box(p - [9.0, 3.4, 0], (2.7, 2.2, 2.5), 0.9), "iron", obj=70, **kw, paint=rusty("iron", 8, 0.35))
    add(sc, lambda p: sd_box(p - [12.6, 2.9, 0], (2.6, 0.95, 1.7), 0.5), "steel", obj=71, **kw)
    add(sc, lambda p: sd_box(p - [12.2, 0.7, 0], (2.5, 0.6, 1.5), 0.4), "rust", obj=72, **kw)
    add(sc, lambda p: np.min([np.linalg.norm(p - [10.8 + i * 1.2, 1.7, s * 1.3], axis=-1) - 0.5 for i in range(4) for s in (-1, 1)], axis=0),
        "enamel", obj=73, **kw)
    for s in (-1, 1):
        add(sc, lambda p, s=s: sd_ellipsoid(p - [11.0, 4.5, s * 1.6], (0.75, 0.75, 0.75)), "lamp", obj=74 + s, **kw)
        tip = at + B @ np.array([6.4, 8.8, s * 2.4])
        spike(sc, at + B @ np.array([7.6, 5.0, s * 1.6]), tip, 1.15, "rust", obj=78 + s)
    add(sc, lambda p: sd_ring((p - [6.6, 2.2, 0])[:, [1, 0, 2]], 2.2, 3.2, 0.7, 0.3), "red", obj=82, **kw)
    # Tail: a length of spring.
    rod(sc, at + B @ np.array([-6.4, 2.0, 0]), at + B @ np.array([-10.6, 6.4, 1.4 * math.sin(step)]), 0.7, "steel", obj=83)
    # Legs: front pair and back pair swing against each other.
    for i, (x, s, phase) in enumerate(((4.6, 1, 0.0), (4.6, -1, 0.7), (-4.8, 1, math.pi), (-4.8, -1, math.pi + 0.7))):
        swing = 4.4 * math.sin(step + phase)
        up = max(0.0, 2.0 * math.cos(step + phase))
        hip = at + B @ np.array([x, -1.4, s * 2.7])
        paw = np.array(R @ np.array([x + swing, 0, s * 2.9])) + [0, 0.9 + up, 0]
        knee = (hip + paw) / 2 + R @ np.array([1.5 if x > 0 else -1.5, 0.4, 0])
        rod(sc, hip, knee, 1.25, "iron", obj=84 + i)
        rod(sc, knee, paw, 0.9, "steel", obj=88 + i)
        ball(sc, (1.5, 1.0, 1.3), tuple(paw), "black", obj=92 + i)
    eyes = [tuple(at + B @ np.array([11.2, 4.5, s * 1.7])) for s in (-1, 1)]
    return sc, light(sc, "lamp", GLOW_RED, lambda x, y, l: 0.75, glow_at=eyes, radius=3.5, color="#ff3020", strength=0.35)


def _equipment(name, head_y, tip, scene_at, mat, ramp, at, radius, color):
    """The Turret item's own scene, on a plate."""
    def draw(k):
        a = 2 * math.pi * k / AIMS
        sc = scene_at(a)
        spot = np.array([0, head_y, 0]) + sentry.head_R(a) @ np.array(at)

        def overlay(img, buf, project):
            lit = buf["light"]
            emissive(img, buf, sc, mat, ramp, lambda x, y: 0.62 + 0.4 * min(lit[y, x], 1.0))
            seen = int((buf["alpha"] & (buf["mat"] == sc.names.index(mat))).sum())
            if seen:
                glow(img, *project(spot), radius, color, 0.5 * min(1.0, seen / 4.0))
        return sc, overlay
    prop(name, 84, 84, frames=AIMS, zoom=ZOOM, exposure=1.75)(draw)
    MUZZLES[name] = (round(head_y * LEAN * ZOOM, 1), round(tip * ZOOM, 1))


_equipment("gun_turret", sentry.HEAD_Y, sentry.GUN_TIP, sentry.sentry_scene, "eye", sentry.EYE, sentry.EYE_AT, 4.5, "#ff3a2a")
_equipment("flame_turret", sentry.HEAD_Y, sentry.FLAME_TIP, sentry.flame_scene, "pilot", sentry.PILOT, sentry.PILOT_AT, 5.0, "#ff8a2a")


if __name__ == "__main__":
    for name, (head, tip) in MUZZLES.items():
        print('"%s": "head": %s, "tip": %s' % (name, head, tip))
