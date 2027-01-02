"""The Mini Turret's frames keep the Turret's size and pivot, so turret_art.gd
draws either sheet. Only its barrels' length differs (MUZZLE, printed)."""
import math
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "pixel-art", "junkyard"))
sys.path.insert(0, os.path.join(ROOT, "pixel-art", "equipment"))

import decoy  # noqa: E402
import pixr  # noqa: E402
import turret  # noqa: E402
from equipment_hd import _mats, emissive, glow, CHROME, GUNMETAL  # noqa: E402
from pixr import Scene, Shape, fbm, sd_box, sd_capsule, sd_cyl  # noqa: E402

FRAME = (51, 48)
PIVOT = (23, 17)
ZOOM = 1.06
TIP = 11.4
EYE_AT = (3.9, 1.5, 0.0)

DYNAMITE = ["#2c0606", "#5e0e0c", "#971a14", "#cc2e1e", "#ea5a3c", "#fba07a"]
TAPE = ["#0e0e12", "#1a1a20", "#26262e", "#363640", "#4c4c58"]


def mini_scene(angle):
    sc = Scene(_mats(
        armour=(turret.HAZARD, dict(albedo=0.98, ks=0.5, shin=20)),
        stripe=(turret.BLACK_PAINT, dict(albedo=0.9, ks=0.35, shin=16)),
        metal=(GUNMETAL, dict(albedo=1.0, ks=0.55, shin=24)),
        barrel=(turret.BLACK_PAINT, dict(albedo=1.0, ks=0.7, shin=30)),
        chrome=(CHROME, dict(albedo=1.0, ks=0.8, shin=34)),
        rubber=(turret.RUBBER, dict(albedo=0.9, ks=0.15, shin=8)),
        eye=(turret.EYE, dict(albedo=1.0)),
    ))
    turret.add_tripod(sc)
    R = turret.head_R(angle)
    at = (0.0, turret.HEAD_Y, 0.0)

    def paint(pl, pw, n):
        m = np.array(["armour"] * len(pl), object)
        m[np.abs(pl[:, 2]) < 0.75] = "stripe"
        m[pl[:, 1] < -1.7] = "metal"
        return m, 0.92 + 0.12 * fbm(pl * 0.9, 3, seed=5)

    sc.add(Shape(lambda p: pixr.sd_ellipsoid(p, (4.9, 4.3, 4.7)), "armour", at=at, R=R, paint=paint, obj=1))
    for k, side in enumerate((-1, 1)):
        off = np.array([0.0, -0.3, side * 2.5])
        sc.add(Shape(lambda p, o=off: sd_box(p - o - [3.6, 0, 0], (2.0, 1.4, 1.2), 0.4), "metal",
                     at=at, R=R, obj=2 + k))
        sc.add(Shape(lambda p, o=off: sd_capsule(p, o + [5.0, 0, 0], o + [TIP - 0.6, 0, 0], 0.85), "barrel",
                     at=at, R=R, obj=4 + k))
        sc.add(Shape(lambda p, o=off: turret.ring_x(p - o - [TIP - 0.7, 0, 0], 0.45, 1.3, 0.75, 0.2), "chrome",
                     at=at, R=R, obj=6 + k))
    sc.add(Shape(lambda p: pixr.sd_ellipsoid(p - EYE_AT, (1.0, 1.0, 1.15)), "eye", at=at, R=R, obj=50))
    return sc


def mini_frame(k):
    a = math.tau * k / turret.FRAMES
    w, h = FRAME
    sc = mini_scene(a)
    center = turret.center_for((0, turret.HEAD_Y, 0), PIVOT, w, h, ZOOM)
    buf = sc.render(w, h, center, ground=True, zoom=ZOOM)
    img = pixr.to_photo(sc, buf, exposure=1.75, grade_it=False, seed=31 + k)
    light = buf["light"]
    emissive(img, buf, sc, "eye", turret.EYE, lambda x, y: 0.62 + 0.4 * min(light[y, x], 1.0))
    seen = int((buf["alpha"] & (buf["mat"] == sc.names.index("eye"))).sum())
    if seen:
        eye = np.array([0, turret.HEAD_Y, 0]) + turret.head_R(a) @ np.array(EYE_AT)
        ex, ey = turret.project(center, w, h, eye, ZOOM)
        glow(img, ex, ey, 3.5, "#ff3a2a", 0.5 * min(1.0, seen / 3.0))
    return img


def rigged_scene():
    # The target would sit under the dynamite.
    plain = decoy.burlap_paint(31)
    was, decoy.torso_paint = decoy.torso_paint, plain
    sc = decoy.scene()
    decoy.torso_paint = was
    sc.materials.update(_mats(
        dynamite=(DYNAMITE, dict(albedo=1.0, ks=0.35, shin=16)),
        tape=(TAPE, dict(albedo=0.95, ks=0.4, shin=18)),
        cap=(decoy.PAINT_CREAM, dict(albedo=1.0, ks=0.1, shin=10))))
    sc.names = list(sc.materials)
    for i, x in enumerate((-3.0, -1.0, 1.0, 3.0)):
        z = 3.5 - 0.09 * x * x
        sc.add(Shape(lambda p: sd_cyl(p, 1.05, 3.0, 0.25), "dynamite", at=(x, 17.0, z), obj=60 + i,
                     paint=lambda pl, pw, n: (np.where(np.abs(pl[:, 1]) > 2.75, "cap", "dynamite"), None)))
    sc.add(Shape(decoy.scaled(lambda p: pixr.sd_ring(p, 3.6, 5.3, 0.55, 0.2), 1.0, 1.0, 0.9), "tape",
                 at=(0, 17.0, 0.4), obj=70))
    sc.add(Shape(lambda p: sd_box(p, (1.2, 0.95, 0.5), 0.2), "tape", at=(0, 17.0, 5.1), obj=71))
    return sc


def render_all(out):
    os.makedirs(out, exist_ok=True)
    sheet = np.concatenate([mini_frame(k) for k in range(turret.FRAMES)], axis=1)
    Image.fromarray(sheet, "RGBA").save(os.path.join(out, "mini_turret.png"))
    print("mini_turret.png: MUZZLE %.2f" % (TIP * ZOOM))
    rigged(out)


def rigged(out):
    sc = rigged_scene()
    img, _, project = decoy.render(sc, decoy.W, decoy.H, "booby_trap", str(out), zoom=decoy.ZOOM,
                                   overlay=decoy.overlay, margin=8)
    print("booby_trap.png: BASE", project((0, 0, 0)), "light", project((0, 17.0, 5.6)))
