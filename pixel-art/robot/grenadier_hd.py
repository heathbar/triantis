"""The robot act's Grenadier (scripts/enemyai/grenadier.gd): a stocky
cyberpunk street droid, hunched forward. Dark gunmetal armour with a big
power pack on its back, a chrome head with a cyan visor slit and a hot-pink
neon mohawk, pink neon trim on its chest, shoulders, knees and boots. It
carries a plasma grenade (a steel canister with a glowing cyan band and a
pink arming light), cocks it back over its head and lobs it.

Out (out/enemies/, installed into assets/robot/enemies/ by build.py):
  grenadier-1a..d       walking (near foot forward, passing, far foot
                        forward, passing)
  grenadier-throw-1     the wind-up: arm cocked back, grenade over its head
  grenadier-shell-1a..d the grenade in flight, a quarter turn per frame
All frames of the droid share one canvas, feet on the bottom row, facing
right (the game mirrors it to face left). Side-on like the other acts'
Grenadiers, turned YAW degrees toward the camera.

Modelled with pixr, outlined by ../grenadier_common.py (neon parts get a
dark-pink edge instead of the black outline, so they read as lit tubes),
then given the same treatment and grade as the act's painted robots
(upgrade.py). The grenade is drawn pixel by pixel (too small to model).
grenadier.gd's HELD_GRENADE["robot"] is where the throw pose holds it: move
GRENADE_HELD and that needs measuring again.

python3 grenadier_hd.py  -> out/enemies/grenadier-*.png + previews/grenadier.png
"""
import math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))

import pixr
from pixr import Scene, Shape, Material, fbm, rot
import grenadier_common as gc
from grenadier_common import ell, cap, box, cyl, blend

OUT = os.path.join(HERE, "out", "enemies")
PREVIEW = os.path.join(HERE, "previews", "grenadier.png")

W, H = 30, 32
SHELL = 11
# (No `halo` or `close`: the neon and the grenade's light aren't stray specks.
# `black`: the neon's dark pink edge is outline too.)
PAINT = {"spec": 0.7, "halo": False, "close": False, "black": 0.2}
SMALL = {**PAINT, "spec": 0.8, "volume": 0.22, "parts": 0.15, "relief": 0.35, "texture": 0.04}

MATS = {
    "chrome": Material(["#181a24", "#363c4e", "#646e88", "#a0aac0", "#dae2ee"], ks=1.0, shin=50),
    "armor": Material(["#0e0e18", "#1a1b2a", "#2a2c42", "#424662", "#666c92", "#a4aad0"], ks=1.0, shin=36),
    "steel": Material(["#12131c", "#2a3246", "#46526a", "#6c7a94", "#a2b0c4"], ks=0.7, shin=30),
    "joint": Material(["#0a0a10", "#15161e", "#24262e", "#383a42"]),
    "neon": Material(["#4a0a3a", "#a0187a", "#e8309e", "#ff72c8", "#ffd4ee"], ks=0.0, shin=8),
    "visor": Material(["#0a2a36", "#1a5a70", "#36a0c0", "#8ae0ee", "#e2fbff"], ks=0.9, shin=50),
}
NEON_EDGE = "#7a1060"   # neon parts' outline: a dark glow, not black ink
GRENADE_HEX = {
    "steel": ["#14161e", "#2a3040", "#4c566c", "#8090a8", "#c8d4e4"],
    "glow": ["#0e4a5a", "#1e8aa4", "#4ad0ea", "#b4f4ff", "#f0feff"],
    "led": ["#a0187a", "#ff72c8", "#ffe0f4"],
}

LEG = 3.9          # thigh and shin length
HIP_Y = 8.6
CHEST_C = np.array([0.6, 15.2, 0.0])
HEAD_C = np.array([4.6, 21.0, 0.0])   # hunched: head forward, low
# Its throwing arm is the near one (+z); the far one hangs.
THROW_SHOULDER = np.array([1.4, 17.8, 5.2])
OTHER_SHOULDER = np.array([1.4, 17.8, -5.2])
# The grenade: in its fist out in front, or cocked back over its head.
GRENADE_CARRIED = (7.6, 11.4, 6.2)
GRENADE_HELD = (-1.6, 26.4, 6.0)
# Turned this far (degrees) from side-on toward the camera: still side-on
# like the other acts' Grenadiers, but its shoulders and face show a bit.
YAW = 20.0
_t = math.radians(YAW)
TURN = np.array([[math.cos(_t), 0.0, -math.sin(_t)], [0.0, 1.0, 0.0], [math.sin(_t), 0.0, math.cos(_t)]])


def knee(hip, foot):
    """Where the knee goes (two equal bones, bending forward)."""
    v = foot - hip
    d = min(np.linalg.norm(v[:2]), 2 * LEG - 0.05)
    u = v[:2] / max(np.linalg.norm(v[:2]), 1e-6)
    h = math.sqrt(max(LEG * LEG - (d / 2) ** 2, 0.0))
    m = hip[:2] + u * d / 2
    perp = np.array([-u[1], u[0]])
    if perp[0] < 0:
        perp = -perp
    k = m + perp * h
    return np.array([k[0], k[1], (hip[2] + foot[2]) / 2])


def glow(level):
    """Paint for a part that's all lit neon/visor (no shading)."""
    return lambda pl, pw, n: (None, np.full(len(pl), level))


def droid(pose):
    """A stocky street droid, hunched forward. Built in model space (x
    forward, z toward the camera), then turned a little toward the camera.
    pose: bob (body up, px), near/far ((x, lift) of each foot), arm
    ("carry" or "up"), swing (the hanging arm's swing, px)."""
    s = Scene(dict(MATS))
    bob = pose["bob"]
    up = np.array([0.0, bob, 0.0])

    # A deep barrel chest tilted forward over a narrower waist.
    cc = CHEST_C + up
    chest = box(cc, (5.0, 3.8, 4.4), rot(roll=-14), round_=2.0)
    waist = box(np.array([-0.2, 10.6, 0.0]) + up, (3.0, 1.6, 3.2), round_=1.0)

    def torso_paint(pl, pw, n):
        y = pw[:, 1] - cc[1]
        x = pw[:, 0] - cc[0]
        side = n[:, 2] > 0.4
        # A neon stripe slanting round the chest, a glowing cyan core high on
        # its near side, panel seams.
        stripe = np.abs(y + 0.25 * x - 0.2) < 0.7
        core = side & ((y - 1.6) ** 2 + (x - 2.0) ** 2 < 1.6)
        seam = (side & (np.abs(x + 1.6) < 0.3) & (np.abs(y + 0.25 * x - 0.2) > 0.7)) | (pw[:, 1] < 11.6 + bob) & (pw[:, 1] > 11.0 + bob)
        names = np.where(core, "visor", np.where(stripe, "neon", "armor"))
        light = np.where(core, 1.5, np.where(stripe, 1.25, np.where(seam, 0.45, 1.0)))
        return names, light * (0.94 + 0.12 * fbm(pl * 1.4, 2, 6))
    s.add(Shape(blend([chest, waist], 1.2), "armor", paint=torso_paint, obj=0))

    # A big power pack on its back: cyan status lights down its side, a
    # pink neon tube along its top edge.
    pack_c = np.array([-5.6, 16.4, 0.0]) + up

    def pack_paint(pl, pw, n):
        dy = pw[:, 1] - pack_c[1]
        leds = (np.abs(pw[:, 0] - (pack_c[0] + 0.4)) < 0.55) & (n[:, 2] > 0.4) & \
               (np.abs((dy % 1.7) - 0.85) < 0.5) & (np.abs(dy) < 2.4)
        tube = (dy > 2.7) & (n[:, 1] < 0.8)
        names = np.where(leds, "visor", np.where(tube, "neon", "armor"))
        return names, np.where(leds, 1.5, np.where(tube, 1.25, 0.9))
    s.add(Shape(box(pack_c, (2.4, 3.6, 3.4), rot(roll=-14), round_=0.9), "armor", paint=pack_paint, obj=3))

    # Head jutting forward: a chrome skull, a cyan visor slit, a grille jaw,
    # and a neon pink mohawk of separate spikes.
    s.add(Shape(cap(np.array([2.4, 18.6, 0.0]) + up, np.array([3.8, 20.0, 0.0]) + up, 1.3), "joint", obj=9))
    hc = HEAD_C + up
    helmet = box(hc, (2.8, 2.5, 2.4), round_=1.1)

    def head_paint(pl, pw, n):
        y = pw[:, 1] - hc[1]
        x = pw[:, 0] - hc[0]
        visor = (y > -0.1) & (y < 1.1) & ((n[:, 0] > 0.25) | ((np.abs(n[:, 2]) > 0.3) & (x > -0.6)))
        jaw = (y < -0.8) & (x > 0.4)
        grille = jaw & (np.round(pw[:, 0] * 1.4) % 2 == 0)
        light = np.where(visor, 1.6, np.where(grille, 0.55, 1.0)) * (0.95 + 0.1 * fbm(pl * 1.6, 2, 9))
        return np.where(visor, "visor", np.where(jaw, "steel", "chrome")), light
    s.add(Shape(helmet, "chrome", paint=head_paint, obj=10))
    crest_y = hc[1] + 2.0
    spikes = [cap(np.array([hc[0] + x0, crest_y, 0.0]), np.array([hc[0] + x0 - 1.4, crest_y + h, 0.0]), 0.75)
              for x0, h in ((1.9, 2.0), (0.4, 2.8), (-1.1, 2.6), (-2.5, 1.9))]
    s.add(Shape(lambda p: np.maximum(np.min([f(p) for f in spikes], 0), np.abs(p[:, 2]) - 0.8), "neon",
                paint=glow(1.25), obj=11))

    # Short thick legs: armoured thighs, steel shins, neon knee lights,
    # heavy boots with a neon sole line.
    for i, (key, z) in enumerate((("near", 2.4), ("far", -2.4))):
        fx, lift = pose[key]
        hip = np.array([-0.4, HIP_Y, z]) + up
        foot = np.array([fx, 1.5 + lift, z])
        k = knee(hip, foot)
        s.add(Shape(cap(hip, k, 1.9), "armor", obj=12 + i))
        s.add(Shape(cap(k, foot + np.array([0, 0.5, 0]), 1.4), "steel", obj=14 + i))
        s.add(Shape(ell(k, (1.4, 1.4, 1.3)), "neon", paint=glow(1.1), obj=16 + i))
        boot_c = foot + np.array([0.9, -0.3, 0.0])

        def boot_paint(pl, pw, n, b=boot_c):
            sole = pw[:, 1] < b[1] - 0.5
            return np.where(sole, "neon", "armor"), np.where(sole, 1.1, 1.0)
        s.add(Shape(box(boot_c, (2.6, 1.3, 1.6), round_=0.5), "armor", paint=boot_paint, obj=18 + i))

    def arm(shoulder, elbow, hand, obj):
        """A shoulder plate trimmed in neon, a steel upper arm, a heavy
        chrome forearm with a neon band, a fist."""
        pc = shoulder + np.array([0.0, 0.5, 0.0])

        def pad_paint(pl, pw, n):
            trim = (pw[:, 1] < pc[1] - 0.9) & (n[:, 1] < 0.5)
            return np.where(trim, "neon", "armor"), np.where(trim, 1.2, 1.0)
        s.add(Shape(ell(pc, (2.6, 2.2, 2.3)), "armor", paint=pad_paint, obj=obj))
        s.add(Shape(cap(shoulder, elbow, 1.3), "steel", obj=obj + 1))
        fa = elbow + (hand - elbow) * 0.5

        def fore_paint(pl, pw, n):
            band = np.abs((pl - fa) @ ((hand - elbow) / np.linalg.norm(hand - elbow))) < 0.55
            return np.where(band, "neon", "chrome"), np.where(band, 1.2, 1.0)
        s.add(Shape(cap(elbow, hand, 1.7), "chrome", paint=fore_paint, obj=obj + 2))
        s.add(Shape(ell(hand, (1.6, 1.5, 1.5)), "joint", obj=obj + 3))

    # The far arm hangs, swinging a little.
    ls = OTHER_SHOULDER + up
    le = ls + np.array([0.2 - pose["swing"] * 0.5, -3.6, -0.6])
    arm(ls, le, le + np.array([1.0 + pose["swing"], -3.0, 0.0]), 20)
    # The near arm throws, its fist round the grenade.
    rs = THROW_SHOULDER + up
    if pose["arm"] == "carry":
        elbow = rs + np.array([1.4, -3.4, 0.8])
        hand = np.array(GRENADE_CARRIED) + up + np.array([-0.9, -0.2, -0.4])
    else:
        elbow = rs + np.array([1.0, 3.6, 0.6])
        hand = np.array(GRENADE_HELD) + up + np.array([0.6, -2.0, -0.2])
    arm(rs, elbow, hand, 24)
    # Turn it all toward the camera (paint still sees model space).
    for sh_ in s.shapes:
        sh_.R = TURN
        if sh_.paint:
            sh_.paint = (lambda f: lambda pl, pw, n: f(pl, pl, n @ TURN))(sh_.paint)
    return s


def neon_edges(img, scene, buf):
    """Neon parts' silhouette edge in a dark glow instead of black ink."""
    from palette import hex_rgb
    a = buf["alpha"]
    pad = np.pad(a, 1)
    edge = a & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
    neon = scene.names.index("neon")
    mask = edge & (buf["mat"] == neon)
    img[mask, :3] = hex_rgb(NEON_EDGE)
    return img


def grenade_pixels(n=SHELL):
    """The plasma grenade, drawn pixel by pixel: a short steel canister lit
    from the top left, a glowing cyan band round its middle, a spoon lever
    down its right side and a pink arming light on top. Ungraded."""
    from grade import from_oklab
    labs = {k: gc.ramp_lab(v) for k, v in GRENADE_HEX.items()}

    def col(name, f):
        L = labs[name]
        f = float(np.clip(f, 0, 1)) * (len(L) - 1)
        i = int(min(np.floor(f), len(L) - 2))
        t = f - i
        return np.clip(np.round(from_oklab((L[i] * (1 - t) + L[i + 1] * t)[None])[0]), 0, 255)
    img = np.zeros((n, n, 4), np.uint8)

    def put(x, y, name, f):
        img[y, x, :3] = col(name, f)
        img[y, x, 3] = 255
    cx = n // 2
    # Rows from top: cap, shoulder, body, band x2, body, base.
    rows = [(2, 1, "steel"), (3, 2, "steel"), (4, 2, "steel"), (5, 2, "glow"), (6, 2, "glow"),
            (7, 2, "steel"), (8, 1, "steel")]
    for y, half, name in rows:
        for x in range(cx - half, cx + half + 1):
            t = (x - (cx - half)) / max(2 * half, 1)   # 0 left .. 1 right
            if name == "glow":
                f = 0.95 - 0.7 * abs(t - 0.4)
            else:
                f = 0.85 - 0.6 * t - (0.25 if y >= 7 else 0.0) + (0.1 if y == 3 else 0.0)
            put(x, y, name, f)
    # Pink arming light on top, spoon lever down the right side.
    put(cx, 1, "led", 0.8)
    put(cx + 3, 3, "steel", 0.7)
    put(cx + 3, 4, "steel", 0.55)
    put(cx + 3, 5, "steel", 0.4)
    return gc.outline_out(img)


def render(scene, center, pose, w=W, h=H):
    buf = scene.render(w, h, center=center, ss=4, steps=160)
    img = gc.source_pixels(scene, buf, inner=0.5)
    img = neon_edges(img, scene, buf)
    at = TURN @ (np.array(GRENADE_HELD if pose["arm"] == "up" else GRENADE_CARRIED) + np.array([0, pose["bob"], 0]))
    x, y = gc.project(pixr, at, center, w, h)
    gc.stamp(img, grenade_pixels(), x, y)
    return img


POSES = {
    "a": dict(bob=-0.4, near=(2.6, 0.0), far=(-2.6, 0.0), arm="carry", swing=-1.0),
    "b": dict(bob=0.3, near=(0.0, 0.0), far=(0.6, 1.8), arm="carry", swing=0.0),
    "c": dict(bob=-0.4, near=(-2.6, 0.0), far=(2.6, 0.0), arm="carry", swing=1.0),
    "d": dict(bob=0.3, near=(0.6, 1.8), far=(0.0, 0.0), arm="carry", swing=0.0),
    "throw": dict(bob=0.0, near=(2.0, 0.0), far=(-2.0, 0.0), arm="up", swing=0.4),
}


def build():
    with gc.side_view(pixr, 18):
        _build()


def _build():
    center, size = pixr.fit_center(droid(POSES["a"]), W, H, margin=0, anchor="bottom")
    raw = {k: render(droid(p), center, p) for k, p in POSES.items()}
    fin = {k: gc.finish(v, PAINT) for k, v in raw.items()}
    for k in "abcd":
        gc.save(fin[k], os.path.join(OUT, "grenadier-1%s.png" % k))
    gc.save(fin["throw"], os.path.join(OUT, "grenadier-throw-1.png"))
    shell = gc.finish(grenade_pixels(), SMALL)
    shells = gc.tumble(shell)
    for k, f in zip("abcd", shells):
        gc.save(f, os.path.join(OUT, "grenadier-shell-1%s.png" % k))
    others = [os.path.join(gc.ASSETS, "robot", "enemies", n) for n in
              ("grunt-1a.png", "shooter-1a.png", "grunt-3a.png", "bomber-1a.png")]
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    gc.preview("robot", [("walk a-d, throw", [fin[k] for k in ("a", "b", "c", "d", "throw")] + shells[:1]),
                         ("raw", [raw[k] for k in ("a", "b", "c", "d", "throw")])],
               PREVIEW, scale=6, ink=(18, 19, 28), others=others)
    print("robot grenadier ->", OUT, "size", size)


if __name__ == "__main__":
    build()
