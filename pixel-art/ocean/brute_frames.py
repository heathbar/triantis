"""The hermit crab's (act 2 brute) walk frames, cut from the user's drawing.

src/brute-1.png is the user's original 40x27 crab. This writes eight 40x28
frames (one spare row on top for the bob) to orig/enemies/brute-1a..h.png,
which harmonize.py then grades like every other ocean enemy.

  - legs: the back leg (A) and the middle legs' foot (BC) lift a pixel in
    turn; the shell rises a pixel while a leg is up, and the planted leg
    stretches to keep it joined (the body's old bottom row is drawn under it)
  - fingers: the five tentacle fingers at the front sway left and right on a
    travelling wave, the tip first and the bend climbing higher at the ends
    of the swing, and each tip curls up a pixel at the front of its swing
  - nothing tears: a pixel the art had that a frame leaves empty is filled
    with a shadowed copy of itself, unless it's in the bottom two rows of its
    column (a lifted foot or a spreading tip shows the ground under it) or
    outside the frame's silhouette (a finger swaying in from the edge)

Legs step on a 4-frame cycle and the fingers wave on an 8-frame one, so the
whole loop is 8 frames (brute.gd plays act art at 0.15 s a frame).

python3 brute_frames.py   (build.py runs it before harmonize.py)
"""
import math, os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "src", "brute-1.png")
DST = os.path.join(HERE, "orig", "enemies")
FRAMES = 8
PAD = 1  # the spare row on top, so the shell can rise

# Moving parts, in frame coordinates (the drawing sits PAD rows down):
# (name, x0, x1, top row, bottom row), inclusive.
LEGS = [
    ("A", 8, 12, 24, 26),    # back leg's foot
    ("BC", 15, 21, 24, 27),  # the middle legs' shared foot
]
# Fingers: (name, x0, x1, top row of the moving part). They run to row 27.
FINGERS = [
    ("D", 24, 27, 22),
    ("E", 28, 31, 22),
    ("F1", 32, 34, 21),
    ("F2", 35, 36, 20),
    ("F3", 37, 39, 20),
]
# Which leg is up on each step of the 4-frame cycle (None: both planted).
STEP_UP = ["A", None, "BC", None]
SHADOW = 0.35  # a torn-open pixel keeps this much of its own colour


def load_base():
    src = np.array(Image.open(SRC).convert("RGBA"))
    h, w = src.shape[:2]
    base = np.zeros((h + PAD, w, 4), np.uint8)
    base[PAD:] = src
    return base


def finger_offsets(i, frame):
    """Per-row (dx, dy) for finger i: a sway that starts at the tip."""
    s = math.sin(2 * math.pi * frame / FRAMES - i * math.pi / 3)
    tip = 1 if s > 0.38 else (-1 if s < -0.38 else 0)
    full = abs(s) > 0.9  # the ends of the swing bend it higher up
    curl = -1 if s > 0.9 else 0
    return tip, full, curl


def paste(canvas, layer, dx, dy):
    """Draws `layer`'s opaque pixels onto canvas, moved by (dx, dy)."""
    h, w = layer.shape[:2]
    moved = np.zeros_like(layer)
    ys0, ys1 = max(0, -dy), min(h, h - dy)
    xs0, xs1 = max(0, -dx), min(w, w - dx)
    moved[ys0 + dy:ys1 + dy, xs0 + dx:xs1 + dx] = layer[ys0:ys1, xs0:xs1]
    on = moved[..., 3] > 0
    canvas[on] = moved[on]


def make_frame(base, frame):
    h, w = base.shape[:2]
    solid = base[..., 3] > 0
    # Every moving part's own layer, cut out of the body.
    parts = {}
    body = base.copy()
    for name, x0, x1, y0, y1 in LEGS:
        layer = np.zeros_like(base)
        layer[y0:y1 + 1, x0:x1 + 1] = base[y0:y1 + 1, x0:x1 + 1]
        body[y0:y1 + 1, x0:x1 + 1] = 0
        parts[name] = layer
    for name, x0, x1, y0 in FINGERS:
        layer = np.zeros_like(base)
        layer[y0:, x0:x1 + 1] = base[y0:, x0:x1 + 1]
        body[y0:, x0:x1 + 1] = 0
        parts[name] = layer

    up = STEP_UP[frame % len(STEP_UP)]
    bob = -1 if up else 0
    out = np.zeros_like(base)
    paste(out, body, 0, 0)    # the old bottom row, so a planted leg stretches
    paste(out, body, 0, bob)  # the body, risen while a leg is up
    for name, *_ in LEGS:
        paste(out, parts[name], 0, -1 if name == up else 0)
    # Fingers hang from the claw, so they bob with the body. Still ones
    # first, so the moving ones draw on top of their neighbours.
    order = sorted(range(len(FINGERS)), key=lambda i: finger_offsets(i, frame)[0] != 0)
    for i in order:
        name, x0, x1, y0 = FINGERS[i]
        tip, full, curl = finger_offsets(i, frame)
        layer = parts[name]
        # Rows: the first two stay put (the knuckle); below them the tip's
        # sway (or, at the ends of the swing, from the knuckle down).
        bend_from = y0 + (1 if full else 2)
        upper = layer.copy()
        upper[bend_from:] = 0
        lower = layer.copy()
        lower[:bend_from] = 0
        paste(out, upper, 0, bob)
        if curl:
            # The last two rows curl up under the finger.
            end = np.nonzero(layer[..., 3].any(axis=1))[0].max()
            tipl = lower.copy()
            tipl[:end - 1] = 0
            lower[end - 1:] = 0
            paste(out, lower, tip, bob)
            paste(out, tipl, tip, bob + curl)
        else:
            paste(out, lower, tip, bob)

    # Mend tears: art the frame left empty is shadowed, except in the bottom
    # two rows of its column (a lifted foot or a spread tip).
    torn = solid & (out[..., 3] == 0)
    bottom = np.array([np.nonzero(solid[:, x])[0].max() if solid[:, x].any() else -1 for x in range(w)])
    rows = np.arange(h)[:, None]
    torn &= rows < (bottom[None, :] - 1)
    # A finger swaying in from the outside edge just moves the edge in.
    drawn = out[..., 3] > 0
    for y in range(h):
        xs = np.nonzero(drawn[y])[0]
        if len(xs):
            torn[y, :xs.min()] = False
            torn[y, xs.max() + 1:] = False
    out[torn, :3] = np.round(base[torn, :3] * SHADOW).astype(np.uint8)
    out[torn, 3] = 255
    return out


def holes(img):
    """Transparent pixels with no way out to the frame's edge."""
    from scipy import ndimage
    clear = img[..., 3] == 0
    lab, n = ndimage.label(clear)
    edge = set(lab[0]) | set(lab[-1]) | set(lab[:, 0]) | set(lab[:, -1])
    return int(sum((lab == k).sum() for k in range(1, n + 1) if k not in edge))


def build():
    base = load_base()
    os.makedirs(DST, exist_ok=True)
    for f in range(FRAMES):
        img = make_frame(base, f)
        assert holes(img) == 0, "frame %d has a hole" % f
        Image.fromarray(img, "RGBA").save(os.path.join(DST, "brute-1%s.png" % "abcdefgh"[f]))
    print("hermit crab: %d frames -> %s" % (FRAMES, DST))


if __name__ == "__main__":
    build()
