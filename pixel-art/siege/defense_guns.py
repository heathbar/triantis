from defense_common import *  # noqa: F401,F403
from defense_towers import MUZZLES, aimed, tripod, cyl_x, ring_x, _flying


def _bore(p, x, r, y=0.0, z=0.0):
    return -np.maximum(np.hypot(p[:, 1] - y, p[:, 2] - z) - r, x - p[:, 0])


def _glint(at, R, spot):
    return tuple(np.array(at) + R @ np.array(spot, float))


@aimed("suppressor", 88, 84, 12.6, 16.8)
def suppressor(sc, R, at):
    tripod(sc, hub=6.4, foot=10.6, mat="olive")
    for i, deg in enumerate(sentry.LEGS):
        a = math.radians(deg)
        bag(sc, (math.cos(a) * 10.2, 2.7, math.sin(a) * 10.2), (3.7, 1.7, 2.3), 90 - deg, seed=i + 3, tint=0.95 + 0.06 * i, obj=200 + i)
    cyl(sc, 1.7, 2.6, (0, 9.0, 0), "gunmetal")
    kw = dict(at=at, R=R)
    add(sc, lambda p: sd_box(p - [-3.6, 0.2, 0], (3.8, 2.1, 1.7), 0.5), "gunmetal", **kw, paint=worn("gunmetal", 3, 0.2, 0.8, chip="steel", chip_at=0.7))

    def jacket(p):
        r = np.hypot(p[:, 1] - 0.4, p[:, 2])
        rib = 0.35 * (np.mod(p[:, 0], 1.7) < 0.85)
        return np.maximum(r - 2.35 - rib, np.abs(p[:, 0] - 7.4) - 6.6) * 0.8

    add(sc, jacket, "olive", **kw, paint=worn("olive", 5, 0.2, 0.8, chip="steel", chip_at=0.7))
    for x in (1.0, 13.8):
        add(sc, lambda p, x=x: cyl_x(p - [x, 0.4, 0], 2.9, 0.7, 0.3), "brass", **kw)
    add(sc, lambda p: np.maximum(cyl_x(p - [15.4, 0.4, 0], 1.3, 1.6, 0.2), _bore(p, 15.0, 0.7, 0.4)), "black", **kw)
    add(sc, lambda p: np.maximum(sd_box(p - [0.2, 1.4, 0], (0.45, 3.9, 5.4), 0.4), -sd_box(p - [0, 3.6, 0], (2, 1.2, 1.4))), "olive", **kw,
        paint=worn("olive", 9, 0.24, 0.6, chip="rust", chip_at=0.66))
    add(sc, lambda p: sd_capsule(p, (12.6, -1.8, 0.8), (6.0, -5.4, 4.0), 0.6), "rubber", **kw)
    add(sc, lambda p: sd_box(p - [-3.4, -0.4, 4.6], (2.4, 2.4, 1.8), 0.4), "olive", **kw, paint=worn("olive", 12, 0.24, chip="steel", chip_at=0.68))
    for i in range(4):
        add(sc, lambda p, i=i: sd_capsule(p - [-3.2, 2.2 + 0.4 * math.sin(i * 1.1), 3.8 - i * 0.75], (-1.1, 0, 0), (1.1, 0, 0), 0.5), "brass", obj=60 + i, **kw)
    for z in (-1.0, 1.0):
        add(sc, lambda p, z=z: sd_capsule(p, (-7.2, 1.4, z), (-9.0, -0.8, z), 0.65), "wood", obj=70 + int(z), **kw)


@aimed("ap_cannon", 112, 100, 12.4, 24.0, zoom=1.3)
def ap_cannon(sc, R, at):
    for i, deg in enumerate((45, 135, 225, 315)):
        a = math.radians(deg)
        d = np.array([math.cos(a), 0.0, math.sin(a)])
        rod(sc, d * 3.0 + [0, 3.6, 0], d * 11.6 + [0, 1.2, 0], 1.35, "olive", obj=90 + i, paint=worn("olive", 20 + i, 0.24, chip="steel", chip_at=0.66))
        cyl(sc, 2.1, 0.6, tuple(d * 11.6 + [0, 0.6, 0]), "gunmetal", obj=94 + i)
    cyl(sc, 5.0, 1.5, (0, 4.2, 0), "gunmetal", 0.5, paint=worn("gunmetal", 7, 0.24, chip="rust", chip_at=0.64))
    cyl(sc, 3.0, 2.6, (0, 7.6, 0), "olive", 0.4)
    kw = dict(at=at, R=R)

    def shield(p):
        q = p - [1.0, 1.4, 0]
        lean = q[:, 0] + 0.34 * q[:, 1] + 0.42 * np.maximum(np.abs(q[:, 2]) - 2.6, 0)
        half = 7.4 - 0.3 * np.maximum(q[:, 1], 0)
        return np.maximum(np.maximum(np.abs(lean) - 0.55, np.abs(q[:, 1]) - 4.6), np.maximum(np.abs(q[:, 2]) - half, 1.8 - np.hypot(q[:, 1] + 1.2, q[:, 2]))) * 0.8

    add(sc, shield, "olive", **kw, paint=worn("olive", 5, 0.24, 0.6, chip="rust", chip_at=0.65, extra=lambda pl, n, m, mult: (
        m, mult * np.where((np.abs(pl[:, 2]) < 0.25) | (np.abs(np.abs(pl[:, 2]) - 5.4) < 0.25), 0.55, 1.0))))
    add(sc, lambda p: sd_box(p - [-4.0, 0.2, 0], (3.6, 1.9, 1.9), 0.5), "gunmetal", **kw, paint=worn("gunmetal", 9, 0.2, chip="steel", chip_at=0.66))
    add(sc, lambda p: sd_box(p - [-7.4, 0.2, 0], (0.7, 2.3, 1.2), 0.3), "steel", **kw)
    add(sc, lambda p: cyl_x(p - [5.6, 0.2, 0], 1.55, 5.0, 0.3), "olive", **kw, paint=worn("olive", 11, 0.2, chip="steel", chip_at=0.68))
    add(sc, lambda p: cyl_x(p - [14.0, 0.2, 0], 1.05, 7.0, 0.2), "gunmetal", **kw)
    add(sc, lambda p: np.maximum(np.maximum(sd_box(p - [22.0, 0.2, 0], (2.0, 1.4, 2.1), 0.4), -(np.abs(np.mod(p[:, 0], 1.7) - 0.85) - 0.35) - 2.0 * (np.abs(p[:, 2]) < 1.1)),
                                 _bore(p, 22.6, 0.75, 0.2)) * 0.8, "gunmetal", **kw)
    add(sc, lambda p: cyl_x(p - [3.6, 3.0, 0], 1.0, 4.6, 0.4), "steel", **kw)
    for x in (12.4, 14.4, 16.4):
        add(sc, lambda p, x=x: ring_x(p - [x, 0.2, 0], 0.9, 1.35, 0.45, 0.1), "enamel", obj=60 + int(x), **kw)
    add(sc, lambda p: sd_ring((p - [-3.0, 0.6, 4.4])[:, [0, 2, 1]], 1.3, 2.2, 0.4, 0.2), "steel", **kw)
    for i, (x, z) in enumerate(((-9.4, 5.0), (-7.0, 7.4), (-10.6, 1.8))):
        cyl(sc, 1.05, 2.6, (x, 3.4, z), "brass", 0.2, obj=70 + i)
        spike(sc, (x, 5.8, z), (x, 10.2, z), 1.0, "gunmetal", obj=74 + i)


@aimed("ricochet_tower", 100, 92, 15.4, 14.6)
def ricochet_tower(sc, R, at):
    cyl(sc, 8.6, 1.2, (0, 1.2, 0), "gunmetal", 0.5, paint=worn("gunmetal", 3, 0.24, chip="brass", chip_at=0.68))
    cyl(sc, 6.6, 0.8, (0, 3.2, 0), "brass", 0.3)

    def neck(p):
        r = np.interp(p[:, 1], [0, 2.4, 6.0, 8.6, 9.6], [5.6, 3.0, 1.9, 2.6, 3.4])
        return np.maximum(np.hypot(p[:, 0], p[:, 2]) - r, np.abs(p[:, 1] - 4.8) - 4.8) * 0.7

    add(sc, neck, "brass", (0, 3.6, 0), paint=worn("brass", 5, 0.2, 0.8))
    kw = dict(at=at, R=R)
    add(sc, lambda p: sd_ellipsoid(p - [-1.6, 0, 0], (4.8, 3.4, 4.0)) * 0.9, "brass", **kw, paint=worn("brass", 8, 0.18, 0.8, chip="gunmetal", chip_at=0.7))
    add(sc, lambda p: np.maximum(cyl_x(p - [6.4, 0, 0], 1.7, 5.4, 0.3), _bore(p, 9.6, 1.15)), "chrome", **kw)
    for x in (3.6, 6.2, 8.8):
        add(sc, lambda p, x=x: ring_x(p - [x, 0, 0], 1.5, 2.5, 0.42, 0.15), "gold", obj=50 + int(x), **kw)
    for i in range(3):
        a = math.radians(90 + i * 120)
        turn = rot(pitch=math.degrees(a))

        def blade(p, turn=turn):
            q = (p - [0, 0, 0]) @ turn
            lean = q[:, 1] - 2.0 - 0.34 * (q[:, 0] - 9.6)
            wide = np.interp(q[:, 0], [9.0, 11.4, 13.6], [1.5, 2.3, 1.3])
            return np.maximum(np.maximum(np.abs(lean) - 0.35, np.abs(q[:, 2]) - wide), np.abs(q[:, 0] - 11.3) - 2.3) * 0.7
        add(sc, blade, "chrome", obj=60 + i, **kw)
    add(sc, lambda p: np.maximum(sd_ring(p - [-2.0, 4.6, 0], 2.5, 3.5, 1.5, 0.3), -(p[:, 1] - 3.0)), "gold", **kw)
    spots = [(0, 0), (1.7, 0), (-1.7, 0), (0.9, 1.5), (-0.9, 1.5), (0.9, -1.5), (-0.9, -1.5)]
    add(sc, lambda p: np.min([np.linalg.norm(p - [-2.0 + x, 6.4, z], axis=-1) - 1.05 for x, z in spots]
                             + [np.linalg.norm(p - [-2.0 + x, 7.9, z], axis=-1) - 1.05 for x, z in ((0, 0.9), (0.9, -0.6), (-0.9, -0.6))], axis=0),
        "chrome", obj=66, **kw)


@aimed("ballista", 104, 96, 13.6, 15.8, zoom=1.3)
def ballista(sc, R, at):
    box(sc, (9.4, 1.1, 1.6), (0, 1.1, 0), "wood", 0.3, R=rot(yaw=45), paint=grain("wood", 0, 3))
    box(sc, (9.4, 1.1, 1.6), (0, 1.1, 0), "wood", 0.3, R=rot(yaw=-45), paint=grain("wood", 0, 4))
    for i, deg in enumerate((45, 135, 225, 315)):
        a = math.radians(deg)
        rod(sc, (math.cos(a) * 7.8, 2.0, math.sin(a) * 7.8), (math.cos(a) * 1.4, 9.4, math.sin(a) * 1.4), 0.85, "wood", obj=90 + i, paint=grain("wood", 1, 5 + i))
    cyl(sc, 1.9, 4.8, (0, 6.6, 0), "wood", paint=grain("wood", 1, 9))
    cyl(sc, 2.7, 0.7, (0, 11.4, 0), "iron", paint=rusty("iron", 3, 0.4))
    kw = dict(at=at, R=R)
    add(sc, lambda p: np.maximum(sd_box(p - [0.6, 0, 0], (10.4, 1.1, 1.7), 0.3), -(np.hypot(p[:, 1] - 1.3, p[:, 2]) - 0.75)), "wood", **kw,
        paint=grain("wood", 0, 12))
    for x in (-6.4, 2.2):
        add(sc, lambda p, x=x: sd_box(p - [x, -0.1, 0], (0.6, 1.3, 1.95), 0.2), "iron", obj=50 + int(x), **kw, paint=rusty("iron", 14, 0.4))
    for s in (-1, 1):
        add(sc, lambda p, s=s: np.maximum(sd_box(p - [6.4, 0.6, s * 3.7], (1.9, 3.1, 1.6), 0.3), -sd_box(p - [6.4, 0.6, s * 3.7], (3, 2.1, 0.9))), "iron",
            obj=60 + s, **kw, paint=rusty("iron", 16 + s, 0.35))
        add(sc, lambda p, s=s: sd_cyl(p - [6.4, 0.6, s * 3.7], 1.15, 2.7, 0.2), "rope", obj=63 + s, **kw,
            paint=lambda pl, pw, n: (None, 0.7 + 0.5 * np.abs(np.sin(pl[:, 1] * 3.0 + pl[:, 0]))))
        add(sc, lambda p, s=s: np.minimum(sd_capsule(p, (6.4, 0.7, s * 3.7), (5.2, 0.9, s * 8.4), 0.95), sd_capsule(p, (5.2, 0.9, s * 8.4), (2.4, 1.0, s * 12.4), 0.7)),
            "wood", obj=66 + s, **kw, paint=grain("wood", 2, 18 + s))
        add(sc, lambda p, s=s: sd_ellipsoid(p - [2.4, 1.0, s * 12.4], (0.9, 1.0, 0.9)), "iron", obj=69 + s, **kw)
        add(sc, lambda p, s=s: sd_capsule(p, (2.4, 1.0, s * 12.4), (-5.4, 1.4, 0), 0.32), "rope", obj=72 + s, **kw)
    add(sc, lambda p: sd_capsule(p, (-5.6, 1.6, 0), (12.4, 1.6, 0), 0.6), "cutwood", **kw)
    add(sc, lambda p: np.maximum(np.abs(p[:, 1] - 1.6) + np.abs(p[:, 2]) * 0.62 - np.interp(p[:, 0], [11.4, 12.6, 16.4], [0.2, 1.7, 0.0]),
                                 np.abs(p[:, 0] - 13.9) - 2.5) * 0.6, "blade", **kw)
    for s in (-1, 1):
        add(sc, lambda p, s=s: np.maximum(sd_box(p - [-4.4, 1.9, s * 0.9], (1.7, 0.16, 0.8), 0.1), -(p[:, 0] + 6.4)), "red", obj=80 + s, **kw)
    add(sc, lambda p: sd_capsule(p, (-8.4, 0.2, -3.0), (-8.4, 0.2, 3.0), 1.1), "wood", **kw)
    for s in (-1, 1):
        add(sc, lambda p, s=s: np.minimum(sd_box(p - [-8.4, 0.2, s * 3.4], (2.6, 0.4, 0.4), 0.2), sd_box(p - [-8.4, 0.2, s * 3.4], (0.4, 2.6, 0.4), 0.2)),
            "iron", obj=84 + s, **kw)


@aimed("laser_tower", 88, 96, 16.6, 12.8)
def laser_tower(sc, R, at):
    cyl(sc, 8.4, 1.2, (0, 1.2, 0), "enamel", 0.5, paint=worn("enamel", 3, 0.14, 0.7, chip="steel", chip_at=0.72))
    cyl(sc, 6.2, 0.8, (0, 3.0, 0), "gunmetal", 0.3)

    def mast(p):
        r = 3.6 - 0.1 * p[:, 1]
        return np.maximum(np.maximum(np.abs(p[:, 0]), np.abs(p[:, 2])) * 0.82 + np.hypot(p[:, 0], p[:, 2]) * 0.18 - r, np.abs(p[:, 1] - 5.0) - 5.4) * 0.85

    add(sc, mast, "enamel", (0, 3.2, 0), paint=worn("enamel", 5, 0.12, 0.7, extra=lambda pl, n, m, mult: (
        m, mult * np.where(np.abs(np.mod(pl[:, 1], 3.6) - 1.8) < 0.16, 0.6, 1.0))))
    for i, (x, z) in enumerate(((-3.8, 2.2), (3.8, 2.2), (0, -4.0))):
        rod(sc, (x * 1.3, 2.4, z * 1.3), (x * 0.8, 13.0, z * 0.8), 0.6, "copper", obj=90 + i)
    kw = dict(at=at, R=R)

    def trim(pl, n, m, mult):
        side = np.abs(n[:, 2]) > 0.6
        m[side & (np.abs(pl[:, 1] - 0.3 - 0.14 * pl[:, 0]) < 0.45) & (pl[:, 0] > -4.0)] = "red"
        return m, mult

    add(sc, lambda p: sd_box(p - [-0.6, 0.2, 0], (5.0, 2.4, 2.6), 1.1), "enamel", **kw, paint=worn("enamel", 7, 0.1, 0.7, extra=trim))
    for i in range(5):
        add(sc, lambda p, i=i: sd_box(p - [-6.4 - i * 0.95, 0.4, 0], (0.24, 3.0 - 0.16 * i, 3.1 - 0.16 * i), 0.1), "black", obj=50 + i, **kw)
    add(sc, lambda p: np.maximum(cyl_x(p - [7.0, 0.2, 0], 2.3, 3.0, 0.4), _bore(p, 8.4, 1.7, 0.2)), "gunmetal", **kw)
    add(sc, lambda p: ring_x(p - [9.7, 0.2, 0], 1.7, 2.6, 0.45, 0.2), "chrome", **kw)
    add(sc, lambda p: sd_ellipsoid(p - [9.0, 0.2, 0], (1.2, 1.7, 1.7)) * 0.9, "lamp", **kw)
    add(sc, lambda p: sd_capsule(p, (9.6, 0.2, 0), (12.6, 0.2, 0), 0.3), "lamp", **kw)
    add(sc, lambda p: cyl_x(p - [0.4, 3.6, 0], 0.9, 2.6, 0.3), "gunmetal", **kw)
    add(sc, lambda p: cyl_x(p - [3.0, 3.6, 0], 0.7, 0.25, 0.1), "lamp", **kw)
    return light(sc, "lamp", GLOW_RED, lambda x, y, l: 0.86, glow_at=_glint(at, R, (10.4, 0.2, 0)), radius=8, color="#ff3428", strength=0.55)


@aimed("missile_rack", 96, 100, 16.4, 9.6, zoom=1.3)
def missile_rack(sc, R, at):
    cyl(sc, 9.2, 1.3, (0, 1.3, 0), "gunmetal", 0.5, paint=worn("gunmetal", 3, 0.24, chip="steel", chip_at=0.68))
    cyl(sc, 6.4, 0.8, (0, 3.2, 0), "hazard", 0.3, paint=stripes(width=2.0, along=(0, 1), seed=4))
    cyl(sc, 3.0, 4.0, (0, 7.4, 0), "olive", 0.4, paint=worn("olive", 5, 0.2, chip="steel", chip_at=0.68))
    kw = dict(at=at, R=R)
    for s in (-1, 1):
        add(sc, lambda p, s=s: sd_box(p - [-0.6, -2.0, s * 5.7], (2.2, 4.0, 0.7), 0.4), "gunmetal", obj=40 + s, **kw)
        add(sc, lambda p, s=s: sd_cyl((p - [-0.6, 0.0, s * 6.3])[:, [0, 2, 1]], 1.4, 0.7, 0.2), "steel", obj=43 + s, **kw)
    add(sc, lambda p: sd_box(p - [-0.6, -5.4, 0], (2.4, 0.8, 6.2), 0.4), "gunmetal", **kw)
    tilt = R @ rot(roll=20)
    kw = dict(at=at, R=tilt)
    cells_ = [(y, z) for y in (1.9, -1.9) for z in (-3.2, 0.0, 3.2)]

    def rack(p):
        body = sd_box(p, (6.4, 4.0, 5.1), 0.4)
        for y, z in cells_:
            body = np.maximum(body, _bore(p, 2.0, 1.35, y, z))
        return body * 0.9

    def stencil(pl, n, m, mult):
        rim = (pl[:, 0] > 5.0) & (np.abs(n[:, 0]) < 0.7) & (np.maximum(np.abs(pl[:, 1]) - 4.0, np.abs(pl[:, 2]) - 5.1) > -0.5)
        m[rim] = "hazard"
        inner = np.min([np.hypot(pl[:, 1] - y, pl[:, 2] - z) for y, z in cells_], axis=0) < 1.4
        bar = (np.abs(n[:, 1]) > 0.7) & (np.abs(np.abs(pl[:, 2]) - 2.5) < 0.3)
        return m, mult * np.where(inner & (pl[:, 0] > 1.8), 0.3, 1.0) * np.where(bar, 0.6, 1.0)

    add(sc, rack, "olive", **kw, paint=worn("olive", 9, 0.22, 0.6, chip="rust", chip_at=0.67, extra=stencil))
    for i, (y, z) in enumerate(cells_):
        add(sc, lambda p, y=y, z=z: sd_ellipsoid(p - [5.0, y, z], (2.6, 1.05, 1.05)) * 0.8, "red", obj=60 + i, **kw)
        add(sc, lambda p, y=y, z=z: cyl_x(p - [4.0, y, z], 1.12, 0.6, 0.1), "enamel", obj=66 + i, **kw)
    for y in (-2.0, 2.0):
        add(sc, lambda p, y=y: cyl_x(p - [-6.8, y, 0], 1.0, 0.8, 0.2), "black", obj=74 + int(y), **kw)
    add(sc, lambda p: sd_box(p - [1.6, 5.0, 0], (1.4, 1.0, 1.2), 0.3), "gunmetal", **kw)
    add(sc, lambda p: cyl_x(p - [3.2, 5.0, 0], 0.7, 0.3, 0.1), "lamp", **kw)
    return light(sc, "lamp", GLOW_AMBER, lambda x, y, l: 0.8, glow_at=tuple(np.array(at) + tilt @ np.array([3.4, 5.0, 0])), radius=4, color="#ffb040", strength=0.35)


@aimed("flak_gun", 100, 100, 13.4, 18.0, zoom=1.3)
def flak_gun(sc, R, at):
    for i, yaw in enumerate((45, -45)):
        box(sc, (11.0, 1.0, 1.5), (0, 1.8, 0), "olive", 0.3, R=rot(yaw=yaw), obj=90 + i, paint=worn("olive", 3 + i, 0.24, chip="rust", chip_at=0.64))
    for i, deg in enumerate((45, 135, 225, 315)):
        a = math.radians(deg)
        cyl(sc, 1.9, 0.5, (math.cos(a) * 10.4, 0.5, math.sin(a) * 10.4), "gunmetal", obj=94 + i)
        cyl(sc, 0.7, 1.7, (math.cos(a) * 10.4, 3.0, math.sin(a) * 10.4), "chrome", obj=98 + i)
    cyl(sc, 4.4, 1.6, (0, 4.2, 0), "olive", 0.4, paint=worn("olive", 8, 0.24, chip="steel", chip_at=0.66))
    cyl(sc, 2.4, 3.0, (0, 8.0, 0), "gunmetal")
    kw = dict(at=at, R=R)
    add(sc, lambda p: sd_box(p - [-2.6, 0, 0], (3.6, 1.9, 3.4), 0.6), "olive", **kw, paint=worn("olive", 9, 0.22, chip="steel", chip_at=0.68))
    tilt = R @ rot(roll=13)
    tk = dict(at=at, R=tilt)
    for i, z in enumerate((-1.9, 1.9)):
        add(sc, lambda p, z=z: cyl_x(p - [6.6, 0.7, z], 0.85, 8.4, 0.2), "black", obj=50 + i, **tk)
        add(sc, lambda p, z=z: cyl_x(p - [3.4, 0.7, z], 1.35, 3.0, 0.3), "gunmetal", obj=52 + i, **tk)

        def funnel(p, z=z):
            r = np.hypot(p[:, 1] - 0.7, p[:, 2] - z)
            flare = np.interp(p[:, 0], [14.4, 18.2], [0.9, 2.0])
            return np.maximum(np.maximum(r - flare, np.abs(p[:, 0] - 16.3) - 1.9), -np.maximum(r - flare * 0.72, 16.2 - p[:, 0])) * 0.8
        add(sc, funnel, "steel", obj=54 + i, **tk, paint=worn("steel", 11 + i, 0.24, chip="black", chip_at=0.62))
        for j in range(3):
            add(sc, lambda p, z=z, j=j: sd_box(p - [-2.6 - 0.5 * j, 2.6 + j * 1.1, z], (1.6, 0.42, 0.75), 0.2), "brass" if j % 2 == 0 else "gunmetal", obj=60 + i * 4 + j, **kw)
    add(sc, lambda p: ring_x(p - [2.4, 4.4, 0], 1.5, 2.1, 0.22, 0.1), "steel", **kw)
    add(sc, lambda p: np.minimum(sd_box(p - [2.4, 4.4, 0], (0.2, 1.7, 0.16), 0.1), sd_box(p - [2.4, 4.4, 0], (0.2, 0.16, 1.7), 0.1)), "steel", **kw)
    for s in (-1, 1):
        add(sc, lambda p, s=s: sd_box(p - [1.2, 0.8, s * 5.0], (0.4, 3.0, 1.9), 0.3), "olive", obj=70 + s, **kw, paint=worn("olive", 15 + s, 0.24, chip="rust", chip_at=0.62))
    add(sc, lambda p: sd_box(p - [-7.2, -2.2, 0], (1.6, 0.5, 1.8), 0.4), "bark", **kw)
    add(sc, lambda p: sd_capsule(p, (-7.0, -2.6, 0), (-3.0, -3.2, 0), 0.6), "gunmetal", **kw)


@aimed("bulldozer_cannon", 92, 88, 11.6, 13.0, zoom=1.3)
def bulldozer_cannon(sc, R, at):
    base = np.array([at[0], 0.0, at[2]])
    kw = dict(at=tuple(base), R=R)

    def treads(pl, n, m, mult):
        around = np.where(np.abs(n[:, 1]) > np.abs(n[:, 0]), pl[:, 0], pl[:, 1])
        return m, mult * np.where((np.abs(n[:, 2]) < 0.7) & (np.mod(around, 1.9) < 0.7), 0.5, 1.0)

    for s in (-1, 1):
        add(sc, lambda p, s=s: sd_box(p - [-0.6, 2.7, s * 6.4], (8.8, 2.7, 1.9), 2.4), "rubber", obj=40 + s, **kw, paint=worn("rubber", 4 + s, 0.3, extra=treads))
        for x in (-6.0, -0.6, 4.8):
            add(sc, lambda p, s=s, x=x: sd_cyl((p - [x, 2.7, s * 8.0])[:, [0, 2, 1]], 1.7, 0.6, 0.2), "hazard", obj=43 + s, **kw,
                paint=worn("hazard", 6, 0.24, chip="rust", chip_at=0.6))
    add(sc, lambda p: sd_box(p - [-1.4, 5.4, 0], (6.6, 2.0, 5.2), 0.8), "hazard", **kw, paint=worn("hazard", 8, 0.2, 0.7, chip="gunmetal", chip_at=0.68))

    def blade(p):
        q = p - [10.4, 3.4, 0]
        curve = q[:, 0] - 0.09 * q[:, 1] ** 2
        return np.maximum(np.abs(curve) - 0.6, np.maximum(np.abs(q[:, 1]) - 3.4, np.abs(q[:, 2]) - 8.2)) * 0.75

    add(sc, blade, "steel", **kw, paint=worn("steel", 9, 0.28, 0.6, chip="rust", chip_at=0.6, extra=lambda pl, n, m, mult: (
        np.where(pl[:, 1] > 5.2, "hazard", m), mult)))
    for s in (-1, 1):
        add(sc, lambda p, s=s: sd_capsule(p, (3.0, 3.6, s * 4.4), (9.8, 2.6, s * 4.4), 0.7), "gunmetal", obj=50 + s, **kw)
    kw = dict(at=at, R=R @ rot(roll=8))

    def tube(p):
        r = np.hypot(p[:, 1], p[:, 2])
        out = np.interp(p[:, 0], [-6.0, -2.0, 8.0, 11.0], [4.6, 4.8, 3.9, 4.3])
        return np.maximum(np.maximum(r - out, np.abs(p[:, 0] - 2.6) - 8.6), _bore(p, 4.0, 2.9)) * 0.85

    def bands(pl, n, m, mult):
        r = np.hypot(pl[:, 1], pl[:, 2])
        inside = r < 3.1
        stripe = (np.abs(pl[:, 0] - 2.4) < 1.9) & ~inside
        m[stripe] = "hazard"
        m[stripe & (np.mod((pl[:, 0] + np.arctan2(pl[:, 2], pl[:, 1]) * 4.0) / 3.1, 1.0) < 0.5)] = "black"
        return m, mult * np.where(inside, 0.25, 1.0)

    add(sc, tube, "gunmetal", **kw, paint=worn("gunmetal", 11, 0.2, 0.7, chip="steel", chip_at=0.68, extra=bands))
    add(sc, lambda p: ring_x(p - [10.4, 0, 0], 3.0, 4.9, 0.9, 0.4), "steel", **kw)
    add(sc, lambda p: sd_ellipsoid(p - [-6.6, 0, 0], (2.2, 2.8, 2.8)) * 0.9, "steel", **kw)
    add(sc, lambda p: sd_capsule(p, (-6.0, 8.0, 3.8), (-6.0, 13.6, 3.8), 0.8), "black", at=tuple(base), R=R)


@aimed("napalm_mortar", 84, 88, 9.0, 12.0, frames=16)
def napalm_mortar(sc, R, at):
    cyl(sc, 9.6, 1.0, (0, 1.0, 0), "iron", 0.4, paint=rusty("iron", 3, 0.4, extra=lambda pl, n, m, mult: (
        m, mult * np.where(np.abs(np.hypot(pl[:, 0], pl[:, 2]) - 8.4) < 0.3, 0.55, 1.0))))
    rivets(sc, [(math.cos(i * math.pi / 4) * 8.8, 2.1, math.sin(i * math.pi / 4) * 8.8) for i in range(8)], 0.6)
    base = np.array([at[0], 0.0, at[2]])
    up = R @ np.array([math.cos(math.radians(64)), math.sin(math.radians(64)), 0.0])
    foot = base + [0, 3.0, 0] - R @ np.array([2.0, 0, 0])
    side = np.cross(up, [0.0, 1.0, 0.0])
    side /= np.linalg.norm(side)
    T = np.stack([side, up, np.cross(side, up)], -1)

    def tube(p):
        r = np.hypot(p[:, 0], p[:, 2])
        out = np.interp(p[:, 1], [0, 3, 11, 14.4], [4.0, 4.0, 3.2, 4.2])
        return np.maximum(np.maximum(r - out, np.abs(p[:, 1] - 7.2) - 7.2), -np.maximum(r - 2.5, 8.0 - p[:, 1])) * 0.85

    def scorched(pl, n, m, mult):
        r = np.hypot(pl[:, 0], pl[:, 2])
        a = np.arctan2(pl[:, 2], pl[:, 0])
        flame = pl[:, 1] < 6.4 + 2.2 * np.abs(np.sin(a * 2.5)) + 0.9 * np.sin(a * 7)
        m[flame & (r > 2.6)] = "hazard"
        m[(pl[:, 1] < 4.6 + 1.9 * np.abs(np.sin(a * 2.5 + 0.4))) & (r > 2.6)] = "red"
        soot = pl[:, 1] > 12.4 - 2.4 * fbm(pl * 0.5, 2, seed=5)
        m[soot | (r < 2.6)] = "black"
        return m, mult * np.where(r < 2.6, 0.35, 1.0)

    add(sc, tube, "orange", tuple(foot), R=T, paint=worn("orange", 5, 0.2, 0.7, chip="iron", chip_at=0.7, extra=scorched))
    add(sc, lambda p: sd_ring(p - [0, 14.2, 0], 2.4, 4.5, 0.6, 0.3), "gunmetal", tuple(foot), R=T)
    ball(sc, (3.4, 2.4, 3.4), tuple(foot), "gunmetal")
    for i, s in enumerate((-1, 1)):
        spot = base + R @ np.array([-5.4, 0, s * 3.6])
        cyl(sc, 2.6, 4.2, tuple(spot + [0, 6.0, 0]), "red", 0.8, obj=60 + i, paint=worn("red", 9 + i, 0.24, chip="rust", chip_at=0.62, extra=lambda pl, n, m, mult: (
            np.where(np.abs(np.abs(pl[:, 1]) - 2.0) < 0.35, "gunmetal", m), mult)))
        cyl(sc, 0.8, 0.7, tuple(spot + [0, 10.6, 0]), "brass", 0.2, obj=64 + i)
        rod(sc, spot + [0, 11.0, 0], foot + up * 5.0 + R @ np.array([-2.0, 0, s * 2.4]), 0.55, "rubber", obj=68 + i)
    tip = foot + up * 14.6 + R @ np.array([0, 0, 4.2])
    rod(sc, foot + up * 7.0 + R @ np.array([0, 0, 4.0]), tip, 0.55, "brass", obj=72)
    spike(sc, tip, tip + [0, 3.4, 0], 0.9, "lamp", obj=73)
    return light(sc, "lamp", GLOW_AMBER, lambda x, y, l: 0.75, glow_at=tuple(tip + [0, 1.6, 0]), radius=6, color="#ff9a30", strength=0.5)


@aimed("mounted_gun", 96, 92, 14.2, 19.0, zoom=1.3)
def mounted_gun(sc, R, at):
    cyl(sc, 11.4, 1.2, (0, 1.2, 0), "gunmetal", 0.4, paint=worn("gunmetal", 3, 0.26, 0.5, chip="steel", chip_at=0.6), bump=lambda p: 0.3 * np.sin(p[:, 0] * 2.0) * np.sin(p[:, 2] * 2.0))
    add(sc, lambda p: sd_torus(p, 11.4, 0.7), "hazard", (0, 2.2, 0), paint=lambda pl, pw, n: (
        np.where(np.mod(np.arctan2(pl[:, 2], pl[:, 0]) * 11.4 / 3.6, 1.0) < 0.5, "hazard", "black"), None))
    for i, deg in enumerate((30, 150, 270)):
        a = math.radians(deg)
        rod(sc, (math.cos(a) * 6.0, 2.4, math.sin(a) * 6.0), (0, 8.4, 0), 0.9, "olive", obj=90 + i)
    cyl(sc, 1.9, 5.0, (0, 7.4, 0), "gunmetal")
    kw = dict(at=at, R=R)
    for i, z in enumerate((-1.7, 1.7)):
        add(sc, lambda p, z=z: sd_box(p - [-2.2, 0.2, z], (4.2, 1.5, 1.1), 0.3), "gunmetal", obj=50 + i, **kw, paint=worn("gunmetal", 6 + i, 0.2, chip="steel", chip_at=0.68))
        add(sc, lambda p, z=z: cyl_x(p - [7.0, 0.4, z], 1.15, 5.2, 0.2), "black", obj=52 + i, **kw, paint=lambda pl, pw, n: (
            None, np.where((np.abs(np.mod(pl[:, 0], 1.8) - 0.9) < 0.45) & (np.abs(pl[:, 1] - 0.4) < 0.7), 0.35, 1.25)))
        add(sc, lambda p, z=z: cyl_x(p - [14.8, 0.4, z], 0.7, 3.0, 0.15), "gunmetal", obj=54 + i, **kw)
        add(sc, lambda p, z=z: cyl_x(p - [18.4, 0.4, z], 1.0, 1.0, 0.2), "steel", obj=56 + i, **kw)
        s = 1 if z > 0 else -1
        add(sc, lambda p, s=s: sd_box(p - [-1.8, 0.4, s * 5.2], (2.6, 2.4, 1.7), 0.4), "olive", obj=58 + i, **kw, paint=worn("olive", 9 + i, 0.24, chip="steel", chip_at=0.68))
        for j in range(3):
            add(sc, lambda p, s=s, j=j: sd_capsule(p - [-1.8, 2.4 - 0.2 * j, s * (4.2 - j * 0.8)], (-1.2, 0, 0), (1.2, 0, 0), 0.5), "brass", obj=70 + i * 3 + j, **kw)
        add(sc, lambda p, z=z: sd_capsule(p, (-6.4, 1.2, z), (-9.4, 0.4, z * 1.4), 0.5), "steel", obj=80 + i, **kw)
        add(sc, lambda p, z=z: sd_capsule(p, (-9.4, 1.8, z * 1.4), (-9.4, -1.0, z * 1.4), 0.75), "rubber", obj=82 + i, **kw)

    def shield(p):
        q = p - [2.6, 2.2, 0]
        bent = q[:, 0] + 0.5 * np.maximum(np.abs(q[:, 2]) - 2.8, 0) + 0.12 * q[:, 1]
        slab = np.maximum(np.maximum(np.abs(bent) - 0.5, np.abs(q[:, 1]) - 4.6), np.abs(q[:, 2]) - 6.8)
        holes = np.minimum(np.minimum(np.hypot(q[:, 1] + 1.8, q[:, 2] - 1.7), np.hypot(q[:, 1] + 1.8, q[:, 2] + 1.7)) - 1.5,
                           np.maximum(np.abs(q[:, 1] - 2.2) - 0.8, np.abs(q[:, 2]) - 2.6))
        return np.maximum(slab, -holes) * 0.75

    add(sc, shield, "olive", **kw, paint=worn("olive", 14, 0.24, 0.6, chip="rust", chip_at=0.66))


@aimed("chain_winch", 92, 92, 13.0, 13.4, zoom=1.3)
def chain_winch(sc, R, at):
    cyl(sc, 9.4, 1.3, (0, 1.3, 0), "iron", 0.5, paint=rusty("iron", 3, 0.36))
    cyl(sc, 6.6, 0.8, (0, 3.2, 0), "hazard", 0.3, paint=stripes(width=2.1, along=(0, 1), seed=6))
    cyl(sc, 3.2, 2.8, (0, 6.0, 0), "gunmetal", 0.4)
    kw = dict(at=at, R=R)
    add(sc, lambda p: sd_box(p - [-1.4, -3.0, 0], (6.4, 1.0, 5.2), 0.4), "gunmetal", **kw, paint=worn("gunmetal", 5, 0.24, chip="rust", chip_at=0.64))
    for s in (-1, 1):
        add(sc, lambda p, s=s: np.maximum(sd_cyl((p - [-1.0, 0.8, s * 4.4])[:, [0, 2, 1]], 4.7, 0.6, 0.3), -(p[:, 1] + 3.4)), "red", obj=50 + s, **kw,
            paint=worn("red", 7 + s, 0.24, chip="iron", chip_at=0.64, extra=lambda pl, n, m, mult: (
                m, mult * np.where(np.abs(np.hypot(pl[:, 0] + 1.0, pl[:, 1] - 0.8) - 3.6) < 0.25, 0.6, 1.0))))
        add(sc, lambda p, s=s: sd_cyl((p - [-1.0, 0.8, s * 5.2])[:, [0, 2, 1]], 1.4, 0.5, 0.2), "chrome", obj=53 + s, **kw)

    def wound(p):
        q = p - [-1.0, 0.8, 0]
        r = np.hypot(q[:, 0], q[:, 1])
        a = np.arctan2(q[:, 1], q[:, 0])
        links = 0.55 * np.abs(np.sin(a * 5 + np.floor(q[:, 2] / 1.6) * 1.3)) + 0.45 * np.abs(np.cos(q[:, 2] * math.pi / 1.6))
        return np.maximum(r - 2.9 - links, np.abs(q[:, 2]) - 3.9) * 0.6

    add(sc, wound, "steel", **kw, paint=lambda pl, pw, n: (None, 0.6 + 0.55 * np.abs(np.sin(np.arctan2(pl[:, 1] - 0.8, pl[:, 0] + 1.0) * 5 + np.floor(pl[:, 2] / 1.6) * 1.3))))
    for s in (-1, 1):
        add(sc, lambda p, s=s: sd_capsule(p, (1.6, -2.0, s * 2.6), (9.4, 1.0, s * 1.3), 0.75), "hazard", obj=60 + s, **kw,
            paint=worn("hazard", 11 + s, 0.22, chip="iron", chip_at=0.62))
    add(sc, lambda p: sd_cyl((p - [9.4, 1.0, 0])[:, [0, 2, 1]], 2.0, 0.8, 0.3), "steel", **kw)
    for i in range(6):
        t = i / 5
        add(sc, lambda p, t=t, i=i: sd_ellipsoid(p - [1.8 + 7.0 * t, 3.6 - 0.6 * t, 0], (0.95, 0.35 + 0.35 * (i % 2), 0.7 - 0.35 * (i % 2))) * 0.7, "chrome", obj=64 + i, **kw)

    def hook(p):
        q = p - [12.6, 1.4, 0]
        shank = sd_capsule(q, (-2.0, 0, 0), (1.4, 0, 0), 0.75)
        d = shank
        for s in (-1, 1):
            d = np.minimum(d, sd_capsule(q, (1.6, 0, 0), (0.2, 0.2, s * 2.6), 0.6))
        return d

    add(sc, hook, "blade", **kw)
    add(sc, lambda p: sd_box(p - [-7.2, -0.4, 0], (1.9, 2.0, 3.0), 0.5), "gunmetal", **kw, paint=worn("gunmetal", 15, 0.2, extra=lambda pl, n, m, mult: (
        m, mult * np.where(np.mod(pl[:, 2], 1.2) < 0.5, 0.5, 1.0))))
    add(sc, lambda p: sd_capsule(p, (-7.6, 1.4, 2.0), (-7.6, 4.6, 2.0), 0.6), "rust", **kw)


@prop("rocket_round", 44, 48, frames=16, zoom=1.0, exposure=1.8)
def rocket_round(k):
    sc = scene()
    kw = dict(R=_flying(k, 16))
    add(sc, lambda p: cyl_x(p - [-0.6, 0, 0], 1.5, 4.6, 0.2), "enamel", **kw, paint=lambda pl, pw, n: (
        np.where(np.abs(pl[:, 0] - 1.8) < 0.7, "red", "enamel"), None))
    add(sc, lambda p: sd_ellipsoid(p - [3.8, 0, 0], (3.4, 1.5, 1.5)) * 0.8, "red", **kw)
    for i in range(4):
        fin = rot(pitch=45 + i * 90)
        add(sc, lambda p, fin=fin: sd_box((p - [-4.4, 0, 0]) @ fin - [0, 1.9, 0], (1.2, 1.3, 0.3), 0.1), "gunmetal", obj=40 + i, **kw)
    add(sc, lambda p: np.maximum(np.hypot(p[:, 1], p[:, 2]) - np.interp(p[:, 0], [-10.4, -5.2], [0.1, 1.3]), np.abs(p[:, 0] + 7.8) - 2.6) * 0.7, "lamp", **kw)
    tail = _flying(k, 16) @ np.array([-7.0, 0, 0])
    return sc, light(sc, "lamp", GLOW_AMBER, lambda x, y, l: 0.85, glow_at=tuple(tail), radius=6, color="#ffa040", strength=0.5)


@prop("napalm_round", 44, 48, frames=16, zoom=1.0, exposure=1.8)
def napalm_round(k):
    sc = scene()
    kw = dict(R=_flying(k, 16))
    add(sc, lambda p: sd_ellipsoid(p, (3.6, 2.7, 2.7)) * 0.9, "red", **kw, paint=lambda pl, pw, n: (
        np.where(np.abs(pl[:, 0]) < 0.6, "gunmetal", "red"), None))
    add(sc, lambda p: cyl_x(p - [3.6, 0, 0], 0.9, 0.8, 0.2), "brass", **kw)

    def flame(p):
        lick = 0.5 * np.sin(p[:, 0] * 1.4 + k)
        r = np.hypot(p[:, 1] - lick * 0.6, p[:, 2])
        return np.maximum(r - np.interp(p[:, 0], [-10.0, -6.0, -2.4], [0.1, 1.7, 2.3]), np.abs(p[:, 0] + 6.2) - 3.8) * 0.6

    add(sc, flame, "lamp", **kw)
    tail = _flying(k, 16) @ np.array([-5.6, 0, 0])
    return sc, light(sc, "lamp", GLOW_AMBER, lambda x, y, l: 0.5 + 0.5 * min(l, 1.0), glow_at=tuple(tail), radius=8, color="#ff8020", strength=0.55)


@prop("cannonball", 44, 52, frames=8, zoom=1.0, exposure=1.7)
def cannonball(k):
    """Turning as it flies, so its scars show."""
    sc = scene()
    R = rot(yaw=-20, pitch=k * 45, roll=18)

    def scars(pl, n, m, mult):
        dent = cells(pl * 0.28 + 3, 7)[0] > 0.78
        band = np.abs(pl[:, 0]) < 0.35
        m[band] = "steel"
        return m, mult * np.where(dent, 0.62, 1.0)

    add(sc, lambda p: np.linalg.norm(p, axis=-1) - 6.6, "iron", R=R, paint=worn("iron", 5, 0.3, 0.5, chip="rust", chip_at=0.64, extra=scars), bump=pits(6, 0.7, 0.5))
    return sc


if __name__ == "__main__":
    for name, (head, tip) in MUZZLES.items():
        print('"%s": "head": %s, "tip": %s' % (name, head, tip))
