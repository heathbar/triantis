"""A tiny ray-marcher that renders simple 3D shapes as palette pixel art.

Props are modelled from signed-distance shapes (boxes, tyres, cylinders...)
in pixel units, seen from the front and above like the rest of the act's
art (the camera looks down PHI degrees), lit from the top left with soft
shadows, ambient occlusion and a little shine. Each shape has a material:
a palette ramp plus optional texture (colour patches, bumps). Every pixel's
light level then snaps to its material's ramp with a light ordered dither,
and edges get the act's dark outline, so the result is crisp pixel art in
the palette, with far more shading and detail than flat fills.

World axes: x right, y up, z toward the viewer. 1 unit = 1 pixel.
"""
import math
import numpy as np
from PIL import Image

from palette import INK, SHADOW, hex_rgb

PHI = math.radians(38)
FWD = np.array([0.0, -math.sin(PHI), -math.cos(PHI)])
UP = np.array([0.0, math.cos(PHI), -math.sin(PHI)])
RIGHT = np.array([1.0, 0.0, 0.0])
LIGHT = np.array([-0.55, 0.78, 0.45]); LIGHT /= np.linalg.norm(LIGHT)
## Shadows cast on the ground fall to the screen's bottom right, like the
## ground texture's own (its light is at the top left of the screen), so they
## come from a light behind and to the left of the prop.
SHADOW_LIGHT = np.array([-0.42, 0.88, -0.22]); SHADOW_LIGHT /= np.linalg.norm(SHADOW_LIGHT)
VIEW = -FWD
HALF = (LIGHT + VIEW) / np.linalg.norm(LIGHT + VIEW)

BAYER4 = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16.0 - 0.5


# --- maths -------------------------------------------------------------------

def norm(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def rot(yaw=0.0, pitch=0.0, roll=0.0):
    """Rotation matrix (degrees): yaw about y, pitch about x, roll about z."""
    y, p, r = (math.radians(a) for a in (yaw, pitch, roll))
    Ry = np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]])
    Rx = np.array([[1, 0, 0], [0, math.cos(p), -math.sin(p)], [0, math.sin(p), math.cos(p)]])
    Rz = np.array([[math.cos(r), -math.sin(r), 0], [math.sin(r), math.cos(r), 0], [0, 0, 1]])
    return Ry @ Rx @ Rz


def _hash(i, seed):
    i = i.astype(np.int64)
    h = (i[..., 0] * 73856093) ^ (i[..., 1] * 19349663) ^ (i[..., 2] * 83492791) ^ (seed * 2654435761)
    h = (h ^ (h >> 13)) * 1274126177
    h = h ^ (h >> 16)
    return (h & 0xFFFF) / 65535.0


def noise(p, seed=0):
    """Smooth value noise in [0, 1] at points p (..., 3)."""
    pi = np.floor(p)
    f = p - pi
    u = f * f * (3 - 2 * f)
    acc = 0.0
    for dx in (0, 1):
        wx = u[..., 0] if dx else 1 - u[..., 0]
        for dy in (0, 1):
            wy = u[..., 1] if dy else 1 - u[..., 1]
            for dz in (0, 1):
                wz = u[..., 2] if dz else 1 - u[..., 2]
                acc = acc + wx * wy * wz * _hash(pi + np.array([dx, dy, dz]), seed)
    return acc


def fbm(p, octaves=4, seed=0):
    total, amp, norm_ = 0.0, 1.0, 0.0
    for k in range(octaves):
        total = total + amp * noise(p * (2 ** k), seed + k * 17)
        norm_ += amp
        amp *= 0.5
    return total / norm_


def cells(p, seed=0):
    """3D Voronoi: (cell id in [0, 1), distance to the nearest cell edge)."""
    pi = np.floor(p)
    best = np.full(p.shape[:-1], 9.0)
    second = np.full(p.shape[:-1], 9.0)
    ident = np.zeros(p.shape[:-1])
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                c = pi + np.array([dx, dy, dz])
                jitter = np.stack([_hash(c, seed + k) for k in (1, 2, 3)], -1)
                d = np.linalg.norm(c + jitter - p, axis=-1)
                closer = d < best
                second = np.where(closer, best, np.minimum(second, d))
                ident = np.where(closer, _hash(c, seed + 9), ident)
                best = np.where(closer, d, best)
    return ident, (second - best) * 0.5


# --- shapes (signed distance, local coordinates) -------------------------------

def sd_box(p, half, round_=0.0):
    q = np.abs(p) - (np.asarray(half) - round_)
    outside = np.linalg.norm(np.maximum(q, 0), axis=-1)
    inside = np.minimum(np.max(q, axis=-1), 0)
    return outside + inside - round_


def sd_ring(p, r_in, r_out, half_h, round_=0.0):
    """A tyre or washer lying flat (axis y): radii r_in..r_out, height 2*half_h."""
    radial = np.linalg.norm(p[..., [0, 2]], axis=-1)
    mid, hw = (r_in + r_out) / 2, (r_out - r_in) / 2
    q = np.stack([np.abs(radial - mid) - (hw - round_), np.abs(p[..., 1]) - (half_h - round_)], -1)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(np.max(q, axis=-1), 0) - round_


def sd_cyl(p, r, half_h, round_=0.0):
    """Cylinder along local y."""
    radial = np.linalg.norm(p[..., [0, 2]], axis=-1)
    q = np.stack([radial - (r - round_), np.abs(p[..., 1]) - (half_h - round_)], -1)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(np.max(q, axis=-1), 0) - round_


def sd_capsule(p, a, b, r):
    a, b = np.asarray(a, float), np.asarray(b, float)
    pa, ba = p - a, b - a
    h = np.clip((pa @ ba) / (ba @ ba), 0, 1)
    return np.linalg.norm(pa - h[..., None] * ba, axis=-1) - r


def sd_ellipsoid(p, radii):
    radii = np.asarray(radii, float)
    k0 = np.linalg.norm(p / radii, axis=-1)
    k1 = np.linalg.norm(p / (radii * radii), axis=-1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def sd_torus(p, R, r):
    """Torus round local y."""
    q = np.stack([np.linalg.norm(p[..., [0, 2]], axis=-1) - R, p[..., 1]], -1)
    return np.linalg.norm(q, axis=-1) - r


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


# --- scene -------------------------------------------------------------------

class Material:
    """ramp: palette colours dark -> light. albedo scales the light; shine
    adds a highlight (ks strength, shin tightness); dither: how much the
    ordered dither blends neighbouring ramp steps (0-1)."""

    def __init__(self, ramp, albedo=1.0, ks=0.0, shin=16, dither=0.35, ambient=1.0):
        self.ramp = [hex_rgb(c) for c in ramp]
        self.albedo, self.ks, self.shin, self.dither, self.ambient = albedo, ks, shin, dither, ambient


class Shape:
    """sdf(local points) -> distance. at/R place it in the world.
    paint(local, world, normal) -> (material names array or None,
    light multiplier array or None); bump(local) -> height (small, px)."""

    def __init__(self, sdf, mat, at=(0, 0, 0), R=None, obj=None, paint=None, bump=None, bump_k=1.0):
        self.sdf, self.mat = sdf, mat
        self.at = np.asarray(at, float)
        self.R = np.eye(3) if R is None else np.asarray(R, float)
        self.obj, self.paint, self.bump, self.bump_k = obj, paint, bump, bump_k

    def local(self, p):
        return (p - self.at) @ self.R

    def dist(self, p):
        return self.sdf(self.local(p))


class Scene:
    def __init__(self, materials):
        self.materials = materials
        self.names = list(materials)
        self.shapes = []

    def add(self, shape):
        if shape.obj is None:
            shape.obj = len(self.shapes)
        self.shapes.append(shape)
        return shape

    def dist(self, p):
        ds = np.stack([s.dist(p) for s in self.shapes], 0)
        return ds.min(0), ds.argmin(0)

    def _dist_objects(self, p):
        """Distance to the scene, leaving out the ground plane."""
        ds = np.stack([s.dist(p) for s in self.shapes if s.mat != "__ground"], 0)
        return ds.min(0), ds.argmin(0)

    # -- rendering --

    def render(self, w, h, center=(0.0, 0.0), ss=3, steps=140, shadows=True, zoom=1.0, ground=False):
        """Returns per pixel: alpha, material index, light (0-1), depth, object
        id, and (ground=True) "shade": how dark the ground under the scene is
        at pixels the scene doesn't cover (its cast shadow and contact
        darkening, 0-1). zoom > 1 draws the scene bigger."""
        if ground:
            plane = Shape(lambda p: p[:, 1], "__ground", obj=-2)
            self.shapes.append(plane)
            if "__ground" not in self.materials:
                self.materials["__ground"] = Material([INK, INK])
                self.names.append("__ground")
            try:
                return self._render(w, h, center, ss, steps, shadows, zoom, True)
            finally:
                self.shapes.remove(plane)
        return self._render(w, h, center, ss, steps, shadows, zoom, False)

    def _render(self, w, h, center, ss, steps, shadows, zoom, ground):
        n = w * h * ss * ss
        sub = (np.arange(ss) + 0.5) / ss
        px = (np.arange(w)[:, None] + sub[None, :]).reshape(-1)
        py = (np.arange(h)[:, None] + sub[None, :]).reshape(-1)
        U, V = np.meshgrid((px - w / 2) / zoom + center[0], -(py - h / 2) / zoom + center[1])
        U, V = U.reshape(-1), V.reshape(-1)
        origin = U[:, None] * RIGHT + V[:, None] * UP - FWD * 300.0
        t = np.zeros(n)
        hit = np.zeros(n, bool)
        alive = np.ones(n, bool)
        for _ in range(steps):
            idx = np.nonzero(alive)[0]
            if idx.size == 0:
                break
            d, _ = self.dist(origin[idx] + t[idx, None] * FWD)
            t[idx] += d * 0.8
            done = d < 0.02
            hit[idx[done]] = True
            alive[idx[done]] = False
            alive[idx[t[idx] > 700]] = False
        P = origin + t[:, None] * FWD
        mat = np.full(n, -1)
        light = np.zeros(n)
        obj = np.full(n, -1)
        shade = np.zeros(n)
        if ground:
            g_idx = len(self.shapes) - 1
            _, which_all = self.dist(P)
            on_ground = hit & (which_all == g_idx)
            gi = np.nonzero(on_ground)[0]
            if gi.size:
                pg = P[gi]
                up = np.tile(np.array([0.0, 1.0, 0.0]), (gi.size, 1))
                sh = self._shadow(pg + up * 0.15, light_dir=SHADOW_LIGHT, floor=0.0)
                ao = self._ao(pg, up)
                # Fade the cast shadow with distance from the scene, so it
                # reads as contact shade and never runs off the canvas.
                near, _ = self._dist_objects(pg)
                fade = np.clip(1.15 - near / 9.0, 0, 1)
                shade[gi] = np.clip((1 - sh) * 0.85 * fade + (1 - ao) * 0.9, 0, 1)
            hit = hit & ~on_ground
        hi = np.nonzero(hit)[0]
        if hi.size:
            ph = P[hi]
            d, which = self.dist(ph)
            N = self._normal(ph)
            Nb = N.copy()
            mats = np.array([self.names.index(self.shapes[k].mat) for k in which])
            mult = np.ones(hi.size)
            for k, shape in enumerate(self.shapes):
                sel = which == k
                if not sel.any():
                    continue
                pl = shape.local(ph[sel])
                if shape.bump is not None:
                    Nb[sel] = self._bump(shape, pl, N[sel])
                if shape.paint is not None:
                    m, l = shape.paint(pl, ph[sel], Nb[sel])
                    if m is not None:
                        lut = {name: i for i, name in enumerate(self.names)}
                        mats[sel] = np.array([lut[x] for x in m])
                    if l is not None:
                        mult[sel] = l
            obj[hi] = np.array([self.shapes[k].obj for k in which])
            mat[hi] = mats
            light[hi] = self._shade(ph, N, Nb, mats, shadows) * mult
        # Resolve the ss x ss samples of each pixel.
        A = hit.reshape(h, ss, w, ss).transpose(0, 2, 1, 3).reshape(h, w, ss * ss)
        M = mat.reshape(h, ss, w, ss).transpose(0, 2, 1, 3).reshape(h, w, ss * ss)
        Lt = light.reshape(h, ss, w, ss).transpose(0, 2, 1, 3).reshape(h, w, ss * ss)
        T = np.where(hit, t, np.inf).reshape(h, ss, w, ss).transpose(0, 2, 1, 3).reshape(h, w, ss * ss)
        O = obj.reshape(h, ss, w, ss).transpose(0, 2, 1, 3).reshape(h, w, ss * ss)
        SHd = shade.reshape(h, ss, w, ss).transpose(0, 2, 1, 3).reshape(h, w, ss * ss)
        alpha = A.sum(-1) * 2 > ss * ss
        out_shade = np.where(alpha, 0.0, SHd.mean(-1))
        out_m = np.full((h, w), -1)
        out_l = np.zeros((h, w))
        out_d = np.full((h, w), np.inf)
        out_o = np.full((h, w), -1)
        for y in range(h):
            for x in range(w):
                if not alpha[y, x]:
                    continue
                ms = M[y, x][A[y, x]]
                os_ = O[y, x][A[y, x]]
                # The pixel's object: whichever covers most of it (ties: nearest).
                vals, counts = np.unique(os_, return_counts=True)
                o = vals[counts.argmax()]
                sel = A[y, x] & (O[y, x] == o)
                mv, mc = np.unique(M[y, x][sel], return_counts=True)
                m = mv[mc.argmax()]
                sel2 = sel & (M[y, x] == m)
                out_m[y, x] = m
                out_o[y, x] = o
                out_l[y, x] = Lt[y, x][sel2].mean()
                out_d[y, x] = T[y, x][sel].min()
        return dict(alpha=alpha, mat=out_m, light=out_l, depth=out_d, obj=out_o, shade=out_shade)

    def _normal(self, p, e=0.03):
        ex, ey, ez = np.eye(3) * e
        g = np.stack([self.dist(p + ex)[0] - self.dist(p - ex)[0],
                      self.dist(p + ey)[0] - self.dist(p - ey)[0],
                      self.dist(p + ez)[0] - self.dist(p - ez)[0]], -1)
        return norm(g)

    def _bump(self, shape, pl, N, e=0.25):
        ex, ey, ez = np.eye(3) * e
        g_local = np.stack([shape.bump(pl + ex) - shape.bump(pl - ex),
                            shape.bump(pl + ey) - shape.bump(pl - ey),
                            shape.bump(pl + ez) - shape.bump(pl - ez)], -1) / (2 * e)
        g = g_local @ shape.R.T  # to world
        g = g - (g * N).sum(-1, keepdims=True) * N
        return norm(N - shape.bump_k * g)

    def _shade(self, p, N, Nb, mats, shadows):
        diff = np.clip((Nb * LIGHT).sum(-1), 0, 1)
        if shadows:
            diff = diff * self._shadow(p + N * 0.15)
        ao = self._ao(p, N)
        sky = 0.5 + 0.5 * Nb[:, 1]
        out = np.zeros(len(p))
        for i, name in enumerate(self.names):
            sel = mats == i
            if not sel.any():
                continue
            m = self.materials[name]
            spec = m.ks * np.clip((Nb[sel] * HALF).sum(-1), 0, 1) ** m.shin
            out[sel] = m.albedo * (0.30 * m.ambient * sky[sel] * ao[sel] + 0.85 * diff[sel]) + spec
        return out

    def _shadow(self, p, k=6.0, light_dir=None, floor=0.25):
        light_dir = LIGHT if light_dir is None else light_dir
        res = np.ones(len(p))
        t = np.full(len(p), 0.3)
        for _ in range(48):
            d, _ = self.dist(p + t[:, None] * light_dir)
            res = np.minimum(res, np.clip(k * d / t, 0, 1))
            t += np.clip(d, 0.25, 4.0)
            if (t > 60).all():
                break
        return floor + (1 - floor) * res

    def _ao(self, p, N):
        occ = np.zeros(len(p))
        for i, step in enumerate((0.6, 1.4, 2.6, 4.2, 6.0)):
            d, _ = self.dist(p + N * step)
            occ += (step - np.clip(d, 0, step)) / (2 ** i)
        return np.clip(1 - 0.35 * occ, 0.2, 1)


# --- to pixels ---------------------------------------------------------------

def _ramp_at(ramp_lab, f):
    """Colour at position f (0 .. len-1) along a ramp, blended in OKLab."""
    i = int(np.clip(np.floor(f), 0, len(ramp_lab) - 2))
    t = float(np.clip(f - i, 0, 1))
    return ramp_lab[i] * (1 - t) + ramp_lab[i + 1] * t


def to_photo(scene, buf, exposure=1.55, contrast=2.0, edge=0.62, inner=0.72, shadow_alpha=0.6, grain=0.05, seed=0,
             grade_it=True):
    """Photo-real pixels: each material's surface colour (its ramp at
    `albedo_at`, in linear light) times the rendered light, a little per-pixel
    grain, then the act's grade. No outline: silhouette pixels are darkened
    (`edge`), so are pixels just behind a nearer object (`inner`). The ground
    shadow (render(ground=True)) becomes see-through INK under the scene."""
    from grade import to_oklab, from_oklab, grade, srgb_to_linear, linear_to_srgb
    h, w = buf["alpha"].shape
    rng = np.random.default_rng(seed)
    base = {}
    for name, m in scene.materials.items():
        lab = to_oklab(np.array(m.ramp, float))
        pos = getattr(m, "albedo_at", 0.7) * (len(m.ramp) - 1)
        base[name] = srgb_to_linear(from_oklab(_ramp_at(lab, pos)[None])[0])
    lin = np.zeros((h, w, 3))
    a = buf["alpha"]
    jitter = 1 + grain * rng.standard_normal((h, w))
    for y in range(h):
        for x in range(w):
            if a[y, x]:
                name = scene.names[buf["mat"][y, x]]
                # The light was tuned for ramps (perceptual); ^contrast makes it linear.
                lin[y, x] = base[name] * max(buf["light"][y, x], 0) ** contrast * exposure * jitter[y, x]
    factor = np.ones((h, w))
    pad = np.pad(a, 1)
    sil = a & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
    d, o = buf["depth"], buf["obj"]
    for y in range(h):
        for x in range(w):
            if not a[y, x]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and a[ny, nx] and o[ny, nx] != o[y, x] and d[y, x] - d[ny, nx] > 2.5:
                    factor[y, x] = min(factor[y, x], inner)
    factor[sil] = np.minimum(factor[sil], edge)
    lin *= factor[..., None]
    rgb = linear_to_srgb(lin)
    if grade_it:
        rgb = grade(rgb.reshape(-1, 3)).reshape(h, w, 3)
    img = np.zeros((h, w, 4), np.uint8)
    img[..., :3] = np.clip(np.round(rgb), 0, 255)
    img[..., 3] = np.where(a, 255, 0)
    shade = buf.get("shade")
    if shade is not None:
        s = (~a) & (shade > 0.04)
        img[s, :3] = hex_rgb(INK)
        img[s, 3] = np.clip(shade[s] * shadow_alpha * 255, 0, 255).astype(np.uint8)
    return img


def to_pixels(scene, buf, outline=True, inner_lines=True, inner_depth=2.5, gamma=0.85, smooth=True):
    """Turn a render into pixels: each pixel's light picks a place along its
    material's ramp: blended smoothly between the ramp's colours (smooth,
    the act's full-colour look; then put through grade.py) or snapped to
    one of them with an ordered dither. Then the silhouette gets INK and
    edges between objects a dark line."""
    from grade import to_oklab, from_oklab, grade
    h, w = buf["alpha"].shape
    img = np.zeros((h, w, 4), np.uint8)
    names = scene.names
    labs = {name: to_oklab(np.array(m.ramp, float)) for name, m in scene.materials.items()}
    lab_out = np.zeros((h, w, 3))
    for y in range(h):
        for x in range(w):
            if not buf["alpha"][y, x]:
                continue
            name = names[buf["mat"][y, x]]
            m = scene.materials[name]
            n = len(m.ramp)
            l = np.clip(buf["light"][y, x], 0, 1) ** gamma
            if smooth:
                lab_out[y, x] = _ramp_at(labs[name], l * (n - 1))
            else:
                f = l * (n - 1) + BAYER4[y % 4, x % 4] * m.dither
                img[y, x, :3] = m.ramp[int(np.clip(round(f), 0, n - 1))]
            img[y, x, 3] = 255
    if smooth:
        rgb = grade(from_oklab(lab_out.reshape(-1, 3))).reshape(h, w, 3)
        img[..., :3] = np.where(buf["alpha"][..., None], np.clip(np.round(rgb), 0, 255), 0).astype(np.uint8)
    a = buf["alpha"]
    if inner_lines:
        d, o = buf["depth"], buf["obj"]
        for y in range(h):
            for x in range(w):
                if not a[y, x]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and a[ny, nx] and o[ny, nx] != o[y, x] \
                            and d[y, x] - d[ny, nx] > inner_depth:
                        img[y, x, :3] = hex_rgb(INK)  # behind a nearer object: dark edge
                        break
    if outline:
        pad = np.pad(a, 1)
        edge = a & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
        img[edge, :3] = hex_rgb(INK)
    return img


def save(img, path):
    Image.fromarray(img, "RGBA").save(path)


def bounds(scene, w=160, h=160, center=(0, 0), zoom=1.0):
    """Screen-space extent of a scene: (left, top, right, bottom) in pixels
    relative to a w x h canvas centred on `center` (quick, 1 sample)."""
    buf = scene.render(w, h, center, ss=1, shadows=False, zoom=zoom)
    ys, xs = np.nonzero(buf["alpha"])
    return xs.min(), ys.min(), xs.max(), ys.max()


def fit_center(scene, w, h, margin=0, anchor="bottom", zoom=1.0):
    """The view centre that puts the scene in a w x h canvas: centred across,
    standing on the bottom edge (or centred both ways). Also returns the
    scene's size in pixels."""
    W = H = 200
    l, t, r, b = bounds(scene, W, H, zoom=zoom)
    cx = ((l + r + 1) / 2 - W / 2) / zoom
    if anchor == "bottom":
        cy = (-(b + 0.5 - H / 2) + (h - margin - 0.5) - h / 2) / zoom
    else:
        cy = -((t + b + 1) / 2 - H / 2) / zoom
    return (cx, cy), (r - l + 1, b - t + 1)
