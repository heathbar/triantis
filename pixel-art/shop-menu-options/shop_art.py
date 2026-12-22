"""Shop menu art options (mock-ups only): four photo-real pixel-art looks for
the between-wave shop screen (scripts/ui/shop.gd).

Legibility first: every surface text sits on (the column's field, item rows,
tabs, the details box, the price tags) is dark, flat and calm (texture kept to
a few percent of brightness). The detail lives in the frames, edges, corners
and hardware, where there's no text.

  walnut   merchant's cabinet: walnut frame, brass corner plates and screws,
           dark green baize field, polished dark walnut rows
  chalk    market chalkboard (the one the game uses): weathered pine frame,
           slate field, chalk-ruled rows, a chalk box round the chosen row,
           chalked-in price tags. Solid pixels only, toned by crisp() rather
           than the meadow grade (see the chalkboard section)
  steel    quartermaster's case: olive-drab steel, rivets and bolted gussets,
           gunmetal field, black rubber rows
  stone    carved stone, like the other menus: the menus' own tablet
           (assets/ui/panel/stone-kit.png) round a polished black stone field

Each look is a set of nine-patches at 1 texel per pixel, saved x5 (UI units
per texel, like assets/ui/buttons and assets/ui/panel), plus meta.json with
each one's geometry (texels): pad (round the body, for shadows and rims),
the four fixed edges (l, r, t, b) and the repeating middles.

  panel      a player's column           row / row-lit / row-rim  item rows
  tab / tab-active                       plaque   behind the SHOP title
  strip      controls hint and timer     inset    the item details box
  tag        (chalk only) price tags     *-rim    white, tinted in Godot
  (the chalk look has no row-lit: its chosen row is just the rim; its tabs
  are tab-line, the active tab's chalk underline; its panel's bottom rail is
  a chalk tray, with tray-eraser and tray-stick to lie on it)

Grade: the meadow's (pixel-art/meadow/grade.py), like the menus' slab buttons
and stone panels, except chalk (crisp()).

python3 shop_art.py [--install | --install-soft]   -> out/<look>/*.png, meta.json; previews/sheet.png
  --install-soft: the chalk-soft variant into assets/ui/shop/ (the one the
                  game uses: the user's pick, 2026-12-13)
  --install: the solid chalk look there instead (the fallback)
  --soft-into=<dir>: chalk-soft into another directory (a preview copy)
"""
import json, math, os, sys
import numpy as np
from scipy import ndimage
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
MEADOW = os.path.join(HERE, "..", "meadow")
sys.path.insert(0, MEADOW)
from palette import RAMPS, INK, hex_rgb  # noqa: E402
from misc_hd import lin, render, LIGHT  # noqa: E402
from grade import linear_to_srgb  # noqa: E402

OUT = os.path.join(HERE, "out")
PREV = os.path.join(HERE, "previews")
PROJECT = os.path.normpath(os.path.join(HERE, "..", ".."))
UI = 5
INK_RGB = np.array(hex_rgb(INK))


# --- geometry -----------------------------------------------------------------

class Patch:
    """A nine-patch in texels: `pad` round the body; fixed edges l, r, t, b;
    middles tx, ty repeat (Godot TILE_FIT). Noise from field() is periodic
    over the middles, so every seam is continuous."""

    def __init__(self, pad, l, tx, r, t, ty, b, seed):
        self.pad, self.l, self.tx, self.r, self.t, self.ty, self.b = pad, l, tx, r, t, ty, b
        self.W = 2 * pad + l + tx + r
        self.H = 2 * pad + t + ty + b
        y, x = np.mgrid[0:self.H, 0:self.W]
        self.y, self.x = y, x
        self.bx, self.by = x - pad, y - pad
        self.bw, self.bh = self.W - 2 * pad, self.H - 2 * pad
        self.rx = np.mod(x - (pad + l), tx)
        self.ry = np.mod(y - (pad + t), ty)
        self.inside = (self.bx >= 0) & (self.bx < self.bw) & (self.by >= 0) & (self.by < self.bh)
        d4 = np.stack([self.by, self.bh - 1 - self.by, self.bx, self.bw - 1 - self.bx])
        self.straight = d4.min(0).astype(float)
        self.side = d4.argmin(0)           # 0 top, 1 bottom, 2 left, 3 right
        self.rng = np.random.default_rng(seed)

    def field(self, sigma, white=False):
        """Unit-variance noise, periodic over the middles (rows too short to
        tile vertically use their real y)."""
        tiled_y = self.ty >= 4
        ny = self.ty if tiled_y else self.H
        n = self.rng.standard_normal((ny, self.tx))
        if not white:
            n = ndimage.gaussian_filter(n, sigma, mode=["wrap" if tiled_y else "reflect", "wrap"])
        n = (n - n.mean()) / (n.std() + 1e-9)
        return n[self.ry if tiled_y else self.y, self.rx]

    def meta(self):
        return {"pad": self.pad, "l": self.l, "r": self.r, "t": self.t, "b": self.b,
                "tx": self.tx, "ty": self.ty, "w": self.W, "h": self.H}


def rounded(P, radius):
    """Body mask with rounded corners, and each pixel's distance in from the
    edge (straight along the sides, so the bands tile; round at corners)."""
    if radius <= 0:
        return P.inside.copy(), P.straight.copy()
    cx = np.clip(P.bx + 0.5, radius, P.bw - radius) - (P.bx + 0.5)
    cy = np.clip(P.by + 0.5, radius, P.bh - radius) - (P.by + 0.5)
    dist_c = np.hypot(cx, cy)
    mask = P.inside & (dist_c <= radius)
    corner = (cx != 0) & (cy != 0)
    edge = np.where(corner, radius - dist_c, P.straight)
    return mask, np.maximum(edge, 0.0)


def chamfered(P, cut):
    c = np.minimum(P.bx, P.bw - 1 - P.bx) + np.minimum(P.by, P.bh - 1 - P.by)
    mask = P.inside & (c >= cut)
    edge = np.minimum(P.straight, (c - cut) / math.sqrt(2) + 0.5)
    return mask, np.where(mask, edge, 0.0)


def mix(a, b, t):
    t = np.asarray(t, float)
    if t.ndim:
        t = t[..., None]
    return a * (1 - t) + b * t


def dome(P, cx, cy, r):
    """Height of a round dome (a screw head or rivet) at body texel (cx, cy)."""
    d = np.hypot(P.bx + 0.5 - cx, P.by + 0.5 - cy)
    return np.clip(1 - (d / r) ** 2, 0, 1) ** 0.5, d < r


def finish(P, height, albedo, mask, shadow=((1, 2, 120),), **kw):
    """Light and grade (misc_hd.render), then a drop shadow outside the mask."""
    kw.setdefault("wrap", False)
    img = render(np.where(mask, height, height[mask].min() - 1.0), albedo,
                 alpha=np.where(mask, 255, 0).astype(np.uint8), **kw)
    img[~mask] = 0
    out = np.zeros_like(img)
    for dx, dy, a in shadow:
        sh = np.zeros_like(mask)
        sh[dy:, dx:] = mask[:P.H - dy, :P.W - dx]
        sh &= ~mask & (out[..., 3] < a)
        out[sh, :3] = INK_RGB
        out[sh, 3] = a
    out[mask] = img[mask]
    return out


def rim_of(mask, inner=None, outer_faint=True):
    """White rim round `mask` (tinted in Godot), and an optional inner line."""
    img = np.zeros(mask.shape + (4,), np.uint8)
    r1 = ndimage.binary_dilation(mask) & ~mask
    img[r1] = (255, 255, 255, 255)
    if outer_faint:
        r2 = ndimage.binary_dilation(mask, iterations=2) & ~mask & ~r1
        img[r2] = (255, 255, 255, 110)
    if inner is not None:
        img[inner] = (255, 255, 255, 200)
    return img


def flat_dark(P, base, amount=0.03, seed_sigma=(2.5, 2.5), grain=0.025):
    """A calm surface for text: `base` (linear) with a few percent of soft
    variation and fine grain, nothing more."""
    return base * (1 + amount * P.field(seed_sigma) + grain * P.field(0, white=True))[..., None]


# --- walnut & brass -----------------------------------------------------------

WALNUT_DARK, WALNUT_MID, WALNUT_LIGHT = lin("#2e1a10"), lin("#5a3520"), lin("#8a5a34")
BRASS_DARK, BRASS_MID, BRASS_LIGHT = lin("#5a4114"), lin("#a7802f"), lin("#e8c870")


def wood_grain(P, along_x, dark, mid, light, ring_k=0.9, contrast=1.0):
    gx = P.field((0.45, 7.0))
    gy = P.field((7.0, 0.45))
    g = np.where(along_x, gx, gy)
    wob_x, wob_y = P.field((1.5, 9.0)), P.field((9.0, 1.5))
    cross = np.where(along_x, P.y + 2.5 * wob_x, P.x + 2.5 * wob_y)
    rings = np.sin(cross * ring_k + 1.7 * np.where(along_x, wob_y, wob_x))
    t = np.clip(0.5 + contrast * (0.2 * g + 0.16 * rings), 0, 1)
    alb = np.where((t < 0.5)[..., None], mix(dark, mid, t * 2), mix(mid, light, (t - 0.5) * 2))
    pores = (P.field(0, white=True) > 1.9) & (np.where(along_x, gx, gy) < 0.3)
    alb[pores] *= 0.62
    return alb, g


def brass(P, sel):
    n = P.field(1.2)
    alb = mix(BRASS_DARK, BRASS_MID, np.clip(0.75 + 0.2 * n, 0, 1))
    # Old brass: darker, greener tarnish in the low parts.
    tarnish = np.clip(P.field(2.0) - 0.6, 0, 1)
    alb = mix(alb, lin("#4a4a2a"), 0.5 * tarnish)
    return np.where(sel[..., None], alb, 0)


def screw(P, height, albedo, cx, cy, r=1.6, slot_angle=0.6):
    h, m = dome(P, cx, cy, r)
    height[m] += 0.55 * h[m] + 0.25
    albedo[m] = mix(BRASS_MID, BRASS_LIGHT, 0.3)[None] * (0.9 + 0.2 * h[m])[..., None]
    # The slot: a dark line through the head.
    u = (P.bx + 0.5 - cx) * math.cos(slot_angle) + (P.by + 0.5 - cy) * math.sin(slot_angle)
    v = -(P.bx + 0.5 - cx) * math.sin(slot_angle) + (P.by + 0.5 - cy) * math.cos(slot_angle)
    slot = m & (np.abs(v) < 0.45) & (np.abs(u) < r * 0.8)
    height[slot] -= 0.35
    albedo[slot] = BRASS_DARK * 0.5


def walnut_frame(P, band, radius, seed_field=None, brass_corners=True, plate_leg=12, screws=True):
    mask, edge = rounded(P, radius)
    along_x = P.side <= 1
    wood, _ = wood_grain(P, along_x, WALNUT_DARK, WALNUT_MID, WALNUT_LIGHT)
    # Moulding profile across the band: a round bead, a cove, a flat, then a
    # step down to the field.
    e = edge
    profile = np.interp(e, [0, 1.0, 2.0, 3.0, 4.0, band - 2, band - 1, band],
                        [0.3, 1.25, 1.55, 1.15, 1.35, 1.4, 1.2, 0.0])
    height = np.where(e < band, profile, 0.0) + 0.06 * P.field((0.5, 5))
    albedo = wood.copy()
    # Mitre joints: a dark hairline where one rail meets the next.
    side = P.side
    mitre = np.zeros_like(mask)
    mitre[:, 1:] |= side[:, 1:] != side[:, :-1]
    mitre[1:, :] |= side[1:, :] != side[:-1, :]
    mitre &= e < band
    albedo[mitre] *= 0.45
    height[mitre] -= 0.15
    # Darker in the cove and the inner step; worn lighter on the bead.
    albedo *= np.interp(e, [0, 1.5, 3, 4, band - 1, band], [0.8, 1.15, 0.75, 1.0, 0.9, 0.55])[..., None]
    if brass_corners:
        corner = ((P.bx < plate_leg) | (P.bx >= P.bw - plate_leg)) & ((P.by < plate_leg) | (P.by >= P.bh - plate_leg))
        near_x = np.minimum(P.bx, P.bw - 1 - P.bx)
        near_y = np.minimum(P.by, P.bh - 1 - P.by)
        leg = (np.minimum(near_x, near_y) >= 1) & (np.minimum(near_x, near_y) < band - 1)
        plate = mask & corner & leg & (np.maximum(near_x, near_y) < plate_leg)
        # Clip the plate's leg ends at 45 degrees.
        plate &= (np.maximum(near_x, near_y) - np.minimum(near_x, near_y)) < plate_leg - 1
        height[plate] = 1.75 + 0.05 * P.field(0.8)[plate]
        albedo[plate] = brass(P, plate)[plate]
        edge_p = plate & ~ndimage.binary_erosion(plate)
        albedo[edge_p] *= 0.7
        if screws:
            for cx, cy in ((band / 2, band / 2), (band / 2, plate_leg - 3), (plate_leg - 3, band / 2)):
                for fx in (False, True):
                    for fy in (False, True):
                        sx = P.bw - cx if fx else cx
                        sy = P.bh - cy if fy else cy
                        screw(P, height, albedo, sx, sy, r=1.5, slot_angle=0.5 + cx * 0.3 + fx + 2 * fy)
    return mask, edge, height, albedo


def walnut(out):
    pieces = {}
    # Column panel: walnut frame, green baize field.
    P = Patch(3, 16, 32, 16, 16, 32, 16, 101)
    band = 9
    mask, edge, height, albedo = walnut_frame(P, band, 2)
    felt = flat_dark(P, lin("#16301f") * 0.55, amount=0.03, grain=0.035)
    field = edge >= band
    albedo[field] = felt[field]
    height[field] = -0.4
    img = finish(P, height, albedo, mask, shadow=((1, 2, 130), (2, 3, 70)), bump=1.6, ambient=0.3,
                 exposure=1.05, shadow_len=3, shine=0.28)
    inner = mask & (edge >= band - 1) & (edge < band)
    pieces["panel"] = (P, img, rim_of(mask, inner))

    # Item row: a polished dark walnut plank with brass pins at the ends.
    P = Patch(2, 8, 32, 8, 6, 1, 6, 102)
    mask, edge = rounded(P, 1.5)
    wood, _ = wood_grain(P, np.ones_like(mask), WALNUT_DARK * 0.32, WALNUT_DARK * 0.55, WALNUT_DARK * 0.95,
                         ring_k=0.7, contrast=0.5)
    height = np.interp(edge, [0, 1, 2], [0.5, 0.85, 0.9]) + 0.02 * P.field((0.5, 6))
    albedo = wood.copy()
    albedo *= np.interp(edge, [0, 1, 2], [0.75, 1.05, 1.0])[..., None]
    kw = dict(bump=1.1, ambient=0.34, exposure=1.05, shadow_len=2, shine=0.2)
    pieces["row"] = (P, finish(P, height, albedo, mask, shadow=((1, 1, 110),), **kw), rim_of(mask))
    lit, _ = wood_grain(P, np.ones_like(mask), WALNUT_MID * 0.75, WALNUT_MID * 1.05, WALNUT_LIGHT * 1.0,
                        ring_k=0.7, contrast=0.5)
    lit *= np.interp(edge, [0, 1, 2], [0.75, 1.05, 1.0])[..., None]
    pieces["row-lit"] = (P, finish(P, height, lit, mask, shadow=((1, 1, 110),), **kw), None)

    # Tabs: leather tags with a stitched edge. Idle dark brown; active
    # neutral grey leather, tinted with the player's colour in Godot.
    for name, base in (("tab", lin("#3a2418") * 0.8), ("tab-active", lin("#a8a49c") * 0.85)):
        P = Patch(1, 4, 8, 4, 4, 1, 4, 103)
        mask, edge = rounded(P, 2.0)
        grainy = P.field(0.6) * 0.5 + P.field(0, white=True) * 0.5
        height = np.interp(edge, [0, 1, 2], [0.3, 0.8, 1.0]) + 0.08 * grainy
        albedo = base * (1 + 0.06 * grainy)[..., None]
        stitch = mask & (np.abs(edge - 1.5) < 0.5) & (np.mod(P.bx + P.by, 3) != 0)
        albedo[stitch] = albedo[stitch] * 0.55 + (lin("#d8c8a0") if name == "tab" else lin("#ffffff")) * 0.18
        height[stitch] -= 0.2
        albedo *= np.interp(edge, [0, 1, 2], [0.7, 1.08, 1.0])[..., None]
        pieces[name] = (P, finish(P, height, albedo, mask, shadow=((1, 1, 90),), bump=1.4, ambient=0.34,
                                  exposure=1.05, shadow_len=2, shine=0.12), None)

    # Title plaque: walnut board, brass screws at the corners.
    P = Patch(3, 12, 16, 12, 10, 16, 10, 104)
    mask, edge, height, albedo = walnut_frame(P, 6, 2, brass_corners=False)
    inner = edge >= 6
    board, _ = wood_grain(P, np.ones_like(mask), WALNUT_DARK * 0.6, WALNUT_DARK * 1.1, WALNUT_MID,
                          ring_k=0.5, contrast=0.6)
    albedo[inner] = board[inner]
    height[inner] = -0.2 + 0.03 * P.field((0.5, 6))[inner]
    for cx, cy in ((3, 3), (P.bw - 3, 3), (3, P.bh - 3), (P.bw - 3, P.bh - 3)):
        screw(P, height, albedo, cx, cy, r=1.6, slot_angle=cx * 0.37 + cy * 0.11)
    pieces["plaque"] = (P, finish(P, height, albedo, mask, shadow=((1, 2, 130), (2, 3, 70)), bump=1.6,
                                  ambient=0.3, exposure=1.05, shadow_len=3, shine=0.28), None)

    # Hint / timer strip: a slim walnut board.
    P = Patch(2, 6, 16, 6, 4, 4, 4, 105)
    mask, edge = rounded(P, 1.5)
    board, _ = wood_grain(P, np.ones_like(mask), WALNUT_DARK * 0.5, WALNUT_DARK * 0.95, WALNUT_MID * 0.75,
                          ring_k=0.6, contrast=0.5)
    height = np.interp(edge, [0, 1, 2], [0.3, 0.9, 1.0]) + 0.03 * P.field((0.5, 6))
    albedo = board * np.interp(edge, [0, 1, 2], [0.7, 1.12, 1.0])[..., None]
    pieces["strip"] = (P, finish(P, height, albedo, mask, shadow=((1, 2, 120),), bump=1.4, ambient=0.32,
                                 exposure=1.05, shadow_len=2, shine=0.3), None)

    # Details box: a slightly sunken, darker patch of the baize.
    pieces["inset"] = sunken(Patch(0, 6, 32, 6, 6, 32, 6, 106), lin("#16301f") * 0.42, 0.05, 106)
    save_look(out, "walnut", pieces)


def sunken(P, base, grain, seed):
    """A recessed well: dark top-left inner edge, light bottom-right lip."""
    mask = P.inside.copy()
    albedo = flat_dark(P, base, amount=0.03, grain=grain)
    height = np.zeros((P.H, P.W))
    e = P.straight
    height += np.interp(e, [0, 1, 2], [0.9, 0.35, 0.0])
    img = finish(P, height, albedo, mask, shadow=(), bump=1.4, ambient=0.34, exposure=1.05, shadow_len=2)
    return (P, img, None)


# --- chalkboard ---------------------------------------------------------------
#
# Second pass (2026-12-13): the user found the first one blurry and a little
# see-through, so every piece is now solid colour.
#   - Chalk marks vary from bright white to dusty grey texel by texel, not in
#     opacity, and their gaps are clean.
#   - Third pass, same day: clean solid lines no longer looked like chalk, so
#     chalk_mark() gives the texture back with solid texels (the slate's
#     tooth dropping texels out, ragged edges, dust specks), plus a faint
#     eraser haze on the slate. Bright chalk, so tinted colours stay vivid.
#   - The pine and slate are lit like the other looks, but toned by crisp()
#     instead of the meadow grade. The grade's INK floor had flattened the
#     dark slate.
#   - crisp() keeps the blacks deep and sharpens at texel scale, so each
#     texel reads.
# The selected row has no smear any more, just the player-coloured chalk box.

PINE_DARK, PINE_MID, PINE_LIGHT = lin("#3a2414"), lin("#9c7448"), lin("#dcb583")
PINE_EDGE = lin("#1a1008")
SLATE = lin("#232b2c")
NAIL = lin("#62646a")


def lit_linear(height, albedo, bump, ambient, exposure, shadow_len, shine=None):
    """misc_hd.render's lighting (light from the top left), in linear colour,
    without its grade."""
    def roll(a, s, ax):
        return ndimage.shift(a, [s if ax == 0 else 0, s if ax == 1 else 0], order=0, mode="nearest")
    gx = (roll(height, -1, 1) - roll(height, 1, 1)) / 2
    gy = (roll(height, -1, 0) - roll(height, 1, 0)) / 2
    n = np.stack([-gx * bump, -gy * bump, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    diff = np.clip((n * LIGHT).sum(-1), 0, 1)
    shadow = np.ones_like(height)
    lx, ly, _ = LIGHT
    for k in range(1, shadow_len + 1):
        ox, oy = int(round(-lx / math.hypot(lx, ly) * k)), int(round(-ly / math.hypot(lx, ly) * k))
        other = roll(roll(height, oy, 0), ox, 1)
        shadow = np.minimum(shadow, np.clip(1 - (other - height - 0.35 * math.hypot(ox, oy)) * 1.4, 0.3, 1))
    ao = np.clip(1 + 0.4 * (height - ndimage.gaussian_filter(height, 1.5, mode="nearest")), 0.45, 1.15)
    col = albedo * (ambient * ao + 0.95 * diff * shadow)[..., None] * exposure
    if shine is not None:
        spec = np.clip((n * np.array([-0.3, -0.35, 0.89])).sum(-1), 0, 1) ** 20 * shine
        col = col + spec[..., None] * 0.6
    return col


def crisp(P, height, albedo, mask, shadow=((1, 1, 150), (2, 2, 150)), sharpen=0.5, **kw):
    """Light (lit_linear), tone to sRGB with full-depth blacks, sharpen the
    texel detail (an unsharp mask inside `mask`), then a hard-edged drop
    shadow outside it."""
    col = lit_linear(np.where(mask, height, height[mask].min() - 1.0), albedo, **kw)
    s = linear_to_srgb(col)
    m = mask.astype(float)
    blur = ndimage.gaussian_filter(s * m[..., None], (0.8, 0.8, 0)) \
        / np.maximum(ndimage.gaussian_filter(m, 0.8), 1e-6)[..., None]
    s = s + sharpen * (s - blur)
    out = np.zeros((P.H, P.W, 4), np.uint8)
    for dx, dy, a in shadow:
        sh = np.zeros_like(mask)
        sh[dy:, dx:] = mask[:P.H - dy, :P.W - dx]
        out[sh & ~mask] = (10, 12, 10, a)
    out[mask, :3] = np.clip(np.round(s[mask]), 0, 255)
    out[mask, 3] = 255
    return out


def pine(P, along_x, contrast=1.15):
    """Weathered pine albedo: long grain streaks and dark grain lines running
    along the board (not texel speckle, which read as cork)."""
    wood, _ = wood_grain(P, along_x, PINE_DARK, PINE_MID, PINE_LIGHT, ring_k=1.2, contrast=contrast)
    wood = mix(wood, wood.mean(-1, keepdims=True) * np.array([1.0, 0.96, 0.88]), 0.15)
    streak = np.where(along_x, P.field((0.35, 10.0)), P.field((10.0, 0.35)))
    wood = wood * (1 + 0.12 * streak + 0.03 * P.field(0, white=True))[..., None]
    lines = np.where(along_x, P.field((0.3, 9.0)), P.field((9.0, 0.3))) > 1.5
    wood[lines] *= 0.55
    bump = 0.14 * np.where(along_x, P.field((0.3, 4.0)), P.field((4.0, 0.3)))
    return wood, bump


def nail(P, height, albedo, cx, cy):
    h, m = dome(P, cx, cy, 1.2)
    height[m] += 0.5 * h[m]
    albedo[m] = NAIL * (0.55 + 0.7 * h[m])[..., None]
    rust = m & (P.field(1.0) > 0.5)
    albedo[rust] = mix(albedo[rust], lin("#7a4424"), 0.55)


def stroke(P, coord, center, width, wobble):
    """Coverage (1 at the middle, 0 at `width` texels out) of a hand-drawn
    chalk line across `coord` at `center`, wobbling a little."""
    d = np.abs(coord - center - wobble * P.field((6.0, 6.0)))
    return np.clip(1.0 - d / width, 0, 1)


## The "soft" chalk variant (out/chalk-soft, --install-soft): chalk texels
## part-see-through (about 45-100%) with a little warm/cool variation, between
## the first pass's thin chalk and the solid one. Set by chalk(soft=True).
SOFT = False
## Faint dust outside the chosen row's chalk box (chalk_box's halo).
BOX_HALO = 0.0


def chalk_mark(P, cover, base, along_x=True, rough=1.0, dust=True, opacity=0.95):
    """Chalk drawn over `cover` (0..1), as RGBA. Solid texels (unless SOFT,
    when they're `opacity`-ish, thinner at the edges). The chalk feel comes
    from texture:
      - the slate's tooth drops texels out, more at the thin edges and along
        the stroke;
      - brightness varies texel to texel, and dims towards the edges;
      - dust specks sit just outside the stroke.
    `base` is the brightest grey (white is tinted in Godot, so a high base
    keeps tinted chalk vibrant). Returns (rgba, where)."""
    grain = P.field(0, white=True)
    tooth = P.field((0.3, 2.0)) if along_x else P.field((2.0, 0.3))
    score = cover + rough * (0.2 * grain + 0.16 * tooth)
    on = (cover > 0) & (score > 0.45)
    v = base - 34 * (1 - cover) + 7 * P.field(0, white=True) + 5 * tooth
    a = np.ones_like(v)
    if SOFT:
        a = np.clip(opacity - 0.3 * (1 - cover) + 0.1 * P.field(0, white=True) + 0.06 * tooth, 0.45, 1.0)
    speck = np.zeros_like(on)
    if dust:
        near = ndimage.binary_dilation(cover > 0.35, iterations=2) & (cover <= 0.1)
        speck = near & (P.field(0, white=True) > 1.45)
        v = np.where(speck, base * 0.7 + 6 * grain, v)
        a = np.where(speck, 0.55 if SOFT else 1.0, a)
        on |= speck
    v = np.clip(v, 0, 255)
    rgb = np.stack([v - 3, v, v + 1], -1)
    if SOFT:
        # Warm and cool patches, like two sticks of chalk.
        rgb = rgb + 5 * P.field((2.0, 2.0))[..., None] * np.array([1.0, 0.2, -1.0])
    return np.concatenate([np.clip(rgb, 0, 255), (a * 255)[..., None]], -1), on


def chalk_box(P, overshoot=2, halo=0.0, skips=1.35, pressure_depth=0.2, sides=(0, 1, 2, 3)):
    """A hand-drawn chalk box round the body, as RGBA (white, tinted in
    Godot). What makes it read as one stroke of chalk rather than noise:
      - a solid core two texels wide, straddling the body's edge; the outer
        texel crumbles away here and there, but nothing pokes out past it;
      - the slate's tooth shows through in short gaps that run *along* each
        side (streaks in x on the top and bottom, in y up the sides);
      - pressure: brightness swells and fades slowly along the stroke
        (by up to `pressure_depth`);
      - `skips` scales how often the slate shows through;
      - quick-hand corners: each line runs `overshoot` texels past the other;
      - `halo`: faint dust in broken runs just outside the line (0 = none).
    The inner texel is pressed harder (fewer, fainter gaps) so a side never
    fades away, and the sides' middle texel (repeated to the row's height in
    Godot) is solid, so a long side can't come out all gap.
    `sides`: which (0 top, 1 bottom, 2 left, 3 right); (1,) is an underline.
    Needs a pad of at least overshoot + 1."""
    A = np.zeros((P.H, P.W))
    V = np.zeros((P.H, P.W))
    lo = -1 - overshoot
    for side in sides:
        horizontal = side < 2
        # Across: 0 the inner texel, 1 the outer, 2 just outside (dust).
        if side == 0:
            across = -P.by - 0.0
        elif side == 1:
            across = P.by - (P.bh - 1.0)
        elif side == 2:
            across = -P.bx - 0.0
        else:
            across = P.bx - (P.bw - 1.0)
        along = P.bx if horizontal else P.by
        length = P.bw if horizontal else P.bh
        in_span = (along >= lo) & (along <= length - 1 + overshoot)
        streak = P.field((0.3, 1.6)) if horizontal else P.field((1.6, 0.3))
        crumble = P.field((0.3, 1.2)) if horizontal else P.field((1.2, 0.3))
        pressure = P.field((6.0, 6.0))
        tip = (along < 0) & (along >= lo) | (along > length - 1)   # past the corner
        full = 0.93 + 0.04 * P.field(0, white=True)
        gap = np.where(across == 0, 0.55, 0.35)
        a = np.where(streak > np.where(across == 0, 1.3, 1.0) / skips, gap, full)
        core = in_span & ((across == 0) | (across == 1))
        # The outer texel crumbles; past the corner the line thins to one
        # texel and fades out at its last.
        crumbly = crumble > 1.25
        if not horizontal:
            middle = (P.by >= P.t) & (P.by < P.t + P.ty)
            a = np.where(middle, full, a)
            crumbly &= ~middle
        core &= ~((across == 1) & crumbly)
        core &= ~(tip & (across == 1))
        last = (along == lo) | (along == length - 1 + overshoot)
        a = np.where(tip, a * np.where(last, 0.55, 0.85), a)
        v = 255 * (1 - pressure_depth + pressure_depth * np.clip(pressure * 0.6 + 0.5, 0, 1)) \
            - 6 * (across == 1)
        if halo > 0:
            dust = in_span & ~tip & (across == 2) & (streak < -0.6) & (crumble > 0.2)
            a = np.where(dust, halo, a)
            core |= dust
        take = core & (a > A)
        A = np.where(take, a, A)
        V = np.where(take, v, V)
    rgba = np.zeros((P.H, P.W, 4))
    rgba[..., 0] = V - 2
    rgba[..., 1] = V
    rgba[..., 2] = V
    rgba[..., 3] = A * 255
    return np.clip(rgba, 0, 255), A > 0


def solid(rgb, where):
    """An RGBA image: `rgb` (sRGB, 0..255; with alpha if it has 4 channels,
    else opaque) where `where`, clear elsewhere."""
    img = np.zeros(where.shape + (4,), np.uint8)
    n = rgb.shape[-1]
    img[where, :n] = np.clip(np.round(rgb[where]), 0, 255)
    if n == 3:
        img[where, 3] = 255
    return img


def chalk(out, soft=False):
    global SOFT
    SOFT = soft
    pieces = {}
    # Column panel: a pine frame with nail heads round a slate field.
    P = Patch(3, 16, 64, 16, 16, 64, 16, 201)   # big middles: less repetition
    band = 8
    mask, edge = rounded(P, 1)
    along_x = P.side <= 1
    wood, grain_bump = pine(P, along_x)
    profile = np.interp(edge, [0, 1, 2, band - 2, band - 1, band], [0.3, 1.1, 1.3, 1.3, 1.0, -0.3])
    on_frame = edge < band
    height = np.where(on_frame, profile + grain_bump, -0.3)
    albedo = wood.copy()
    albedo[edge < 1] = PINE_EDGE
    groove = mask & (edge >= band - 1) & on_frame
    albedo[groove] = PINE_EDGE * 1.3
    split = (P.field((0.3, 6)) > 2.0) & on_frame & (edge > 1) & (edge < band - 1)
    albedo[split] *= 0.4
    height[split] -= 0.3
    # Mitred corners.
    joint = np.zeros_like(mask)
    joint[:, 1:] |= P.side[:, 1:] != P.side[:, :-1]
    joint[1:, :] |= P.side[1:, :] != P.side[:-1, :]
    joint &= on_frame & (edge >= 1)
    albedo[joint] = PINE_EDGE * 1.6
    for cx, cy in ((band / 2, band / 2 + 3), (band / 2 + 3, band / 2)):
        for fx in (False, True):
            for fy in (False, True):
                nail(P, height, albedo, P.bw - cx if fx else cx, P.bh - cy if fy else cy)
    # Slate: dark blue-green-grey, a little tonal drift and texel grain and
    # the faint hues real slate has. Calm: the text sits on it. (No crisp
    # ghosts of old chalk: tiled, they made a regular pattern of dashes.)
    field = mask & ~on_frame
    tone = 1 + 0.06 * P.field((2.0, 2.0)) + 0.05 * P.field((7.0, 7.0)) + 0.06 * P.field(0, white=True)
    slate = SLATE * tone[..., None]
    slate = slate * (1 + 0.06 * P.field((5.0, 5.0))[..., None] * np.array([-1.0, 0.2, 1.0]))
    # Eraser haze: broad, soft swipes of old chalk dust (low-frequency, so
    # it tiles without a pattern and stays calm under the text).
    haze = np.clip(0.6 * P.field((3.0, 12.0)) + 0.6 * P.field((9.0, 9.0)) - 0.2, 0, 1.5)
    slate = mix(slate, lin("#6d7a76"), 0.085 * haze)
    albedo[field] = slate[field]
    # The chalk tray: the bottom rail is a ledge across the board's whole
    # width (over the side rails' feet): a groove where the slate stops, the
    # tray's top (lit from above, chalk dust in it), a rounded lip, then the
    # front face in shade. Its eraser and chalk are separate pieces
    # (tray-eraser, tray-stick), placed by chalk_style.gd so they don't
    # repeat along the tiled rail.
    r = P.by - (P.bh - band)
    tray = mask & (r >= 0)
    tray_wood, tray_grain = pine(P, np.ones_like(mask))
    tray_groove = tray & (r == 0)
    tray_top = tray & (r >= 1) & (r <= 3)
    tray_lip = tray & (r == 4)
    tray_face = tray & (r >= 5)
    albedo[tray] = tray_wood[tray]
    albedo[tray_top] *= 1.1
    albedo[tray_lip] *= 1.35
    albedo[tray_face] *= 0.8
    albedo[tray_groove] = PINE_EDGE * 0.8
    albedo[tray & (r == band - 1)] = PINE_EDGE
    tray_height = np.select([tray_groove, tray_top, tray_lip],
                            [np.full_like(r, -0.25, dtype=float), 1.0 + tray_grain, np.full_like(r, 1.4, dtype=float)],
                            1.15 - 0.25 * (r - 4) + tray_grain)
    height[tray] = tray_height[tray]
    tray_dust = tray_top & (P.field((0.4, 3.0)) > 0.5) & (P.field(0, white=True) > 0.6)
    albedo[tray_dust] = lin("#cfd0c6") * (0.8 + 0.2 * P.field(0, white=True)[tray_dust])[..., None]
    img = crisp(P, height, albedo, mask, bump=1.7, ambient=0.34, exposure=1.2, shadow_len=3, shine=0.1)
    # The rim, tinted in Godot: a line round the outside and one where the
    # frame meets the slate.
    rim = solid(np.full((P.H, P.W, 3), 255.0), (ndimage.binary_dilation(mask) & ~mask) | groove)
    pieces["panel"] = (P, img, rim)

    # Row: nothing behind the text, just a chalk rule under it.
    P = Patch(3, 8, 64, 8, 6, 1, 6, 202)       # long middle: no visible repeat
    ends = (P.bx >= 1) & (P.bx < P.bw - 1)
    cover = stroke(P, P.by.astype(float), P.bh - 1.0, 1.0, 0.15) * ends
    rgb, on = chalk_mark(P, cover, 176, rough=1.2, dust=False, opacity=0.8)
    img = solid(rgb, on)
    # The chosen row: a chalk box round it in the player's colour (tinted in
    # Godot), nothing behind it: one clear stroke of chalk (chalk_box).
    rgb, on = chalk_box(P, halo=BOX_HALO)
    pieces["row"] = (P, img, solid(rgb, on))

    # Tabs: just their names; the active one underlined with a stroke of
    # chalk (white, tinted the player's colour in Godot). Underlined rather
    # than chalked in: a filled tab put white text on white chalk for a
    # white player, and dark text on chalk strains the eye.
    P = Patch(3, 6, 16, 6, 4, 1, 4, 203)
    rgb, on = chalk_box(P, sides=(1,))
    pieces["tab-line"] = (P, solid(rgb, on), None)

    # On the tray: a felt eraser and sticks of chalk (white, tinted the
    # player's colour in Godot), lying on its top. Drawn once each, not tiled.
    P = Patch(1, 0, 20, 0, 0, 7, 0, 208)
    m = P.inside & ~(((P.bx == 0) | (P.bx == P.bw - 1)) & ((P.by == 0) | (P.by == P.bh - 1)))
    back = m & (P.by <= 2)
    felt = m & (P.by >= 3)
    albedo = np.zeros((P.H, P.W, 3))
    ewood, egrain = pine(P, np.ones_like(m))
    albedo[back] = ewood[back] * 0.8
    albedo[felt] = lin("#4d4b47") * (1 + 0.08 * P.field(0, white=True)[felt])[..., None]
    efelt_dust = felt & (P.field(0, white=True) > 0.5) & (P.field((0.6, 2.0)) > -0.2)
    albedo[efelt_dust] = mix(albedo[efelt_dust], lin("#c9cac0"), 0.6)
    height = np.where(back, 1.6 + egrain - 0.15 * P.by, np.where(felt, 1.0 - 0.1 * (P.by - 3), 0.0))
    pieces["tray-eraser"] = (P, crisp(P, height, albedo, m, shadow=((1, 1, 150),), bump=1.6, ambient=0.36,
                                      exposure=1.2, shadow_len=2, shine=0.06), None)
    P = Patch(1, 0, 13, 0, 0, 3, 0, 209)
    m = P.inside & ~((P.bx == P.bw - 1) & (P.by != 1))      # the worn, rounded end
    v = np.choose(np.clip(P.by, 0, 2), [252.0, 230.0, 196.0]) + 6 * P.field(0, white=True)
    v = np.where(P.bx == 0, v - 14, v)                        # the cut end
    stick = np.zeros((P.H, P.W, 4))
    stick[..., 0], stick[..., 1], stick[..., 2], stick[..., 3] = v - 2, v, v - 1, 255
    shadow = np.zeros_like(m)
    shadow[1:, 1:] = m[:-1, :-1]
    stick[shadow & ~m] = (10, 12, 10, 150)
    pieces["tray-stick"] = (P, np.clip(stick, 0, 255).astype(np.uint8) * (m | shadow)[..., None], None)

    # Title plaque: two pine planks with nails.
    P = Patch(3, 12, 16, 12, 10, 16, 10, 204)
    mask, edge = rounded(P, 1)
    wood, grain_bump = pine(P, np.ones_like(mask), contrast=1.0)
    height = np.interp(edge, [0, 1, 2], [0.3, 1.0, 1.1]) + grain_bump
    seam = np.abs(P.by + 0.5 - P.bh / 2) < 0.6
    height[seam] -= 0.7
    albedo = wood * 0.5            # stained darker, for the chalk-white title
    albedo[edge < 1] = PINE_EDGE
    albedo[seam] = PINE_EDGE
    for cx in (3, P.bw - 3):
        for cy in (P.bh / 4, 3 * P.bh / 4):
            nail(P, height, albedo, cx, cy)
    pieces["plaque"] = (P, crisp(P, height, albedo, mask, shadow=((1, 1, 150), (2, 2, 150), (3, 3, 150)),
                                 bump=1.7, ambient=0.34, exposure=1.15, shadow_len=3, shine=0.08), None)

    # Hint / timer strip: a slate strip in a thin pine edge.
    P = Patch(2, 6, 16, 6, 4, 4, 4, 205)
    mask, edge = rounded(P, 1)
    wood, grain_bump = pine(P, P.side <= 1)
    on_frame = edge < 2
    height = np.where(on_frame, np.interp(edge, [0, 1, 2], [0.4, 1.0, 0.0]) + grain_bump, -0.2)
    albedo = np.where(on_frame[..., None], wood,
                      SLATE * (1 + 0.05 * P.field((2.0, 2.0)) + 0.05 * P.field(0, white=True))[..., None])
    albedo[edge < 1] = PINE_EDGE
    pieces["strip"] = (P, crisp(P, height, albedo, mask, bump=1.6, ambient=0.34, exposure=1.2,
                                shadow_len=2, shine=0.06), None)

    # Details: straight on the slate (no box).
    P = Patch(0, 6, 32, 6, 6, 32, 6, 206)
    pieces["inset"] = (P, np.zeros((P.H, P.W, 4), np.uint8), None)

    # Price tags chalked in on the slate (dark prices on them): clipped
    # corners and a hole at the left, a chalk string off to the left.
    P = TAG_PATCH()
    pieces["tag"] = (P, chalk_tag(P), None)
    save_look(out, "chalk-soft" if soft else "chalk", pieces)


def TAG_PATCH():
    return Patch(1, 7, 8, 2, 3, 4, 3, 207)


def chalk_tag(P):
    b = np.minimum(P.by, P.bh - 1 - P.by)
    shape = P.inside & ((P.bx + b) >= 3)
    edge = shape & ~ndimage.binary_erosion(shape)
    hole_c = (3.2, P.bh / 2)
    hd = np.hypot(P.bx + 0.5 - hole_c[0], P.by + 0.5 - hole_c[1])
    # Filled in with the side of the chalk: streaks along it, a ragged edge
    # where the chalk thins out, the odd speck of slate through (fewer
    # behind the price, on the right).
    cover = np.clip((ndimage.distance_transform_edt(shape) - 0.2) / 1.6, 0, 1)
    rough = np.where(P.bx >= 7, 0.55, 1.0)
    rgb, on = chalk_mark(P, cover, 250, rough=rough, dust=False, opacity=0.86)
    ring = (hd >= 1.05) & (hd < 1.9)
    rgb[ring] = (252, 254, 252, 250 if SOFT else 255)   # pressed harder round the hole
    where = shape & (hd >= 1.05) & (on | ring)
    img = solid(rgb, where)
    # The string: a wobbly chalk line from the hole off the left edge.
    for sx in range(0, int(hole_c[0]) + 1):
        sy = int(round(P.pad + hole_c[1] - 0.5 + 0.5 * math.sin(sx * 1.3)))
        if not where[sy, sx]:
            img[sy, sx] = (220, 223, 224, 200 if SOFT else 255)
    return img


# --- quartermaster steel --------------------------------------------------------

OLIVE = lin("#4f5a2c")
STEEL = lin("#7d8288")
GUNMETAL = lin("#1c2023") * 0.6


def paint_chips(P, edge, amount=1.0):
    n = P.field(0.9) + 0.6 * P.field(0, white=True)
    near_edge = np.clip(1.6 - edge / 2.0, 0, 1)
    return (n * 0.6 + near_edge * 2.2 * amount) > 2.0


def rivet_row(P, height, albedo, mask, edge, at, period, metal):
    """Rivets along the band, `at` texels in from the edge, every `period`
    texels (period divides the middles, so they tile)."""
    pos_x = np.mod(P.x - (P.pad + P.l), period) + 0.5 - period / 2
    pos_y = np.mod(P.y - (P.pad + P.t), period) + 0.5 - period / 2
    along_x = P.side <= 1
    u = np.where(along_x, pos_x, pos_y)
    v = edge + 0.5 - at
    d = np.hypot(u, v)
    corner = ((P.bx < P.l) | (P.bx >= P.bw - P.r)) & ((P.by < P.t) | (P.by >= P.bh - P.b))
    m = mask & (d < 1.4) & ~corner
    h = np.clip(1 - (d / 1.4) ** 2, 0, 1) ** 0.5
    height[m] += 0.6 * h[m]
    albedo[m] = metal * (0.75 + 0.35 * h[m])[..., None]


def bolt(P, height, albedo, cx, cy, r=1.8):
    d = np.hypot(P.bx + 0.5 - cx, P.by + 0.5 - cy)
    ang = np.arctan2(P.by + 0.5 - cy, P.bx + 0.5 - cx)
    hexd = d * np.cos(np.mod(ang, math.pi / 3) - math.pi / 6) / math.cos(math.pi / 6)
    m = hexd < r
    washer = (d < r + 0.9) & ~m
    height[washer] += 0.25
    albedo[washer] = STEEL * 0.6
    height[m] += 0.7 - 0.2 * (hexd[m] / r)
    albedo[m] = STEEL * (0.8 + 0.2 * (1 - hexd[m] / r))[..., None]


def steel(out):
    pieces = {}
    P = Patch(3, 16, 32, 16, 16, 32, 16, 301)
    band = 8
    mask, edge = rounded(P, 2)
    profile = np.interp(edge, [0, 1, 2, band - 2, band - 1, band], [0.4, 1.15, 1.25, 1.25, 1.1, -0.2])
    height = np.where(edge < band, profile, 0.0)
    paint = OLIVE * (0.9 + 0.08 * P.field(1.5) + 0.05 * P.field(0, white=True))[..., None]
    chips = paint_chips(P, edge) & (edge < band)
    albedo = paint.copy()
    bare = STEEL * (0.7 + 0.2 * P.field(0.7))[..., None]
    albedo[chips] = bare[chips]
    height[chips] -= 0.12
    rust = chips & (P.field(1.2) > 0.9)
    albedo[rust] = mix(albedo[rust], lin("#7a3e1c"), 0.65)
    # Grime settling at the inner lip and along the bottom.
    albedo *= np.interp(edge, [0, 1.5, band - 1.5, band], [0.8, 1.05, 0.95, 0.6])[..., None]
    albedo[P.side == 1] *= 0.92
    rivet_row(P, height, albedo, mask, edge, band / 2, 8, OLIVE * 1.1)
    # Corner gussets: triangular plates bolted over the corners.
    near_x = np.minimum(P.bx, P.bw - 1 - P.bx)
    near_y = np.minimum(P.by, P.bh - 1 - P.by)
    gusset = mask & (near_x + near_y < 13) & (near_x >= 1) & (near_y >= 1)
    height[gusset] = 1.7
    albedo[gusset] = OLIVE * 0.85 * (1 + 0.06 * P.field(1.0)[gusset])[..., None]
    gchips = gusset & paint_chips(P, np.minimum(near_x, near_y) * 1.0 + (12 - near_x - near_y) * 0.4, 0.7)
    albedo[gchips] = bare[gchips]
    ge = gusset & ~ndimage.binary_erosion(gusset)
    albedo[ge] *= 0.65
    for fx in (False, True):
        for fy in (False, True):
            sx, sy = (P.bw - 4 if fx else 4), (P.bh - 4 if fy else 4)
            bolt(P, height, albedo, sx, sy, 1.5)
    field = edge >= band
    brushed = GUNMETAL * (1 + 0.035 * P.field((0.3, 9.0)) + 0.025 * P.field(0, white=True))[..., None]
    albedo[field] = brushed[field]
    height[field] = -0.3
    img = finish(P, height, albedo, mask, shadow=((1, 2, 130), (2, 3, 70)), bump=1.5, ambient=0.3,
                 exposure=1.05, shadow_len=3, shine=0.3)
    inner = mask & (edge >= band - 1) & (edge < band)
    pieces["panel"] = (P, img, rim_of(mask, inner))

    # Row: a black rubber plate, a raised lip, hex bolts at the ends.
    P = Patch(2, 8, 32, 8, 6, 1, 6, 302)
    mask, edge = rounded(P, 1.5)
    rubber = lin("#16181a") * 0.75
    albedo = flat_dark(P, rubber, amount=0.03, grain=0.05)
    height = np.interp(edge, [0, 1, 1.6, 2.2], [0.5, 1.0, 0.75, 0.7])
    lip = edge < 1.4
    albedo[lip] = lin("#3a3e42")[None] * (0.8 + 0.2 * P.field(0.8)[lip])[..., None]
    kw = dict(bump=1.4, ambient=0.32, exposure=1.05, shadow_len=2, shine=0.25)
    pieces["row"] = (P, finish(P, height, albedo, mask, shadow=((1, 1, 110),), **kw), rim_of(mask))
    lit = albedo.copy()
    lit[~lip] = lit[~lip] * 2.0 + lin("#2a3036") * 0.6
    pieces["row-lit"] = (P, finish(P, height, lit, mask, shadow=((1, 1, 110),), **kw), None)

    for name, base in (("tab", lin("#2c3034") * 0.8), ("tab-active", lin("#b4b8bc") * 0.85)):
        P = Patch(1, 4, 8, 4, 4, 1, 4, 303)
        mask, edge = chamfered(P, 2)
        height = np.interp(edge, [0, 1, 2], [0.3, 0.9, 1.0]) + 0.04 * P.field((0.3, 4))
        albedo = base * (1 + 0.05 * P.field((0.3, 5)) + 0.03 * P.field(0, white=True))[..., None]
        albedo *= np.interp(edge, [0, 1, 2], [0.7, 1.1, 1.0])[..., None]
        pieces[name] = (P, finish(P, height, albedo, mask, shadow=((1, 1, 90),), bump=1.4, ambient=0.34,
                                  exposure=1.05, shadow_len=2, shine=0.25), None)

    P = Patch(3, 12, 16, 12, 10, 16, 10, 304)
    mask, edge = chamfered(P, 3)
    height = np.interp(edge, [0, 1, 2], [0.4, 1.0, 1.1]) + 0.03 * P.field(1.0)
    paint = OLIVE * (0.85 + 0.08 * P.field(1.5) + 0.05 * P.field(0, white=True))[..., None]
    albedo = paint.copy()
    chips = paint_chips(P, edge, 0.8)
    albedo[chips] = (STEEL * (0.7 + 0.2 * P.field(0.7))[..., None])[chips]
    albedo *= np.interp(edge, [0, 1, 2], [0.7, 1.1, 1.0])[..., None]
    for cx, cy in ((4, 4), (P.bw - 4, 4), (4, P.bh - 4), (P.bw - 4, P.bh - 4)):
        bolt(P, height, albedo, cx, cy, 1.5)
    pieces["plaque"] = (P, finish(P, height, albedo, mask, shadow=((1, 2, 130), (2, 3, 70)), bump=1.5,
                                  ambient=0.3, exposure=1.05, shadow_len=3, shine=0.25), None)

    P = Patch(2, 6, 16, 6, 4, 4, 4, 305)
    mask, edge = chamfered(P, 2)
    height = np.where(edge < 2, np.interp(edge, [0, 1, 2], [0.4, 1.0, 0.0]), -0.2)
    albedo = np.where((edge < 2)[..., None], OLIVE * 0.9, GUNMETAL * (1 + 0.04 * P.field((0.3, 8)))[..., None])
    pieces["strip"] = (P, finish(P, height, albedo, mask, shadow=((1, 2, 120),), bump=1.4, ambient=0.32,
                                 exposure=1.05, shadow_len=2, shine=0.25), None)
    pieces["inset"] = sunken(Patch(0, 6, 32, 6, 6, 32, 6, 306), GUNMETAL * 0.75, 0.05, 306)
    save_look(out, "steel", pieces)


# --- carved stone (the menus' tablet) --------------------------------------------

def stone(out):
    """The column panel is the menus' own tablet (Godot draws it with
    StonePanelStyle); this makes the rest to match: polished black stone rows
    and tabs set into it, a plaque and strip from the same stone."""
    S = RAMPS["stone"]
    pieces = {}
    P = Patch(2, 8, 32, 8, 6, 1, 6, 402)
    mask, edge = rounded(P, 1)
    speck = P.field(0, white=True)
    base = lin("#141619") * 0.8
    albedo = base * (1 + 0.03 * P.field((2, 4)) + 0.04 * speck)[..., None]
    crystals = (speck > 2.0)
    albedo[crystals] = albedo[crystals] * 1.9
    # Carved in: dark top-left inner edge, a light bottom-right lip.
    height = np.interp(edge, [0, 1, 2], [0.8, 0.25, 0.0])
    kw = dict(bump=1.6, ambient=0.34, exposure=1.05, shadow_len=2, shine=0.45)
    pieces["row"] = (P, finish(P, height, albedo, mask, shadow=(), **kw), rim_of(mask))
    lit = albedo * 2.1 + lin(S[1]) * 0.05
    pieces["row-lit"] = (P, finish(P, height, lit, mask, shadow=(), **kw), None)
    for name, base in (("tab", lin("#1e2125") * 0.8), ("tab-active", lin("#a8aaa8") * 0.8)):
        P = Patch(1, 4, 8, 4, 4, 1, 4, 403)
        mask, edge = rounded(P, 1.5)
        speck = P.field(0, white=True)
        albedo = base * (1 + 0.03 * P.field(1.5) + 0.05 * speck)[..., None]
        height = np.interp(edge, [0, 1, 2], [0.3, 0.9, 1.0])
        albedo *= np.interp(edge, [0, 1, 2], [0.75, 1.1, 1.0])[..., None]
        pieces[name] = (P, finish(P, height, albedo, mask, shadow=((1, 1, 90),), bump=1.4, ambient=0.34,
                                  exposure=1.05, shadow_len=2, shine=0.3), None)
    # The details box: a shallow carved well of the same polished stone.
    pieces["inset"] = sunken(Patch(0, 6, 32, 6, 6, 32, 6, 406), lin("#141619") * 0.7, 0.05, 406)
    save_look(out, "stone", pieces)


# --- output -------------------------------------------------------------------

def save_look(out, look, pieces):
    d = os.path.join(out, look)
    os.makedirs(d, exist_ok=True)
    meta = {}
    for name, (P, img, rim) in pieces.items():
        meta[name] = P.meta()
        for suffix, im in (("", img), ("-rim", rim)):
            if im is None:
                continue
            Image.fromarray(im, "RGBA").save(os.path.join(d, "%s%s-1x.png" % (name, suffix)))
            big = np.repeat(np.repeat(im, UI, 0), UI, 1)
            Image.fromarray(big, "RGBA").save(os.path.join(d, "%s%s.png" % (name, suffix)))
            if suffix:
                meta[name]["rim"] = True
    json.dump(meta, open(os.path.join(d, "meta.json"), "w"), indent=1)


def sheet(out):
    """Every piece of every look at 4x on the meadow grass (a quick look)."""
    looks = ["walnut", "chalk", "chalk-soft", "steel", "stone"]
    grass = Image.open(os.path.join(PROJECT, "assets", "meadow", "environment", "background-1.png")).convert("RGBA")
    rows = []
    for look in looks:
        d = os.path.join(out, look)
        meta = json.load(open(os.path.join(d, "meta.json")))
        ims = []
        for name in meta:
            ims.append(Image.open(os.path.join(d, name + "-1x.png")))
            if meta[name].get("rim"):
                ims.append(Image.open(os.path.join(d, name + "-rim-1x.png")))
        w = sum(i.size[0] + 4 for i in ims) + 4
        h = max(i.size[1] for i in ims) + 8
        canvas = grass.crop((0, 0, w, h)).copy()
        dim = Image.new("RGBA", canvas.size, (0, 0, 0, 190))
        canvas.alpha_composite(dim)
        x = 4
        for i in ims:
            canvas.alpha_composite(i, (x, 4))
            x += i.size[0] + 4
        rows.append(canvas)
    W = max(r.size[0] for r in rows)
    H = sum(r.size[1] for r in rows)
    s = Image.new("RGBA", (W, H), (20, 20, 20, 255))
    y = 0
    for r in rows:
        s.alpha_composite(r, (0, y))
        y += r.size[1]
    os.makedirs(PREV, exist_ok=True)
    s.resize((W * 4, H * 4), Image.NEAREST).save(os.path.join(PREV, "sheet.png"))


## The chalk look's pieces the game uses (scripts/ui/chalk_style.gd), copied
## to assets/ui/shop/ by --install. The chalked-in price tag ("tag") is still
## drawn but no longer installed: prices are written on the slate (2026-12-19).
INSTALL = ["panel", "panel-rim", "row", "row-rim", "tab-line", "tray-eraser", "tray-stick", "plaque", "strip"]
INSTALL_DIR = os.path.join(PROJECT, "assets", "ui", "shop")


def install(out, look="chalk", into=INSTALL_DIR):
    import shutil
    os.makedirs(into, exist_ok=True)
    meta = json.load(open(os.path.join(out, look, "meta.json")))
    for name in INSTALL:
        shutil.copy(os.path.join(out, look, name + ".png"), os.path.join(into, name + ".png"))
    for name in ("panel", "row", "tab-line", "plaque", "strip"):
        m = meta[name]
        print("%-7s pad %d  l %d  t %d  r %d  b %d" % (name, m["pad"], m["l"], m["t"], m["r"], m["b"]))
    print("installed", look, "into", into)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    out = args[0] if args else OUT
    walnut(out)
    chalk(out)
    chalk(out, soft=True)
    steel(out)
    stone(out)
    sheet(out)
    print("drew", out)
    if "--install" in sys.argv:
        install(out)
    if "--install-soft" in sys.argv:
        install(out, "chalk-soft")
    for a in sys.argv:
        if a.startswith("--soft-into="):      # e.g. a scratch copy, to preview
            install(out, "chalk-soft", a.split("=", 1)[1])


if __name__ == "__main__":
    main()
