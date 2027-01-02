from defense_common import *  # noqa: F401,F403


@prop("foxhole", 72, 80, zoom=0.86, pit=(9.6, 14.4))
def foxhole(k):
    sc = scene()
    deep = 9.0

    def earth(p):
        hole = sd_box(p - [0, -deep / 2 + 1, 0], (9.4, deep / 2 + 3, 14.2), 2.0)
        r = np.maximum(np.abs(p[:, 0]) / 14.8, np.abs(p[:, 2]) / 24.4)
        h = 2.4 * np.clip(1.12 - r ** 3, 0, 1) + 1.0 * fbm(p * 0.45, 3, seed=5)
        bank = np.maximum((p[:, 1] - h) * 0.5, (r - 1.0 + 0.05 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 6)) * 11)
        return np.maximum(np.maximum(bank, -p[:, 1] - deep), -hole) * 0.9

    add(sc, earth, "dirt", paint=lambda pl, pw, n: (np.where(cells(pl * 0.26, 5)[0] > 0.88, "stone", "dirt"),
                                                   (0.72 + 0.6 * fbm(pl * 0.4, 3, seed=6)) * np.clip(1.0 + np.minimum(pl[:, 1], 0) * 0.07, 0.4, 1.0)),
        bump=pits(8, 1.0, 0.6))
    box(sc, (8.6, 0.5, 13.4), (0, -deep + 1.4, 0), "oldwood", 0.2, paint=grain("oldwood", 0, 4, plank=3.0, across=2))
    box(sc, (9.0, 4.4, 0.6), (0, -3.8, -13.4), "oldwood", 0.2, paint=grain("oldwood", 0, 7, plank=2.6, across=1))
    n = 0
    for y, z, xs in ((3.6, -18.4, (-9.6, -0.4, 9.2)), (8.0, -18.8, (-5.0, 4.6))):
        for x in xs:
            n += 1
            bag(sc, (x, y, z), (4.9, 2.4, 3.2), 5 * math.sin(n * 2.1), seed=n, tint=0.9 + 0.2 * ((n * 31) % 7) / 6)
    for x in (-12.2, 12.2):
        for z in (-9.0, 0.6, 10.0):
            n += 1
            bag(sc, (x, 3.6, z), (4.9, 2.4, 3.0), 90 + 6 * math.sin(n * 1.7), seed=n, tint=0.9 + 0.2 * ((n * 31) % 7) / 6)
    n = 0
    for y, z, xs in ((2.6, 19.6, (-9.8, -0.2, 9.6)), (6.8, 19.2, (-5.0, 4.8))):
        for x in xs:
            n += 1
            bag(sc, (x, y, z), (5.0, 2.4, 3.3), 5 * math.sin(n * 1.9), seed=n + 20, tint=0.92 + 0.2 * ((n * 29) % 7) / 6)
    box(sc, (2.6, 1.7, 1.5), (9.8, 7.8, -18.0), "olive", 0.3, R=rot(yaw=-10), paint=worn("olive", 5, 0.24, chip="steel", chip_at=0.66))
    ball(sc, (1.4, 1.8, 0.9), (-10.6, 7.4, -17.4), "steel")
    return sc


def _flag(sc, mat, x0, x1, y, high, step, paint=None, wave=1.5, obj=50, z=0.0):
    long = abs(x1 - x0)

    def sdf(p):
        t = (p[:, 0] - x0) / (x1 - x0)
        ripple = wave * np.clip(t, 0, 1) * np.sin(t * 5.2 - step * math.pi / 2)
        droop = 1.4 * np.clip(t, 0, 1) ** 2 + 0.5 * ripple
        d = np.abs(p[:, 2] - z - ripple) * 0.75 - 0.35
        return np.maximum(np.maximum(d, np.abs(p[:, 1] - y + droop) - high), np.abs(t - 0.5) * long - long / 2) * 0.7

    def cloth(pl, pw, n):
        t = (pl[:, 0] - x0) / (x1 - x0)
        m = np.array([mat] * len(pl), object)
        mult = (0.9 + 0.32 * np.cos(t * 5.2 - step * math.pi / 2)) * (0.9 + 0.2 * noise(pl * 1.4, 3))
        if paint:
            m, mult = paint(t, (pl[:, 1] - y + 1.4 * t * t) / high, m, mult)
        return m, mult
    add(sc, sdf, mat, obj=obj, paint=cloth)


@prop("rally_banner", 104, 100, frames=4, zoom=1.15, exposure=1.75)
def rally_banner(k):
    sc = scene()
    for i in range(6):
        a = i / 6 * 2 * math.pi + 0.3
        bag(sc, (math.cos(a) * 6.6, 2.0, math.sin(a) * 6.6), (3.5, 1.9, 2.3), 90 - math.degrees(a), seed=i + 1, tint=0.88 + 0.05 * i, obj=90 + i)
    cyl(sc, 2.6, 2.2, (0, 3.2, 0), "gunmetal", 0.4)
    rod(sc, (0, 3.0, 0), (0, 38.0, 0), 0.8, "wood", paint=grain("wood", 1, 3))
    for y in (18.4, 35.6):
        cyl(sc, 1.2, 0.6, (0, y, 0), "gold", 0.2)
    ball(sc, (1.2, 1.7, 1.2), (0, 40.0, 0), "gold")
    for s in (-1, 1):
        spike(sc, (s * 0.8, 40.0, 0), (s * 4.0, 43.0, -0.4), 1.2, "gold", obj=40 + s)

    def heraldry(t, v, m, mult):
        point = np.mod((t - 0.16 + 0.16 * np.abs(v)) / 0.2, 1.0) < 0.45
        band = (t > 0.18) & (t < 0.78)
        m[band & point & (np.abs(v) < 0.72)] = "gold"
        m[(t > 0.93) | (np.abs(v) > 0.88)] = "gold"
        return m, mult

    _flag(sc, "olive", 0.8, 17.4, 28.0, 7.2, k, heraldry)
    rod(sc, (-1.4, 14.0, 1.2), (-4.4, 9.6, 2.0), 0.7, "brass")
    spike(sc, (-6.2, 6.8, 2.6), (-3.4, 11.0, 1.8), 2.1, "brass")
    return sc


@prop("magnet_post", 80, 96, frames=3, zoom=1.2, exposure=1.75)
def magnet_post(k):
    sc = scene()
    add(sc, lambda p: sd_ring(p, 3.8, 9.0, 1.9, 1.0), "rubber", (0, 1.9, 0), paint=worn("rubber", 4, 0.3, 1.1),
        bump=lambda p: 0.4 * np.sin(np.arctan2(p[:, 2], p[:, 0]) * 24) * (np.hypot(p[:, 0], p[:, 2]) > 7.2))
    cyl(sc, 4.0, 1.4, (0, 2.0, 0), "rust", paint=rusty("iron", 6, 0.7))
    cyl(sc, 1.6, 7.6, (0, 10.0, 0), "iron", 0.3, paint=rusty("iron", 7, 0.45))
    box(sc, (3.0, 2.0, 2.0), (5.8, 5.6, 4.4), "gunmetal", 0.3, paint=worn("gunmetal", 8, 0.24, extra=lambda pl, n, m, mult: (
        np.where(pl[:, 1] > 1.2, "hazard", m), mult)))
    for x, mat in ((4.4, "red"), (7.2, "blue")):
        cyl(sc, 0.5, 0.6, (x, 8.0, 4.4), "chrome", 0.1)
        rod(sc, (x, 8.4, 4.4), (x * 0.3, 14.6, 1.6), 0.42, mat)

    def shoe(p):
        r = np.hypot(p[:, 0], p[:, 1])
        bend = np.maximum(np.maximum(np.abs(r - 5.6) - 2.0, np.abs(p[:, 2]) - 1.9), p[:, 1])
        legs = np.maximum(np.maximum(np.abs(np.abs(p[:, 0]) - 5.6) - 2.0, np.abs(p[:, 2]) - 1.9), np.maximum(-p[:, 1], p[:, 1] - 8.4))
        return np.minimum(bend, legs) * 0.9

    def poles(pl, n, m, mult):
        m[pl[:, 1] > 5.0] = "steel"
        return m, mult * np.where(np.abs(pl[:, 1] - 5.0) < 0.3, 0.55, 1.0)

    add(sc, shoe, "red", (0, 24.4, 0), paint=worn("red", 5, 0.24, 0.7, chip="rust", chip_at=0.62, extra=poles))
    for i, (x, y, r) in enumerate(((-7.8, 29.0, 0.9), (8.0, 30.4, 1.0), (4.0, 31.4, 0.8), (-3.8, 30.2, 0.7))):
        add(sc, lambda p, r=r: np.maximum(sd_cyl(p, r, 0.4, 0.1), 0.3 * r - np.hypot(p[:, 0], p[:, 2])), ("steel", "brass", "rust", "chrome")[i], (x, y, 1.6),
            R=rot(pitch=60, roll=i * 40), obj=60 + i)
    if not k:
        return sc

    def pull(img, buf, project):
        for s in (-1, 1):
            glow(img, *project((s * 5.6, 33.4, 0)), 9, "#7ac8ff", 0.55)
        a, b = project((-5.6, 33.0, 0)), project((5.6, 33.0, 0))
        rng = np.random.default_rng(k)
        x, y = a
        while x < b[0]:
            yy = int(round(y + rng.uniform(-2.4, 1.0)))
            xx = int(round(x))
            if 0 <= yy < img.shape[0] and 0 <= xx < img.shape[1]:
                img[yy, xx] = (226, 246, 255, 255)
            x += 1
    return sc, pull


@prop("recycler", 88, 88, frames=3, zoom=1.05, exposure=1.7)
def recycler(k):
    sc = scene()

    def arrows(pl, n, m, mult):
        q = pl - [0, 0.2, 0]
        r, a = np.hypot(q[:, 0], q[:, 1]), np.arctan2(q[:, 1], q[:, 0])
        t = np.mod(a / (2 * math.pi) * 3 + 0.2, 1.0)
        front = n[:, 2] > 0.7
        wide = np.where(t < 0.66, 0.62, 1.5 * np.clip((1 - t) / 0.34, 0, 1))
        m[front & (np.abs(r - 3.4) < wide) & (t > 0.1)] = "enamel"
        return m, mult

    box(sc, (9.6, 6.6, 7.4), (0, 8.0, 0), "teal", 0.8, paint=worn("teal", 5, 0.3, 0.6, chip="rust", chip_at=0.62, extra=arrows))
    box(sc, (10.4, 1.0, 8.2), (0, 1.4, 0), "gunmetal", 0.3, paint=rusty("gunmetal", 6, 0.4))

    def hopper(p):
        r = 0.62 * p[:, 1]
        outer = np.maximum(np.maximum(np.abs(p[:, 0]) - 8.0 - r, np.abs(p[:, 2]) - 5.2 - r), np.abs(p[:, 1] - 2.4) - 2.4)
        inner = np.maximum(np.maximum(np.abs(p[:, 0]) - 7.2 - r, np.abs(p[:, 2]) - 4.4 - r), -p[:, 1] - 2)
        return np.maximum(outer, -inner) * 0.8

    add(sc, hopper, "teal", (0, 14.4, 0), paint=worn("teal", 7, 0.3, chip="steel", chip_at=0.62))
    box(sc, (7.0, 0.4, 4.2), (0, 14.6, 0), "black", 0.1)
    for i, z in enumerate((-2.3, 2.3)):
        turn = k * 20 * (1 if i else -1)

        def roller(p, turn=turn):
            a = np.arctan2(p[:, 2], p[:, 1]) + math.radians(turn)
            r = np.hypot(p[:, 1], p[:, 2])
            tooth = np.mod(a / (2 * math.pi) * 6 + 0.5 * (np.mod(np.floor(p[:, 0] / 2.0), 2)), 1.0)
            return np.maximum(r - 1.5 - 1.1 * (1 - tooth), np.abs(p[:, 0]) - 6.8) * 0.6
        add(sc, roller, "gunmetal", (0, 16.4, z), obj=60 + i)
    box(sc, (3.0, 0.7, 2.4), (-3.2, 19.8 - k * 0.6, -0.4), "red", 0.2, R=rot(yaw=20, roll=30, pitch=20), paint=worn("red", 9, 0.24, chip="rust", chip_at=0.62))
    rod(sc, (2.4, 18.4 - k * 0.6, 0.8), (5.8, 21.4 - k * 0.6, -0.8), 1.1, "copper")
    cube = lambda pl, pw, n: (np.array(["rust", "steel", "gunmetal", "teal"], object)[(cells(pl * 0.7, 5)[0] * 3.99).astype(int)], np.where(cells(pl * 0.7, 5)[1] < 0.08, 0.5, 1.0))
    box(sc, (2.6, 2.6, 2.6), (-7.0, 2.6, 13.0), "rust", 0.4, R=rot(yaw=14), paint=cube)
    box(sc, (2.4, 2.4, 2.4), (-0.4, 2.4, 14.4), "rust", 0.4, R=rot(yaw=-10), paint=cube)
    ball(sc, 1.3, (8.0, 15.6, 6.6), "lamp2")
    return sc, light(sc, "lamp2", GLOW_GREEN, lambda x, y, l: 0.55 + 0.18 * k, glow_at=(8.0, 15.6, 6.6), radius=6 + k, color="#58ff80", strength=0.4)


@prop("bounty_post", 84, 92, frames=2, zoom=1.1, exposure=1.7)
def bounty_post(k):
    sc = scene()
    for x in (-9.6, 9.6):
        log(sc, (x, 0, 0), (x, 27.4, -2.4), 1.3, seed=int(x) + 20, mat="wood")

    def bills(pl, n, m, mult):
        front = n[:, 2] > 0.7
        for i, (x, y, w, h) in enumerate(((-5.2, 1.2, 3.0, 4.6), (1.6, 0.4, 3.0, 5.2), (6.8, 2.4, 1.8, 3.2))):
            u, v = (pl[:, 0] - x) / w, (pl[:, 1] - y) / h
            on = front & (np.maximum(np.abs(u), np.abs(v)) < 1)
            m[on] = "cutwood"
            face = on & (np.hypot(u, (v - 0.05) * 1.1) < 0.46)
            m[face] = "bark"
            m[on & (np.abs(v - 0.76) < 0.12) & (np.abs(u) < 0.7)] = "black"
            m[on & (np.abs(v + 0.72) < 0.12) & (np.abs(u) < 0.6)] = "teal"
            if k:
                cross = on & (np.abs(np.abs(u) - np.abs(v)) < 0.2)
                m[cross] = "red"
            mult = np.where(on & (np.maximum(np.abs(u), np.abs(v)) > 0.93), mult * 0.7, mult)
        return m, mult

    box(sc, (9.4, 7.4, 0.8), (0, 16.4, 0.6), "oldwood", 0.3, R=rot(pitch=-24), paint=grain("oldwood", 0, 5, plank=3.4, across=1, extra=bills))
    for s in (-1, 1):
        box(sc, (11.0, 0.5, 1.7), (0, 27.6, -2.4 + s * 1.3), "wood", 0.2, R=rot(pitch=s * 34), paint=grain("wood", 2, 7 + s, plank=2.2, across=0), obj=50 + s)
    rod(sc, (9.0, 25.0, 0.4), (12.4, 25.0, 2.6), 0.4, "iron")
    cyl(sc, 1.4, 1.9, (12.4, 21.6, 2.6), "lamp2", 0.4)
    for y in (19.4, 23.8):
        cyl(sc, 1.8, 0.4, (12.4, y, 2.6), "iron", 0.2)
    lid = -62 if k else 0
    box(sc, (4.6, 2.4, 3.0), (-2.4, 2.4, 9.0), "wood", 0.3, paint=grain("wood", 0, 9, plank=2.0, across=1, extra=lambda pl, n, m, mult: (
        np.where((np.abs(np.abs(pl[:, 0]) - 2.8) < 0.5) | ((np.abs(pl[:, 0]) < 0.9) & (np.abs(pl[:, 1] - 1.2) < 0.9)), "iron", np.where((n[:, 1] > 0.7) & (k == 1), "black", m)), mult)))
    hinge = np.array([-2.4, 4.9, 6.0])
    box(sc, (4.7, 0.8, 3.1), tuple(hinge + rot(pitch=lid) @ np.array([0, 0.7, 3.0])), "wood", 0.5, R=rot(pitch=lid), paint=grain("wood", 0, 12))
    if not k:
        for i, (x, z) in enumerate(((4.4, 9.6), (6.0, 11.4), (3.6, 12.6))):
            box(sc, (1.1, 0.7, 1.1), (x, 0.7, z), "lamp2", 0.3, R=rot(yaw=i * 25), obj=60 + i)
    return sc, light(sc, "lamp2", GLOW_GREEN, lambda x, y, l: 0.24 if k else 0.66 + 0.2 * min(l, 1.0),
                     glow_at=(12.4, 21.6, 2.6), radius=4 if k else 10, color="#58ff80", strength=0.1 if k else 0.5)


@prop("flare_post", 92, 104, frames=4, zoom=1.2, exposure=1.7)
def flare_post(k):
    sc = scene()
    for i, deg in enumerate((35, 155, 275)):
        a = math.radians(deg)
        d = np.array([math.cos(a), 0.0, math.sin(a)])
        log(sc, d * 9.4, d * 1.4 + [0, 15.6, 0], 0.95, seed=i + 3, mat="wood", obj=90 + i)
    cyl(sc, 1.7, 0.9, (0, 14.6, 0), "rope", 0.2)
    rod(sc, (0, 14.0, 0), (0, 24.6, 0), 0.95, "gunmetal")
    for i in range(5):
        a = i * 2 * math.pi / 5 + 0.4
        x, z = math.cos(a) * 2.5, math.sin(a) * 2.5
        cyl(sc, 1.05, 3.0, (x, 24.0, z), "red", 0.2, obj=60 + i, paint=lambda pl, pw, n: (np.where(pl[:, 1] > 1.9, "enamel", "red"), None))
    add(sc, lambda p: sd_torus(p, 3.4, 0.35), "steel", (0, 23.0, 0))
    cyl(sc, 1.1, 3.6, (0, 27.0, 0), "red", 0.2)
    flick = (0.0, 0.7, -0.4, 0.4)[k]
    spike(sc, (0, 30.0, 0), (flick * 1.6, 36.6 + 1.6 * math.cos(k * 2.1), 0), 1.7, "lamp")
    box(sc, (3.4, 1.7, 2.4), (6.0, 1.7, 7.4), "olive", 0.3, R=rot(yaw=-18), paint=worn("olive", 6, 0.24, chip="steel", chip_at=0.66))
    for i in range(3):
        rod(sc, (4.2 + i * 1.6, 4.1, 6.4), (4.6 + i * 1.6, 4.1, 9.0), 0.65, "red", obj=70 + i)

    def burn(img, buf, project):
        x, y = project((flick * 0.6, 32.6, 0))
        glow(img, x, y, 22 + 2 * math.sin(k * 1.9), "#ff5a30", 0.5)
        glow(img, x, y, 10, "#ffd0a0", 0.75)
        rng = np.random.default_rng(k + 4)
        for i in range(9):
            a, far = rng.uniform(0, 2 * math.pi), rng.uniform(4, 11)
            xx, yy = int(x + math.cos(a) * far), int(y + math.sin(a) * far)
            if 0 <= yy < img.shape[0] and 0 <= xx < img.shape[1]:
                img[yy, xx] = (255, 214, 140, 255) if i % 2 else (255, 120, 60, 255)
    return sc, together(light(sc, "lamp", GLOW_AMBER, lambda x, y, l: 0.96), burn)


@prop("generator", 92, 84, frames=4, zoom=1.1, exposure=1.7)
def generator(k):
    sc = scene()
    shake = (0.0, 0.35, 0.0, -0.2)[k]
    for z in (-6.0, 6.0):
        box(sc, (12.4, 1.0, 1.2), (0, 1.0, z), "gunmetal", 0.3, paint=rusty("gunmetal", 4, 0.4))

    def louvres(pl, n, m, mult):
        front = n[:, 2] > 0.7
        slot = front & (np.abs(pl[:, 0] + 3.4) < 2.7) & (np.abs(pl[:, 1]) < 3.4) & (np.mod(pl[:, 1], 1.7) < 0.8)
        m[front & (np.abs(pl[:, 1] + 4.1) < 0.55)] = "black"
        return m, mult * np.where(slot, 0.3, 1.0)

    box(sc, (8.0, 5.2, 5.6), (-2.0, 7.4 + shake, 0), "hazard", 0.9, paint=worn("hazard", 5, 0.24, 0.7, chip="rust", chip_at=0.63, extra=louvres))
    def wheel(p):
        q = p @ rot(yaw=-24)
        r = np.hypot(q[:, 1], q[:, 2])
        a = np.arctan2(q[:, 2], q[:, 1]) + math.radians(k * 22.5)
        rim = np.maximum(np.abs(r - 4.6) - 0.9, np.abs(q[:, 0]) - 0.9)
        spokes = np.maximum(np.maximum(np.abs(np.mod(a / (2 * math.pi) * 4, 1.0) - 0.5) * r * 1.4 - 0.5, r - 4.4), np.abs(q[:, 0]) - 0.5)
        return np.minimum(np.minimum(rim, spokes), np.maximum(r - 1.3, np.abs(q[:, 0]) - 1.2)) * 0.6

    add(sc, wheel, "red", (8.6, 7.6 + shake, 0.6), paint=worn("red", 8, 0.24, chip="iron", chip_at=0.62))
    rod(sc, (-7.0, 14.0 + shake, -1.4), (3.0, 14.0 + shake, -1.4), 2.4, "gunmetal", paint=worn("gunmetal", 9, 0.24, chip="rust", chip_at=0.62))
    cyl(sc, 0.9, 0.6, (-2.0, 16.6 + shake, -1.4), "brass", 0.2)
    rod(sc, (-8.0, 11.6 + shake, 3.0), (-8.0, 19.6 + shake, 3.0), 0.95, "rust")
    box(sc, (2.6, 2.2, 0.5), (2.8, 8.4 + shake, 5.8), "gunmetal", 0.2)
    ball(sc, 0.8, (1.6, 9.4 + shake, 6.4), "lamp2")
    ball(sc, 0.8, (4.0, 9.4 + shake, 6.4), "lamp")
    a, b, c = (3.2, 6.4, 6.4), (4.4, 0.9, 11.4), (12.0, 0.9, 14.6)
    rod(sc, a, b, 0.7, "rubber", obj=60)
    rod(sc, b, c, 0.7, "rubber", obj=62)
    ball(sc, 1.2, c, "copper", obj=64)

    def puff(img, buf, project):
        x, y = project((-8.0, 21.6 + shake, 3.0))
        for i in range(3):
            t = ((k + i * 1.33) % 4) / 4
            glow(img, x - 1.5 * t, y - 9 * t, 2.4 + 2.6 * t, "#b8b8c0", 0.55 * (1 - t))
    return sc, together(light(sc, "lamp2", GLOW_GREEN, lambda x, y, l: 0.8), light(sc, "lamp", GLOW_AMBER, lambda x, y, l: 0.86 if k % 2 else 0.4), puff)


@prop("shield_generator", 88, 88, frames=4, zoom=1.2, exposure=1.75)
def shield_generator(k):
    on = k < 3
    sc = scene()
    cyl(sc, 9.4, 1.4, (0, 1.4, 0), "enamel", 0.5, paint=worn("enamel", 3, 0.14, 0.7, chip="steel", chip_at=0.72))
    cyl(sc, 7.4, 0.9, (0, 3.6, 0), "gunmetal", 0.3)
    add(sc, lambda p: sd_torus(p, 6.0, 0.6), "lamp", (0, 4.8, 0))
    for i in range(3):
        a = math.radians(90 + 60 + i * 120)
        d = np.array([math.cos(a), 0, math.sin(a)])
        pts = [d * 7.4 + [0, 3.6, 0], d * 8.8 + [0, 9.4, 0], d * 7.6 + [0, 15.0, 0], d * 4.0 + [0, 19.4, 0]]
        for j, (p0, p1) in enumerate(zip(pts, pts[1:])):
            rod(sc, p0, p1, 1.35 - 0.2 * j, "enamel", obj=60 + i, paint=worn("enamel", 5 + i, 0.12, chip="steel", chip_at=0.72))
        ball(sc, 1.0, tuple(pts[-1]), "gold", obj=66 + i)
    cyl(sc, 2.4, 1.6, (0, 5.6, 0), "gunmetal", 0.3)
    at = (0, (12.4, 12.9, 12.6, 9.6)[k], 0)
    ball(sc, 3.3 if on else 2.9, at, "lamp" if on else "glass")
    for i in range(3):
        a = math.radians(30 + i * 120 + 90)
        box(sc, (0.5, 0.7, 1.2), (math.cos(a) * 8.9, 2.0, math.sin(a) * 8.9), "blue", 0.2, R=rot(yaw=90 - math.degrees(a)), obj=70 + i)
    ys = on and light(sc, "lamp", GLOW_BLUE, lambda x, y, l: 0.62 + 0.1 * k + 0.2 * min(l, 1.0), glow_at=[at, (0, 5, 4)], radius=14, color="#5ac0ff", strength=0.5)
    return sc, ys or light(sc, "lamp", GLOW_BLUE, lambda x, y, l: 0.12)


@prop("close_quarters_post", 84, 88, zoom=1.12, exposure=1.7)
def close_quarters_post(k):
    sc = scene()
    def door(pl, n, m, mult):
        front = n[:, 2] > 0.6
        panel = front & (np.abs(np.abs(pl[:, 0]) - 6.0) < 0.35) | front & (np.abs(np.abs(pl[:, 1]) - 9.0) < 0.35)
        stripe = front & (pl[:, 1] < -6.6)
        m[stripe] = "hazard"
        m[stripe & (np.mod((pl[:, 0] + pl[:, 1]) / 4.0, 1.0) < 0.5)] = "black"
        dent = np.hypot(pl[:, 0] - 3.0, pl[:, 1] - 4.0)
        return m, mult * np.where(panel, 0.55, 1.0) * np.where(front & (dent < 3.0), 0.7, 1.0)

    box(sc, (8.0, 11.4, 0.9), (0, 12.0, -3.4), "orange", 0.4, R=rot(pitch=-12), paint=worn("orange", 5, 0.26, 0.6, chip="gunmetal", chip_at=0.62, extra=door))
    for x in (-8.6, 8.6):
        box(sc, (0.9, 12.6, 1.2), (x, 12.4, -3.4), "gunmetal", 0.3, paint=rusty("gunmetal", int(x) + 30, 0.36))
    box(sc, (10.6, 1.0, 6.0), (0, 1.0, 0), "gunmetal", 0.4, paint=worn("gunmetal", 7, 0.26, chip="rust", chip_at=0.62))

    def shotgun(a, b, obj):
        a, b = np.asarray(a, float), np.asarray(b, float)
        d = (b - a) / np.linalg.norm(b - a)
        rod(sc, a, a + d * 6.0, 1.6, "cutwood", obj=obj, paint=grain("cutwood", 1, obj))
        rod(sc, a + d * 6.0, a + d * 10.4, 1.4, "steel", obj=obj + 1)
        rod(sc, a + d * 10.0, b, 0.95, "steel", obj=obj + 2)
        rod(sc, a + d * 12.4 + [0, -1.2, 0.6], a + d * 17.4 + [0, -1.2, 0.6], 1.3, "cutwood", obj=obj + 3)

    shotgun((-7.4, 3.6, 0.6), (8.2, 23.6, -0.8), 50)
    shotgun((7.4, 3.6, 1.8), (-8.2, 23.6, 0.6), 56)
    rod(sc, (-7.0, 3.6, 7.6), (4.6, 3.6, 8.6), 1.9, "black", paint=worn("black", 9, 0.3, chip="steel", chip_at=0.62))
    for x in (-4.4, 1.6):
        add(sc, lambda p: np.maximum(np.abs(np.hypot(p[:, 0], p[:, 1]) - 1.7) - 0.4, np.abs(p[:, 2]) - 0.4), "steel", (x, 5.8, 8.0 + x * 0.05), obj=70 + int(x))
    for i in range(5):
        x, z = 6.4 + (i % 3) * 1.9 - (i // 3) * 0.9, 7.4 + (i // 3) * 2.6
        cyl(sc, 0.85, 1.4, (x, 2.0, z), "red", 0.2, obj=74 + i, paint=lambda pl, pw, n: (np.where(pl[:, 1] < -0.5, "brass", "red"), None))
    ball(sc, 1.3, (0, 25.0, -3.4), "lamp")
    return sc, light(sc, "lamp", GLOW_RED, lambda x, y, l: 0.76, glow_at=(0, 25.0, -3.4), radius=9, color="#ff4a28", strength=0.45)


def frog(sc, at, size=1.0, mat="frog", leap=0.0, eyes="lamp", obj=20):
    at = np.asarray(at, float)
    s = size

    def spot(x, y, z):
        return tuple(at + np.array([x, y, z], float) * s)

    def skin(pl, pw, n):
        blotch = fbm(pl * 0.55 / s + 5, 3, seed=6) > 0.6
        belly = (n[:, 1] < 0.1) & (n[:, 2] > 0.3)
        return np.where(belly, "straw", mat).astype(object), np.where(blotch, 0.55, 1.0) * (0.9 + 0.2 * noise(pl * 1.6 / s, 4))

    add(sc, lambda p: sd_ellipsoid(p, (4.7 * s, 3.2 * s, 5.2 * s)) * 0.85, mat, spot(0, 3.6, -0.6), R=rot(pitch=-22), paint=skin, obj=obj)
    add(sc, lambda p: sd_ellipsoid(p, (4.3 * s, 2.2 * s, 3.1 * s)) * 0.85, mat, spot(0, 5.2, 3.0), paint=skin, obj=obj)
    for i, side in enumerate((-1, 1)):
        ball(sc, 1.7 * s, spot(side * 2.7, 7.2, 2.8), mat, obj=obj + 1)
        ball(sc, (1.05 * s, 1.1 * s, 0.9 * s), spot(side * 2.9, 7.7, 3.9), eyes, obj=obj + 2)
        ball(sc, (1.9 * s, 2.3 * s, 3.1 * s), spot(side * (4.6 - 0.4 * leap), 2.6, -1.6 - 2.6 * leap), mat, obj=obj + 3 + i, paint=skin)
        ball(sc, (1.5 * s, 0.6 * s, 2.3 * s), spot(side * (5.4 - 1.2 * leap), 0.7, 1.6 - 9.4 * leap), mat, obj=obj + 5 + i)
        rod(sc, spot(side * 3.2, 3.2, 3.2), spot(side * 3.8, 0.9, 4.6 + 2.6 * leap), 1.0 * s, mat, obj=obj + 7 + i)
        ball(sc, (1.3 * s, 0.5 * s, 1.4 * s), spot(side * 3.9, 0.6, 5.4 + 3.0 * leap), mat, obj=obj + 9 + i)
    rod(sc, spot(-2.6, 4.7, 5.6), spot(2.6, 4.7, 5.6), 0.3 * s, "black", obj=obj + 11)


@prop("hex_totem", 80, 96, frames=2, zoom=1.2, exposure=1.75)
def hex_totem(k):
    sc = scene()
    for i in range(6):
        a = i / 6 * 2 * math.pi + 0.4
        d = np.array([math.cos(a), 0, math.sin(a)])
        rod(sc, d * 3.4 + [0, 4.4, 0], d * 8.6 + [0, 0.8, 0], 1.3, "bark", obj=90 + i, paint=grain("bark", 1, i + 3))

    def stump(p):
        a = np.arctan2(p[:, 2], p[:, 0]) + p[:, 1] * 0.09
        r = 5.4 - 0.13 * p[:, 1] + 0.7 * np.sin(a * 5)
        return np.maximum(np.hypot(p[:, 0], p[:, 2]) - r, np.abs(p[:, 1] - 8.4) - 8.4) * 0.7

    def runes(pl, n, m, mult):
        a = np.arctan2(pl[:, 0], pl[:, 2])
        u, v = a * 4.6, pl[:, 1] - 9.0
        eye = np.abs(np.hypot(u * 0.62, v) - 2.2) < 0.5
        pupil = np.hypot(u * 1.6, v) < 1.0
        ticks = (np.abs(np.abs(u) - 0.9) < 0.3) & ((np.abs(v - 5.0) < 1.3) | (np.abs(v + 5.0) < 1.1))
        m[(pl[:, 2] > 0) & (eye | pupil | ticks)] = "lamp"
        return m, mult

    add(sc, stump, "bark", paint=grain("bark", 1, 5, extra=runes), bump=pits(5, 0.7, 0.8))
    cyl(sc, 5.2, 0.6, (0, 17.0, 0), "cutwood", 0.2, paint=lambda pl, pw, n: (None, 0.66 + 0.3 * np.sin(np.hypot(pl[:, 0], pl[:, 2]) * 4.4)))
    frog(sc, (0, 17.4, -0.8), 1.0, mat="grass", eyes="lamp2")
    for i, (x, y) in enumerate(((-6.0, 11.4), (6.2, 12.6))):
        rod(sc, (x * 0.72, 16.6, 2.4), (x, y + 1.2, 3.4), 0.25, "rope", obj=60 + i)
        ball(sc, (1.1, 1.4, 1.0), (x, y, 3.4), "enamel", obj=62 + i)
        rod(sc, (x, y - 1.4, 3.4), (x, y - 4.0, 3.6), 0.5, ("red", "teal")[i], obj=64 + i)
    return sc, together(light(sc, "lamp", GLOW_VIOLET, lambda x, y, l: 0.86 if k else 0.46, glow_at=(0, 9.4, 5.6), radius=14 if k else 8, color="#b060ff",
                              strength=0.55 if k else 0.25),
                        light(sc, "lamp2", GLOW_TOXIC, lambda x, y, l: 0.9 if k else 0.5))


@prop("echo_stone", 84, 92, frames=2, zoom=1.2, exposure=1.75)
def echo_stone(k):
    sc = scene()
    cyl(sc, 9.0, 1.3, (0, 1.3, 0), "stone", 0.5, paint=rough("stone", 5), bump=pits(3, 0.6, 0.8))
    box(sc, (5.0, 1.8, 3.6), (0, 4.0, 0), "stone", 0.7, paint=rough("stone", 7), bump=pits(4, 0.6, 0.8))

    def ring(p):
        r = np.hypot(p[:, 0], p[:, 1])
        wide = 2.7 + 0.5 * np.sin(np.arctan2(p[:, 1], p[:, 0]) * 3 + 1.0)
        return np.maximum(np.abs(r - 8.0) - wide, np.abs(p[:, 2]) - 2.2 + 0.2 * np.maximum(np.abs(r - 8.0) - 1.5, 0)) * 0.8

    def waves(pl, n, m, mult):
        r = np.hypot(pl[:, 0], pl[:, 1])
        a = np.arctan2(pl[:, 1], pl[:, 0])
        front = pl[:, 2] > 1.4
        groove = np.abs(r - 8.0 - 0.5 * np.sin(a * 9)) < 0.5
        m[front & groove & (np.mod(a / (2 * math.pi) * 6, 1.0) < 0.8)] = "lamp"
        return m, mult

    add(sc, ring, "stone", (0, 16.6, 0), R=rot(yaw=-12), paint=rough("stone", 11, extra=waves), bump=pits(12, 0.5, 0.8))
    ball(sc, (2.6, 1.0, 1.6), (-4.4, 5.6, 2.6), "grass", paint=worn("grass", 4, 0.5))
    ball(sc, (1.9, 0.8, 1.4), (5.0, 5.2, 2.2), "grass", paint=worn("grass", 5, 0.5))
    add(sc, lambda p: (np.maximum(np.abs(p[:, 0]), np.abs(p[:, 2])) * 1.9 + np.abs(p[:, 1]) - 4.6) / 2.2, "violet", (0, 16.6, 0), R=rot(yaw=30))

    def hum(img, buf, project):
        x, y = project((0, 16.6, 0))
        glow(img, x, y, 13 if k else 9, "#b070ff", 0.7 if k else 0.3)
    return sc, together(light(sc, "lamp", GLOW_VIOLET, lambda x, y, l: 0.88 if k else 0.44), hum)


def _cross(u, v, long, wide):
    return ((np.abs(u) < wide) & (np.abs(v) < long)) | ((np.abs(v) < wide) & (np.abs(u) < long))


@prop("healing_station", 84, 92, frames=2, zoom=1.15, exposure=1.7)
def healing_station(k):
    sc = scene()

    def cabinet(pl, n, m, mult):
        front, top = n[:, 2] > 0.7, n[:, 1] > 0.7
        m[front & _cross(pl[:, 0], pl[:, 1] - 2.6, 3.2, 1.1)] = "lamp"
        # On the lid too, where it's seen best.
        m[top & _cross(pl[:, 0], pl[:, 2] * SQUASH, 3.0, 1.1)] = "lamp"
        m[(front | (np.abs(n[:, 0]) > 0.7)) & (np.abs(pl[:, 1] - 8.0) < 0.6)] = "red"
        seam = front & ((np.abs(pl[:, 1] + 2.6) < 0.25) | (np.abs(pl[:, 0]) < 0.2) & (pl[:, 1] < -2.6))
        return m, mult * np.where(seam, 0.55, 1.0)

    box(sc, (7.4, 7.6, 6.6), (-1.6, 9.2, -1.6), "enamel", 1.0, paint=worn("enamel", 4, 0.12, 0.7, chip="steel", chip_at=0.74, extra=cabinet))
    box(sc, (8.0, 0.9, 7.2), (-1.6, 1.0, -1.6), "gunmetal", 0.4)
    rod(sc, (8.4, 0.6, 1.0), (8.4, 27.0, 1.0), 0.55, "chrome")
    rod(sc, (5.4, 27.0, 1.0), (11.4, 27.0, 1.0), 0.5, "chrome")
    for d in ((3.0, 2.6), (-2.4, 2.8), (0.2, -3.6)):
        rod(sc, (8.4, 1.4, 1.0), (8.4 + d[0], 0.6, 1.0 + d[1]), 0.5, "chrome")
    for i, x in enumerate((5.6, 11.2)):
        box(sc, (1.7, 2.6, 0.9), (x, 23.2, 1.0), "lamp2" if i else "lamp", 0.8, obj=60 + i)
        rod(sc, (x, 20.6, 1.2), (8.4 if i else 6.0, 12.6, 3.0), 0.3, "enamel", obj=62 + i)
    box(sc, (3.0, 1.7, 2.0), (2.6, 1.7, 10.0), "red", 0.5, R=rot(yaw=12), paint=worn("red", 6, 0.2, chip="steel", chip_at=0.7, extra=lambda pl, n, m, mult: (
        np.where((n[:, 1] > 0.6) & _cross(pl[:, 0], pl[:, 2], 1.5, 0.55), "enamel", m), mult)))
    rod(sc, (1.6, 4.0, 10.2), (3.6, 4.0, 9.8), 0.35, "gunmetal")
    ball(sc, 1.2, (4.4, 17.8, 3.6), "lamp2")
    return sc, together(light(sc, "lamp", GLOW_RED, lambda x, y, l: 0.52 + 0.2 * min(l, 1.0)),
                        light(sc, "lamp2", GLOW_GREEN, lambda x, y, l: 0.8 if k else 0.34, glow_at=[(4.4, 17.8, 3.6), (11.2, 23.2, 1.0)], radius=12 if k else 6,
                              color="#58ff90", strength=0.6 if k else 0.2))


@prop("stim_post", 76, 96, frames=2, zoom=1.2, exposure=1.75)
def stim_post(k):
    sc = scene()
    cyl(sc, 8.0, 1.3, (0, 1.3, 0), "enamel", 0.5, paint=worn("enamel", 3, 0.14, chip="steel", chip_at=0.72))
    cyl(sc, 5.4, 0.9, (0, 3.4, 0), "teal", 0.3)

    def marks(pl, pw, n):
        a = np.arctan2(pl[:, 0], pl[:, 2])
        tick = (np.mod(pl[:, 1], 2.4) < 0.5) & (np.abs(a) < 0.55 + 0.35 * (np.mod(pl[:, 1], 4.8) < 2.4))
        level = pl[:, 1] < 4.4
        return np.where(tick, "enamel", np.where(level, "lamp", "glass")).astype(object), None

    cyl(sc, 3.7, 8.4, (0, 14.6, 0), "lamp", 0.4, paint=marks)
    for y in (5.8, 23.2):
        cyl(sc, 4.4, 0.7, (0, y, 0), "chrome", 0.2)
    cyl(sc, 2.2, 1.3, (0, 25.0, 0), "chrome", 0.4)
    cyl(sc, 1.2, 0.9, (0, 27.0, 0), "teal", 0.2)
    spike(sc, (0, 27.6, 0), (0, 37.0, 0), 0.85, "chrome")
    for i, deg in enumerate((150, 90, 30, 200, -20)):
        a = math.radians(deg)
        x, z = math.cos(a) * 6.8, math.sin(a) * 6.8
        cyl(sc, 0.95, 2.0, (x, 5.8, z), "lamp", 0.2, obj=60 + i)
        cyl(sc, 1.2, 0.35, (x, 8.0, z), "enamel", 0.1, obj=66 + i)
        rod(sc, (x, 8.2, z), (x, 9.8, z), 0.35, "chrome", obj=72 + i)
    return sc, light(sc, "lamp", GLOW_BLUE, lambda x, y, l: (0.5 if k else 0.4) + 0.4 * min(l, 1.0), glow_at=(0, 13, 4), radius=14 + 2 * k, color="#50e8ff",
                     strength=0.36 + 0.12 * k)


@prop("revive_beacon", 80, 100, frames=2, zoom=1.2, exposure=1.75)
def revive_beacon(k):
    sc = scene()
    for y, r in ((1.2, 9.0), (3.4, 6.8)):
        cyl(sc, r, 1.2, (0, y, 0), "enamel", 0.5, paint=worn("enamel", int(r), 0.16, chip="steel", chip_at=0.72))

    def column(p):
        r = np.interp(p[:, 1], [0, 1.6, 10, 12], [4.0, 2.7, 2.3, 3.6])
        flute = 0.22 * np.cos(np.arctan2(p[:, 2], p[:, 0]) * 9)
        return np.maximum(np.hypot(p[:, 0], p[:, 2]) - r - flute, np.abs(p[:, 1] - 6.0) - 6.0) * 0.8

    add(sc, column, "enamel", (0, 4.4, 0), paint=worn("enamel", 5, 0.14, 0.7))
    cyl(sc, 4.4, 0.8, (0, 17.0, 0), "gold", 0.3)
    for s in (-1, 1):
        for i in range(4):
            root = np.array([s * 3.0, 18.8 + i * 1.5, -0.6])
            tip = root + [s * (8.4 - i * 1.3), 4.0 + i * 2.6, -0.6]
            add(sc, lambda p, root=root, tip=tip: np.maximum(sd_capsule(p, root, tip, 1.25), np.abs(p[:, 2] + 0.9) - 0.7), "enamel", obj=60 + i + s * 5)
    cyl(sc, 3.0, 0.6, (0, 18.4, 0), "gunmetal", 0.2)

    def heart(p):
        x, y = np.abs(p[:, 0]), p[:, 1]
        lobe = np.hypot(x - 1.75, y - 1.5) - 2.35
        wedge = np.maximum((x + 0.92 * -(y - 1.2)) / 1.36 - 2.42, np.maximum(y - 1.6, x - 4.0))
        return np.maximum(np.minimum(lobe, wedge), np.abs(p[:, 2]) - 1.6) * 0.8

    add(sc, heart, "lamp2" if not k else "glass", (0, 23.4, 0.6))
    add(sc, lambda p: sd_torus(p[:, [0, 2, 1]], 4.6, 0.5), "gold", (0, 24.0, -1.4))
    if k:
        return sc

    def shine(img, buf, project):
        x, y = project((0, 24.0, 0.6))
        glow(img, x, y, 17, "#70ffb0", 0.6)
    return sc, together(light(sc, "lamp2", GLOW_GREEN, lambda x, y, l: 0.62 + 0.36 * min(l, 1.0)), shine)


@prop("tracer_post", 84, 96, frames=2, zoom=1.15, exposure=1.7)
def tracer_post(k):
    sc = scene()
    cyl(sc, 8.0, 1.2, (0, 1.2, 0), "gunmetal", 0.4, paint=worn("gunmetal", 3, 0.24, chip="rust", chip_at=0.64))
    cyl(sc, 1.6, 9.0, (0, 11.0, 0), "olive", 0.3, paint=worn("olive", 4, 0.24, chip="steel", chip_at=0.68))

    def board(pl, pw, n):
        r = np.hypot(pl[:, 0], pl[:, 1])
        front = n[:, 2] > 0.6
        lines = ((np.abs(pl[:, 0]) < 0.42) | (np.abs(pl[:, 1]) < 0.42)) & (r > 1.6) | (np.abs(r - 4.6) < 0.42) | (r < 0.8)
        m = np.where(front & lines & (r < 7.0), "lamp", np.where(front & (r < 7.2), "glass", "gunmetal")).astype(object)
        return m, np.where(m == "glass", 0.62 + 0.03 * pl[:, 1], 1.0)

    add(sc, lambda p: np.maximum(np.hypot(p[:, 0], p[:, 1]) - 8.4, np.abs(p[:, 2]) - 1.1) * 0.9, "gunmetal", (0, 25.0, 0), R=rot(pitch=-16), paint=board)
    add(sc, lambda p: np.maximum(np.abs(np.hypot(p[:, 0], p[:, 1]) - 8.2) - 0.8, np.abs(p[:, 2]) - 1.6) * 0.9, "olive", (0, 25.0, 0), R=rot(pitch=-16),
        paint=worn("olive", 7, 0.24, chip="steel", chip_at=0.66))
    for i in range(6):
        x = -5.0 + i * 2.0
        rod(sc, (x, 11.0, 2.6), (x, 14.4, 2.4), 0.72, "brass", obj=60 + i)
        spike(sc, (x, 14.6, 2.4), (x, 17.4, 2.3), 0.72, "lamp" if i % 2 else "copper", obj=66 + i)
    box(sc, (6.4, 0.7, 0.8), (0, 11.8, 2.2), "gunmetal", 0.2)
    box(sc, (3.0, 2.0, 2.2), (5.0, 2.4, 6.4), "olive", 0.4, paint=worn("olive", 9, 0.24, chip="steel", chip_at=0.66))
    rod(sc, (4.0, 4.2, 5.6), (0.8, 9.0, 1.4), 0.4, "rubber")
    return sc, light(sc, "lamp", GLOW_AMBER if k else GLOW_RED, lambda x, y, l: 0.86 if k else 0.4, glow_at=(0, 25.0, 1.6), radius=14 if k else 7, color="#ff7a30",
                     strength=0.55 if k else 0.18)


@prop("guardian_statue", 88, 104, frames=2, zoom=1.15, exposure=1.7)
def guardian_statue(k):
    sc = scene()
    box(sc, (8.6, 2.0, 8.0), (0, 2.0, 0), "stone", 0.5, paint=rough("stone", 4), bump=pits(3, 0.6, 0.8))
    box(sc, (7.2, 0.9, 6.6), (0, 4.8, 0), "stone", 0.4, paint=rough("stone", 6), bump=pits(5, 0.5, 0.8))
    carve = dict(bump=pits(9, 0.4, 0.9))
    for x in (-2.7, 2.7):
        cyl(sc, 2.2, 5.0, (x, 10.0, -0.4), "stone", 0.8, obj=40 + int(x), paint=rough("stone", 11), **carve)
    add(sc, lambda p: sd_box(p, (4.8, 5.4, 3.2), 1.6), "stone", (0, 19.0, -0.6), paint=rough("stone", 12), **carve)
    for s in (-1, 1):
        ball(sc, (2.7, 2.4, 2.8), (s * 6.0, 23.0, -0.6), "stone", obj=44 + s, paint=rough("stone", 14))
        rod(sc, (s * 6.6, 21.6, -0.4), (s * 6.4, 15.0, 2.2), 1.7, "stone", obj=47 + s, paint=rough("stone", 15))

    def helm(p):
        body = np.maximum(sd_ellipsoid(p, (3.4, 4.2, 3.6)) * 0.9, -p[:, 1] - 2.8)
        slit = sd_box(p - [0, 0.6, 3.4], (2.4, 0.5, 1.6))
        return np.maximum(body, -slit)

    add(sc, helm, "stone", (0, 28.4, -0.4), paint=rough("stone", 17), **carve)
    spike(sc, (0, 31.6, -0.6), (0, 36.4, -1.6), 1.2, "stone", paint=rough("stone", 18))
    box(sc, (2.3, 0.5, 0.4), (0, 29.0, 2.0), "lamp", 0.1)

    def shield(p):
        half = np.interp(p[:, 1], [-9.6, -4.0, 5.0, 8.4], [0.4, 5.0, 5.8, 5.4])
        bow = p[:, 2] + 0.05 * p[:, 0] ** 2
        return np.maximum(np.maximum(np.abs(p[:, 0]) - half, np.abs(p[:, 1]) - 8.6) * 0.8, np.abs(bow) - 0.9) * 0.85

    def device(pl, n, m, mult):
        half = np.interp(pl[:, 1], [-9.6, -4.0, 5.0, 8.4], [0.4, 5.0, 5.8, 5.4])
        rim = (np.abs(pl[:, 0]) > half - 0.95) | (pl[:, 1] > 7.6)
        m[rim] = "gold"
        rune = (np.abs(np.abs(pl[:, 0]) + np.abs(pl[:, 1]) * 0.72 - 3.2) < 0.5) | ((np.abs(pl[:, 0]) < 0.42) & (np.abs(pl[:, 1]) < 6.2))
        m[~rim & rune] = "lamp"
        return m, mult

    add(sc, shield, "basalt", (0, 13.4, 5.6), R=rot(pitch=-4), paint=rough("basalt", 20, extra=device), **carve)
    for i in range(6):
        ball(sc, (1.3, 0.9, 1.1), (-8.0 + 0.5 * math.sin(i * 2.2), 1.4 + i * 1.0, 6.0 - i * 1.1), "grass", obj=70 + i)
    return sc, light(sc, "lamp", GLOW_BLUE, lambda x, y, l: 0.86 if k else 0.36, glow_at=[(0, 13.4, 6.6), (0, 29, 2)], radius=14 if k else 6, color="#78b0ff",
                     strength=0.5 if k else 0.16)


@prop("dash_pad", 72, 76, frames=4, zoom=0.86)
def dash_pad(k):
    sc = scene()

    def deck(pl, n, m, mult):
        up = n[:, 1] > 0.6
        x, z = pl[:, 0], pl[:, 2] * SQUASH
        r, a = np.hypot(x, z), np.arctan2(z, x)
        swirl = np.mod((a - r * 0.16) / (2 * math.pi) * 3, 1.0)
        gust = (swirl < 0.34 - 0.016 * r) & (r > 2.6) & (r < 12.0)
        m[up & gust] = "lamp"
        ring = up & (np.abs(r - 13.2) < 0.55) & (np.maximum(np.abs(pl[:, 0]) - 14.2, np.abs(pl[:, 2]) - 23.2) < 0)
        m[ring] = "gold"
        frame = up & (np.maximum(np.abs(pl[:, 0]) - 13.6, np.abs(pl[:, 2]) - 22.6) > 0)
        m[frame] = "lacquer"
        plank = up & ~frame & (np.abs(np.mod(pl[:, 2] / 5.4, 1.0) - 0.5) > 0.47)
        return m, mult * np.where(plank, 0.55, 1.0)

    box(sc, (15.0, 1.3, 24.4), (0, 1.3, 0), "black", 0.6, paint=worn("black", 5, 0.3, 0.6, extra=deck))
    for x in (-14.0, 14.0):
        for z in (-23.0, 23.0):
            ball(sc, (1.9, 1.5, 1.9), (x, 2.4, z), "gold")

    def f(x, y, l):
        r = math.hypot(x, y)
        return 0.62 + 0.34 * math.sin(k * math.pi / 2 - r * 0.42)

    def shine(img, buf, project):
        cx, cy = project((0, 2.6, 0))
        light(sc, "lamp", GLOW_AMBER, lambda x, y, l: f(x - cx, y - cy, l))(img, buf, project)
        glow(img, cx, cy, 13 + k % 2, "#ffd060", 0.22)
    return sc, shine


@prop("duel_banner", 84, 108, frames=4, zoom=1.15, exposure=1.7)
def duel_banner(k):
    sc = scene()
    box(sc, (7.4, 1.4, 6.6), (0, 1.4, 0), "black", 0.4, paint=worn("black", 3, 0.3, 0.6))
    box(sc, (5.6, 0.8, 4.8), (0, 3.4, 0), "lacquer", 0.3, paint=worn("lacquer", 4, 0.2))
    rod(sc, (-4.6, 3.0, -1.0), (-4.6, 41.6, -1.0), 0.8, "black", paint=worn("black", 5, 0.3))
    rod(sc, (-5.0, 40.0, -1.0), (6.4, 40.0, -1.0), 0.6, "black")
    spike(sc, (-4.6, 41.4, -1.0), (-4.6, 46.0, -1.0), 1.1, "gold")
    ball(sc, 0.9, (6.6, 40.0, -1.0), "gold")

    def ripple(p):
        t = np.clip((p[:, 0] + 4.0) / 10.0, 0, 1)
        down = np.clip((39.6 - p[:, 1]) / 28.0, 0, 1)
        return 1.6 * t * (0.3 + 0.7 * down) * np.sin(down * 7.0 - k * math.pi / 2)

    def cloth(p):
        hem = 11.6 + 1.6 * np.abs(np.mod((p[:, 0] + 4.0) / 3.4, 1.0) - 0.5)
        return np.maximum(np.maximum(np.abs(p[:, 2] + 1.0 - ripple(p)) * 0.8 - 0.4, np.abs(p[:, 0] - 1.0) - 5.0), np.maximum(p[:, 1] - 39.6, hem - p[:, 1])) * 0.7

    def crest(pl, pw, n):
        u, v = pl[:, 0] - 1.0, pl[:, 1] - 31.0
        down = np.clip((39.6 - pl[:, 1]) / 28.0, 0, 1)
        m = np.array(["lacquer"] * len(pl), object)
        r, a = np.hypot(u, v), np.arctan2(v, u)
        m[(r < 1.1) | ((np.abs(r - 3.0) < 0.62) & (np.mod(a / (2 * math.pi) * 3 + 0.1, 1.0) < 0.78))] = "gold"
        m[(np.abs(u) > 4.3) | (pl[:, 1] > 38.6)] = "gold"
        for y in (22.4, 18.8, 15.4):
            m[(np.abs(pl[:, 1] - y) < 0.55) & (np.abs(u) < 2.4)] = "black"
            m[(np.abs(u - 0.8 * math.sin(y)) < 0.5) & (np.abs(pl[:, 1] - y) < 1.5)] = "black"
        shade = 0.95 + 0.3 * np.cos(down * 7.0 - k * math.pi / 2) * np.clip((u + 5) / 10, 0, 1)
        return m, shade * (0.92 + 0.16 * noise(pl * 1.6, 3))

    add(sc, cloth, "lacquer", paint=crest)
    from defense_machines import _katana
    _katana(sc, (-6.4, 11.4, 5.0), (6.0, 2.6, 7.4), (0, -1.4, 0), obj=60, wide=0.9)
    _katana(sc, (6.4, 11.4, 5.6), (-6.0, 2.6, 8.0), (0, -1.4, 0), obj=64, wide=0.9)
    return sc
