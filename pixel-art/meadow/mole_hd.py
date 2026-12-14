"""The meadow's boss, the Great Mole (scripts/bosses/mole.gd): a huge velvety
mole that tunnels under the meadow and bursts up out of the ground.

Out (out/boss/, installed into assets/meadow/boss/ by build.py):
  mole-rise-1a..e   bursting up out of its hole (a: claw tips, e: up to its
                    hips with its digging hands thrown up)
  mole-daze-1a..d   sitting up out of the hole, dazed, swaying (a loop)
  mole-dead-1a..b   dead: X'd-out eyes, then its mouth drops open
                    (asked 2026-12-13)
  mole-hole-1       the hole it leaves (a decal on the ground)
  mole-mound-1a..c  the mound of earth heaving along over it while it digs
  mole-clod-1a..b   a lump of earth it throws out when it bursts up
All the mole's frames share one canvas, the hole's middle on the same spot.

Modelled with pixr (signed-distance shapes, lit from the top left), turned
into outlined pixel art by ../grenadier_common.py, then given the meadow's
furry-enemy treatment and grade (as grenadier_hd.py does).

python3 mole_hd.py  -> out/boss/mole-*.png + previews/mole.png
"""
import math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))

import pixr
from pixr import Scene, Shape, Material, fbm, rot
import grenadier_common as gc
from grenadier_common import ell, cap, blend

OUT = os.path.join(HERE, "out", "boss")
PREVIEW = os.path.join(HERE, "previews", "mole.png")

# The mole's canvas, and where the middle of its hole is on it (the game
# draws every mole frame with this pixel on the hole's centre).
W, H = 72, 66
HOLE_AT = (36, 58)
FUR = {"spec": 0.0}
SOIL = {"spec": 0.0, "volume": 0.3, "parts": 0.2, "texture": 0.1}

MATS = {
    "fur": Material(["#141110", "#211b19", "#2f2724", "#403631", "#544840", "#6c5d52", "#867462"]),
    "pink": Material(["#4e2224", "#7e3e3e", "#b2665f", "#d89488", "#efbcae", "#f8dcd0"], ks=0.25, shin=14),
    "claw": Material(["#3e3628", "#766c52", "#b2a684", "#dcd2b2", "#f2ecd8"], ks=0.4, shin=20),
    "eye": Material(["#060508", "#100e12", "#26222a"], ks=0.7, shin=30),
    "soil": Material(["#1a110a", "#30200f", "#4a321a", "#664828", "#866038", "#a47c4c"]),
    "mouth": Material(["#1c0608", "#36100f", "#521a18", "#6e2a24"], ks=0.3, shin=16),
    "pit": Material(["#050405", "#0b0808", "#140f0c", "#1e1610"], ambient=0.5),
    "grass": Material(["#1a2a12", "#2e4a1c", "#4a6c2a", "#6a8e3a"]),
}
CATCHLIGHT = "#e8e4ee"
EYE = 20
SOIL_OBJ, PIT_OBJ = 40, 41
MOUTH = 30


def soil_bump(scale=0.7, amp=0.9, seed=5):
    return lambda p: fbm(p * scale, 3, seed) * amp


def fur_bump(scale=1.0, amp=0.3, seed=3):
    return lambda p: fbm(p * scale, 3, seed) * amp


def above_ground(fn, ground=0.0):
    """`fn` cut off at the ground (only what's above y = ground is left)."""
    return lambda p: np.maximum(fn(p), ground - p[:, 1])


def rim_shapes(s, radius=18.0, tube=4.6, seed=5, heave=1.0):
    """The broken earth round the hole: a lumpy ring of soil with a few
    thrown clods and grass tufts torn up with it."""
    def ring(p):
        q = np.stack([np.sqrt(p[:, 0] ** 2 + (p[:, 2] * 1.0) ** 2) - radius, p[:, 1] - 0.4], -1)
        lump = fbm(p * 0.45, 2, seed) * 2.2
        return np.sqrt((q ** 2).sum(-1)) - tube * heave - lump
    s.add(Shape(above_ground(ring), "soil", bump=soil_bump(seed=seed), bump_k=0.9, obj=SOIL_OBJ))
    rng = np.random.default_rng(seed)
    for k in range(7):
        a = k / 7 * 2 * math.pi + rng.uniform(-0.3, 0.3)
        r = radius + tube + rng.uniform(1.0, 4.0)
        c = (math.cos(a) * r, rng.uniform(0.6, 1.4), math.sin(a) * r)
        s.add(Shape(above_ground(ell(c, (rng.uniform(1.4, 2.4),) * 3)), "soil",
                    bump=soil_bump(1.1, 0.5, seed + k), obj=SOIL_OBJ + 2 + k))
    for k in range(5):
        a = k / 5 * 2 * math.pi + 0.5 + rng.uniform(-0.2, 0.2)
        r = radius + tube * 0.6
        base = np.array([math.cos(a) * r, 2.0 * heave, math.sin(a) * r])
        tip = base + np.array([math.cos(a) * 2.5, 3.5, math.sin(a) * 2.5])
        s.add(Shape(cap(base, tip, 0.8), "grass", obj=SOIL_OBJ + 12 + k))


def pit_shape(s, radius=17.0):
    """The dark mouth of the tunnel inside the rim."""
    s.add(Shape(lambda p: np.maximum(np.sqrt(p[:, 0] ** 2 + p[:, 2] ** 2) - radius, np.abs(p[:, 1] - 0.2) - 0.2),
                "pit", obj=PIT_OBJ))


def mole(s, pose):
    """pose: sink (px into the ground), arms ("up", "out", "droop"), sway
    (deg the body leans side to side), eyes ("open", "shut" or "x": dead),
    head (deg the head tilts), mouth (True: hanging open)."""
    down = np.array([0.0, -pose["sink"], 0.0])
    sway = pose["sway"]
    R = rot(roll=sway)

    def at(v):
        return np.asarray(v, float) @ R.T + down

    cut = lambda fn: above_ground(fn)
    # Body: a big velvety pear, widest at the shoulders.
    body = blend([ell(at((0.0, 10.0, 0.0)), (14.5, 14.0, 11.5)),
                  ell(at((0.0, 22.0, 1.0)), (15.5, 9.5, 11.0))], 4.0)
    s.add(Shape(cut(body), "fur", bump=fur_bump(), bump_k=0.7, obj=0))
    # Head: low and broad, melting into the shoulders, then the long snout.
    tilt = rot(roll=pose["head"])
    hc = at((0.0, 31.0, 3.5))
    head = blend([ell(hc, (10.5, 8.0, 8.5), tilt),
                  cap(hc + np.array([0.0, -1.0, 5.0]), hc + np.array([0.0, -3.4, 12.0]), 3.6)], 2.6)
    s.add(Shape(cut(head), "fur", bump=fur_bump(1.2, 0.22), bump_k=0.6, obj=1))
    tip = hc + np.array([0.0, -3.8, 13.6])
    s.add(Shape(cut(ell(tip, (3.4, 2.7, 2.4))), "pink", obj=2))
    for dx in (-1.3, 1.3):
        s.add(Shape(cut(ell(tip + np.array([dx, -0.3, 2.0]), (0.7, 0.8, 0.5))), "eye", obj=3))
    # Eyes: tiny beads sunk in the fur (or squeezed shut: dark slits).
    for side in (-1, 1):
        ec = hc + np.array([side * 5.2, 2.4, 6.0])
        if pose["eyes"] == "open":
            s.add(Shape(cut(ell(ec, (1.1, 1.1, 0.8))), "eye", obj=EYE if side < 0 else EYE + 1))
        elif pose["eyes"] == "x":
            # (Marked by a bead; the X is drawn over it as pixels, x_eyes.)
            s.add(Shape(cut(ell(ec, (1.1, 1.1, 0.8))), "eye", obj=EYE + 4 + (side > 0)))
        else:
            s.add(Shape(cut(ell(ec, (1.4, 0.45, 0.6), rot(roll=-side * 15))), "eye", obj=EYE + 2 + side))
    # The mouth, hanging open under the nose: dark inside, the pink lower
    # jaw dropped below it.
    if pose.get("mouth"):
        mc = tip + np.array([0.0, -3.6, -0.8])
        s.add(Shape(cut(ell(mc, (2.3, 2.2, 1.4))), "mouth", obj=MOUTH))
        s.add(Shape(cut(ell(mc + np.array([0.0, -2.4, -0.3]), (2.7, 1.1, 1.5))), "pink", obj=MOUTH + 1))
    # Arms and the great spade hands, each with five pale digging claws.
    arm = pose["arms"]
    for side in (-1, 1):
        shoulder = at((side * 11.5, 21.0, 4.0))
        if arm == "up":
            hand = at((side * 22.0, 33.0, 6.0))
            spread, lift = 0.55, 1.0
        elif arm == "out":
            hand = at((side * 23.0, 20.0, 7.0))
            spread, lift = 0.35, 0.3
        else:
            hand = at((side * 13.0, 11.0, 10.0))
            spread, lift = 0.2, -0.6
        s.add(Shape(cut(cap(shoulder, hand, 4.4)), "fur", bump=fur_bump(), obj=4 + (side > 0)))
        out = (hand - shoulder) / np.linalg.norm(hand - shoulder)
        Rh = rot(roll=side * (-30 if arm == "up" else -10 if arm == "out" else 20))
        s.add(Shape(cut(ell(hand, (5.6, 6.4, 2.6), Rh)), "pink", obj=6 + (side > 0)))
        for k in range(5):
            f = (k - 2) * spread
            d = out * math.cos(f) + np.array([0.0, 1.0, 0.0]) * math.sin(f) * side
            d = d + np.array([0.0, lift * 0.4, 0.15])
            d /= np.linalg.norm(d)
            base = hand + d * 4.6
            s.add(Shape(cut(cap(base, base + d * 4.2, 0.9)), "claw", obj=8 + k + (5 if side > 0 else 0)))


def scene(pose):
    s = Scene(dict(MATS))
    pit_shape(s)
    rim_shapes(s, heave=pose.get("heave", 1.0))
    if pose is not None and pose.get("sink", 99) < 46:
        mole(s, pose)
    return s


def render(s, center, w, h):
    buf = s.render(w, h, center=center, ss=4, steps=180)
    img = gc.source_pixels(s, buf, inner=0.55)
    gc.highlight(img, buf, EYE, CATCHLIGHT)
    gc.highlight(img, buf, EYE + 1, CATCHLIGHT)
    return img


RISE = {
    "a": dict(sink=33, arms="up", sway=0, eyes="shut", head=0, heave=1.25),
    "b": dict(sink=30, arms="up", sway=-3, eyes="shut", head=4, heave=1.2),
    "c": dict(sink=18, arms="up", sway=2, eyes="open", head=-3, heave=1.1),
    "d": dict(sink=8, arms="up", sway=0, eyes="open", head=0, heave=1.0),
    "e": dict(sink=2, arms="up", sway=0, eyes="open", head=0, heave=1.0),
}
DAZE = {
    "a": dict(sink=4, arms="droop", sway=-5, eyes="shut", head=8),
    "b": dict(sink=4, arms="droop", sway=-1, eyes="shut", head=3),
    "c": dict(sink=4, arms="droop", sway=5, eyes="shut", head=-8),
    "d": dict(sink=4, arms="droop", sway=1, eyes="shut", head=-3),
}


DEAD = dict(sink=6, arms="droop", sway=-3, eyes="x", head=0, mouth=True)
X_INK = "#08060a"


def x_eyes(img, buf):
    """A black 3x3 X over each of the dead pose's eye beads (one hidden behind
    the snout: mirrored across the nose from the other)."""
    spots = {}
    for obj in (EYE + 4, EYE + 5):
        ys, xs = np.nonzero((buf["obj"] == obj) & buf["alpha"])
        if len(xs):
            spots[obj] = (int(round(xs.mean())), int(round(ys.mean())))
    if len(spots) == 1:
        ys, xs = np.nonzero((buf["obj"] == 2) & buf["alpha"])
        nose = xs.mean()
        (cx, cy), = spots.values()
        spots[0] = (int(round(2 * nose - cx)), cy)
    for cx, cy in spots.values():
        for d in (-1, 0, 1):
            for x, y in ((cx + d, cy + d), (cx + d, cy - d)):
                gc.put(img, x, y, X_INK)


def mound(seed, heave):
    s = Scene(dict(MATS))
    hump = lambda p: pixr.sd_ellipsoid(p - np.array([0.0, -2.0, 0.0]), np.array([11.0, 8.0 * heave, 9.0]))
    lump = lambda p: hump(p) - fbm(p * 0.5, 2, seed) * 1.6
    s.add(Shape(above_ground(lump), "soil", bump=soil_bump(0.9, 0.8, seed), bump_k=1.0, obj=SOIL_OBJ))
    rng = np.random.default_rng(seed)
    for k in range(4):
        a = rng.uniform(0, 2 * math.pi)
        c = (math.cos(a) * 12.0, 0.8, math.sin(a) * 9.0)
        s.add(Shape(above_ground(ell(c, (1.5,) * 3)), "soil", obj=SOIL_OBJ + 1 + k))
    for k in range(3):
        a = rng.uniform(0, 2 * math.pi)
        base = np.array([math.cos(a) * 7.0, 3.0 * heave, math.sin(a) * 5.0])
        s.add(Shape(cap(base, base + np.array([math.cos(a) * 1.5, 3.0, 0.5]), 0.7), "grass", obj=SOIL_OBJ + 6 + k))
    return s


def build():
    with gc.side_view(pixr, 30):
        _build()


def _build():
    # One view for every mole frame: the full sitting-up pose standing on
    # the canvas bottom (less a margin), so the hole is in the same place.
    full = scene(RISE["e"])
    center, size = pixr.fit_center(full, W, H, margin=2, anchor="bottom")
    center = (center[0] - 0.5, center[1])
    raw, fin = {}, {}
    for name, poses in (("rise", RISE), ("daze", DAZE)):
        for k, pose in poses.items():
            img = render(scene(pose), center, W, H)
            raw[name + k] = img
            fin[name + k] = gc.finish(img, FUR)
            gc.save(fin[name + k], os.path.join(OUT, "mole-%s-1%s.png" % (name, k)))
    for k, mouth in (("a", False), ("b", True)):
        dead = scene(dict(DEAD, mouth=mouth))
        buf = dead.render(W, H, center=center, ss=4, steps=180)
        fin["dead" + k] = gc.finish(gc.source_pixels(dead, buf, inner=0.55), FUR)
        x_eyes(fin["dead" + k], buf)
        gc.save(fin["dead" + k], os.path.join(OUT, "mole-dead-1%s.png" % k))
    # The hole alone, on the same canvas (it's drawn as a decal under the
    # mole, so the rise frames' own rim covers it while it's there).
    hole = Scene(dict(MATS))
    pit_shape(hole)
    rim_shapes(hole, heave=0.8)
    hole_img = gc.finish(render(hole, center, W, H), SOIL)
    ys, xs = np.nonzero(hole_img[..., 3])
    hole_img = hole_img[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    print("hole box", xs.min(), ys.min(), xs.max(), ys.max())
    gc.save(hole_img, os.path.join(OUT, "mole-hole-1.png"))
    mounds = []
    for k, (seed, heave) in zip("abc", ((11, 1.0), (12, 1.18), (13, 0.9))):
        m = mound(seed, heave)
        mc, _ = pixr.fit_center(mound(11, 1.2), 30, 22, margin=1, anchor="bottom")
        img = gc.finish(render(m, mc, 30, 22), SOIL)
        mounds.append(img)
        gc.save(img, os.path.join(OUT, "mole-mound-1%s.png" % k))
    clods = []
    for k, seed in zip("ab", (21, 22)):
        s = Scene(dict(MATS))
        s.add(Shape(lambda p, sd=seed: pixr.sd_ellipsoid(p, np.array([3.4, 3.0, 3.2])) - fbm(p * 0.8, 2, sd) * 0.9,
                    "soil", bump=soil_bump(1.2, 0.5, seed), obj=SOIL_OBJ))
        s.add(Shape(cap((0.5, 2.4, 0.5), (1.6, 5.0, 1.0), 0.6), "grass", obj=SOIL_OBJ + 1))
        img = gc.finish(render(s, (0.4, 1.2), 11, 12), SOIL)
        clods.append(img)
        gc.save(img, os.path.join(OUT, "mole-clod-1%s.png" % k))
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    others = [os.path.join(gc.ASSETS, "meadow", "enemies", n) for n in
              ("brute-1a.png", "grenadier-1a.png", "grunt-1a.png")]
    gc.preview("meadow", [("rise a-e", [fin["rise" + k] for k in "abcde"]),
                          ("daze a-d, dead", [fin["daze" + k] for k in "abcd"] + [fin["deada"], fin["deadb"]]),
                          ("hole, mounds, clods", [hole_img] + mounds + clods),
                          ("raw", [raw["rise" + k] for k in "ace"] + [raw["dazea"]])],
               PREVIEW, scale=5, ink=(26, 32, 25), others=others)
    print("meadow mole ->", OUT, "size", size)


if __name__ == "__main__":
    build()
