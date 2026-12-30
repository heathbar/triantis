"""Turret art, rendered with the junkyard's ray-marcher (pixel-art/junkyard/
pixr.py) like the other equipment, not put through any act's grade.

  turret.png               the Engineer's Turret (scripts/equipment/turret.gd,
                           also in the tutorial): a sentry
                           gun on a folding tripod. Its head is safety-yellow
                           armour round a six-barrel rotary gun, with a belt-fed
                           ammo can on its side and a red sensor eye on top.
  mounted-turret.png       the gun in a Campaign gun port (scripts/braid/
                           braid_turret.gd): a twin heavy machine gun on a
                           pedestal, behind a curved armour shield, fed brass
                           belts from an ammo box each side, spade grips at the
                           back for the gunner.
  mounted-turret-base.png  the steel deck that fills the gun port, with a heavy
                           traverse ring and hazard chevrons on the edge that
                           faces the lane it fires into.

The guns are seen from the game's 3/4 camera, so they can't just be turned
flat: each sheet holds FRAMES frames side by side, frame k aimed at screen
angle k * 360 / FRAMES degrees (0 = right, 90 = down, as Godot's angles).
In every frame the gun's pivot is at the same pixel (printed, and written
into the scripts). The base has 4 frames: facing right, down, left, up.

Siege's gun and flame turrets are the sentry_scene and flame_scene here, but
pixel-art/siege/defense_towers.py draws them.

    python3 pixel-art/equipment/turret.py [sentry] [mount]
"""
import math
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "pixel-art", "junkyard"))
sys.path.insert(0, HERE)

import pixr  # noqa: E402
from pixr import Scene, Shape, sd_box, sd_cyl, sd_capsule, fbm, rot, RIGHT, UP, PHI  # noqa: E402
from equipment_hd import (_mats, emissive, glow, PREV, EQUIP, GUNMETAL, STEEL,  # noqa: E402
                          CHROME)

MISC = os.path.join(ROOT, "assets", "misc")
FRAMES = 32
# Screen y of a world distance along z (toward the camera): the 3/4 squash.
SQUASH = math.sin(PHI)

HAZARD = ["#2a1a0a", "#5c380c", "#9c6410", "#d89814", "#f4c024", "#ffe070", "#fff6c8"]
BLACK_PAINT = ["#0e0e12", "#18181e", "#22222a", "#30303a", "#44444e", "#5c5c66"]
OLIVE = ["#161a0e", "#262c16", "#3a4220", "#52582c", "#6c7038", "#8c8c4c"]
BRASS = ["#2c1c08", "#5a3a10", "#8e6418", "#c09428", "#e4c048", "#fff0a0"]
RUBBER = ["#101014", "#18181e", "#22222a", "#2e2e38", "#3c3c48"]
EYE = ["#2a0004", "#6a0410", "#b0101c", "#ee2c2c", "#ff7a5a", "#ffd8c0"]
DECK = ["#16181c", "#22252a", "#30343a", "#40444a", "#54585c", "#6e7072", "#909090"]
SHIELD = ["#16180e", "#262a18", "#383e24", "#4c5430", "#626a3e", "#7c8450", "#a4aa7c"]
FIRE_RED = ["#2a0806", "#561008", "#8c1c0e", "#c03018", "#e25228", "#f68a50", "#ffd0a0"]
SOOT = ["#0c0a0a", "#181412", "#28201c", "#3c302a", "#54443a", "#74604e"]
PILOT = ["#5a1804", "#b03a08", "#f07818", "#ffb83c", "#ffe88c", "#fffbe0"]
ARMOUR = ["#1c1e24", "#2c3038", "#40444e", "#565a64", "#70747c", "#8e9096", "#b4b4b6"]


def cyl_x(p, r, half, round_=0.0):
    """Cylinder along local x, centred on the origin."""
    return sd_cyl(p[:, [1, 0, 2]], r, half, round_)


def ring_x(p, r_in, r_out, half, round_=0.0):
    """A collar round local x."""
    return pixr.sd_ring(p[:, [1, 0, 2]], r_in, r_out, half, round_)


def world_yaw(screen_angle):
    """The world angle (in the ground plane, 0 = right, toward +z = toward
    the camera) that looks like `screen_angle` on screen."""
    return math.atan2(math.sin(screen_angle) / SQUASH, math.cos(screen_angle))


def head_R(screen_angle):
    # rot(yaw) turns local +x toward -z; the head's +x should point at the
    # world angle t (toward +z for positive t).
    return rot(yaw=-math.degrees(world_yaw(screen_angle)))


def project(center, w, h, p, zoom=1.0):
    p = np.asarray(p, float)
    u, v = p @ RIGHT, p @ UP
    return ((u - center[0]) * zoom + w / 2, -(v - center[1]) * zoom + h / 2)


def center_for(pivot_world, pivot_px, w, h, zoom=1.0):
    """The view centre that puts world point `pivot_world` at pixel `pivot_px`."""
    p = np.asarray(pivot_world, float)
    u, v = p @ RIGHT, p @ UP
    return (u - (pivot_px[0] - w / 2) / zoom, v + (pivot_px[1] - h / 2) / zoom)


def _rim(alpha):
    pad = np.pad(alpha, 1)
    return alpha & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])


def crop_sheet(frames, pivot):
    """Crops every frame to the union of what any frame covers. Returns
    (frames, new pivot)."""
    a = np.zeros(frames[0].shape[:2], bool)
    for f in frames:
        a |= f[..., 3] > 0
    ys, xs = np.nonzero(a)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    return [f[y0:y1, x0:x1] for f in frames], (pivot[0] - x0, pivot[1] - y0)


def write_sheet(frames, path, name, marks=()):
    sheet = np.concatenate(frames, axis=1)
    Image.fromarray(sheet, "RGBA").save(path)
    os.makedirs(PREV, exist_ok=True)
    pic = Image.fromarray(sheet, "RGBA")
    fw = frames[0].shape[1]
    # Previews: on the meadow's grass, in rows of 8, zoomed.
    cols = 8
    rows = math.ceil(len(frames) / cols)
    fh = frames[0].shape[0]
    bg = Image.new("RGBA", (cols * (fw + 2), rows * (fh + 2)), (78, 98, 58, 255))
    for k in range(len(frames)):
        cell = pic.crop((k * fw, 0, (k + 1) * fw, fh))
        bg.alpha_composite(cell, ((k % cols) * (fw + 2) + 1, (k // cols) * (fh + 2) + 1))
        for m in marks:
            x, y = m(k)
            bg.putpixel((int((k % cols) * (fw + 2) + 1 + x), int((k // cols) * (fh + 2) + 1 + y)),
                        (255, 0, 255, 255))
    bg.resize((bg.width * 5, bg.height * 5), Image.NEAREST).save(os.path.join(PREV, name + ".png"))


# --- the Engineer's sentry turret ---------------------------------------------------

HEAD_Y = 14.5        # the head's pivot, above the ground
GUN_TIP = 16.6       # muzzle, forward of the pivot (local x)
GUN_AXIS = (0.0, -0.4, 0.0)  # barrel cluster's axis offset (local y, z) from the pivot
LEGS = (35.0, 155.0, 275.0)  # tripod legs (degrees in the ground plane, 90 = toward camera)
FOOT_R = 10.5
SENTRY_ZOOM = 1.4
EYE_AT = (2.75, 3.4, 0.9)


def add_tripod(sc):
    # Tripod: three splayed tubular legs on rubber feet, a telescoping mast,
    # a clamp collar, and a chrome-rimmed turntable.
    hub_y = 8.0
    for i, deg in enumerate(LEGS):
        a = math.radians(deg)
        d = np.array([math.cos(a), 0.0, math.sin(a)])
        top = np.array([0, hub_y, 0]) + d * 1.6
        foot = d * FOOT_R + np.array([0, 1.0, 0])
        sc.add(Shape(lambda p, t=top, f=foot: sd_capsule(p, t, f, 0.95), "metal", obj=10 + i))
        sc.add(Shape(lambda p: sd_cyl(p, 1.7, 0.55, 0.3), "rubber", at=tuple(d * FOOT_R + [0, 0.55, 0]),
                     obj=20 + i))
        # A hinge knuckle where each leg meets the collar.
        sc.add(Shape(lambda p: pixr.sd_ellipsoid(p, (1.3, 1.3, 1.3)), "metal",
                     at=tuple(np.array([0, hub_y, 0]) + d * 2.2), obj=30 + i))
    sc.add(Shape(lambda p: sd_cyl(p, 1.6, 4.5, 0.3), "chrome", at=(0, 7.5, 0), obj=40))
    sc.add(Shape(lambda p: sd_cyl(p, 2.6, 1.1, 0.5), "metal", at=(0, hub_y, 0), obj=41))
    sc.add(Shape(lambda p: sd_cyl(p, 4.4, 0.7, 0.35), "metal", at=(0, 11.6, 0), obj=42,
                 paint=lambda pl, pw, n: (np.where(np.hypot(pl[:, 0], pl[:, 2]) > 3.7, "chrome", "metal"),
                                         None)))


def sentry_scene(screen_angle):
    mats = _mats(
        armour=(HAZARD, dict(albedo=0.98, ks=0.45, shin=18)),
        stripe=(BLACK_PAINT, dict(albedo=0.9, ks=0.35, shin=16)),
        metal=(GUNMETAL, dict(albedo=1.0, ks=0.55, shin=24)),
        barrel=(BLACK_PAINT, dict(albedo=1.0, ks=0.7, shin=30)),
        chrome=(CHROME, dict(albedo=1.0, ks=0.8, shin=34)),
        can=(OLIVE, dict(albedo=0.95, ks=0.3, shin=14)),
        brass=(BRASS, dict(albedo=1.0, ks=0.8, shin=28)),
        rubber=(RUBBER, dict(albedo=0.9, ks=0.15, shin=8)),
        eye=(EYE, dict(albedo=1.0)),
    )
    sc = Scene(mats)

    add_tripod(sc)
    R = head_R(screen_angle)
    at = (0.0, HEAD_Y, 0.0)

    def head_paint(pl, pw, n):
        x, y, z = pl[:, 0], pl[:, 1], pl[:, 2]
        m = np.array(["armour"] * len(pl), object)
        # The underside is bare gunmetal; a black chevron band round the back.
        m[y < -1.9] = "metal"
        # Two bold black stripes slanting across the back of the cowl.
        chevron = (x < -1.6) & (np.mod((x - z * 0.55) / 2.6, 1.0) < 0.42) & (y >= -1.9)
        m[chevron] = "stripe"
        mult = 0.94 + 0.08 * fbm(pl * 0.8, 3, seed=7)
        # Vent slots along the side panels, and a seam round the cowl.
        vent = (np.abs(z) > 2.9) & (x > -0.5) & (x < 3.0) & (np.abs(np.mod(x, 1.1) - 0.55) < 0.2) & \
               (np.abs(y + 0.2) < 1.0)
        seam = np.abs(y - 0.9) < 0.12
        mult = mult * np.where(vent, 0.45, 1.0) * np.where(seam, 0.7, 1.0)
        # Wear: chipped paint showing gunmetal on the edges.
        chip = (fbm(pl * 1.7, 2, seed=13) > 0.8) & (m == "armour")
        m[chip] = "metal"
        return m, mult

    # Receiver: a rounded armoured box, sloped toward the front.
    def receiver(p):
        box = sd_box(p - [-0.6, 0.0, 0.0], (5.0, 2.6, 3.4), 1.3)
        slope = (p[:, 0] * 0.55 + p[:, 1] - 2.9) / math.hypot(0.55, 1.0)
        return np.maximum(box, slope)

    sc.add(Shape(receiver, "armour", at=at, R=R, paint=head_paint, obj=1))
    # Yoke underneath, sitting on the turntable.
    sc.add(Shape(lambda p: sd_cyl(p - [0, -2.4, 0], 2.4, 0.9, 0.4), "metal", at=at, R=R, obj=2))

    # Six-barrel rotary gun.
    ax = np.array([0.0, GUN_AXIS[1], GUN_AXIS[2]])

    def barrels(p):
        q = p - ax
        d = None
        for k in range(6):
            a = k * math.pi / 3 + 0.3
            off = np.array([0.0, math.cos(a) * 1.25, math.sin(a) * 1.25])
            dk = sd_capsule(q, off + [4.0, 0, 0], off + [GUN_TIP - 0.4, 0, 0], 0.55)
            d = dk if d is None else np.minimum(d, dk)
        return d

    sc.add(Shape(barrels, "barrel", at=at, R=R, obj=3))
    # Clamps and the muzzle ring; the barrel housing coming out of the receiver.
    sc.add(Shape(lambda p: cyl_x(p - ax - [4.9, 0, 0], 2.3, 1.0, 0.35), "metal", at=at, R=R, obj=4))
    sc.add(Shape(lambda p: ring_x(p - ax - [10.2, 0, 0], 0.6, 2.15, 0.5, 0.2), "chrome", at=at, R=R, obj=5))
    sc.add(Shape(lambda p: ring_x(p - ax - [GUN_TIP - 0.6, 0, 0], 1.2, 2.45, 0.7, 0.25), "chrome",
                 at=at, R=R, obj=6))

    # Ammo can on the left side, its brass belt running up into the receiver.
    can_at = np.array([-1.2, -0.9, -5.0])
    sc.add(Shape(lambda p: sd_box(p - can_at, (2.6, 2.3, 1.5), 0.45), "can", at=at, R=R, obj=7,
                 paint=lambda pl, pw, n: (None, np.where(np.abs(pl[:, 1] - can_at[1] - 1.5) < 0.2, 0.6, 1.0)
                                          * (0.94 + 0.1 * fbm(pl * 1.1, 2, seed=3)))))

    def belt(p):
        d = None
        for k in range(4):
            t = k / 3.0
            c = np.array([-0.4 + 0.5 * t, 1.5 + 0.6 * math.sin(t * math.pi), -4.0 + 1.6 * t])
            dk = sd_capsule(p - c, (0, 0, -0.1), (0, 0, 0.1), 0.62)
            d = dk if d is None else np.minimum(d, dk)
        return d

    sc.add(Shape(belt, "brass", at=at, R=R, obj=8))
    # Sensor pod on top, its red eye looking down the barrels.
    sc.add(Shape(lambda p: sd_box(p - [0.6, 3.3, 0.9], (2.0, 1.2, 1.4), 0.5), "metal", at=at, R=R, obj=9))
    sc.add(Shape(lambda p: pixr.sd_ellipsoid(p - [2.5, 3.4, 0.9], (0.7, 0.95, 1.0)), "eye", at=at, R=R,
                 obj=50))
    # A stubby antenna at the back right.
    sc.add(Shape(lambda p: sd_capsule(p, (-4.0, 2.0, 2.2), (-4.6, 6.4, 2.4), 0.42), "rubber", at=at, R=R,
                 obj=51))
    return sc


def sentry_frame(k, w, h, pivot_px):
    a = 2 * math.pi * k / FRAMES
    sc = sentry_scene(a)
    center = center_for((0, HEAD_Y, 0), pivot_px, w, h, SENTRY_ZOOM)
    buf = sc.render(w, h, center, ground=True, zoom=SENTRY_ZOOM)
    img = pixr.to_photo(sc, buf, exposure=1.75, grade_it=False, seed=91 + k)
    light = buf["light"]
    emissive(img, buf, sc, "eye", EYE, lambda x, y: 0.62 + 0.4 * min(light[y, x], 1.0))
    R = head_R(a)
    eye = np.array([0, HEAD_Y, 0]) + R @ np.array(EYE_AT)
    ex, ey = project(center, w, h, eye, SENTRY_ZOOM)
    # Glows only as much as the eye shows (none from behind).
    seen = int((buf["alpha"] & (buf["mat"] == sc.names.index("eye"))).sum())
    if seen:
        glow(img, ex, ey, 4.5, "#ff3a2a", 0.55 * min(1.0, seen / 4.0))
    muzzle = np.array([0, HEAD_Y, 0]) + R @ (np.array([GUN_TIP, 0, 0]) + np.array([0.0, GUN_AXIS[1], GUN_AXIS[2]]))
    return img, project(center, w, h, muzzle, SENTRY_ZOOM)


def sentry():
    w, h = 62, 58
    pivot = (31, 25)
    frames, muzzles = [], []
    for k in range(FRAMES):
        img, m = sentry_frame(k, w, h, pivot)
        frames.append(img)
        muzzles.append((m[0] - pivot[0], m[1] - pivot[1]))
        print("  sentry frame", k, file=sys.stderr)
    frames, pivot = crop_sheet(frames, pivot)
    write_sheet(frames, os.path.join(EQUIP, "turret.png"), "turret",
                marks=[lambda k: pivot, lambda k: (pivot[0] + muzzles[k][0], pivot[1] + muzzles[k][1])])
    fh, fw = frames[0].shape[:2]
    print("turret.png: %d frames of %dx%d, pivot %s" % (FRAMES, fw, fh, pivot))
    print("  muzzle 0 %s, 8 %s, 16 %s, 24 %s" % tuple(
        "(%.1f, %.1f)" % muzzles[i] for i in (0, 8, 16, 24)))
    print("  muzzle = %.2f * (cos t, %.4f sin t) + (0, %.2f), t the world angle; ground under pivot +%.2f" % (
        GUN_TIP * SENTRY_ZOOM, SQUASH, -GUN_AXIS[1] * math.cos(PHI) * SENTRY_ZOOM,
        HEAD_Y * math.cos(PHI) * SENTRY_ZOOM))


# --- Siege's flame turret -------------------------------------------------------------

FLAME_TIP = 13.6     # the nozzle's mouth, forward of the pivot
PILOT_AT = (11.6, -2.7, 0.0)


def flame_scene(screen_angle):
    mats = _mats(
        armour=(FIRE_RED, dict(albedo=0.98, ks=0.45, shin=18)),
        stripe=(BLACK_PAINT, dict(albedo=0.9, ks=0.35, shin=16)),
        hazard=(HAZARD, dict(albedo=0.98, ks=0.4, shin=16)),
        metal=(GUNMETAL, dict(albedo=1.0, ks=0.55, shin=24)),
        soot=(SOOT, dict(albedo=0.95, ks=0.3, shin=12)),
        chrome=(CHROME, dict(albedo=1.0, ks=0.8, shin=34)),
        brass=(BRASS, dict(albedo=1.0, ks=0.8, shin=28)),
        rubber=(RUBBER, dict(albedo=0.9, ks=0.15, shin=8)),
        pilot=(PILOT, dict(albedo=1.0)),
    )
    sc = Scene(mats)
    add_tripod(sc)
    R = head_R(screen_angle)
    at = (0.0, HEAD_Y, 0.0)

    def body_paint(pl, pw, n):
        m = np.array(["armour"] * len(pl), object)
        m[pl[:, 1] < -1.7] = "metal"
        chip = (fbm(pl * 1.7, 2, seed=23) > 0.8) & (m == "armour")
        m[chip] = "metal"
        seam = np.abs(pl[:, 0] - 1.2) < 0.16
        return m, (0.94 + 0.08 * fbm(pl * 0.8, 3, seed=19)) * np.where(seam, 0.65, 1.0)

    sc.add(Shape(lambda p: sd_box(p - [0.6, 0.0, 0.0], (3.9, 2.4, 2.9), 1.2), "armour", at=at, R=R,
                 paint=body_paint, obj=1))
    sc.add(Shape(lambda p: sd_cyl(p - [0, -2.4, 0], 2.4, 0.9, 0.4), "metal", at=at, R=R, obj=2))

    # Two fuel tanks standing at the back, a hazard band round each.
    def tank_paint(pl, pw, n):
        m = np.array(["armour"] * len(pl), object)
        band = np.abs(pl[:, 1] - 0.6) < 1.0
        m[band] = "hazard"
        m[np.abs(np.abs(pl[:, 1] - 0.6) - 1.15) < 0.2] = "stripe"
        return m, 0.93 + 0.1 * fbm(pl * 0.9, 2, seed=29)

    for i, z in enumerate((-2.7, 2.7)):
        sc.add(Shape(lambda p, z=z: sd_capsule(p, (-5.4, -1.0, z), (-5.4, 2.7, z), 2.45), "armour", at=at, R=R,
                     paint=tank_paint, obj=3 + i))
        sc.add(Shape(lambda p, z=z: sd_cyl(p - [-5.4, 5.6, z], 0.95, 0.7, 0.25), "brass", at=at, R=R, obj=5 + i))
        # A hose from each valve over into the body.
        sc.add(Shape(lambda p, z=z: sd_capsule(p, (-5.2, 5.4, z), (-1.2, 2.4, z * 0.45), 0.55), "rubber",
                     at=at, R=R, obj=7 + i))

    # The projector: a fat pipe with cooling fins, flaring into a sooty mouth.
    sc.add(Shape(lambda p: cyl_x(p - [6.6, 0, 0], 1.55, 3.0, 0.3), "metal", at=at, R=R, obj=9))
    for i, x in enumerate((5.6, 7.2, 8.8)):
        sc.add(Shape(lambda p, x=x: cyl_x(p - [x, 0, 0], 2.3, 0.38, 0.15), "chrome", at=at, R=R, obj=10 + i))

    def mouth(p):
        x = p[:, 0]
        r = np.hypot(p[:, 1], p[:, 2])
        t = np.clip((x - 9.4) / (FLAME_TIP - 9.4), 0, 1)
        outer = 1.6 + 1.5 * t
        shell = np.maximum(np.abs(r - outer) - 0.5, np.abs(x - (9.4 + FLAME_TIP) / 2) - (FLAME_TIP - 9.4) / 2)
        plug = np.maximum(r - outer, np.abs(x - 10.0) - 0.6)
        return np.minimum(shell, plug) * 0.85

    sc.add(Shape(mouth, "soot", at=at, R=R, obj=14))
    # The pilot light's pipe and its flame, under the mouth.
    sc.add(Shape(lambda p: sd_capsule(p, (4.0, -2.3, 0), (10.6, -2.7, 0), 0.45), "brass", at=at, R=R, obj=15))
    sc.add(Shape(lambda p: pixr.sd_ellipsoid(p - np.array(PILOT_AT), (1.5, 0.85, 0.85)), "pilot", at=at, R=R,
                 obj=50))
    # A pressure gauge on top.
    sc.add(Shape(lambda p: sd_cyl(p - [1.6, 2.9, 0], 1.25, 0.6, 0.2), "chrome", at=at, R=R, obj=16))
    return sc


# --- the Campaign gun port's heavy gun ------------------------------------------------

MOUNT_ZOOM = 1.5
MOUNT_Y = 7.6         # the gun's pivot above the deck
MOUNT_TIP = 20.4      # muzzle brakes' ends, forward of the pivot
BARREL_Z = 2.0       # the twin barrels either side of the middle


def mount_gun_scene(screen_angle):
    mats = _mats(
        metal=(GUNMETAL, dict(albedo=1.0, ks=0.55, shin=24)),
        shield=(SHIELD, dict(albedo=1.0, ks=0.45, shin=18)),
        hazard=(HAZARD, dict(albedo=0.95, ks=0.35, shin=16)),
        jacket=(BLACK_PAINT, dict(albedo=1.0, ks=0.6, shin=26)),
        barrel=(STEEL, dict(albedo=0.8, ks=0.7, shin=30)),
        box=(OLIVE, dict(albedo=0.95, ks=0.3, shin=14)),
        brass=(BRASS, dict(albedo=1.0, ks=0.85, shin=28)),
        rubber=(RUBBER, dict(albedo=0.9, ks=0.15, shin=8)),
        chrome=(CHROME, dict(albedo=1.0, ks=0.8, shin=34)),
    )
    sc = Scene(mats)
    # Pedestal (round, so not turned).
    sc.add(Shape(lambda p: sd_cyl(p, 2.4, 2.6, 0.4), "metal", at=(0, 2.6, 0), obj=40))
    sc.add(Shape(lambda p: sd_cyl(p, 4.6, 0.55, 0.3), "chrome", at=(0, 0.55, 0), obj=41))

    R = head_R(screen_angle)
    at = (0.0, MOUNT_Y, 0.0)

    def cradle_paint(pl, pw, n):
        mult = 0.93 + 0.1 * fbm(pl * 1.0, 3, seed=5)
        seam = np.abs(pl[:, 0] - 1.0) < 0.14
        return None, mult * np.where(seam, 0.65, 1.0)

    # Receiver / cradle between the barrels.
    sc.add(Shape(lambda p: sd_box(p - [-0.8, 0.2, 0], (4.6, 2.0, 3.0), 0.9), "metal", at=at, R=R, obj=1,
                 paint=cradle_paint))
    sc.add(Shape(lambda p: sd_box(p - [0, -1.9, 0], (2.2, 1.0, 2.2), 0.5), "metal", at=at, R=R, obj=2))

    def jacket_paint(pl, pw, n):
        # Perforated cooling jackets: rows of dark holes.
        x = pl[:, 0]
        ang = np.arctan2(pl[:, 1] - 0.2, np.abs(pl[:, 2]) - BARREL_Z)
        hole = (np.abs(np.mod(x * 0.95, 1.0) - 0.5) < 0.22) & (np.abs(np.mod(ang / (math.pi / 3), 1.0) - 0.5) < 0.28)
        return None, np.where(hole, 0.35, 1.0)

    for i, s in enumerate((-1.0, 1.0)):
        z = s * BARREL_Z
        sc.add(Shape(lambda p, z=z: cyl_x(p - [8.6, 0.2, z], 1.3, 4.8, 0.35), "jacket", at=at, R=R,
                     obj=3 + i, paint=jacket_paint))
        sc.add(Shape(lambda p, z=z: cyl_x(p - [15.6, 0.2, z], 0.68, 2.8), "barrel", at=at, R=R, obj=5 + i))
        # Muzzle brakes: a slotted block on each barrel.
        sc.add(Shape(lambda p, z=z: sd_box(p - [MOUNT_TIP - 1.4, 0.2, z], (1.4, 1.2, 1.2), 0.35), "metal",
                     at=at, R=R, obj=7 + i,
                     paint=lambda pl, pw, n: (None, np.where(np.abs(np.mod(pl[:, 0] * 1.6, 1.0) - 0.5) < 0.18,
                                                             0.4, 1.0))))
        # Ammo box each side, a brass belt curling up into the receiver.
        bz = s * 5.6
        sc.add(Shape(lambda p, bz=bz: sd_box(p - [-1.8, -0.8, bz], (2.4, 2.1, 1.3), 0.4), "box", at=at, R=R,
                     obj=9 + i,
                     paint=lambda pl, pw, n: (None, (0.93 + 0.1 * fbm(pl * 1.3, 2, seed=11))
                                              * np.where(np.abs(pl[:, 1] + 0.8 - 1.4) < 0.18, 0.6, 1.0))))

        def belt(p, s=s):
            d = None
            for k in range(4):
                t = k / 3.0
                c = np.array([-1.0 + 0.4 * t, 1.4 + 0.7 * math.sin(t * math.pi), s * (4.7 - 1.8 * t)])
                dk = sd_capsule(p - c, (0, 0, -0.12), (0, 0, 0.12), 0.6)
                d = dk if d is None else np.minimum(d, dk)
            return d

        sc.add(Shape(belt, "brass", at=at, R=R, obj=11 + i))
        # Spade grips at the back, for the gunner.
        sc.add(Shape(lambda p, s=s: sd_capsule(p, (-6.3, -0.9, s * 1.7), (-6.3, 1.4, s * 1.7), 0.55), "rubber",
                     at=at, R=R, obj=13 + i))
    sc.add(Shape(lambda p: sd_box(p - [-5.8, 0.25, 0], (0.8, 0.45, 1.8), 0.3), "metal", at=at, R=R, obj=15))

    # The armour shield: a curved plate in front of the receiver, the barrels
    # through it, a sight slit, hazard chevrons along its top edge.
    SH_R = 9.0

    def shield_q(p):
        x, y, z = p[:, 0], p[:, 1], p[:, 2]
        r = np.hypot(x + SH_R - 4.2, z)
        s = np.arctan2(z, x + SH_R - 4.2) * SH_R
        return np.stack([s, y - 0.9, r - SH_R], -1)

    def shield(p):
        q = shield_q(p)
        plate = sd_box(q, (7.2, 3.9, 0.55), 0.45)
        # A sight slit in the top middle.
        slit = sd_box(q - [0, 2.0, 0], (1.6, 0.5, 2.0), 0.0)
        return np.maximum(plate, -slit)

    def shield_paint(pl, pw, n):
        q = shield_q(pl)
        m = np.array(["shield"] * len(pl), object)
        top = q[:, 1] > 2.7
        chev = top & (np.mod((q[:, 0] + (q[:, 1] - 2.7) * 1.1) / 2.0, 1.0) < 0.5)
        m[chev] = "hazard"
        mult = 0.9 + 0.15 * fbm(pl * 0.9, 3, seed=17)
        rivet = (np.abs(np.abs(q[:, 0]) - 5.9) < 0.5) & (np.abs(np.abs(q[:, 1] + 0.3) - 1.8) < 0.5)
        mult = mult * np.where(rivet & (q[:, 2] > 0), 1.35, 1.0)
        return m, mult

    sc.add(Shape(shield, "shield", at=at, R=R, obj=16, paint=shield_paint))
    return sc


def mount_gun_frame(k, w, h, pivot_px):
    a = 2 * math.pi * k / FRAMES
    sc = mount_gun_scene(a)
    center = center_for((0, MOUNT_Y, 0), pivot_px, w, h, MOUNT_ZOOM)
    buf = sc.render(w, h, center, ground=True, zoom=MOUNT_ZOOM)
    img = pixr.to_photo(sc, buf, exposure=2.0, grade_it=False, seed=57 + k, shadow_alpha=0.55)
    R = head_R(a)
    muzzle = np.array([0, MOUNT_Y, 0]) + R @ np.array([MOUNT_TIP, 0.2, 0])
    return img, project(center, w, h, muzzle, MOUNT_ZOOM)


def mount_base_frame(k, w, h):
    """The deck plate for a gun port facing screen angle k * 90 degrees."""
    facing = (1, 0) if k == 0 else (0, 1) if k == 1 else (-1, 0) if k == 2 else (0, -1)
    port_along, port_across = 40.0, 32.0
    # On screen: a horizontal wall's port is 40 wide and 32 tall; a vertical
    # one's 32 wide and 40 tall. World depth is the screen height / SQUASH.
    sx, sy = (port_across, port_along) if facing[0] else (port_along, port_across)
    hx, hz = sx / 2.0, sy / 2.0 / SQUASH
    mats = _mats(
        deck=(DECK, dict(albedo=0.85, ks=0.4, shin=16)),
        hazard=(HAZARD, dict(albedo=0.92, ks=0.3, shin=14)),
        stripe=(BLACK_PAINT, dict(albedo=0.9, ks=0.3, shin=14)),
        ring=(GUNMETAL, dict(albedo=1.0, ks=0.55, shin=24)),
        well=(BLACK_PAINT, dict(albedo=0.7)),
        bolt=(CHROME, dict(albedo=1.0, ks=0.7, shin=30)),
        sill=(GUNMETAL, dict(albedo=1.0, ks=0.5, shin=20)),
    )
    sc = Scene(mats)
    fx, fz = facing  # in world: screen down = +z
    # Screen pixels to world units along each axis.
    kx, kz = 1.0, 1.0 / SQUASH

    def frame_coords(pl):
        x, z = pl[:, 0], pl[:, 2]
        # Screen-pixel distances: out toward the target edge, and along it.
        out = x * fx / kx + z * fz / kz
        side = x * (-fz) / kx + z * fx / kz
        return out, side

    half_out = (hx / kx) if fx else (hz / kz)
    half_side = (hz / kz) if fx else (hx / kx)

    def deck_paint(pl, pw, n):
        out, side = frame_coords(pl)
        m = np.array(["deck"] * len(pl), object)
        mult = 0.88 + 0.2 * fbm(pl * 0.4, 3, seed=29)
        # Grime toward the plate's edges, scuffs where the gunner stands.
        edge = np.minimum(half_out - np.abs(out), half_side - np.abs(side))
        mult = mult * (0.82 + 0.18 * np.clip(edge / 6.0, 0, 1))
        mult = mult * np.where(out < -half_out + 8, 0.9 + 0.16 * fbm(pl * 1.6, 2, seed=8), 1.0)
        # Big bolts in the four corners.
        corner = (np.abs(half_out - np.abs(out) - 2.6) < 1.0) & (np.abs(half_side - np.abs(side) - 2.6) < 1.0)
        m[corner] = "bolt"
        return m, mult

    def tread(pl):
        """Raised diamond tread: lozenges in a 4px checker, alternating 45
        degrees each way (screen pixels)."""
        sx_, sy_ = pl[:, 0] / kx, pl[:, 2] / kz
        ci, cj = np.floor(sx_ / 4.0), np.floor(sy_ / 4.0)
        u, v = sx_ - (ci + 0.5) * 4.0, sy_ - (cj + 0.5) * 4.0
        flip = np.where(np.mod(ci + cj, 2) == 0, 1.0, -1.0)
        a = (u + flip * v) / math.sqrt(2)
        b = (u - flip * v) / math.sqrt(2)
        d = (a / 1.55) ** 2 + (b / 0.6) ** 2
        return 0.45 * np.clip(1 - d, 0, 1)

    sc.add(Shape(lambda p: sd_box(p, (hx, 0.9, hz), 0.35), "deck", at=(0, 0.9, 0), paint=deck_paint, obj=1,
                 bump=tread, bump_k=1.6))

    # The armoured sill along the target edge: a raised lip with chevrons.
    lip_out = 4.0  # screen px deep
    if fx:
        lip_half = (lip_out * kx / 2, 1.5, hz)
        lip_at = (fx * (hx - lip_out * kx / 2), 1.5, 0)
    else:
        lip_half = (hx, 1.5, lip_out * kz / 2)
        lip_at = (0, 1.5, fz * (hz - lip_out * kz / 2))

    def sill_paint(pl, pw, n):
        out, side = frame_coords(pl + np.array(lip_at))
        chev = np.mod((side + (half_out - out) * 1.0) / 3.4, 1.0) < 0.5
        top = pl[:, 1] > 1.0
        m = np.where(top | (out > half_out - 0.6), np.where(chev, "hazard", "stripe"), "sill")
        return m, 0.92 + 0.1 * fbm(pl * 1.1, 2, seed=37)

    sc.add(Shape(lambda p: sd_box(p, lip_half, 0.4), "sill", at=lip_at, paint=sill_paint, obj=3))

    # The traverse ring, bolted, round a dark well.
    def ring_paint(pl, pw, n):
        theta = np.arctan2(pl[:, 2], pl[:, 0])
        r = np.hypot(pl[:, 0], pl[:, 2])
        bolt = (np.abs(np.mod(theta / (2 * math.pi) * 12, 1.0) - 0.5) < 0.12) & (pl[:, 1] > 0.5) & \
               (np.abs(r - 9.4) < 0.9)
        return np.where(bolt, "bolt", "ring"), 0.93 + 0.1 * fbm(pl * 1.2, 2, seed=31)

    sc.add(Shape(lambda p: pixr.sd_ring(p, 6.4, 11.2, 1.4, 0.6), "ring", at=(0, 3.0, 0), paint=ring_paint,
                 obj=2))
    sc.add(Shape(lambda p: sd_cyl(p, 6.6, 0.2), "well", at=(0, 1.85, 0), obj=4))
    # Centre the deck's top on the canvas centre.
    center = center_for((0, 1.8, 0), (w / 2, h / 2), w, h)
    buf = sc.render(w, h, center, ground=False)
    img = pixr.to_photo(sc, buf, exposure=1.7, grade_it=False, seed=13 + k)
    return img


def mount():
    w, h = 80, 76
    pivot = (40, 38)
    frames, muzzles = [], []
    for k in range(FRAMES):
        img, m = mount_gun_frame(k, w, h, pivot)
        frames.append(img)
        muzzles.append((m[0] - pivot[0], m[1] - pivot[1]))
        print("  mount frame", k, file=sys.stderr)
    frames, pivot = crop_sheet(frames, pivot)
    write_sheet(frames, os.path.join(MISC, "mounted-turret.png"), "mounted-turret",
                marks=[lambda k: pivot, lambda k: (pivot[0] + muzzles[k][0], pivot[1] + muzzles[k][1])])
    fh, fw = frames[0].shape[:2]
    print("mounted-turret.png: %d frames of %dx%d, pivot %s" % (FRAMES, fw, fh, pivot))
    print("  muzzle 0 %s, 8 %s, 16 %s, 24 %s" % tuple("(%.1f, %.1f)" % muzzles[i] for i in (0, 8, 16, 24)))
    print("  muzzle = %.2f * (cos t, %.4f sin t) + (0, %.2f); deck under pivot +%.2f" % (
        MOUNT_TIP * MOUNT_ZOOM, SQUASH, -0.2 * math.cos(PHI) * MOUNT_ZOOM, MOUNT_Y * math.cos(PHI) * MOUNT_ZOOM))
    bases = [mount_base_frame(k, 44, 44) for k in range(4)]
    write_sheet(bases, os.path.join(MISC, "mounted-turret-base.png"), "mounted-turret-base")
    print("mounted-turret-base.png: 4 frames of 44x44, centred")


ALL = {"sentry": sentry, "mount": mount}

if __name__ == "__main__":
    for name in sys.argv[1:] or ALL:
        ALL[name]()
