"""Photo-real meadow menu buttons, three looks to choose from:

  plank   a weathered oak plank: flowing grain, nails at the ends, split end
          grain, moss in the lower corner, grass and a buttercup at its feet
  slab    a chiselled granite slab: speckled dark granite, plain (the
          user had the lichen, moss and plants taken off), the one in use
  bark    a live-edge board: a sawn honey-wood face with the bark left on
          along the top and bottom edges, a pale cambium line between

Each look has five states, drawn from the same fields so they line up:
  normal, hover (sunlit, gold rim), pressed (sunk one texel, gold rim),
  disabled (washed out, see-through), focus (the gold rim alone),
  lit (sunlit, no rim) and rim (a white rim alone, tinted in Godot: the
  shop's selected row is lit + a rim in the player's colour).

Buttons are drawn in texels (one texel = one pixel of the 640x360 world,
as the menu grass is) and saved twice: out/ui/<look>/ at 1x for previews
and out/ui/<look>/x5/ scaled x5 (nearest) for Godot's StyleBoxTexture,
since UI units are ~5x a texel (1864 / 360).

Nine-patch layout (texels; x5 for the Godot margins):
  PAD round the body for the shadow and the gold rim (expand margins).
  The middle TILE texels across repeat seamlessly (axis_stretch TILE_FIT);
  the ends (PAD + CAP) carry the nails, moss and grass.
  Vertically everything but the middle MID rows is margin.

Sizes: "tall" has a 28-texel body (140 UI units, most menu buttons),
"short" an 18-texel body (90 UI units: Boss Test, sandbox), "slim" a
14-texel body (70 UI units: shop rows, dropdowns).

python3 buttons_hd.py            -> out/ui/..., previews/buttons_sheet.png
python3 buttons_hd.py --install  -> also copies the slab look (x5) into
                                    assets/ui/buttons/slab-<size>-<state>.png
"""
import math, os, shutil, sys, zlib
import numpy as np
from scipy import ndimage
from PIL import Image

import pixr
from palette import RAMPS, INK, hex_rgb
from misc_hd import lin, noise, render

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out", "ui")
PREV = os.path.join(HERE, "previews")
G, SG, E, S, BK, Y, RO, V = (RAMPS[k] for k in ("grass", "sage", "earth", "stone", "bark", "sun", "rose", "violet"))

PAD = 3          # texels round the body: shadow (down-right) and the gold rim
CAP = 14         # body texels at each end drawn once (decorations live here)
TILE = 32        # body texels in the middle that repeat
MID = 4          # rows in the vertical middle (the rest is margin)
UI = 5           # UI units per texel in the Godot copies
SIZES = {"tall": 28, "short": 18, "slim": 14}
GOLD = hex_rgb(Y[2])
## The slab's stone (linear albedo scale), after the user asked for darker buttons.
SLAB_DARKEN = 0.42


# ---------------------------------------------------------------------------
# Shared geometry

class Frame:
    """Coordinates for one button size: full texture, body rect, and the
    periodic column index that makes the middle tile seamless."""

    def __init__(self, body_h, seed):
        self.bh = body_h
        self.h = body_h + 2 * PAD
        self.w = 2 * (PAD + CAP) + TILE
        self.rng = np.random.default_rng(seed)
        y, x = np.mgrid[0:self.h, 0:self.w]
        self.y, self.x = y.astype(float), x.astype(float)
        self.by = self.y - PAD                     # body-relative
        self.bx = self.x - PAD
        self.bw = self.w - 2 * PAD
        # Column into the periodic fields: continuous across every seam.
        self.col = np.mod(x - (PAD + CAP), TILE)
        self.left = self.bx < CAP                  # end regions (body coords)
        self.right = self.bx >= self.bw - CAP

    def periodic(self, sigma, scale=1.0):
        """Smooth noise that repeats every TILE columns, spread over the
        full width (rows don't repeat)."""
        n = ndimage.gaussian_filter(self.rng.standard_normal((self.h, TILE)), sigma, mode="wrap")
        n = (n - n.mean()) / (n.std() + 1e-9)
        return n[np.arange(self.h)[:, None], self.col] * scale

    def white(self):
        """Per-texel noise, periodic in the middle like the rest."""
        return self.rng.standard_normal((self.h, TILE))[np.arange(self.h)[:, None], self.col]

    def rounded(self, r, wobble=None):
        """Body mask: a rect with corners cut to radius r."""
        bx, by = self.bx, self.by
        dx = np.maximum(np.maximum(r - bx, bx - (self.bw - 1 - r)), 0)
        dy = np.maximum(np.maximum(r - by, by - (self.bh - 1 - r)), 0)
        inside = (bx >= 0) & (bx < self.bw) & (by >= 0) & (by < self.bh)
        d = np.hypot(dx, dy)
        lim = r + 0.35 + (0 if wobble is None else wobble)
        return inside & (d <= lim)

    def chamfer(self, c):
        bx, by = self.bx, self.by
        inside = (bx >= 0) & (bx < self.bw) & (by >= 0) & (by < self.bh)
        cut = np.minimum(bx, self.bw - 1 - bx) + np.minimum(by, self.bh - 1 - by)
        return inside & (cut >= c)


def bevel(mask, width, power=0.6):
    """0 at the silhouette rising to 1 `width` texels in: a rounded edge."""
    d = ndimage.distance_transform_edt(np.pad(mask, 1))[1:-1, 1:-1]
    return np.clip(d / width, 0, 1) ** power


def blade_layer(f, spots, rng, colours, tall=(3, 7)):
    """Grass blades rising from just under the body's bottom edge at the
    given x spots (texture coords). Returns (mask, height, albedo)."""
    mask = np.zeros((f.h, f.w), bool)
    height = np.zeros((f.h, f.w))
    albedo = np.zeros((f.h, f.w, 3))
    base = PAD + f.bh + 1
    for sx in spots:
        for _ in range(rng.integers(4, 7)):
            x0 = sx + rng.integers(-3, 4)
            n = int(rng.integers(*tall))
            lean = rng.uniform(-0.45, 0.45)
            c = lin(colours[rng.integers(len(colours))])
            for k in range(n):
                yy = base - k
                xx = int(round(x0 + lean * k * k / n))
                if 0 <= yy < f.h and 0 <= xx < f.w:
                    mask[yy, xx] = True
                    height[yy, xx] = 2.4 + 0.15 * k
                    albedo[yy, xx] = c * (0.75 + 0.5 * k / n)
    return mask, height, albedo


def flower(mask, height, albedo, x, y, petal, centre):
    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        mask[y + dy, x + dx] = True
        height[y + dy, x + dx] = 3.2
        albedo[y + dy, x + dx] = lin(petal)
    mask[y, x] = True
    height[y, x] = 3.5
    albedo[y, x] = lin(centre)


# ---------------------------------------------------------------------------
# The three looks. Each returns (mask, height, albedo, extras) where extras
# is a (mask, height, albedo) layer that sits in front (grass, flowers).

def plank(f):
    rng = f.rng
    wob = 0.6 * np.clip(f.periodic(1.0), -1, 1) * (f.left | f.right)
    mask = f.rounded(3, wob)
    by = f.by
    # Grain: growth lines flowing along the plank, bent by slow noise.
    flow = f.periodic((4, 12), 1.3) + 0.6 * np.sin(f.col / TILE * 2 * math.pi) * np.cos(by / f.bh * math.pi)
    rings = np.sin((by + flow) * 1.1)
    fine = f.periodic((0.4, 5.0))
    height = 0.10 * fine + 0.10 * (rings > 0.75)
    albedo = lin("#8a5a36") * (1 + 0.14 * fine - 0.12 * (rings > 0.7) + 0.04 * f.white())[..., None]
    # A few long darker streaks (heartwood), and weathered grey at the ends.
    streak = f.periodic((0.6, 8.0)) > 1.4
    albedo[streak] *= 0.78
    end = np.clip(1 - np.minimum(f.bx, f.bw - 1 - f.bx) / 7, 0, 1)
    albedo = albedo * (1 - 0.32 * end[..., None]) + lin(S[2]) * 0.22 * end[..., None]
    # Split end grain: dark cracks running in from each end.
    for x0, step in ((PAD, 1), (PAD + f.bw - 1, -1)):
        for cy in rng.choice(np.arange(4, f.bh - 4), 2, replace=False):
            n = int(rng.integers(3, 7))
            for k in range(n):
                yy, xx = PAD + cy + (k // 3) * (1 if cy < f.bh / 2 else -1), x0 + step * k
                height[yy, xx] -= 0.8
                albedo[yy, xx] = lin(INK) * 0.9
    # A knot in the left end.
    kx, ky = PAD + 10, PAD + f.bh * 0.62
    kd = np.hypot((f.x - kx) / 1.6, f.y - ky)
    albedo[kd < 1.6] = lin(BK[0]) * 0.7
    height += 0.5 * np.exp(-kd ** 2 / 3)
    albedo[(kd >= 1.6) & (kd < 2.6)] *= 0.82
    # Nails: dark steel heads, rust weeping below.
    for nx in (PAD + 4, PAD + f.bw - 5):
        for ny in (PAD + 4, PAD + f.bh - 5):
            height[ny, nx] += 1.2
            albedo[ny, nx] = lin(S[1])
            albedo[ny - 1, nx] = lin(S[3])
            albedo[ny, nx + 1] = lin(INK)
            height[ny - 1, nx] += 0.8
            albedo[ny + 1:ny + 3, nx] = albedo[ny + 1:ny + 3, nx] * 0.6 + lin("#8a4a26") * 0.4
    # Moss creeping up the bottom-left corner.
    moss = mask & (f.bx < 9) & (f.by > f.bh - 7) & \
        (np.hypot(f.bx, f.bh - f.by) + 2.5 * f.periodic(0.8) < 7.5)
    albedo[moss] = (lin(G[1]) * 0.6 + lin(SG[1]) * 0.4) * (0.7 + 0.6 * rng.random((moss.sum(), 1)))
    height[moss] += 0.35 + 0.3 * rng.random(moss.sum())
    height = height + 1.6 * bevel(mask, 2.5)
    # Grass and a buttercup at the plank's feet, both ends.
    em, eh, ea = blade_layer(f, [PAD + 3, PAD + 9, PAD + f.bw - 6], rng, G[2:6])
    flower(em, eh, ea, PAD + 6, PAD + f.bh - 1, Y[1], Y[0])
    return mask, height, albedo, (em, eh, ea)


def slab(f):
    rng = f.rng
    mask = f.chamfer(3)
    blot = f.periodic(3.0)
    speck = f.white()
    grain = f.periodic(0.55)
    # Low relief and faint blotches: the middle repeats every TILE texels,
    # so nothing in it may be big or distinct enough to spot repeating.
    height = 0.05 * f.periodic(0.6) + 0.03 * speck
    albedo = lin(S[2]) * (0.95 + 0.03 * blot + 0.04 * grain)[..., None]
    dark = (grain > 1.35) & (speck > 0.2)
    albedo[dark] = albedo[dark] * 0.45 + lin(S[0]) * 0.55
    albedo[(grain < -1.6) & (speck > 0.6)] = lin(S[3])
    albedo[(speck > 2.6)] = albedo[(speck > 2.6)] * 0.5 + lin(S[4]) * 0.4
    warm = f.periodic(4.0) > 0.9
    albedo[warm] *= np.array([1.06, 1.02, 0.94])
    albedo *= (1 + 0.035 * speck)[..., None]
    # Dark granite, a shade lighter than the menu panels (stone_kit_hd.py) so
    # the buttons stand out on them; cream text with a dark outline on top.
    albedo *= SLAB_DARKEN
    # Plain granite (the user asked for no moss, lichen, crack or plants):
    # just the bevelled stone.
    height = height + 1.9 * bevel(mask, 3.0, 0.8)
    none = np.zeros_like(mask)
    return mask, height, albedo, (none, np.zeros(mask.shape), np.zeros(mask.shape + (3,)))


def bark(f):
    rng = f.rng
    mask = f.rounded(2)
    # Bark band along top and bottom, its inner edge wavy (live edge).
    edge = 4.4 + 0.9 * f.periodic(2.0) if f.bh > 20 else 3.0 + 0.6 * f.periodic(2.0)
    edge = np.clip(edge, 2.5, 6)
    from_edge = np.minimum(f.by, f.bh - 1 - f.by)
    is_bark = mask & (from_edge < edge)
    cambium = mask & ~is_bark & (from_edge < edge + 1)
    # Face: sawn honey wood, strong flowing grain and medullary flecks.
    flow = f.periodic((2.5, 7), 3.0)
    rings = np.sin((f.by - f.bh / 2 + flow) * 0.95)
    fine = f.periodic((0.4, 4.0))
    height = 0.10 * fine + 0.1 * (rings > 0.7)
    albedo = lin("#9a6a40") * (1 + 0.14 * fine - 0.2 * (rings > 0.65) + 0.04 * f.white())[..., None]
    albedo[cambium] = lin(E[3]) * (0.95 + 0.1 * f.white()[cambium])[..., None]
    height[cambium] += 0.2
    # Bark: deep furrows running across the edge (vertically), lichen dabs.
    furrow = f.periodic((2.0, 1.0))
    plates = f.periodic((1.0, 2.2))
    bark_h = 1.5 + 0.3 * furrow + 0.15 * plates
    height = np.where(is_bark, bark_h, height)
    bark_col = (lin(BK[0]) * 0.6 + lin(S[1]) * 0.4) * (0.85 + 0.15 * furrow + 0.1 * plates + 0.03 * f.white())[..., None]
    deep = furrow < -1.3
    bark_col[deep] = bark_col[deep] * 0.7
    albedo = np.where(is_bark[..., None], bark_col, albedo)
    lich = is_bark & (f.periodic(0.8) > 1.6)
    albedo[lich] = lin(SG[2]) * 0.8
    # Saw-cut ends: end grain darker, a ring or two showing.
    end = np.minimum(f.bx, f.bw - 1 - f.bx) < 1.5
    albedo[end & ~is_bark] *= 0.72
    # Moss on the top bark at the right end, ivy-like leaves at the left foot.
    moss = is_bark & (f.by < f.bh / 2) & (f.bx > f.bw - 13) & (f.periodic(1.0) > -0.2)
    albedo[moss] = (lin(G[2]) * 0.5 + lin(SG[1]) * 0.5) * (0.65 + 0.6 * rng.random((moss.sum(), 1)))
    height[moss] += 0.4
    height = height + 1.2 * bevel(mask, 2.0)
    em, eh, ea = blade_layer(f, [PAD + 4, PAD + f.bw - 8, PAD + f.bw - 3], rng, G[2:6])
    flower(em, eh, ea, PAD + f.bw - 5, PAD + f.bh - 1, S[4], Y[1])
    flower(em, eh, ea, PAD + 9, PAD + f.bh, "#5679c0", Y[2])
    return mask, height, albedo, (em, eh, ea)


LOOKS = {"plank": plank, "slab": slab, "bark": bark}


# ---------------------------------------------------------------------------
# States

def ring(mask, n):
    out = mask.copy()
    for _ in range(n):
        out = ndimage.binary_dilation(out)
    return out & ~mask


def compose(f, look, state):
    f.rng = np.random.default_rng(zlib.crc32(look.__name__.encode()) % 1000 + f.bh)
    mask, height, albedo, (em, eh, ea) = look(f)
    height = np.where(mask, height, -1.0)
    albedo = albedo.copy()
    exposure, shine = 1.12, 0.12
    if state in ("hover", "lit", "pressed"):
        albedo *= np.array([1.0, 0.97, 0.92]) if state == "pressed" else np.array([1.12, 1.05, 0.86])
        exposure = 0.92 if state == "pressed" else 1.5
    if state == "disabled":
        grey = albedo.mean(-1, keepdims=True)
        albedo = albedo * 0.3 + grey * 0.7
        ea = ea * 0.3 + ea.mean(-1, keepdims=True) * 0.7
        exposure = 0.95
    solid = mask | em
    full_h = np.where(em, eh, height)
    full_a = np.where(em[..., None], ea, albedo)
    img = render(full_h, full_a, wrap=False, bump=1.8, ambient=0.3, exposure=exposure,
                 shadow_len=2, shine=shine, alpha=np.where(solid, 255, 0).astype(np.uint8))
    img[~solid] = 0
    if state == "pressed":
        img = np.roll(img, 1, 0)
        mask, em, solid = (np.roll(m, 1, 0) for m in (mask, em, solid))
    out = np.zeros_like(img)
    # Drop shadow (see-through ink, down-right): smaller when pressed.
    off = (1, 1) if state == "pressed" else (2, 1)
    sh = np.zeros_like(mask)
    sh[off[0]:, off[1]:] = mask[:-off[0], :-off[1]]
    sh &= ~solid
    out[sh, :3] = hex_rgb(INK)
    out[sh, 3] = 70 if state == "disabled" else 105
    a = img[..., 3] > 0
    out[a] = img[a]
    if state in ("hover", "pressed", "focus"):
        r1, r2 = ring(mask, 1) & ~em, ring(mask, 2) & ~ring(mask, 1) & ~em
        for r, alpha in ((r2, 80), (r1, 235)):
            out[r, :3] = GOLD
            out[r, 3] = np.maximum(out[r, 3], alpha)
        # Sunlit inner rim along the top edge.
        if state != "focus":
            top = mask & ~np.roll(mask, 1, 0)
            out[top, :3] = np.clip(out[top, :3] * 0.5 + np.array(GOLD) * 0.5, 0, 255)
    if state == "focus":
        out[~ring(mask, 2) | em] = 0         # the gold rim alone
    if state == "rim":
        # White rim alone, tinted in Godot (a shop row's player colour).
        out[:] = 0
        for r, alpha in ((ring(mask, 2) & ~ring(mask, 1) & ~em, 90), (ring(mask, 1) & ~em, 255)):
            out[r] = (255, 255, 255, alpha)
    if state == "disabled":
        out[..., 3] = (out[..., 3] * 0.78).astype(np.uint8)
    return out


STATES = ("normal", "hover", "pressed", "disabled", "focus", "lit", "rim")
## Where --install puts the chosen look for Godot (scripts/ui/slab_style.gd).
INSTALL_LOOK = "slab"
INSTALL_DIR = os.path.join(HERE, "..", "..", "assets", "ui", "buttons")


def tiled(img, width_texels):
    """What Godot draws at a given body width: ends kept, middle repeated
    (whole tiles, as TILE_FIT does before its small stretch)."""
    left, mid, right = img[:, :PAD + CAP], img[:, PAD + CAP:PAD + CAP + TILE], img[:, PAD + CAP + TILE:]
    n = max(1, round((width_texels - 2 * CAP) / TILE))
    return np.concatenate([left] + [mid] * n + [right], 1)


def over(dst, src, x, y):
    h, w = src.shape[:2]
    a = src[..., 3:4] / 255.0
    region = dst[y:y + h, x:x + w, :3]
    dst[y:y + h, x:x + w, :3] = (src[..., :3] * a + region * (1 - a)).astype(np.uint8)


def main():
    made = {}
    for name, look in LOOKS.items():
        for size, bh in SIZES.items():
            for state in STATES:
                f = Frame(bh, 0)
                img = compose(f, look, state)
                made[name, size, state] = img
                d = os.path.join(OUT, name)
                os.makedirs(os.path.join(d, "x5"), exist_ok=True)
                fn = "%s-%s.png" % (size, state)
                pixr.save(img, os.path.join(d, fn))
                big = np.repeat(np.repeat(img, UI, 0), UI, 1)
                pixr.save(big, os.path.join(d, "x5", fn))
    sheet(made)
    print("drew", len(made), "button images")
    if "--install" in sys.argv:
        os.makedirs(INSTALL_DIR, exist_ok=True)
        src = os.path.join(OUT, INSTALL_LOOK, "x5")
        for fn in sorted(os.listdir(src)):
            shutil.copy(os.path.join(src, fn), os.path.join(INSTALL_DIR, "%s-%s" % (INSTALL_LOOK, fn)))
        print("installed", INSTALL_LOOK, "into", os.path.normpath(INSTALL_DIR))


def sheet(made):
    """Each look in every state, at real menu widths, over the menu grass,
    shown at 3x (about how big a texel is on a 1440p screen)."""
    grass = np.array(Image.open(os.path.join(HERE, "..", "..", "assets", "meadow", "environment",
                                             "background-1.png")).convert("RGBA"))
    widths = [192, 120]
    col_w = 4 + 2 * PAD + 192 + 6
    rows = []
    for name in LOOKS:
        for state in STATES[:4]:
            rows.append((name, "tall", state))
        rows.append((name, "short", "normal"))
    row_h = 2 * PAD + 28 + 4
    H = 8 + row_h * len(rows)
    W = 8 + col_w * 2 + 50
    canvas = grass[200:200 + H, 300:300 + W].copy()
    y = 6
    for name, size, state in rows:
        x = 6
        for wt in widths:
            img = tiled(made[name, size, state], wt)
            over(canvas, img, x, y)
            x += col_w
        y += row_h
    big = np.repeat(np.repeat(canvas, 3, 0), 3, 1)
    os.makedirs(PREV, exist_ok=True)
    pixr.save(big, os.path.join(PREV, "buttons_sheet.png"))


if __name__ == "__main__":
    main()
