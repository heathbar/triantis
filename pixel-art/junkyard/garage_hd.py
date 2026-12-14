"""The Crusher's garage and its two propane tanks (scripts/bosses/crusher_garage.gd),
rendered photo-real with pixr.py like the act's other props.

  garage-back.png     104x116  what the truck drives over and into: the dark
                               inside seen through the open doorway, the
                               concrete apron and the garage's ground shadow
  garage-front.png    104x116  the shed itself (corrugated walls, gable roof,
                               door housing, lamp), with the doorway left
                               empty: drawn over the truck, so it vanishes
                               under the roof as it drives in
  garage-door.png      58x24   the roller door filling the doorway (drawn
                               between the two, rolled up from the bottom)
  propane-tank-1.png   56x44   a big white propane tank on its feet
  propane-tank-2.png   56x44   the same, dented, chipped and scorched
  propane-tank-3.png   56x44   what's left once it blows: a torn, charred shell

Where things are (pixels, in the 104x116 garage pictures): the middle of the
door's bottom edge, on the ground, is (52, 104); the doorway runs x 23..81,
y 80..104. In the tank pictures the middle of the tank's footprint is (28, 30).

python3 garage_hd.py [--install] -> out/boss/*.png, previews/hd_garage.png
"""
import math, os, shutil, sys
import numpy as np

import pixr
from pixr import Material, Scene, Shape, sd_box, sd_cyl, sd_capsule, sd_ellipsoid, noise, fbm
from palette import RAMPS, INK, SHADOW, hex_rgb

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "boss")
PREV = os.path.join(HERE, "previews")
ASSETS = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "junkyard", "boss"))
E, S, RU, RD, Y, O, B = (RAMPS[k] for k in ("earth", "steel", "rust", "red", "mustard", "olive", "blue"))
SH = SHADOW

COS, SIN = math.cos(pixr.PHI), math.sin(pixr.PHI)

# --- the garage (world units = pixels; y up, z toward the viewer, the door's
# bottom edge runs along x at y = 0, z = 0) ---
GW, GD, GH = 38.0, 88.0, 38.0      # half width, depth, wall height
RIDGE = 12.0                       # ridge above the eaves
DOOR_HALF, DOOR_H = 29.0, 31.0
WALL = 2.0
G_W, G_H = 104, 116
G_ANCHOR = (52, 104)               # where (0, 0, 0) lands


def materials():
    return {
        "galv": Material([INK, SH, S[0], S[1], S[2], S[3], S[4]], albedo=0.9, ks=0.35, shin=18, dither=0.3),
        "rust": Material([INK, SH, RU[0], RU[1], RU[2], RU[3]], albedo=0.85, ks=0.05),
        "dark_rust": Material([INK, SH, E[0], RU[0], RU[1], RU[2]], albedo=0.8),
        "door": Material([INK, SH, S[0], S[1], S[2], S[3]], albedo=0.85, ks=0.3, shin=14),
        "hazard_y": Material([RU[0], RU[1], Y[0], Y[1], S[5]], albedo=1.05, ks=0.2, shin=14),
        "black": Material([INK, INK, SH, S[0]], albedo=0.7, ks=0.2),
        "concrete": Material([INK, SH, S[0], S[1], S[2], S[3], S[4]], albedo=0.85, dither=0.4),
        "oil": Material([INK, SH, S[0], E[0]], albedo=0.55, ks=0.5, shin=20),
        "inside": Material([INK, SH, E[0], E[1], S[0]], albedo=0.55),
        "lamp": Material([RU[1], Y[0], Y[1], S[5]], albedo=1.3, ks=0.6, shin=24),
        "white": Material([SH, S[1], S[2], S[3], S[4], S[5]], albedo=1.0, ks=0.35, shin=18),
        "red": Material([INK, SH, RD[0], RD[1], RU[2]], albedo=0.9, ks=0.25, shin=14),
        "dust": Material([SH, E[0], E[1], E[2], E[3], E[4]], albedo=0.9, dither=0.6),
        "char": Material([INK, INK, INK, SH, S[0]], albedo=0.6, ks=0.15),
        "ember": Material([RU[0], RU[1], RU[2], Y[1]], albedo=1.4),
    }


def roof_plane(p):
    """Signed distance (roughly) below the gable roof's underside."""
    k = RIDGE / GW
    return (p[:, 1] - (GH + RIDGE) + k * np.abs(p[:, 0])) / math.sqrt(1 + k * k)


def shed_sd(p):
    outer = sd_box(p - np.array([0, GH, -GD / 2]), [GW, GH, GD / 2])
    inner = sd_box(p - np.array([0, GH, -GD / 2]), [GW - WALL, GH + 4, GD / 2 - WALL])
    shell = np.maximum(outer, -inner)
    shell = np.maximum(shell, roof_plane(p))
    door = sd_box(p - np.array([0, DOOR_H / 2 - 1, 0]), [DOOR_HALF, DOOR_H / 2 + 1, 4])
    return np.maximum(shell, -door)


def shed_bump(p):
    # Corrugations: vertical ribs on the walls, 4 px apart.
    on_side = np.abs(np.abs(p[:, 0]) - GW) < 1.5
    along = np.where(on_side, p[:, 2], p[:, 0])
    return 0.45 * np.sin(along * 2 * math.pi / 4.0)


def shed_paint(pl, pw, n):
    mats = np.full(len(pl), "galv", dtype=object)
    mult = np.ones(len(pl))
    # Rust creeping up from the ground and down from the eaves, in blotches.
    up = np.clip(1 - pl[:, 1] / 14.0, 0, 1)
    down = np.clip((pl[:, 1] - (GH - 6)) / 6.0, 0, 1)
    blot = fbm(pl * np.array([0.09, 0.05, 0.09]), 4, 3)
    streak = noise(pl * np.array([0.9, 0.04, 0.9]), 5)
    rust = blot * 0.7 + up * 0.55 + down * streak * 0.6
    mats[rust > 0.78] = "rust"
    mats[rust > 0.95] = "dark_rust"
    # Sheet seams (every 19 px) and bolts.
    along = np.where(np.abs(np.abs(pl[:, 0]) - GW) < 1.5, pl[:, 2], pl[:, 0])
    mult[np.abs(np.mod(along + 2, 19.0) - 1) < 0.6] *= 0.7
    # The inside: dark.
    inside = (np.abs(pl[:, 0]) < GW - WALL + 0.3) & (pl[:, 2] < -WALL + 0.3) & (pl[:, 2] > -GD + WALL - 0.3)
    mats[inside] = "inside"
    # Dirt splashed up the bottom.
    mats[(pl[:, 1] < 3.0) & (noise(pl * 0.6, 9) > 0.45) & ~inside] = "dust"
    return mats, mult


def roof_sd(p):
    k = RIDGE / GW
    d = (p[:, 1] - (GH + RIDGE) + k * np.abs(p[:, 0])) / math.sqrt(1 + k * k)
    slab = np.abs(d - 1.0) - 1.0
    bound = sd_box(p - np.array([0, GH + 6, -GD / 2 - 1.0]), [GW + 3, 14, GD / 2 + 1.5])
    return np.maximum(slab, bound)


def roof_bump(p):
    return 0.5 * np.sin(p[:, 2] * 2 * math.pi / 4.0) + 0.3 * (np.abs(p[:, 0]) < 1.6)


def roof_paint(pl, pw, n):
    mats = np.full(len(pl), "galv", dtype=object)
    mult = np.ones(len(pl))
    blot = fbm(pl * np.array([0.07, 0.07, 0.05]), 4, 11)
    run = noise(pl * np.array([0.08, 0.5, 1.4]), 12)
    rust = blot * 0.75 + run * 0.35
    mats[rust > 0.7] = "rust"
    mats[rust > 0.86] = "dark_rust"
    # A patched sheet, near the back on the left.
    patch = (pl[:, 0] < -8) & (pl[:, 0] > -30) & (pl[:, 2] < -50) & (pl[:, 2] > -72)
    mats[patch & (mats == "galv")] = "door"
    mult[patch] *= 0.92
    # Ridge cap and the sheet overlaps.
    mult[np.abs(pl[:, 0]) < 1.6] *= 1.15
    mult[np.abs(np.mod(pl[:, 2] + 3, 30.0) - 1) < 0.6] *= 0.75
    # Bolts in rows.
    bolts = (np.abs(np.mod(pl[:, 2] + 1, 4.0) - 2) < 0.5) & (np.abs(np.mod(np.abs(pl[:, 0]) + 2, 12.0) - 6) < 0.5)
    mult[bolts] *= 1.3
    return mats, mult


def door_sd(p):
    return sd_box(p - np.array([0, DOOR_H / 2, -1.6]), [DOOR_HALF, DOOR_H / 2, 0.6])


def door_bump(p):
    return 0.5 * np.sin(p[:, 1] * 2 * math.pi / 3.0)


def door_paint(pl, pw, n):
    mats = np.full(len(pl), "door", dtype=object)
    mult = np.ones(len(pl))
    y = pl[:, 1]
    # A hazard stripe along the bottom rail.
    stripe = y < 3.5
    band = np.mod(pl[:, 0] + y + 40, 6.0) < 3
    mats[stripe & band] = "hazard_y"
    mats[stripe & ~band] = "black"
    rust = fbm(pl * np.array([0.12, 0.2, 0.12]), 3, 21) + np.clip(1 - y / 10, 0, 1) * 0.3
    mats[(rust > 0.75) & ~stripe] = "rust"
    # Dents and a grimy handle.
    mult[(np.abs(pl[:, 0] - 18) < 3) & (np.abs(y - 6) < 1.2)] *= 1.35
    mult[noise(pl * 0.8, 23) > 0.82] *= 0.8
    return mats, mult


def apron_paint(pl, pw, n):
    mats = np.full(len(pl), "concrete", dtype=object)
    mult = np.ones(len(pl))
    oil = fbm(pl * np.array([0.12, 1, 0.2]), 3, 31) + np.exp(-((pl[:, 0] / 18) ** 2 + ((pl[:, 2] - 2) / 5) ** 2)) * 0.35
    mats[oil > 0.72] = "oil"
    crack = np.abs(noise(pl * np.array([0.3, 1, 0.3]), 33) - 0.5) < 0.025
    mult[crack] *= 0.55
    mult *= 0.9 + 0.2 * noise(pl * 1.3, 34)
    return mats, mult


def garage_scene(with_door=True):
    sc = Scene(materials())
    sc.add(Shape(shed_sd, "galv", paint=shed_paint, bump=shed_bump, bump_k=0.8, obj=0))
    sc.add(Shape(roof_sd, "galv", paint=roof_paint, bump=roof_bump, bump_k=0.7, obj=1))
    # The inside floor, and the concrete apron out front.
    sc.add(Shape(lambda p: sd_box(p - np.array([0, 0.3, -GD / 2]), [GW - 0.5, 0.3, GD / 2 - 0.5]),
                 "inside", obj=2))
    sc.add(Shape(lambda p: sd_box(p - np.array([0, 0.4, 5.0]), [DOOR_HALF + 5, 0.4, 5.0], 0.3),
                 "concrete", paint=apron_paint, obj=3))
    # The roller door's housing over the doorway, and a lamp above it.
    sc.add(Shape(lambda p: sd_cyl((p - np.array([0, DOOR_H + 2.6, 0.6]))[:, [1, 0, 2]], 2.8, DOOR_HALF + 2, 0.6),
                 "door", obj=4))
    sc.add(Shape(lambda p: sd_box(p - np.array([0, GH + 5.5, 1.2]), [3.5, 1.4, 1.6], 0.5), "black", obj=5))
    sc.add(Shape(lambda p: sd_box(p - np.array([0, GH + 4.0, 2.2]), [2.6, 0.7, 1.0], 0.4), "lamp", obj=6))
    # A downpipe on the front right corner.
    sc.add(Shape(lambda p: sd_cyl(p - np.array([GW - 2.5, GH / 2, 1.3]), 1.2, GH / 2, 0.3), "galv", obj=7))
    if with_door:
        sc.add(Shape(door_sd, "door", paint=door_paint, bump=door_bump, bump_k=0.8, obj=9))
    return sc


def render_garage():
    center = (G_W / 2 - G_ANCHOR[0], G_ANCHOR[1] - G_H / 2)
    sc = garage_scene(True)
    buf = sc.render(G_W, G_H, center, ground=True)
    img = pixr.to_photo(sc, buf, seed=77)
    obj = buf["obj"]
    a = buf["alpha"]
    # The doorway on screen (the front face is the plane z = 0).
    y0 = G_ANCHOR[1] - DOOR_H * COS
    ys, xs = np.mgrid[0:G_H, 0:G_W]
    doorway = (xs >= G_ANCHOR[0] - DOOR_HALF) & (xs < G_ANCHOR[0] + DOOR_HALF) & (ys >= int(round(y0))) & (ys < G_ANCHOR[1])
    door_px = a & (obj == 9)
    # Back: the inside, seen through the doorway; the apron; the ground shadow.
    sc_open = garage_scene(False)
    buf_open = sc_open.render(G_W, G_H, center, ground=True)
    open_img = pixr.to_photo(sc_open, buf_open, seed=77)
    back = np.zeros_like(img)
    sel = doorway & buf_open["alpha"]
    back[sel] = open_img[sel]
    apron = a & (obj == 3) & ~door_px
    back[apron] = img[apron]
    shade = ~a & (img[..., 3] > 0)
    back[shade] = img[shade]
    # Front: the rest of the shed, the doorway left empty.
    front = img.copy()
    front[~a] = 0
    front[doorway] = 0
    front[apron] = 0
    # The door on its own, cut to the doorway.
    top = int(round(y0))
    door = np.zeros((G_ANCHOR[1] - top, int(DOOR_HALF * 2), 4), np.uint8)
    crop = img[top:G_ANCHOR[1], G_ANCHOR[0] - int(DOOR_HALF):G_ANCHOR[0] + int(DOOR_HALF)]
    mask = door_px[top:G_ANCHOR[1], G_ANCHOR[0] - int(DOOR_HALF):G_ANCHOR[0] + int(DOOR_HALF)]
    door[mask] = crop[mask]
    # Fill any gap pixels in the door (edges the shed's wall covered) from
    # the row above, so the rolled door is solid.
    for y in range(door.shape[0]):
        for x in range(door.shape[1]):
            if door[y, x, 3] == 0:
                src = door[y - 1, x] if y > 0 else None
                if src is not None and src[3]:
                    door[y, x] = src
    print("doorway top y", top, "door", door.shape[1], "x", door.shape[0])
    return back, front, door, img


# --- the propane tanks (footprint centred on the origin, long axis along x) ---
T_W, T_H = 56, 44
T_ANCHOR = (28, 30)
T_R, T_HALF = 9.5, 13.0
T_Y = T_R + 3.2


def tank_paint(damage, seed):
    def f(pl, pw, n):
        mats = np.full(len(pl), "white", dtype=object)
        mult = np.ones(len(pl))
        # Grime settles low and rust bleeds down from the valve cover.
        low = pw[:, 1] < T_Y - 3
        mats[low & (fbm(pw * 0.3, 3, seed) > 0.55)] = "dust"
        bleed = (np.abs(pw[:, 0]) < 4 + 3 * noise(pw * np.array([0.3, 0.1, 0.3]), seed + 1)) \
            & (noise(pw * np.array([1.1, 0.06, 1.1]), seed + 2) > 0.62) & (pw[:, 1] > T_Y - 2)
        mats[bleed] = "rust"
        mats[fbm(pw * 0.5, 3, seed + 3) > 0.78] = "rust"
        # A red placard on the side facing us.
        placard = (np.abs(pw[:, 0] - 6) + np.abs(pw[:, 1] - T_Y) < 3.6) & (pw[:, 2] > 5)
        mats[placard] = "red"
        mult[(np.abs(pw[:, 0] - 6) + np.abs(pw[:, 1] - T_Y) < 1.0) & (pw[:, 2] > 5)] *= 1.5
        # A weld seam round each end.
        mult[np.abs(np.abs(pw[:, 0]) - T_HALF) < 0.5] *= 0.75
        if damage:
            # Chipped paint, scorch and bullet pocks.
            chips = noise(pw * 0.9, seed + 5) > 0.7
            mats[chips & (mats == "white")] = "galv"
            scorch = fbm(pw * 0.18 + 3, 3, seed + 6) > 0.6
            mats[scorch] = "char"
            pocks = noise(pw * 2.3, seed + 7) > 0.9
            mats[pocks] = "black"
            mult[pocks] *= 0.6
        return mats, mult
    return f


def tank_dents(p):
    d = np.zeros(len(p))
    for c, r, k in (((-7, 6, 7), 3.4, 1.4), ((5, 3, 8), 2.6, 1.1), ((10, 10, 3), 3.0, 1.2), ((-11, 11, -2), 2.2, 0.9)):
        q = np.linalg.norm(p - np.array([c[0], T_Y + c[1] - T_R, c[2]]), axis=-1)
        d = d - k * np.clip(1 - (q / r) ** 2, 0, 1)
    return d


def tank_scene(state):
    sc = Scene(materials())
    seed = 41
    if state < 3:
        def body(p, state=state):
            d = sd_capsule(p, (-T_HALF, T_Y, 0), (T_HALF, T_Y, 0), T_R)
            if state == 2:
                d = d - tank_dents(p) * 0.6
            return d
        sc.add(Shape(body, "white", paint=tank_paint(state == 2, seed), obj=0))
        # The valve cover: a squat dome on a collar.
        sc.add(Shape(lambda p: sd_cyl(p - np.array([0, T_Y + T_R + 0.8, 0]), 4.4, 1.2, 0.4), "white",
                     paint=tank_paint(state == 2, seed + 10), obj=1))
        sc.add(Shape(lambda p: sd_ellipsoid(p - np.array([0, T_Y + T_R + 2.0, 0]), [4.6, 2.6, 4.6]), "white",
                     paint=tank_paint(state == 2, seed + 20), obj=2))
        sc.add(Shape(lambda p: sd_cyl(p - np.array([1.6, T_Y + T_R + 4.3, 0.8]), 0.9, 1.0, 0.2), "door", obj=3))
    else:
        # Burst: the shell torn open along the top and peeled back, charred.
        def shell(p):
            d = sd_capsule(p, (-T_HALF, T_Y - 2.5, 0), (T_HALF, T_Y - 2.5, 0), T_R - 0.5)
            d = d + (fbm(p * 0.35, 3, 5) - 0.5) * 2.2
            d = np.abs(d) - 0.8
            tear = sd_ellipsoid(p - np.array([1.5, T_Y + T_R - 1.5, 1.0]), [T_HALF + 3, 7.5, 8.5]) \
                + (noise(p * 0.5, 6) - 0.5) * 3.0
            return np.maximum(d, -tear)
        def char(pl, pw, n):
            mats = np.full(len(pl), "char", dtype=object)
            mats[fbm(pw * 0.4, 3, 7) > 0.72] = "dark_rust"
            mats[(fbm(pw * 0.5, 3, 8) > 0.72) & (pw[:, 1] < T_Y)] = "galv"
            mats[(noise(pw * 1.6, 9) > 0.8) & (pw[:, 1] > T_Y - 5)] = "ember"
            return mats, None
        sc.add(Shape(shell, "char", paint=char, obj=0))
        # The valve cover, blown off and lying in front.
        sc.add(Shape(lambda p: sd_ellipsoid(p - np.array([-12, 2.0, 11]), [4.4, 2.2, 4.4]), "char", obj=1))
    # Two concrete saddle blocks under it.
    for i, x in enumerate((-9.0, 9.0)):
        sc.add(Shape(lambda p, x=x: sd_box(p - np.array([x, 2.4, 0]), [2.6, 2.4, 7.0], 0.5), "concrete",
                     obj=10 + i))
    return sc


def render_tank(state):
    center = (T_W / 2 - T_ANCHOR[0], T_ANCHOR[1] - T_H / 2)
    sc = tank_scene(state)
    buf = sc.render(T_W, T_H, center, ground=True)
    img = pixr.to_photo(sc, buf, seed=90 + state)
    return img


def preview(images):
    gap = 6
    w = sum(i.shape[1] for i in images) + gap * (len(images) + 1)
    h = max(i.shape[0] for i in images) + gap * 2
    canvas = np.zeros((h, w, 4), np.uint8)
    canvas[..., :3] = hex_rgb(E[2])
    canvas[..., 3] = 255
    x = gap
    for im in images:
        a = im[..., 3:4] / 255.0
        region = canvas[gap:gap + im.shape[0], x:x + im.shape[1], :3]
        canvas[gap:gap + im.shape[0], x:x + im.shape[1], :3] = (im[..., :3] * a + region * (1 - a)).astype(np.uint8)
        x += im.shape[1] + gap
    big = np.repeat(np.repeat(canvas, 5, 0), 5, 1)
    pixr.save(big, os.path.join(PREV, "hd_garage.png"))


def build():
    os.makedirs(OUT, exist_ok=True)
    back, front, door, whole = render_garage()
    names = {"garage-back": back, "garage-front": front, "garage-door": door}
    for state in (1, 2, 3):
        names["propane-tank-%d" % state] = render_tank(state)
    for name, img in names.items():
        pixr.save(img, os.path.join(OUT, name + ".png"))
        print("drew", name, img.shape[1], "x", img.shape[0])
    # Preview: back+front (door down), back+front (door up), the tanks.
    closed = back.copy()
    for layer in (front,):
        a = layer[..., 3:4] / 255.0
        closed[..., :3] = (layer[..., :3] * a + closed[..., :3] * (1 - a)).astype(np.uint8)
        closed[..., 3] = np.maximum(closed[..., 3], layer[..., 3])
    shut = closed.copy()
    top = G_ANCHOR[1] - door.shape[0]
    left = G_ANCHOR[0] - door.shape[1] // 2
    region = shut[top:G_ANCHOR[1], left:left + door.shape[1]]
    a = door[..., 3:4] / 255.0
    region[..., :3] = (door[..., :3] * a + region[..., :3] * (1 - a)).astype(np.uint8)
    region[..., 3] = np.maximum(region[..., 3], door[..., 3])
    preview([shut, closed] + [names["propane-tank-%d" % s] for s in (1, 2, 3)])
    if "--install" in sys.argv:
        for name in names:
            shutil.copyfile(os.path.join(OUT, name + ".png"), os.path.join(ASSETS, name + ".png"))
        print("installed into", ASSETS)


if __name__ == "__main__":
    build()
