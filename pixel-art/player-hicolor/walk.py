"""Walk cycles: 4 frames made from a skin's standing picture.

  frame 0  contact  - front leg (right of `split`) reaches forward, back leg back
  frame 1  passing  - legs together, whole figure 1px up (the bounce)
  frame 2  contact  - legs swapped
  frame 3  passing

Legs are everything from the `hip` row down; each leg is sheared so its top
stays attached and its foot moves `stride` px. Skins without legs hop
("hop"), swish their hem ("hem") or rock side to side ("waddle": the top
half leans `lean` px one way, then the other, feet planted).

Every picture is padded (PAD_X each side, PAD_TOP on top) so strides and
bounces never clip; the game centres skins on their opaque pixels, so the
padding doesn't move anything.
"""
import numpy as np

FRAMES = 4
PAD_X = 2
PAD_TOP = 1

# name -> settings; anything left out is detected (see detect()).
#   mode: "legs" | "hop" | "hem"
#   hip: first leg row, split: first column of the front leg (unpadded art)
#   stride: foot travel in px, hem: rows the hem swish covers
CONFIG = {
    "pickle": {"mode": "hop"},
    "pirate": {"mode": "legs", "hip": 24, "split": 10, "stride": 2},
    "bunny": {"mode": "legs", "hip": 23, "split": 9, "stride": 2},
    "cat": {"mode": "legs", "hip": 21, "split": 9, "stride": 1},
    "hedgehog": {"mode": "legs", "hip": 23, "split": 11, "stride": 1},
    "anime_girl": {"mode": "legs", "hip": 27, "split": 9, "stride": 1},
    "raccoon": {"mode": "legs", "hip": 25, "split": 10, "stride": 1},
    "knight": {"mode": "legs", "hip": 25, "split": 10, "stride": 1},
    "trooper": {"mode": "legs", "hip": 25, "split": 10, "stride": 1},
    "rogue": {"mode": "legs", "hip": 24, "split": 10, "stride": 1},
    "adventurer": {"mode": "legs", "hip": 25, "split": 10, "stride": 1},
    "army": {"mode": "legs", "hip": 25, "split": 10, "stride": 1},
    "biker": {"mode": "legs", "hip": 23, "split": 11, "stride": 1},
    "chef": {"mode": "legs", "hip": 26, "split": 10, "stride": 1},
    "lumberjack": {"mode": "legs", "hip": 24, "split": 10, "stride": 1},
    "beekeeper": {"mode": "legs", "hip": 23, "split": 10, "stride": 1},
    "diver": {"mode": "legs", "hip": 23, "split": 10, "stride": 1},
    "hazmat": {"mode": "legs", "hip": 23, "split": 10, "stride": 1},
    "axolotl": {"mode": "legs", "hip": 20, "split": 10, "stride": 1},
    "traffic_cone": {"mode": "legs", "hip": 20, "split": 10, "stride": 1},
    "cardboard_box": {"mode": "legs", "hip": 20, "split": 9, "stride": 1},
    "tin_robot": {"mode": "legs", "hip": 25, "split": 10, "stride": 1},
    "penguin": {"mode": "waddle", "lean": 1},
    "owl": {"mode": "waddle", "lean": 1},
    "rubber_duck": {"mode": "waddle", "lean": 1},
    "snowman": {"mode": "waddle", "lean": 1},
    "firefighter": {"mode": "legs", "hip": 24, "split": 10, "stride": 1},
    "sensei": {"mode": "legs", "hip": 23, "split": 10, "stride": 1},
    "warrior": {"mode": "legs", "hip": 24, "split": 10, "stride": 1},
    "mariachi": {"mode": "legs", "hip": 22, "split": 10, "stride": 1},
}


def pad(a):
    H, W = a.shape[:2]
    out = np.zeros((H + PAD_TOP, W + 2 * PAD_X, 4), a.dtype)
    out[PAD_TOP:, PAD_X:PAD_X + W] = a
    return out


def _runs(row):
    runs, start = [], None
    for x, v in enumerate(list(row) + [False]):
        if v and start is None:
            start = x
        elif not v and start is not None:
            runs.append((start, x - 1))
            start = None
    return runs


def detect(a):
    """Lowest stretch of rows split into 2+ opaque runs = the legs."""
    op = a[..., 3] > 0
    rows = np.where(op.any(1))[0]
    bot = rows.max()
    y = bot
    gaps = []
    while y >= rows.min():
        runs = _runs(op[y])
        if len(runs) >= 2:
            # gap between the two widest runs nearest the middle
            runs = sorted(runs, key=lambda r: r[0])
            mid = (runs[0][0] + runs[-1][1]) / 2
            best = min(range(len(runs) - 1), key=lambda i: abs((runs[i][1] + runs[i + 1][0]) / 2 - mid))
            gaps.append((runs[best][1] + 1 + runs[best + 1][0]) // 2)
            y -= 1
        elif y >= bot - 1:      # feet may touch on the last row or two
            y -= 1
        else:
            break
    hip = y + 1
    if bot - hip < 3 or not gaps:
        return {"mode": "hop"}
    split = int(round(np.median(gaps)))
    return {"mode": "legs", "hip": int(hip), "split": split}


def settings(name, a):
    cfg = detect(a)
    cfg.update(CONFIG.get(name, {}))
    if cfg["mode"] == "legs":
        op = a[..., 3] > 0
        bot = np.where(op.any(1))[0].max()
        cfg.setdefault("stride", 2 if bot - cfg["hip"] >= 7 else 1)
    return cfg


def _blit(dst, src, mask, dx_rows, dy):
    H, W = src.shape[:2]
    ys, xs = np.nonzero(mask)
    for y, x in zip(ys, xs):
        nx, ny = x + dx_rows[y], y + dy
        if 0 <= nx < W and 0 <= ny < H:
            dst[ny, nx] = src[y, x]


def frames(name, a):
    """a: unpadded RGBA array -> (padded idle, list of padded frames, cfg)"""
    cfg = settings(name, a)
    p = pad(a)
    H, W = p.shape[:2]
    op = p[..., 3] > 0
    rows = np.where(op.any(1))[0]
    bot = rows.max()
    out = []
    zero = np.zeros(H, int)
    for f in range(FRAMES):
        fr = np.zeros_like(p)
        bob = -1 if f % 2 == 1 else 0
        if cfg["mode"] == "hop":
            _blit(fr, p, op, zero, bob)
        elif cfg["mode"] == "waddle":
            # contact frames lean, passing frames stand straight and bob
            side = 0 if f % 2 else (1 if f == 0 else -1)
            top = rows.min()
            dx = np.zeros(H, int)
            for y in range(top, bot + 1):
                dx[y] = int(round(side * cfg.get("lean", 1) * (bot - y) / max(1, bot - top)))
            _blit(fr, p, op, dx, bob)
        elif cfg["mode"] == "hem":
            n = cfg.get("hem", 4)
            side = 0 if f % 2 else (1 if f == 0 else -1)
            dx = np.zeros(H, int)
            for y in range(bot - n + 1, bot + 1):
                if (y - (bot - n)) * 2 > n:
                    dx[y] = side
            _blit(fr, p, op, dx, bob)
        else:
            hip = cfg["hip"] + PAD_TOP
            split = cfg["split"] + PAD_X
            s = cfg["stride"]
            legs = op.copy()
            legs[:hip] = False
            body = op & ~legs
            _blit(fr, p, body, zero, bob)
            length = max(1, bot - hip)
            sign = 0 if f % 2 else (1 if f == 0 else -1)
            for part, direction in ((np.arange(W) < split, -1), (np.arange(W) >= split, 1)):
                m = legs & part[None, :]
                dx = np.zeros(H, int)
                for y in range(hip, bot + 1):
                    dx[y] = int(round(sign * direction * s * (y - hip) / length))
                _blit(fr, p, m, dx, bob)
        out.append(fr)
    return p, out, cfg


def strip(frs):
    return np.concatenate(frs, axis=1)
