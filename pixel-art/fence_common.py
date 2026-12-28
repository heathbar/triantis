"""Helpers shared by the acts' fences (pixel-art/<act>/fences_hd.py).

A fence is modelled once in 3D and drawn from two sides:
  fence-1.png       192x32  running left to right (tiles every 192 px, the
                            length of a pane: BraidTuning.FENCE_PANE)
  fence-side-1.png  32x192  running up and down, for the panes of vertical
                            slices and for seals (tiles every 192 px too)
Both are seen by the act's usual camera (pixr.py: from the front and above),
so posts stand up in both. Posts are BAY px apart, half a bay in from the
tile's ends, so a pane ends in half a bay against its wall and the tiles
carry on seamlessly along a longer one.

Two kinds of parts:
  solids  pixr.py shapes (posts, rails, floats): crisp pixels, no outline,
          soft dark edges, like the act's props (pixr.to_photo)
  wires   thin round strands along 3D curves (chain-link, netting, rope):
          drawn at K x K samples a pixel, so a strand thinner than a pixel
          comes out see-through instead of broken up
Everything casts its shadow on the ground, down and to the right (pixr's
SHADOW_LIGHT), baked in as see-through INK.

A model is written once, along the fence: `Frame` turns (along, height, out)
into the world for the view being drawn.

The act's modules (palette, grade, pixr) are imported by name, so they
resolve to the calling act's copies (as in props_common.py).
"""
import math, multiprocessing, os
import numpy as np
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
LENGTH = 192          # px a tile covers along the fence
BAY = 48              # px between posts
THICK = 32            # px across the tile
K = 5                 # samples a pixel, each way
FOOT_FRONT = 27.0     # fence-1: the row the fence stands on
LINE_SIDE = 11.0      # fence-side-1: the column the fence stands on (its shadow falls to the right)
FOOT_SIDE = 36.0      # fence-side-1: the row the first post stands on


class Frame:
    """Places the fence for one view. `along` is px along the fence on the
    screen (0 .. LENGTH), `up` the height and `out` the distance in front of
    the fence (toward the viewer from the front, to the right from the
    side), both in world units."""

    def __init__(self, side):
        import pixr
        self.side = side
        self.sin, self.cos = math.sin(pixr.PHI), math.cos(pixr.PHI)
        self.w, self.h = (THICK, LENGTH) if side else (LENGTH, THICK)
        self.posts = [BAY * (k + 0.5) for k in range(LENGTH // BAY)]

    def at(self, along, up=0.0, out=0.0):
        """World point (or points) of a place on the fence."""
        along, up, out = np.broadcast_arrays(*(np.asarray(v, float) for v in (along, up, out)))
        if self.side:
            # Posts' feet: FOOT_SIDE for the first post (along = BAY / 2).
            row = along - BAY / 2 + FOOT_SIDE
            return np.stack([LINE_SIDE - self.w / 2 + out, up, (row - self.h / 2) / self.sin], -1)
        return np.stack([along - self.w / 2, up, (FOOT_FRONT - self.h / 2) / self.sin + out], -1)

    def turn(self):
        """Rotation for a shape modelled along local x. (From the side its
        front, local z, turns to the left.)"""
        import pixr
        return pixr.rot(yaw=-90) if self.side else np.eye(3)

    def screen(self, p):
        """Canvas px (x, y) and depth (nearer is smaller) of world points."""
        import pixr
        return p[..., 0] + self.w / 2, self.h / 2 - (p @ pixr.UP), p @ pixr.FWD + 300.0


class Wire:
    """A round strand through `points` (n, 3), radius `r` px. `color`: linear
    RGB, one or one per point. `shine`: how bright its highlight is."""

    def __init__(self, points, r, color, shine=0.0, light=1.0, casts=1.0):
        self.points = np.asarray(points, float)
        self.r, self.shine, self.casts = r, shine, casts
        self.color = np.broadcast_to(np.asarray(color, float), self.points.shape).copy()
        self.light = np.broadcast_to(np.asarray(light, float), self.points.shape[:1]).copy()

    def dense(self, step):
        """Points every `step` px along it, with their colour, light and
        direction: the ones above the ground."""
        seg = np.diff(self.points, axis=0)
        s = np.r_[0.0, np.cumsum(np.linalg.norm(seg, axis=1))]
        at = np.linspace(0.0, s[-1], max(2, int(s[-1] / step) + 1))
        p = np.stack([np.interp(at, s, self.points[:, k]) for k in range(3)], -1)
        c = np.stack([np.interp(at, s, self.color[:, k]) for k in range(3)], -1)
        t = np.gradient(p, axis=0)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        up = p[:, 1] > -0.3
        return p[up], c[up], np.interp(at, s, self.light)[up], t[up]


def _strand_light(t, shine):
    """Light on a round strand running along `t`: brightest across the sun."""
    import pixr
    diff = np.sqrt(np.clip(1 - (t @ pixr.LIGHT) ** 2, 0, 1))
    spec = np.sqrt(np.clip(1 - (t @ pixr.HALF) ** 2, 0, 1)) ** 24 * shine
    return 0.26 + 0.74 * diff, spec


def _stamp(shape, x, y, r):
    """(rows, cols, which point, height 0-1 on the round) of the samples each
    disc covers."""
    reach = int(math.ceil(r))
    out = []
    for dy in range(-reach, reach + 1):
        for dx in range(-reach, reach + 1):
            cx, cy = np.floor(x) + dx, np.floor(y) + dy
            d2 = (cx + 0.5 - x) ** 2 + (cy + 0.5 - y) ** 2
            ok = (d2 <= r * r) & (cx >= 0) & (cy >= 0) & (cx < shape[1]) & (cy < shape[0])
            i = np.nonzero(ok)[0]
            out.append((cy[i].astype(int), cx[i].astype(int), i, np.sqrt(1 - d2[i] / (r * r))))
    return [np.concatenate(v) for v in zip(*out)]


_job = {}   # what _slice works on: inherited by the forked workers, as a scene can't be pickled


def _slice(at):
    """Samples `at` (x0, x1, y0, y1) of the solids: whether there's one above
    the ground, its colour (linear), its depth, and how dark its shadow and
    the crevice at its foot make the ground there."""
    import pixr
    frame, scene, base, exposure, contrast, reach = (_job[k] for k in
                                                     ("frame", "scene", "base", "exposure", "contrast", "reach"))
    x0, x1, y0, y1 = at
    W, H = x1 - x0, y1 - y0
    center = ((x0 + x1) / 2 / K - frame.w / 2, frame.h / 2 - (y0 + y1) / 2 / K)
    buf = scene.render(W, H, center, ss=1, zoom=K)
    U, V = np.meshgrid((np.arange(x0, x1) + 0.5) / K - frame.w / 2, frame.h / 2 - (np.arange(y0, y1) + 0.5) / K)
    # Anything under the ground is hidden by it.
    height = V * frame.cos - (np.where(buf["alpha"], buf["depth"], 0.0) - 300.0) * frame.sin
    solid = buf["alpha"] & (height > 0)
    col = np.zeros((H, W, 3))
    col[solid] = base[buf["mat"][solid]] * (np.clip(buf["light"][solid], 0, None) ** contrast * exposure)[:, None]
    depth = np.where(solid, buf["depth"], np.inf)
    # The ground between: how far up the caster of its shadow is goes by how
    # far off it is (the shadow runs `tilt` px a unit of height).
    dark = np.zeros((H, W))
    pg = np.stack([U, np.full_like(U, 0.12), -V / frame.sin], -1)[~solid]
    if len(pg):
        L = pixr.SHADOW_LIGHT
        tilt = math.hypot(L[0], L[2]) / L[1]
        lit = scene._shadow(pg, k=9.0, light_dir=L, floor=0.0)
        near, _ = scene.dist(pg)
        ao = scene._ao(pg, np.tile([0.0, 1.0, 0.0], (len(pg), 1)))
        dark[~solid] = np.clip((1 - lit) * np.clip(1.12 - near / (reach * tilt), 0, 1) * 0.9 + (1 - ao) * 0.9, 0, 1)
    return solid, col, depth, dark


def draw(frame, scene, wires, grade_fn, exposure=1.55, contrast=2.0, edge=0.66, inner=0.72, wire_gain=1.35,
         shadow=0.62, reach=30.0, cast_gain=1.7, ink=None, grain=0.05, seed=0):
    """Renders the model to an RGBA picture. `grade_fn`: linear RGB (n, 3) ->
    the act's sRGB 0-255. `reach`: the height whose shadow has nearly faded;
    `cast_gain`: how dark the wires' shadows are; `ink`: the shadows' colour
    (hex; the act's INK)."""
    import pixr
    from palette import INK, hex_rgb
    from grade import to_oklab, from_oklab, srgb_to_linear
    w, h = frame.w, frame.h
    W, H = w * K, h * K
    rng = np.random.default_rng(seed)

    # Solids, one sample per fine pixel, a slice of the fence to each core.
    base = np.zeros((len(scene.names), 3))
    for i, name in enumerate(scene.names):
        m = scene.materials[name]
        lab = to_oklab(np.array(m.ramp, float))
        base[i] = srgb_to_linear(from_oklab(pixr._ramp_at(lab, getattr(m, "albedo_at", 0.7) * (len(m.ramp) - 1))[None])[0])
    _job.update(frame=frame, scene=scene, base=base, exposure=exposure, contrast=contrast, reach=reach)
    step = 12 * K
    slices = [(0, W, y, y + step) for y in range(0, H, step)] if frame.side else \
        [(x, x + step, 0, H) for x in range(0, W, step)]
    with multiprocessing.get_context("fork").Pool() as pool:
        parts = pool.map(_slice, slices, chunksize=1)
    solid, col, solid_depth, dark = (np.concatenate(p, 0 if frame.side else 1) for p in zip(*parts))
    depth = solid_depth.copy()

    # Wires in front of them.
    is_wire = np.zeros((H, W), bool)
    cast = np.zeros((H, W))
    for wire in wires:
        p, c, light, t = wire.dense(0.5 / K)
        diff, spec = _strand_light(t, wire.shine)
        x, y, d = frame.screen(p)
        rows, cols, i, bulge = _stamp((H, W), x * K, y * K, wire.r * K)
        # The nearest sample wins: sort far to near, so it's written last.
        order = np.argsort(-(d[i] - bulge * wire.r), kind="stable")
        rows, cols, i, bulge = rows[order], cols[order], i[order], bulge[order]
        near = d[i] - bulge * wire.r - 0.05
        lit = c[i] * ((0.45 + 0.55 * bulge) * diff[i] * light[i])[:, None] * exposure + (spec[i] * bulge ** 3 * light[i])[:, None]
        got = np.full((H, W), np.inf)
        got[rows, cols] = near
        new = np.zeros((H, W, 3))
        new[rows, cols] = lit
        front = got < depth
        col[front], depth[front], is_wire[front] = new[front], got[front], True
        # Its shadow on the ground.
        if wire.casts:
            L = pixr.SHADOW_LIGHT
            g = p - L * (np.maximum(p[:, 1], 0) / L[1])[:, None]
            sx, sy, _ = frame.screen(g)
            rows, cols, i, _ = _stamp((H, W), sx * K, sy * K, max(wire.r * K, 1.0))
            np.maximum.at(cast, (rows, cols), wire.casts * np.clip(1.12 - p[i, 1] / reach, 0.0, 1.0))

    dark = np.maximum(dark, np.clip(ndimage.gaussian_filter(cast, K * 0.25) * cast_gain, 0, 0.9))

    # Down to pixels.
    def down(a):
        return a.reshape(h, K, w, K, *a.shape[2:]).mean((1, 3))

    s_cov, w_cov = down((solid & ~is_wire).astype(float)), down(is_wire.astype(float))
    s_col = down(col * (solid & ~is_wire)[..., None]) / np.maximum(s_cov, 1e-9)[..., None]
    w_col = down(col * is_wire[..., None]) / np.maximum(w_cov, 1e-9)[..., None]
    body = down(solid.astype(float)) >= 0.5         # pixels of a solid, wire over it or not
    # Dark edges: the silhouette, and just behind a nearer solid.
    pad = np.pad(body, 1)
    rim = body & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
    d_low = np.where(solid, solid_depth, 1e9).reshape(h, K, w, K).transpose(0, 2, 1, 3).reshape(h, w, -1)
    d_low = np.median(d_low, -1)
    behind = np.zeros((h, w), bool)
    for ax, by in ((0, 1), (0, -1), (1, 1), (1, -1)):
        behind |= body & np.roll(body, by, ax) & (d_low - np.roll(d_low, by, ax) > 3.0)
    factor = np.where(rim, edge, np.where(behind, inner, 1.0))
    s_col = s_col * (factor * (1 + grain * rng.standard_normal((h, w))))[..., None]
    share = np.where(body, np.clip(w_cov * 1.1, 0, 1), 1.0)[..., None]
    rgb_lin = s_col * (1 - share) + w_col * share
    alpha = np.where(body, 1.0, np.clip(w_cov * wire_gain, 0, 1))
    alpha[alpha < 0.12] = 0.0
    rgb = np.zeros((h, w, 3))
    on = alpha > 0
    rgb[on] = grade_fn(rgb_lin[on])
    # Over its shadow.
    s = np.clip(down(dark) * shadow, 0, 0.85)
    s[s < 0.03] = 0.0
    out_a = alpha + s * (1 - alpha)
    dark_rgb = np.array(hex_rgb(ink or INK), float)
    out = (rgb * alpha[..., None] + dark_rgb * (s * (1 - alpha))[..., None]) / np.maximum(out_a, 1e-9)[..., None]
    img = np.zeros((h, w, 4), np.uint8)
    img[..., :3] = np.clip(np.round(out), 0, 255)
    img[..., 3] = np.round(out_a * 255)
    img[img[..., 3] == 0] = 0
    return img


def save(img, act, name):
    """Saves it as pixel-art/<act>/out/environment/<name>.png, with a 6x
    preview on the act's ground."""
    from PIL import Image
    import pixr, props_common
    out = os.path.join(HERE, act, "out", "environment")
    os.makedirs(out, exist_ok=True)
    pixr.save(img, os.path.join(out, name + ".png"))
    prev = os.path.join(HERE, act, "previews")
    os.makedirs(prev, exist_ok=True)
    big = props_common.on_ground(img, act)
    big.resize((big.width * 6, big.height * 6), Image.NEAREST).save(os.path.join(prev, "hd_%s.png" % name))
    print("drew", act, name, "%dx%d" % (img.shape[1], img.shape[0]))
