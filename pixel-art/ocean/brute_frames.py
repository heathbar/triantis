"""Cut from src/brute-1.png. A pixel the art had that a frame leaves empty is
filled with a shadowed copy of itself so nothing tears, unless it's in the
bottom two rows of its column (a lifted foot or a spreading tip shows the
ground under it) or outside the frame's silhouette. Legs step on a 4-frame
cycle and the fingers wave on an 8-frame one, so the whole loop is 8
frames. Run it before harmonize.py.

python3 brute_frames.py
"""
import math, os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "src", "brute-1.png")
DST = os.path.join(HERE, "orig", "enemies")
FRAMES = 8
PAD = 1  # So the shell can rise.

LEGS = [
    ("A", 8, 12, 24, 26),
    ("BC", 15, 21, 24, 27),
]
FINGERS = [
    ("D", 24, 27, 22),
    ("E", 28, 31, 22),
    ("F1", 32, 34, 21),
    ("F2", 35, 36, 20),
    ("F3", 37, 39, 20),
]
STEP_UP = ["A", None, "BC", None]
SHADOW = 0.35


def load_base():
    src = np.array(Image.open(SRC).convert("RGBA"))
    h, w = src.shape[:2]
    base = np.zeros((h + PAD, w, 4), np.uint8)
    base[PAD:] = src
    return base


def finger_offsets(i, frame):
    s = math.sin(2 * math.pi * frame / FRAMES - i * math.pi / 3)
    tip = 1 if s > 0.38 else (-1 if s < -0.38 else 0)
    full = abs(s) > 0.9
    curl = -1 if s > 0.9 else 0
    return tip, full, curl


def paste(canvas, layer, dx, dy):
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
    paste(out, body, 0, 0)  # So a planted leg stretches.
    paste(out, body, 0, bob)
    for name, *_ in LEGS:
        paste(out, parts[name], 0, -1 if name == up else 0)
    # Fingers hang from the claw, so they bob with the body. Still ones first,
    # so the moving ones draw on top of their neighbours.
    order = sorted(range(len(FINGERS)), key=lambda i: finger_offsets(i, frame)[0] != 0)
    for i in order:
        name, x0, x1, y0 = FINGERS[i]
        tip, full, curl = finger_offsets(i, frame)
        layer = parts[name]
        bend_from = y0 + (1 if full else 2)
        upper = layer.copy()
        upper[bend_from:] = 0
        lower = layer.copy()
        lower[:bend_from] = 0
        paste(out, upper, 0, bob)
        if curl:
            end = np.nonzero(layer[..., 3].any(axis=1))[0].max()
            tipl = lower.copy()
            tipl[:end - 1] = 0
            lower[end - 1:] = 0
            paste(out, lower, tip, bob)
            paste(out, tipl, tip, bob + curl)
        else:
            paste(out, lower, tip, bob)

    # The bottom two rows of a column may show the ground: a lifted foot or a
    # spread tip.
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
