"""Weathered stone tablets for the menus' boards (scripts/ui/stone_panel_style.gd).

The old tablet was one nine-patch: every panel had the same corners and the
same 48-texel tile repeating, so they all read as flat grey boxes. This is a
kit the style puts together per panel instead, picked by a seed from the
panel's size (and its `variation`), so no two panels come out the same and
each sits in the meadow like a real slab:

  body      the tablet cut into pieces that fit together any way round:
            corners (three variants each: chamfered, rounded, broken off),
            edge segments (EDGE texels long, many variants: chips out of the
            edge, worn dents, darker and lighter weathering) and a plain
            segment that also fills odd lengths. The bottom pieces carry the
            slab's front face (THICK texels of its side, in shade), so it
            stands on the ground rather than floating over it.
  rim       the same pieces as a white outline, tinted in Godot (a player's
            colour round a character select card, the cursor round a tile)
  field     seamless tiles of the sunken middle, one per granite (grey,
            pink, banded gneiss; drawn from a random offset), grainy and
            mottled but low in contrast, so text reads on them
  on field  per-panel character, which may run under text (the style draws
            it fainter there): big soft clouds of lighter, darker, damp and
            rusty stone, quartz veins, hairline fractures, dark enclaves,
            weathering pits, streaks run down from the top, damp at the foot
  on stone  moss cushions and moss in the groove, lichen (orange, yellow,
            grey, white), cracks running in from the edge, spalls, damp and
            algae stains, fallen leaves, petals, a twig, a ladybird, a snail
  ground    (menus over the meadow only) grass tufts round the slab's foot,
            leaning over its front edge, bare soil, dandelion rosettes and
            clover poking out from under it, pebbles, and a soft contact
            shadow (stone-shadow.png) in place of the old hard drop shadow

Two sizes, like before: "big" (a 6-texel raised band) and "small" (3), for
strips too short for the big corners (a controls hint, a player card).

Everything is in texels (one meadow pixel); the atlas is saved x5 (UI units
per texel) since the menus draw with linear filtering. Region data goes to
scripts/ui/stone_kit.gd (generated).

python3 stone_kit_hd.py [--install] -> out/ui/stone/ (atlas, 1x, preview)
                                       --install: assets/ui/panel/ + the .gd
"""
import math, os, shutil, sys
import numpy as np
from scipy import ndimage
from PIL import Image

import pixr
import decals_hd as dh
from palette import RAMPS, INK, SHADOW, TOP, hex_rgb
from grade import grade, grade_image, linear_to_srgb
from misc_hd import lin, render

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(HERE, "out", "ui", "stone")
INSTALL_DIR = os.path.join(ROOT, "assets", "ui", "panel")
INSTALL_GD = os.path.join(ROOT, "scripts", "ui", "stone_kit.gd")
G, SG, E, S, BK, Y, B, RO, VI = (RAMPS[k] for k in
                                 ("grass", "sage", "earth", "stone", "bark", "sun", "sky", "rose", "violet"))
UI = 5

## border: the raised band's width; corner: corner pieces' size (body
## texels); edge: an edge segment's length; thick: the front face's height;
## margin: room round the body (face, rim); variants: edge segments per
## master tablet; masters: tablets rendered (corner variants).
KITS = {
    "big": dict(border=6, corner=14, edge=24, thick=3, margin=5, variants=5, masters=3, seed=410),
    "small": dict(border=3, corner=6, edge=12, thick=2, margin=4, variants=4, masters=3, seed=420),
}
FIELD = 128
SHADOW_CORNER = 8   # stone-shadow.png's nine-patch corner (texels)

# Stone colours (linear), as the old tablet's: a dark carved stone, the band
# a little lighter than the sunken field.
BAND = (lin(S[1]) * 0.8 + lin(E[2]) * 0.2) * 0.5
FIELD_COL = (lin(S[1]) * 0.55 + lin(E[0]) * 0.25 + lin(SG[0]) * 0.2) * 0.78 * 0.28
DAMP = lin(SG[0]) * 0.25
WARM = lin(E[1]) * 0.3
IRON = lin("#7a4a26") * 0.24   # the field's rusty zones


def norm(n):
    return (n - n.mean()) / (n.std() + 1e-9)


def to_rgba(lin_rgb, alpha):
    """Linear colour -> graded sRGB uint8 with `alpha` (0-255)."""
    rgb = grade(linear_to_srgb(np.clip(lin_rgb, 0, None)).reshape(-1, 3)).reshape(lin_rgb.shape)
    out = np.zeros(lin_rgb.shape[:-1] + (4,), np.uint8)
    out[..., :3] = np.clip(np.round(rgb), 0, 255)
    out[..., 3] = alpha
    return out


# =============================================================================
# Body: master tablets cut into pieces

def master(k, m):
    """One master tablet, `variants` edge segments a side between its
    corners. Returns dict of pieces: corners {tl,tr,bl,br}, sides
    {top,bottom,left,right: [img]}, each with a rim twin."""
    Bd, K, Ed, T, M, V = (k[n] for n in ("border", "corner", "edge", "thick", "margin", "variants"))
    rng = np.random.default_rng(k["seed"] + m * 17)
    W = H = 2 * K + V * Ed
    CW, CH = W + 2 * M, H + 2 * M
    y, x = np.mgrid[0:CH, 0:CW]
    bx, by = x - M, y - M
    inside = (bx >= 0) & (bx < W) & (by >= 0) & (by < H)
    dl, dr, dt, db = bx, W - 1 - bx, by, H - 1 - by
    straight = np.minimum.reduce([dl, dr, dt, db]).astype(float)
    # Periodic fields: every EDGE texels along each side the base noise
    # repeats, phase 0 at the corners' inner ends, so any segment can sit
    # next to any other. Each segment's own features stay off its ends.
    pu, pv = np.mod(bx - K, Ed), np.mod(by - K, Ed)

    def per(sigma):
        n = rng.standard_normal((Ed, Ed))
        if sigma > 0:
            n = ndimage.gaussian_filter(n, sigma, mode="wrap")
        return norm(n)[pv, pu]

    white, grain, blot = per(0), per(0.6), per(1.6)

    # --- Silhouette: corners and chips -----------------------------------
    mask = inside.copy()
    corner_style = []
    for ci, (cx, cy) in enumerate([(0, 0), (W - 1, 0), (0, H - 1), (W - 1, H - 1)]):
        u = np.abs(bx - cx).astype(float)
        v = np.abs(by - cy).astype(float)
        style = ["chamfer", "round", "broken"][(m + ci) % 3]
        if Bd <= 3:
            style = ["chamfer", "round", "chamfer"][(m + ci) % 3]
        corner_style.append(style)
        if style == "chamfer":
            c = rng.uniform(2.5, 3.6) if Bd > 3 else 2.2
            cut = u + v < c
        elif style == "round":
            r = rng.uniform(3.5, 5.5) if Bd > 3 else 2.6
            cut = (u < r) & (v < r) & ((r - u) ** 2 + (r - v) ** 2 > r * r)
        else:
            a, b = rng.uniform(6, 9.5), rng.uniform(4.5, 8)
            if rng.random() < 0.5:
                a, b = b, a
            wob = (white * 0.25 + grain * 0.2)
            cut = (u / a) ** 2 + (v / b) ** 2 + wob < 1.0
            cut |= u + v < 2.5
        mask &= ~cut

    def along_depth(side):
        return {"top": (bx, dt), "bottom": (bx, db), "left": (by, dl), "right": (by, dr)}[side]

    plain = (m == 0)  # master 0's first segments are plain (fillers)
    seg_feats = []    # (side, segment, centre along, centre depth, sigma) for blotches
    for side in ("top", "bottom", "left", "right"):
        a, d = along_depth(side)
        for i in range(V):
            if plain and i == 0:
                continue
            s0 = K + i * Ed
            n = rng.choice([0, 1, 1, 2, 2, 3]) if Bd > 3 else rng.choice([0, 1, 1, 2])
            for _ in range(n):
                c = s0 + rng.uniform(6, Ed - 6) if Bd > 3 else s0 + rng.uniform(4, Ed - 4)
                w = rng.uniform(1.6, 4.6) if Bd > 3 else rng.uniform(1.0, 2.2)
                depth = rng.uniform(1.2, 4.2) if Bd > 3 else rng.uniform(0.8, 1.6)
                prof = depth * np.clip(1 - ((a - c) / w) ** 2, 0, 1) ** 0.6 + 0.35 * grain
                mask &= ~((d < prof - 0.4) & (np.abs(a - c) < w + 1))
            seg_feats.append((side, i, s0))

    # The outline wanders a texel in and out (inside segments only).
    for side in ("top", "bottom", "left", "right"):
        a_, d_ = along_depth(side)
        for i in range(V):
            if plain and i == 0:
                continue
            s0 = K + i * Ed
            pos = s0 + 3
            while pos < s0 + Ed - 4:
                run = rng.integers(1, 4)
                if rng.random() < 0.45:
                    mask &= ~((d_ == 0) & (a_ >= pos) & (a_ < min(pos + run, s0 + Ed - 3)))
                pos += run + rng.integers(1, 4)

    # --- Height --------------------------------------------------------------
    bev = ndimage.distance_transform_edt(np.pad(mask, 1))[1:-1, 1:-1] - 0.5
    bw = min(2.2, Bd * 0.6)
    band = np.clip(bev / bw, 0, 1) ** 0.6 * 1.5 - 0.12 * np.clip((straight - 2.5) / 3, 0, 1)
    # The band's top a little rounded across, so the top and left runs catch
    # the light and the bottom and right ones fall into shade.
    band = band + 0.35 * np.sin(np.pi * np.clip((straight + 0.5) / Bd, 0, 1)) * (straight < Bd)
    step = np.clip(straight - Bd + 1, 0, 1)
    height = band - 0.55 * step + 0.05 * grain + 0.03 * white
    groove = (straight >= Bd) & (straight < Bd + 1)
    height[groove] -= 0.25
    albedo = np.where((straight < Bd)[..., None], BAND, FIELD_COL)
    albedo = albedo * (0.95 + 0.04 * blot + 0.05 * grain)[..., None]
    # The band's stone grainy, like the granite slabs: dark and pale grains.
    on_band = (straight < Bd)[..., None]
    speck = np.where(white > 1.3, 0.72, np.where(white < -1.5, 1.3, 1.0))
    albedo = np.where(on_band, albedo * (speck * (1 + 0.08 * grain))[..., None], albedo)

    # Per-segment weathering on the band: dents worn into its top, darker
    # damp patches, paler sun-bleached ones, a greenish or warm cast.
    def blob(cx, cy, sx, sy):
        return np.exp(-(((bx - cx) / sx) ** 2 + ((by - cy) / sy) ** 2) / 2)

    for side, i, s0 in seg_feats:
        for _ in range(rng.integers(1, 4)):
            ca = s0 + rng.uniform(7, Ed - 7) if Bd > 3 else s0 + rng.uniform(4.5, Ed - 4.5)
            cd = rng.uniform(0.5, Bd - 1)
            sig_a = rng.uniform(1.2, 2.2) if Bd > 3 else 1.0
            sig_d = rng.uniform(0.8, 1.6) if Bd > 3 else 0.7
            if side == "top":
                g = blob(ca, cd, sig_a, sig_d)
            elif side == "bottom":
                g = blob(ca, H - 1 - cd, sig_a, sig_d)
            elif side == "left":
                g = blob(cd, ca, sig_d, sig_a)
            else:
                g = blob(W - 1 - cd, ca, sig_d, sig_a)
            kind = rng.integers(0, 4)
            if kind == 0:     # a worn dent
                height -= 0.35 * g
            elif kind == 1:   # damp
                albedo = albedo * (1 - 0.3 * g)[..., None] + DAMP * (0.3 * g)[..., None] * 0.5
            elif kind == 2:   # bleached
                albedo = albedo * (1 + 0.28 * g)[..., None]
            else:             # warm iron stain
                albedo = albedo * (1 - 0.25 * g)[..., None] + WARM * (0.25 * g)[..., None]
    # The corners get weathered too (inside their own K texels).
    for cx, cy in [(0, 0), (W - 1, 0), (0, H - 1), (W - 1, H - 1)]:
        for _ in range(2):
            ox = rng.uniform(1.5, K - 6) if Bd > 3 else rng.uniform(1, K - 3)
            oy = rng.uniform(1, Bd - 1)
            if rng.random() < 0.5:
                ox, oy = oy, ox
            gx = cx + (ox if cx == 0 else -ox)
            gy = cy + (oy if cy == 0 else -oy)
            g = blob(gx, gy, 1.6 if Bd > 3 else 0.9, 1.6 if Bd > 3 else 0.9)
            if rng.random() < 0.5:
                height -= 0.3 * g
            else:
                albedo = albedo * (1 - 0.25 * g)[..., None] + DAMP * (0.25 * g)[..., None] * 0.5
    # Pits.
    pits = (white > 2.1) & (straight < Bd)
    height[pits] -= 0.18
    dark = (grain > 1.5) & (white > 0.4)
    albedo[dark] *= 0.78
    albedo *= (1 + 0.03 * white)[..., None]
    albedo[groove] *= 0.6

    img = render(np.where(mask, height, -1.0), albedo, wrap=False, bump=2.3, ambient=0.3,
                 exposure=1.05, shadow_len=2, shine=0.14, alpha=np.where(mask, 255, 0).astype(np.uint8))

    # --- Front face -------------------------------------------------------
    face = np.zeros_like(mask)
    face_row = np.full(mask.shape, -1)
    lowest = np.where(mask, by, -1).max(axis=0)
    jag = np.zeros(CW, int)
    for i in range(V):
        if plain and i == 0:
            continue
        for _ in range(rng.integers(0, 3)):
            c = int(M + K + i * Ed + rng.uniform(4, Ed - 4))
            jag[c:c + rng.integers(1, 4)] = rng.choice([-1, 1])
    for col in range(CW):
        lo = lowest[col]
        if lo < H - 1 - Bd or lo < 0:
            continue
        t = T + (jag[col] if 0 < col - M < W - 1 else 0)
        t = max(1, t)
        if lo < H - 1:
            t = max(1, t - (H - 1 - lo) // 2)
        for r in range(t):
            yy = lo + 1 + r + M
            if 0 <= yy < CH:
                face[yy, col] = True
                face_row[yy, col] = r if r < t - 1 else 9
    streak = norm(ndimage.gaussian_filter(rng.standard_normal((CH, CW)), (1.2, 0.3)))
    rowf = np.select([face_row == 0, face_row == 9], [0.62, 0.34], 0.46)
    face_lin = BAND[None, None, :] * (rowf * (1 + 0.1 * streak + 0.05 * white))[..., None]
    face_img = to_rgba(face_lin, 255)
    img[face] = face_img[face]

    # --- Field overlay: the step's shadow and lit lip on the sunken field ---
    fy = by - (Bd + 1)
    fx = bx - (Bd + 1)
    fyb = (H - 1 - by) - (Bd + 1)
    fxr = (W - 1 - bx) - (Bd + 1)
    field = mask & (straight >= Bd + 1)
    sh = np.zeros(mask.shape)
    for dist in (fy, fx):
        sh = np.maximum(sh, np.select([dist == 0, dist == 1, dist == 2], [0.42, 0.22, 0.08], 0))
    lit = ((fyb == 0) | (fxr == 0)) & (sh == 0)
    img[field] = 0
    shadow_px = field & (sh > 0)
    img[shadow_px, :3] = hex_rgb(INK)
    img[shadow_px, 3] = np.round(sh[shadow_px] * 255).astype(np.uint8)
    lip = field & lit
    img[lip, :3] = hex_rgb(TOP)
    img[lip, 3] = 26

    # --- Rim ------------------------------------------------------------------
    sil = mask | face
    rim = np.zeros_like(img)
    r1 = ndimage.binary_dilation(sil) & ~sil
    r2 = ndimage.binary_dilation(sil, iterations=2) & ~sil & ~r1
    inner = sil & ~ndimage.binary_erosion(sil)
    rim[r2] = (255, 255, 255, 110)
    rim[r1] = (255, 255, 255, 255)
    rim[inner] = (255, 255, 255, 200)

    # --- Cut ------------------------------------------------------------------
    D3 = Bd + 4  # band, groove and the field overlay's rows
    def cut(a, x0, y0, x1, y1):
        return a[y0:y1, x0:x1].copy()
    pieces = {"corners": {}, "sides": {s: [] for s in ("top", "bottom", "left", "right")}}
    rims = {"corners": {}, "sides": {s: [] for s in ("top", "bottom", "left", "right")}}
    boxes = {"tl": (0, 0, M + K, M + K), "tr": (M + W - K, 0, CW, M + K),
             "bl": (0, M + H - K, M + K, CH), "br": (M + W - K, M + H - K, CW, CH)}
    for name, b in boxes.items():
        pieces["corners"][name] = cut(img, *b)
        rims["corners"][name] = cut(rim, *b)
    for i in range(V):
        a0, a1 = M + K + i * Ed, M + K + (i + 1) * Ed
        for side, b in (("top", (a0, 0, a1, M + D3)), ("bottom", (a0, M + H - D3, a1, CH)),
                        ("left", (0, a0, M + D3, a1)), ("right", (M + W - D3, a0, CW, a1))):
            pieces["sides"][side].append(cut(img, *b))
            rims["sides"][side].append(cut(rim, *b))
    return pieces, rims, corner_style


# =============================================================================
# Field

FIELD_KINDS = ("grey", "pink", "gneiss")
CONTRAST = 0.75  # the grains' contrast (text sits on them)
FACET = 0.04     # how far grains stand proud or sunk of each other
BUMP = 0.9
MEAN = 1.05      # the field's overall brightness (x the old field's)


def periodic_cells(n, rng, count, stretch=1.0):
    """A seamless Voronoi mosaic over an n x n torus: each texel's cell id,
    and whether it sits on a cell boundary. `stretch` > 1 draws the cells out
    sideways (gneiss)."""
    from scipy.spatial import cKDTree
    pw = n / stretch
    pts = np.stack([rng.uniform(0, pw, count), rng.uniform(0, n, count)], -1)
    tiled = np.concatenate([pts + np.array([dx * pw, dy * n]) for dx in (-1, 0, 1) for dy in (-1, 0, 1)])
    yy, xx = np.mgrid[0:n, 0:n].astype(float)
    q = np.stack([(xx.ravel() + 0.5) / stretch, yy.ravel() + 0.5], -1)
    d, idx = cKDTree(tiled).query(q, k=2)
    cell = (idx[:, 0] % count).reshape(n, n)
    edge = ((d[:, 1] - d[:, 0]) < 0.35).reshape(n, n)
    return cell, edge


def field_tile(kind="grey"):
    """The sunken middle: FIELD x FIELD, seamless both ways. Three granites
    (a panel picks one), all as dark as the old field so text reads on them:
      grey    salt and pepper: pale feldspar, glassy quartz, black mica
              grains, a few mica glints
      pink    the same with rosy feldspar, and big feldspar crystals
      gneiss  the grains drawn out and gathered into wavy dark and pale
              bands (a granite that's been squeezed)
    Over that, big soft mottling (lighter, darker, damp-green, warm) so no
    stretch of it is flat, pits, and a couple of faint quartz threads."""
    rng = np.random.default_rng({"grey": 431, "pink": 437, "gneiss": 443}[kind])
    n = FIELD
    y, x = np.mgrid[0:n, 0:n].astype(float)

    def per(sigma):
        a = rng.standard_normal((n, n))
        return norm(ndimage.gaussian_filter(a, sigma, mode="wrap") if sigma > 0 else a)

    huge, big, mid, fine, white = per(18), per(8), per(3), per(0.7), per(0)
    cast, cast2 = per(13), per(16)

    # Minerals: each grain one of (dark mica, quartz, plagioclase, feldspar).
    stretch = 2.2 if kind == "gneiss" else 1.0
    cell, edge = periodic_cells(n, rng, int(n * n / (5.5 if kind != "pink" else 6.5)), stretch)
    pick = rng.random(cell.max() + 1)[cell]
    if kind == "gneiss":
        # Bands: seamless (whole periods across the tile), wavy, uneven.
        phase = 2 * np.pi * (1 * x + 5 * y) / n + 0.9 * per(10)
        b = np.sin(phase) + 0.45 * np.sin(2 * phase + 1.3) + 0.25 * per(5)
        dark_band = np.clip(-b * 0.8, 0, 1)
        pale_band = np.clip(b - 0.4, 0, 1)
        p_mica = 0.08 + 0.55 * dark_band
        p_feld = 0.3 - 0.25 * dark_band + 0.3 * pale_band
    else:
        p_mica = np.full((n, n), 0.17)
        p_feld = np.full((n, n), 0.22)
    mica = pick < p_mica
    feld = (pick >= p_mica) & (pick < p_mica + p_feld)
    quartz = (pick >= p_mica + p_feld) & (pick < p_mica + p_feld + 0.28)
    tone = np.ones((n, n, 3))
    feld_col = np.array([1.75, 1.7, 1.58]) if kind != "pink" else np.array([1.95, 1.5, 1.32])
    tone[feld] = feld_col
    tone[quartz] = np.array([0.82, 0.86, 0.92])
    tone[mica] = np.array([0.55, 0.57, 0.55])
    plag = ~(mica | feld | quartz)
    tone[plag] = np.array([1.0, 1.0, 0.98])
    # Grains vary a little among themselves, and the boundaries are darker.
    tone *= (0.94 + 0.12 * rng.random(cell.max() + 1)[cell])[..., None]
    tone[edge] *= 0.9
    if kind == "pink":
        # Big feldspar crystals, scattered, rectangular-ish.
        for _ in range(26):
            cx, cy = rng.uniform(0, n, 2)
            a_, b_ = rng.uniform(1.6, 3.2), rng.uniform(1.0, 1.8)
            ang = rng.uniform(0, np.pi)
            dx = (x - cx + n / 2) % n - n / 2
            dy = (y - cy + n / 2) % n - n / 2
            u = dx * np.cos(ang) + dy * np.sin(ang)
            v = -dx * np.sin(ang) + dy * np.cos(ang)
            m = (np.abs(u) < a_) & (np.abs(v) < b_)
            tone[m] = np.array([2.1, 1.6, 1.38]) * rng.uniform(0.9, 1.05)
    # The grains at low contrast (text sits on this).
    contrast = CONTRAST if kind != "gneiss" else CONTRAST * 1.12
    tone = 1 + (tone - 1) * contrast
    tone *= MEAN / tone.mean(axis=(0, 1)).mean()  # about as dark on the whole as before
    albedo = FIELD_COL * tone
    # Big soft mottling, lighter and darker.
    albedo = albedo * (1 + 0.22 * huge + 0.09 * big + 0.03 * mid + 0.02 * fine)[..., None]
    # Damp-green and warm casts in big patches.
    albedo = albedo + (DAMP * 0.9 - FIELD_COL)[None, None] * np.clip(cast - 0.3, 0, None)[..., None] * 0.14
    albedo = albedo + (WARM * 0.55 - FIELD_COL)[None, None] * np.clip(cast2 - 0.5, 0, None)[..., None] * 0.12
    # Iron-stained zones: broad brown weathering, its edge broken by the grains.
    iron = np.clip(cast2 - 0.35 + 0.35 * mid + 0.25 * (pick - 0.5), 0, None)
    albedo = albedo + (IRON - FIELD_COL)[None, None] * np.clip(iron * 0.22, 0, 0.35)[..., None]

    # Each grain stands a little proud or sunk of its neighbours, so the
    # light catches some edges (the sparkle of a granite); the slab's big
    # swells under that.
    ncell = cell.max() + 1
    height = 0.07 * big + 0.03 * mid + 0.008 * fine + FACET * rng.normal(0, 1, ncell)[cell]
    height = height + np.where(feld, 0.03, 0) - np.where(mica, 0.02, 0) - np.where(edge, 0.03, 0)
    # Pits, sparse and irregular (no grid).
    pits = (white > 2.4) & (fine > 0)
    height[pits] -= 0.2
    albedo[pits] *= 0.75
    # A couple of faint quartz threads wandering across (seamless).
    vein = np.zeros((n, n), bool)
    for k in range(2):
        x0 = rng.uniform(0, n)
        slope = rng.choice([-1, 1]) * rng.integers(0, 2) * 0.25
        ph = rng.uniform(0, 6.3)
        for yy in range(n):
            xx = x0 + slope * yy + 3.0 * math.sin(yy / n * 2 * math.pi * 2 + ph)
            vein[yy, int(round(xx)) % n] = True
    vein &= per(4) > -0.1
    height[vein] += 0.06
    albedo[vein] = albedo[vein] * 0.55 + lin(S[2]) * 0.07
    # Mica glints.
    glint = mica & (white < -2.2)
    albedo[glint] = albedo[glint] * 0.4 + lin(S[3]) * 0.12
    return render(height, albedo, wrap=True, bump=BUMP, ambient=0.3, exposure=1.05, shadow_len=1, shine=0.12)


# =============================================================================
# Decals

def dome_render(mask, rng, colours, bump=2.2, bumpy=0.35, spores=0):
    """Moss-like cushion: a domed, knobbly mass of `colours` (hex ramp)."""
    h, w = mask.shape
    d = ndimage.distance_transform_edt(np.pad(mask, 1))[1:-1, 1:-1]
    knobs = norm(ndimage.gaussian_filter(rng.standard_normal((h, w)), 0.55))
    height = np.sqrt(np.clip(d, 0, None)) * 0.9 + bumpy * knobs
    t = np.clip(0.45 + 0.25 * knobs + 0.15 * norm(ndimage.gaussian_filter(rng.standard_normal((h, w)), 1.5)), 0, 1)
    ramp = np.array([lin(c) for c in colours])
    f = t * (len(ramp) - 1)
    i = np.clip(np.floor(f).astype(int), 0, len(ramp) - 2)
    albedo = ramp[i] * (1 - (f - i))[..., None] + ramp[i + 1] * (f - i)[..., None]
    img = render(np.where(mask, height, -1.0), albedo, wrap=False, bump=bump, ambient=0.32,
                 exposure=1.15, shadow_len=2, alpha=np.where(mask, 255, 0).astype(np.uint8))
    img[~mask] = 0
    for _ in range(spores):
        ys, xs = np.nonzero(mask & (d > 1.2))
        if len(ys) == 0:
            break
        j = rng.integers(len(ys))
        sx, sy = xs[j], ys[j]
        for yy, col in ((sy, "#6a3a22"), (sy - 1, "#8a4e2a"), (sy - 2, "#c08a48")):
            if 0 <= yy < h:
                img[yy, sx] = hex_rgb(col) + (255,)
    return img


def with_shadow(img, alpha=0.35, off=(1, 1)):
    """A see-through contact shadow down-right of a sprite's opaque pixels."""
    h, w = img.shape[:2]
    out = np.zeros((h + off[1], w + off[0], 4), np.uint8)
    solid = img[..., 3] > 200
    sh = np.zeros(out.shape[:2], bool)
    sh[off[1]:, off[0]:] = solid
    out[sh, :3] = hex_rgb(INK)
    out[sh, 3] = int(alpha * 255)
    region = out[:h, :w]
    a = img[..., 3:4] / 255.0
    region[..., :3] = (img[..., :3] * a + region[..., :3] * (1 - a)).astype(np.uint8)
    region[..., 3] = np.maximum(region[..., 3], img[..., 3])
    return out


def blob_mask(w, h, rng, lobes=3, rough=0.3):
    y, x = np.mgrid[0:h, 0:w].astype(float)
    m = np.zeros((h, w), bool)
    wob = norm(ndimage.gaussian_filter(rng.standard_normal((h, w)), 0.8)) * rough
    for k in range(lobes):
        cx = rng.uniform(w * 0.3, w * 0.7) if k else (w - 1) / 2
        cy = rng.uniform(h * 0.3, h * 0.7) if k else (h - 1) / 2
        rx = rng.uniform(0.3, 0.5) * w if k else 0.48 * w
        ry = rng.uniform(0.3, 0.5) * h if k else 0.46 * h
        m |= ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 + wob < 1
    return m


MOSS = ["#2a3812", "#44601a", "#628222", "#82a02c", "#a2ba3c", "#c0cc58", "#dadc84"]


def moss(w, h, seed, spores=0):
    rng = np.random.default_rng(seed)
    m = blob_mask(w, h, rng, lobes=rng.integers(2, 5), rough=0.35)
    return with_shadow(dome_render(m, rng, MOSS, spores=spores), 0.38)


def groove_moss(length, seed, vertical):
    """Moss grown along the groove between the band and the field: a thin
    run, 2-3 texels, with the odd cushion."""
    rng = np.random.default_rng(seed)
    h = 5
    y, x = np.mgrid[0:h, 0:length].astype(float)
    thick = 0.9 + 0.7 * np.abs(norm(ndimage.gaussian_filter(rng.standard_normal(length), 1.5)))[None, :]
    taper = np.clip(np.minimum(x, length - 1 - x) / 2.5, 0.35, 1)
    m = np.abs(y - 2) < thick * taper
    if vertical:
        m = m.T
    return with_shadow(dome_render(m, rng, MOSS, bump=1.6, bumpy=0.25), 0.3)


LICHENS = {
    "orange": ["#5e3016", "#7e421c", "#9c5626", "#b46a34", "#c8824a"],
    "yellow": ["#444c22", "#5e682a", "#7a8438", "#949c4c", "#aeb266"],
    "grey": ["#3c423c", "#525a52", "#6c7468", "#868e80", "#a0a696"],
    "white": ["#4a4e48", "#64665e", "#808076", "#9c9a8c", "#b6b2a0"],
}


def lichen(r, kind, seed):
    """A crust of lichen: an irregular patch grown from a few specks, its
    edge broken up and see-through where it thins out, the middle mottled;
    orange ones with a few fruiting cups."""
    rng = np.random.default_rng(seed)
    n = int(math.ceil(r * 2 + 4))
    y, x = np.mgrid[0:n, 0:n].astype(float)
    c = (n - 1) / 2
    field = np.zeros((n, n))
    for _ in range(rng.integers(2, 5)):
        cx2, cy2 = c + rng.normal(0, r * 0.35), c + rng.normal(0, r * 0.35)
        rr = r * rng.uniform(0.45, 0.8)
        field = np.maximum(field, 1 - np.hypot(x - cx2, y - cy2) / rr)
    rough = norm(ndimage.gaussian_filter(rng.standard_normal((n, n)), 0.7))
    v = field + 0.18 * rough
    solid = v > 0.12
    thin = (v > -0.08) & ~solid & (rng.random((n, n)) < 0.55)
    ramp = np.array([hex_rgb(h) for h in LICHENS[kind]], float)
    mott = norm(ndimage.gaussian_filter(rng.standard_normal((n, n)), 0.5))
    t = np.clip(0.42 + 0.35 * np.clip(field, 0, 1) + 0.16 * mott - 0.08 * ((x - c + y - c) / max(r, 1)), 0, 0.999)
    f = t * (len(ramp) - 1)
    i = np.floor(f).astype(int)
    rgb = ramp[i] * (1 - (f - i))[..., None] + ramp[i + 1] * (f - i)[..., None]
    img = np.zeros((n, n, 4), np.uint8)
    img[..., :3] = np.clip(np.round(rgb), 0, 255)
    img[..., 3] = np.where(solid, 235, np.where(thin, 120, 0))
    if kind == "orange":
        cups = solid & (field > 0.35) & (rng.random((n, n)) < 0.1)
        img[cups, :3] = ramp[4].astype(np.uint8)
    return grade_image(img)


def crack_path(length, seed):
    """Core texels of a crack running +y from (0, 0), with a branch."""
    rng = np.random.default_rng(seed)
    pts = []
    xx = 0.0
    drift = rng.uniform(-0.45, 0.45)
    for yy in range(length):
        pts.append((int(round(xx)), yy))
        xx += drift + rng.normal(0, 0.45)
        drift = np.clip(drift + rng.normal(0, 0.15), -0.7, 0.7)
    if length > 6 and rng.random() < 0.7:
        start = rng.integers(2, length - 3)
        bx_, by_ = pts[start]
        dx = rng.choice([-1, 1]) * rng.uniform(0.6, 1.2)
        fx = float(bx_)
        for k in range(1, rng.integers(3, max(4, length // 2))):
            fx += dx + rng.normal(0, 0.3)
            pts.append((int(round(fx)), by_ + k))
    return list(dict.fromkeys(pts))


def crack_sprite(pts):
    """Rasterises crack texels: dark core, its lit lower-right lip."""
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    x0, y0 = min(xs) - 1, min(ys) - 1
    w, h = max(xs) - x0 + 2, max(ys) - y0 + 2
    img = np.zeros((h, w, 4), np.uint8)
    core = set((x - x0, y - y0) for x, y in pts)
    n = len(pts)
    for k, (x, y) in enumerate(pts):
        px, py = x - x0, y - y0
        a = 0.78 if k < n * 0.6 else 0.55
        img[py, px] = hex_rgb(INK) + (int(a * 255),)
    for (px, py) in core:
        for dx, dy in ((1, 0), (0, 1)):
            qx, qy = px + dx, py + dy
            if (qx, qy) not in core and 0 <= qx < w and 0 <= qy < h and img[qy, qx, 3] == 0:
                img[qy, qx] = hex_rgb(TOP) + (40,)
    return img, (-x0, -y0)


def spall(rx, ry, seed):
    """A shallow flake knocked out of the stone: paler fresh stone, its
    upper-left wall in shade, the lower-right lit."""
    rng = np.random.default_rng(seed)
    w, h = int(rx * 2 + 3), int(ry * 2 + 3)
    m = blob_mask(w, h, rng, lobes=2, rough=0.25)
    img = np.zeros((h, w, 4), np.uint8)
    img[m] = hex_rgb(TOP) + (22,)
    up = m & ~np.roll(m, 1, 0)
    left = m & ~np.roll(m, 1, 1)
    down = m & ~np.roll(m, -1, 0)
    right = m & ~np.roll(m, -1, 1)
    img[up | left] = hex_rgb(INK) + (110,)
    img[(down | right) & ~(up | left)] = hex_rgb(TOP) + (60,)
    return img


def stain(w, h, seed, colour, alpha):
    """A big soft see-through patch (damp, algae, iron, bleach)."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w].astype(float)
    d = ((x - (w - 1) / 2) / (w / 2)) ** 2 + ((y - (h - 1) / 2) / (h / 2)) ** 2
    n = norm(ndimage.gaussian_filter(rng.standard_normal((h, w)), 2.2))
    a = np.clip(1 - d + 0.35 * n, 0, 1) ** 1.2
    a = np.clip(a * (0.75 + 0.25 * norm(ndimage.gaussian_filter(rng.standard_normal((h, w)), 0.8))), 0, 1)
    # Stepped, as pixel art: four levels.
    a = np.round(a * 4) / 4
    img = np.zeros((h, w, 4), np.uint8)
    img[..., :3] = hex_rgb(colour)
    img[..., 3] = np.round(a * alpha * 255).astype(np.uint8)
    return img


# --- On the field: per-panel character, faint enough for text -----------------

def walk(length, angle, rng, wander=0.35, step=0.5):
    """A wandering line `length` texels long heading `angle`: float points,
    centred on (0, 0)."""
    pts = []
    px = py = 0.0
    off = 0.0
    drift = 0.0
    for i in range(int(length / step)):
        drift = np.clip(drift + rng.normal(0, wander * 0.25), -wander, wander)
        off += drift * step
        u = i * step
        pts.append((u * math.cos(angle) - off * math.sin(angle), u * math.sin(angle) + off * math.cos(angle)))
    pts = np.array(pts)
    return pts - pts[len(pts) // 2]


def raster(pts):
    """Float points -> unique integer texels, in order (an 8-connected line)."""
    out = []
    for x, y in pts:
        q = (int(round(x)), int(round(y)))
        if not out or out[-1] != q:
            out.append(q)
    return list(dict.fromkeys(out))


def vein(length, angle, width, seed):
    """A quartz vein: a pale, flush band wandering across the stone, thicker
    and thinner along its run, tapering out at both ends, now and then
    splitting in two. Centre anchor."""
    rng = np.random.default_rng(seed)
    strands = [walk(length, angle, rng, 0.3)]
    if rng.random() < 0.5:
        k = rng.integers(len(strands[0]) // 4, len(strands[0]) // 2)
        side = walk(length * rng.uniform(0.25, 0.45), angle + rng.choice([-1, 1]) * rng.uniform(0.3, 0.6), rng, 0.4)
        strands.append(side - side[0] + strands[0][k])
    allp = np.concatenate(strands)
    x0, y0 = np.floor(allp.min(0)) - 3
    w, h = int(np.ceil(allp[:, 0].max() - x0)) + 4, int(np.ceil(allp[:, 1].max() - y0)) + 4
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    cover = np.zeros((h, w))
    for si, st in enumerate(strands):
        n = len(st)
        thick = width * (0.7 + 0.5 * np.abs(norm(ndimage.gaussian_filter(rng.standard_normal(n), 4))))
        taper = np.clip(np.minimum(np.arange(n), n - 1 - np.arange(n)) / (n * 0.18), 0.2, 1)
        r = thick * taper * (0.7 if si else 1) / 2
        for (px, py), rr in zip(st, r):
            d = np.hypot(xx - (px - x0), yy - (py - y0))
            cover = np.maximum(cover, np.clip(rr + 0.5 - d, 0, 1))
    img = np.zeros((h, w, 4), np.uint8)
    core = cover > 0.6
    edge = (cover > 0.25) & ~core
    grain = rng.random((h, w))
    img[core | edge, :3] = hex_rgb(S[3])
    img[core, 3] = np.where(grain[core] < 0.2, 84, 112)
    img[edge, 3] = 52
    # A thin darker selvage where the vein meets the granite, so it reads as
    # a vein in the stone rather than a smear on it.
    selv = ndimage.binary_dilation(core | edge) & ~(core | edge) & (grain < 0.75)
    img[selv, :3] = hex_rgb(INK)
    img[selv, 3] = 46
    # A glint or two of clear quartz.
    sp = core & (grain > 0.97)
    img[sp, :3] = hex_rgb(S[4])
    img[sp, 3] = 120
    return grade_image(img), (int(round(-x0)), int(round(-y0)))


def fracture(length, angle, seed):
    """A hairline fracture across the stone: a dark thread with a faint lit
    lip, a short branch off it. Centre anchor."""
    rng = np.random.default_rng(seed)
    main = walk(length, angle, rng, 0.45)
    pts = raster(main)
    if rng.random() < 0.7:
        k = rng.integers(len(main) // 5, 4 * len(main) // 5)
        br = walk(length * rng.uniform(0.2, 0.4), angle + rng.choice([-1, 1]) * rng.uniform(0.5, 1.0), rng, 0.5)
        pts += raster(br - br[0] + main[k])
    img, anchor = crack_sprite(list(dict.fromkeys(pts)))
    # Fainter than the cracks in from the edge: it runs under text.
    img[..., 3] = (img[..., 3] * 0.8).astype(np.uint8)
    c = raster([main[len(main) // 2]])[0]
    return img, (anchor[0] + c[0], anchor[1] + c[1])


def streak(w, length, colour, alpha, seed):
    """Rain or runoff streaks down the stone from its top edge: a few
    see-through columns of uneven length, fading as they go. Top anchor."""
    rng = np.random.default_rng(seed)
    img = np.zeros((length, w, 4), np.uint8)
    img[..., :3] = hex_rgb(colour)
    lens = length * np.clip(0.45 + 0.55 * rng.random(w), 0, 1)
    edge = np.ones(w)
    edge[0] = edge[-1] = 0.6
    for xx in range(w):
        wob = 0
        for yy in range(int(lens[xx])):
            a = alpha * edge[xx] * (1 - yy / lens[xx]) ** 0.7
            a = round(a / alpha * 4) / 4 * alpha
            if yy > 3 and rng.random() < 0.08:
                wob = int(np.clip(wob + rng.choice([-1, 1]), -1, 1))
            img[yy, int(np.clip(xx + wob, 0, w - 1)), 3] = max(img[yy, int(np.clip(xx + wob, 0, w - 1)), 3],
                                                                int(a * 255))
    return img, (w // 2, 0)


def enclave(rx, ry, angle, seed):
    """A dark enclave: a rounded lump of darker rock caught in the granite,
    speckled inside, with a darker skin."""
    rng = np.random.default_rng(seed)
    n = int(max(rx, ry) * 2 + 5)
    m = blob_mask(n, n, rng, lobes=2, rough=0.3)
    yy, xx = np.mgrid[0:n, 0:n].astype(float)
    c = (n - 1) / 2
    u = (xx - c) * math.cos(angle) + (yy - c) * math.sin(angle)
    v = -(xx - c) * math.sin(angle) + (yy - c) * math.cos(angle)
    wob = norm(ndimage.gaussian_filter(rng.standard_normal((n, n)), 0.8)) * 0.18
    m = (u / rx) ** 2 + (v / ry) ** 2 + wob < 1
    img = np.zeros((n, n, 4), np.uint8)
    img[m, :3] = hex_rgb(INK)
    speck = rng.random((n, n))
    img[m, 3] = np.where(speck[m] < 0.25, 50, np.where(speck[m] > 0.85, 125, 90))
    skin = m & ~ndimage.binary_erosion(m)
    img[skin, 3] = 115
    # A faint pale halo round it on the lit side.
    halo = ndimage.binary_dilation(m) & ~m & (np.roll(m, -1, 0) | np.roll(m, -1, 1))
    img[halo, :3] = hex_rgb(TOP)
    img[halo, 3] = 18
    ys, xs = np.nonzero(img[..., 3])
    img = img[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    return img


def pit_cluster(w, h, count, seed):
    """Weathering pits: a scatter of little holes, each shaded at its top
    left and lit at its bottom right lip."""
    rng = np.random.default_rng(seed)
    img = np.zeros((h, w, 4), np.uint8)
    for _ in range(count):
        cx, cy = rng.normal((w - 1) / 2, w / 5), rng.normal((h - 1) / 2, h / 5)
        x, y = int(np.clip(round(cx), 1, w - 3)), int(np.clip(round(cy), 1, h - 3))
        big = rng.random() < 0.3
        cells = [(x, y)] + ([(x + 1, y), (x, y + 1), (x + 1, y + 1)] if big else [])
        for (px, py) in cells:
            img[py, px] = hex_rgb(INK) + (150,)
        for (px, py) in cells:
            for dx, dy in ((1, 0), (0, 1), (1, 1)):
                q = (px + dx, py + dy)
                if q not in cells and q[0] < w and q[1] < h and img[q[1], q[0], 3] == 0:
                    img[q[1], q[0]] = hex_rgb(TOP) + (34,)
    return img


def damp_strip(w, h, colour, alpha, seed):
    """Damp wicking up from the ground along a slab's foot: see-through,
    strongest at the bottom, its top edge ragged. Bottom-centre anchor."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    top = h * (0.35 + 0.4 * (0.5 + 0.5 * norm(ndimage.gaussian_filter(rng.standard_normal(w), 3))))
    ends = np.clip(np.minimum(xx, w - 1 - xx) / (w * 0.2), 0, 1)
    t = np.clip((yy - (h - top[None, :])) / top[None, :], 0, 1) * ends
    a = np.round(t ** 1.2 * 4) / 4
    img = np.zeros((h, w, 4), np.uint8)
    img[..., :3] = hex_rgb(colour)
    img[..., 3] = np.round(a * alpha * 255).astype(np.uint8)
    return img, (w // 2, h - 1)


# Iron staining: weathered biotite and pyrite rust out of a granite in
# brown and ochre (the slab buttons wear these too). Ramps dark to light.
RUST = ["#5a3018", "#74401e", "#8c5226", "#a4682e", "#b8803c"]
RUSTS = {
    "rust": RUST,
    "umber": ["#3e2414", "#52301a", "#664024", "#7a5030", "#8c623c"],
    "ochre": ["#5e3e1a", "#785020", "#906428", "#a47a36", "#b48c48"],
}


def rust_patch(w, h, seed, alpha, hue="rust", tide=False):
    """A brown splotch of iron staining: deepest at its heart, thinning to a
    haze at its ragged edge, mottled inside, rusty specks scattered where it
    runs out; `tide`: a darker tide line where an old wet edge dried. `hue`:
    a RUSTS ramp."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w].astype(float)
    v = np.full((h, w), -1.0)
    for k in range(rng.integers(2, 5)):
        cx = rng.uniform(0.3, 0.7) * w if k else (w - 1) / 2
        cy = rng.uniform(0.3, 0.7) * h if k else (h - 1) / 2
        rx, ry = rng.uniform(0.18, 0.4) * w, rng.uniform(0.18, 0.4) * h
        v = np.maximum(v, 1 - ((x - cx) / rx) ** 2 - ((y - cy) / ry) ** 2)
    soft = norm(ndimage.gaussian_filter(rng.standard_normal((h, w)), 1.6))
    mott = norm(ndimage.gaussian_filter(rng.standard_normal((h, w)), 0.9))
    rough = norm(ndimage.gaussian_filter(rng.standard_normal((h, w)), 0.5))
    v = v + 0.3 * soft + 0.1 * rough
    a = np.clip(v, 0, 1)
    haze = np.clip((v + 0.4) / 0.4, 0, 1)
    alpha_map = np.where(v > 0, (0.35 + 0.65 * a ** 0.7) * (0.85 + 0.15 * mott), 0.25 * haze)
    alpha_map = np.round(np.clip(alpha_map, 0, 1) * 6) / 6     # stepped, as pixel art
    ramp = np.array([hex_rgb(c) for c in RUSTS[hue]], float)
    t = np.clip(0.9 - 0.7 * a + 0.18 * mott, 0, 0.999) * (len(ramp) - 1)
    i = np.floor(t).astype(int)
    rgb = ramp[i] * (1 - (t - i))[..., None] + ramp[i + 1] * (t - i)[..., None]
    # Rusty specks scattered where it runs out.
    speck = (v > -0.45) & (v <= 0.0) & (rng.random((h, w)) < 0.1)
    rgb[speck] = ramp[1]
    alpha_map[speck] = 0.8
    if tide:
        band = (v > 0.1) & (v < 0.22)
        rgb[band] = ramp[0]
        alpha_map[band] = np.maximum(alpha_map[band], 0.75)
    img = np.zeros((h, w, 4), np.uint8)
    img[..., :3] = np.clip(np.round(rgb), 0, 255)
    img[..., 3] = np.round(np.clip(alpha_map * alpha, 0, 1) * 255).astype(np.uint8)
    return grade_image(img)


def rust_specks(w, h, count, seed):
    """Rusty grains: a scatter of iron-stained specks, each a dark brown core
    with an ochre halo, a few bleeding a short run downward."""
    rng = np.random.default_rng(seed)
    img = np.zeros((h, w, 4), np.uint8)
    for _ in range(count):
        cx = int(np.clip(round(rng.normal((w - 1) / 2, w / 4)), 1, w - 3))
        cy = int(np.clip(round(rng.normal((h - 1) / 3, h / 5)), 1, h - 4))
        cells = [(cx, cy)] + ([(cx + 1, cy)] if rng.random() < 0.35 else [])
        for (px, py) in cells:
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                qx, qy = px + dx, py + dy
                if 0 <= qx < w and 0 <= qy < h and img[qy, qx, 3] < 70:
                    img[qy, qx] = hex_rgb(RUST[3]) + (70,)
        if rng.random() < 0.3:
            for k in range(1, rng.integers(3, 7)):
                if cy + k < h:
                    img[cy + k, cx] = hex_rgb(RUST[2]) + (int(130 * (1 - k / 7)),)
        for (px, py) in cells:
            img[py, px] = hex_rgb(RUST[0]) + (190,)
    return grade_image(img)


def rust_bleed(w, length, seed):
    """Rust bled from an iron spot: a dark brown spot with an ochre run
    streaming down the stone from it, fading. Anchored at the spot."""
    rng = np.random.default_rng(seed)
    h = length + 2
    img = np.zeros((h, w + 2, 4), np.uint8)
    c = (w + 1) // 2
    cols = [c + k for k in range(-(w // 2), w - w // 2)]
    wob = 0
    for yy in range(1, h):
        if yy > 3 and rng.random() < 0.12:
            wob = int(np.clip(wob + rng.choice([-1, 1]), -1, 1))
        fade = (1 - (yy - 1) / length) ** 0.8
        for k, xx in enumerate(cols):
            edge = 0.55 if len(cols) > 1 and k in (0, len(cols) - 1) else 1.0
            if rng.random() < 0.9:
                img[yy, int(np.clip(xx + wob, 0, w + 1))] = hex_rgb(RUST[2 if edge < 1 else 1]) \
                    + (int(150 * fade * edge),)
    for xx in cols:
        img[0, xx] = hex_rgb(RUST[0]) + (200,)
        img[1, xx] = hex_rgb(RUST[0]) + (170,)
    return grade_image(img), (c, 0)


def striae(length, angle, count, spacing, tones, seed):
    """Striations: `count` fine near-parallel lines `spacing` apart, drawn
    out along a gently wandering run, each fading in and out and broken here
    and there, so they drift a little closer and apart. `tones`: [(colour,
    alpha)] the lines pick from (dark biotite, brown iron, pale quartz). A
    count of lines one texel apart in one tone makes a soft streaky band.
    Centre anchor."""
    rng = np.random.default_rng(seed)
    base = walk(length, angle, rng, 0.12)
    n = len(base)
    nrm = np.array([-math.sin(angle), math.cos(angle)])
    lines = []
    off = 0.0
    for k in range(count):
        if k:
            off += spacing * rng.uniform(0.7, 1.4)
        m = int(n * rng.uniform(0.5, 1.0))
        s = rng.integers(0, n - m + 1)
        drift = ndimage.gaussian_filter(rng.standard_normal(m), 12) * 6
        pts = base[s:s + m] + nrm[None] * (off + drift)[:, None]
        along = np.arange(m)
        fade = np.clip(np.minimum(along, m - 1 - along) / (m * 0.2), 0, 1)
        broken = ndimage.gaussian_filter(rng.standard_normal(m), 3)
        broken = broken / (broken.std() + 1e-9)
        # Some lines a little wider, a softer texel alongside.
        lines.append((pts, fade * (broken > -1.1), tones[rng.integers(len(tones))], rng.random() < 0.35))
    allp = np.concatenate([p for p, _, _, _ in lines])
    x0, y0 = np.floor(allp.min(0)) - 1
    w = int(np.ceil(allp[:, 0].max() - x0)) + 2
    h = int(np.ceil(allp[:, 1].max() - y0)) + 2
    img = np.zeros((h, w, 4), np.uint8)
    for pts, a, (colour, alpha), wide in lines:
        rgb = hex_rgb(colour)
        for (px, py), aa in zip(pts, a):
            if aa <= 0:
                continue
            v = int(round(np.ceil(aa * 3) / 3 * alpha * 255))
            for side, f in ((0, 1.0), (1, 0.5)) if wide else ((0, 1.0),):
                qx, qy = int(round(px - x0 + nrm[0] * side)), int(round(py - y0 + nrm[1] * side))
                if int(v * f) > img[qy, qx, 3]:
                    img[qy, qx] = rgb + (int(v * f),)
    c = np.round(base[n // 2] - np.array([x0, y0]) + nrm * off / 2).astype(int)
    return img, (int(c[0]), int(c[1]))


def leaf(seed, ramp, length=6, width=3, angle=None):
    rng = np.random.default_rng(seed)
    n = length + 4
    y, x = np.mgrid[0:n, 0:n].astype(float)
    c = (n - 1) / 2
    ang = rng.uniform(0, math.pi) if angle is None else angle
    u = (x - c) * math.cos(ang) + (y - c) * math.sin(ang)
    v = -(x - c) * math.sin(ang) + (y - c) * math.cos(ang)
    m = (u / (length / 2)) ** 2 + (v / (width / 2)) ** 2 * (1 + 0.6 * (u / (length / 2))) < 1
    rgb = np.zeros((n, n, 3))
    lit = np.clip(0.55 - 0.25 * v / max(width, 1) - 0.1 * u / length + 0.1 * rng.standard_normal((n, n)), 0, 0.99)
    rampa = np.array([hex_rgb(h) for h in ramp], float)
    f = lit * (len(rampa) - 1)
    i = np.floor(f).astype(int)
    rgb = rampa[i] * (1 - (f - i))[..., None] + rampa[i + 1] * (f - i)[..., None]
    mid = m & (np.abs(v) < 0.5)
    rgb[mid] *= 0.82
    img = np.zeros((n, n, 4), np.uint8)
    img[..., :3] = np.clip(rgb, 0, 255)
    img[..., 3] = np.where(m, 255, 0)
    return with_shadow(grade_image(img), 0.4)


def small_thing(name):
    """Little pixel sprites: petals, a twig, pebbles, a ladybird, a snail."""
    if name == "petal_w":
        px = [(0, 0, S[4]), (1, 0, S[3]), (0, 1, S[3])]
    elif name == "petal_p":
        px = [(0, 0, "#e6a6b4"), (1, 0, "#c87a8e"), (1, 1, "#b06478")]
    elif name == "twig":
        px = [(i, (i * 2) // 5, BK[1] if i % 3 else "#9a7450") for i in range(8)]
        px += [(i, (i * 2) // 5 + 1, BK[0]) for i in range(0, 8, 2)] + [(5, 0, BK[1]), (6, -1, "#9a7450")]
    elif name == "pebbles":
        px = [(0, 0, S[3]), (1, 0, S[2]), (0, 1, S[2]), (1, 1, S[1]), (3, 1, "#c9a46c"), (4, 1, "#a87e50"),
              (3, 2, "#a87e50"), (2, 3, S[2]), (2, 2, S[3])]
    elif name == "ladybird":
        px = [(1, 0, INK), (2, 0, INK), (0, 1, RO[1]), (1, 1, "#e86a5a"), (2, 1, RO[1]), (3, 1, RO[0]),
              (0, 2, RO[1]), (1, 2, INK), (2, 2, RO[1]), (3, 2, INK), (1, 3, RO[0]), (2, 3, RO[0])]
    elif name == "snail":
        px = [(1, 0, E[3]), (2, 0, E[2]), (0, 1, E[3]), (1, 1, E[1]), (2, 1, E[4]), (3, 1, E[2]),
              (0, 2, E[2]), (1, 2, E[3]), (2, 2, E[1]), (3, 2, E[1]), (1, 3, E[1]), (2, 3, E[0]),
              (4, 3, "#8e8676"), (5, 3, "#a89e8a"), (6, 2, "#8e8676"), (0, 3, "#6e6658"), (3, 3, "#7e7666")]
    else:
        raise ValueError(name)
    xs = [p[0] for p in px]
    ys = [p[1] for p in px]
    x0, y0 = min(xs), min(ys)
    img = np.zeros((max(ys) - y0 + 1, max(xs) - x0 + 1, 4), np.uint8)
    for x, y, col in px:
        img[y - y0, x - x0] = (hex_rgb(col) if isinstance(col, str) else col) + (255,)
    return with_shadow(grade_image(img), 0.45)


# --- ground ------------------------------------------------------------------

class Canvas(dh.Canvas):
    def finish(self, **kw):
        rng = np.random.default_rng(self.w * 31 + self.h)
        solid = self.a[..., 3] == 255
        jitter = 1 + 0.07 * rng.standard_normal(solid.shape)
        rgb = self.a[..., :3].astype(float)
        rgb[solid] *= jitter[solid][:, None]
        self.a[..., :3] = np.clip(np.round(rgb), 0, 255).astype(np.uint8)
        return grade_image(self.a, **kw)


GREEN = [SHADOW, G[0], G[1], G[1], G[2], G[3]]


def tuft(seed, w, h, count, tall, flowers=0, seeds=0, bend=2.5):
    """A clump of meadow grass rooted along the canvas's bottom (anchor at
    the bottom centre, on the roots' line)."""
    rng = np.random.default_rng(seed)
    c = Canvas(w, h)
    cy = h - 3
    dh.clump(c, (w - 1) / 2, cy, w / 2 - 1, 1.2, count, GREEN, rng, tall=tall, bend=bend)
    kinds = [dh.buttercup, dh.daisy, dh.clover_head, dh.buttercup, dh.dandelion]
    for k in range(flowers):
        x = int(round(rng.uniform(2, w - 3)))
        hh = int(rng.integers(tall[0] + 1, tall[1] + 2))
        dh.stem(c, x, cy, cy - hh, rng.uniform(-1, 1))
        kinds[int(rng.integers(len(kinds)))](c, x, cy - hh)
    for k in range(seeds):
        x = rng.uniform(2, w - 3)
        hh = rng.uniform(tall[1], tall[1] + 4)
        b = rng.uniform(-1.5, 1.5)
        dh.blade(c, x, cy, hh, b, [G[1], G[2], G[3], Y[0]], rng)
        tx, ty = int(round(x + b)), int(round(cy - hh))
        for dx, dy, col in [(0, 0, Y[0]), (0, -1, E[3]), (1, -1, Y[0]), (0, -2, E[4])]:
            c.px(tx + dx, ty + dy, col)
    return c.finish(**dh.FLOWER_GRADE) if flowers else c.finish(), ((w - 1) // 2, cy)


def soil(w, h, seed):
    """Bare soil worn round the slab's foot, a pebble or two in it."""
    rng = np.random.default_rng(seed)
    m = blob_mask(w, h, rng, lobes=3, rough=0.45)
    yy, xx = np.mgrid[0:h, 0:w]
    lumps = norm(ndimage.gaussian_filter(rng.standard_normal((h, w)), 0.6))
    height = 0.25 * lumps
    ramp = np.array([lin(c) for c in (E[0], E[1], E[2])])
    t = np.clip(0.5 + 0.3 * norm(ndimage.gaussian_filter(rng.standard_normal((h, w)), 1.2)), 0, 0.99) * 2
    i = np.floor(t).astype(int)
    albedo = ramp[i] * (1 - (t - i))[..., None] + ramp[i + 1] * (t - i)[..., None]
    for _ in range(rng.integers(1, 4)):
        ys, xs = np.nonzero(m)
        j = rng.integers(len(ys))
        g = np.exp(-((xx - xs[j]) ** 2 + (yy - ys[j]) ** 2) / 1.2)
        height += 0.9 * g
        albedo = albedo * (1 - g)[..., None] + lin(S[2])[None, None] * g[..., None]
    img = render(np.where(m, height, -1.0), albedo, wrap=False, bump=2.0, ambient=0.35, exposure=1.05,
                 shadow_len=2, alpha=np.where(m, 255, 0).astype(np.uint8))
    # Ragged, see-through rim so it blends into the turf.
    d = ndimage.distance_transform_edt(np.pad(m, 1))[1:-1, 1:-1]
    edge = m & (d <= 1.0)
    img[edge, 3] = np.where(rng.random(edge.sum()) < 0.5, 150, 0)
    img[~m] = 0
    return img


def rosette_sprite(seed, size):
    rng = np.random.default_rng(seed)
    n = size * 2 + 5
    c = Canvas(n, n)
    dh.rosette(c, n // 2, n // 2, rng, size)
    return c.finish(), (n // 2, n // 2)


def clover(seed):
    rng = np.random.default_rng(seed)
    c = Canvas(11, 8)
    for _ in range(rng.integers(3, 6)):
        x, y = rng.uniform(2, 8), rng.uniform(2, 6)
        for dx, dy, col in [(0, -1, G[3]), (-1, 0, G[2]), (1, 0, G[2]), (0, 0, G[1]), (-1, -1, G[3]),
                            (1, -1, G[4])]:
            c.px(x + dx, y + dy, col)
        c.shade(x + 1, y + 1, 0.3)
    return c.finish(), (5, 4)


# =============================================================================
# Contact shadow

def contact_shadow():
    """A soft dark ring round a rect: a nine-patch with SHADOW_CORNER-texel
    corners and a 2-texel middle. The style stretches it round the body."""
    S_ = SHADOW_CORNER
    n = 2 * S_ + 2
    y, x = np.mgrid[0:n, 0:n].astype(float)
    # Distance outside an inner rect (the body edge sits SPREAD in from the
    # piece's outer edge).
    spread = 5
    ix0, ix1 = spread, n - 1 - spread
    dx = np.maximum(np.maximum(ix0 - x, x - ix1), 0)
    dy = np.maximum(np.maximum(ix0 - y, y - ix1), 0)
    d = np.hypot(dx, dy)
    a = np.clip(1 - d / spread, 0, 1) ** 1.6 * 0.55
    a = np.round(a * 8) / 8
    img = np.zeros((n, n, 4), np.uint8)
    img[..., :3] = hex_rgb(INK)
    img[..., 3] = np.round(a * 255).astype(np.uint8)
    return img, spread


# =============================================================================
# Atlas

def pack(items, width):
    """Shelf-packs [(key, img)] (img texel arrays); 1-texel gutters.
    Returns atlas, {key: (x, y, w, h)}."""
    order = sorted(items, key=lambda kv: -kv[1].shape[0])
    x = y = 1
    shelf = 0
    places = {}
    for key, img in order:
        h, w = img.shape[:2]
        if x + w + 1 > width:
            x = 1
            y += shelf + 1
            shelf = 0
        places[key] = (x, y, w, h)
        x += w + 1
        shelf = max(shelf, h)
    atlas = np.zeros((y + shelf + 1, width, 4), np.uint8)
    for key, img in items:
        px, py, w, h = places[key]
        atlas[py:py + h, px:px + w] = img
    return atlas, places


def gd_rect(r):
    return "Rect2i(%d, %d, %d, %d)" % r


def main():
    items = []
    meta = {}
    for kname, k in KITS.items():
        corners = {c: [] for c in ("tl", "tr", "bl", "br")}
        sides = {s: [] for s in ("top", "bottom", "left", "right")}
        for m in range(k["masters"]):
            pieces, rims, _ = master(k, m)
            for c in corners:
                key = "%s_%s_%d" % (kname, c, m)
                items.append((key, pieces["corners"][c]))
                items.append((key + "_rim", rims["corners"][c]))
                corners[c].append(key)
            for s in sides:
                for i, img in enumerate(pieces["sides"][s]):
                    key = "%s_%s_%d_%d" % (kname, s, m, i)
                    items.append((key, img))
                    items.append((key + "_rim", rims["sides"][s][i]))
                    sides[s].append(key)
        meta[kname] = (corners, sides)

    for kind in FIELD_KINDS:
        items.append(("field_" + kind, field_tile(kind)))

    decals = {}  # group -> [(key, anchor)]

    def add(group, key, img, anchor=None):
        if anchor is None:
            anchor = (img.shape[1] // 2, img.shape[0] // 2)
        items.append((key, img))
        decals.setdefault(group, []).append((key, anchor))

    for i, (w, h) in enumerate([(5, 4), (6, 4), (6, 5), (7, 5)]):
        add("moss_s", "moss_s%d" % i, moss(w, h, 500 + i))
    for i, (w, h) in enumerate([(9, 6), (11, 7), (12, 6), (9, 8)]):
        add("moss_m", "moss_m%d" % i, moss(w, h, 510 + i, spores=i % 2 * 2))
    for i, (w, h) in enumerate([(16, 10), (19, 12), (14, 13), (21, 11)]):
        add("moss_l", "moss_l%d" % i, moss(w, h, 520 + i, spores=3))
    for i, n in enumerate([8, 12, 16, 10]):
        add("groove_h", "groove_h%d" % i, groove_moss(n, 530 + i, False))
        add("groove_v", "groove_v%d" % i, groove_moss(n, 540 + i, True))
    for kind in LICHENS:
        for i, r in enumerate([1.2, 1.7, 2.3, 3.0]):
            add("lichen_" + kind, "lichen_%s%d" % (kind, i), lichen(r, kind, 600 + i * 7 + len(kind)))
    for i, length in enumerate([5, 7, 9, 12, 15]):
        pts = crack_path(length, 700 + i)
        for side, f in (("top", lambda p: p), ("bottom", lambda p: (p[0], -p[1])),
                        ("left", lambda p: (p[1], p[0])), ("right", lambda p: (-p[1], p[0]))):
            img, anchor = crack_sprite([f(p) for p in pts])
            add("crack_" + side, "crack_%s%d" % (side, i), img, anchor)
    for i, (rx, ry) in enumerate([(1.5, 1), (2, 1.5), (3, 2), (2.5, 2.5)]):
        add("spall", "spall%d" % i, spall(rx, ry, 750 + i))
    for i, (w, h, col, a) in enumerate([(26, 18, INK, 0.32), (38, 24, INK, 0.28), (30, 30, SG[0], 0.42),
                                         (44, 26, SG[0], 0.34), (22, 16, E[0], 0.34), (34, 20, TOP, 0.09),
                                         (20, 28, INK, 0.3), (48, 32, SG[0], 0.3), (40, 22, TOP, 0.07)]):
        add("stain", "stain%d" % i, stain(w, h, 760 + i, col, a))
    # Field character (scripts/ui/stone_panel_style.gd _field).
    for i, (w, h, col, a) in enumerate([(64, 40, INK, 0.26), (84, 50, INK, 0.2), (60, 56, SG[0], 0.28),
                                         (76, 44, TOP, 0.08), (56, 38, "#5a3a24", 0.24), (96, 52, SG[0], 0.2),
                                         (70, 46, TOP, 0.07), (110, 60, INK, 0.18)]):
        add("cloud", "cloud%d" % i, stain(w, h, 1000 + i, col, a))
    for i, (length, ang, width) in enumerate([(70, 0.25, 1.6), (90, -0.15, 2.2), (60, 0.9, 1.3), (80, -0.6, 1.8),
                                               (55, 1.35, 1.4), (100, 0.05, 1.2), (65, -1.1, 2.4),
                                               (140, 0.18, 3.4)]):
        img, anchor = vein(length, ang, width, 1020 + i)
        add("vein", "vein%d" % i, img, anchor)
    for i, (length, ang) in enumerate([(40, 0.3), (60, -0.2), (35, 1.2), (55, 0.8), (70, 0.05), (45, -0.9),
                                        (30, 1.5), (50, -0.45)]):
        img, anchor = fracture(length, ang, 1040 + i)
        add("fracture", "fracture%d" % i, img, anchor)
    for i, (rx, ry, ang) in enumerate([(3, 2, 0.3), (4.5, 2.5, -0.4), (6, 3.5, 0.1), (8, 4, 0.6), (3.5, 3.5, 0),
                                        (5, 2, 1.2)]):
        add("enclave", "enclave%d" % i, enclave(rx, ry, ang, 1060 + i))
    for i, (w, h, n) in enumerate([(10, 8, 5), (16, 10, 9), (22, 14, 14), (12, 12, 7)]):
        add("pits", "pits%d" % i, pit_cluster(w, h, n, 1080 + i))
    for i, (w, length, col, a) in enumerate([(3, 18, INK, 0.3), (5, 28, INK, 0.26), (4, 40, INK, 0.22),
                                              (3, 24, SG[0], 0.34), (6, 34, SG[0], 0.28), (3, 22, "#5a3a24", 0.3),
                                              (2, 14, INK, 0.32)]):
        img, anchor = streak(w, length, col, a, 1100 + i)
        add("streak", "streak%d" % i, img, anchor)
    for i, (w, h, col, a) in enumerate([(70, 16, SG[0], 0.3), (90, 20, INK, 0.26), (56, 14, SG[0], 0.34),
                                         (80, 12, INK, 0.3)]):
        img, anchor = damp_strip(w, h, col, a, 1120 + i)
        add("damp", "damp%d" % i, img, anchor)
    # Brown: iron staining, on the field and the slab buttons.
    for i, (w, h, a, hue, tide) in enumerate([
            (12, 9, 0.65, "rust", False), (16, 11, 0.68, "umber", False), (20, 13, 0.6, "rust", True),
            (26, 15, 0.6, "ochre", False), (32, 18, 0.6, "umber", True), (22, 20, 0.6, "rust", False),
            (40, 22, 0.54, "ochre", False), (48, 26, 0.52, "rust", True), (60, 32, 0.52, "umber", False),
            (76, 40, 0.48, "rust", True), (30, 12, 0.6, "ochre", False), (52, 20, 0.54, "umber", False)]):
        add("rust", "rust%d" % i, rust_patch(w, h, 1140 + i, a, hue, tide))
    for i, (w, h, n) in enumerate([(8, 6, 4), (12, 8, 7), (16, 10, 10), (22, 12, 14), (10, 10, 6)]):
        add("rust_specks", "rust_specks%d" % i, rust_specks(w, h, n, 1160 + i))
    for i, (w, length) in enumerate([(1, 6), (2, 9), (1, 12), (2, 15), (3, 11)]):
        img, anchor = rust_bleed(w, length, 1170 + i)
        add("rust_bleed", "rust_bleed%d" % i, img, anchor)
    # Striations: sets of fine lines (dark, brown, pale) and soft streaky bands.
    dark, brown, ochre, pale = (INK, 0.42), ("#6e4424", 0.52), (RUST[3], 0.4), (S[3], 0.2)
    for i, (length, ang, count, spacing, tones) in enumerate([
            (60, 0.12, 4, 2.0, [dark, brown]), (90, -0.08, 5, 2.5, [dark, dark, pale]),
            (120, 0.2, 6, 3.0, [brown, dark, ochre]), (70, -0.25, 3, 1.6, [brown, brown, dark]),
            (140, 0.04, 7, 2.2, [dark, brown, pale]), (50, 0.3, 4, 1.8, [dark, ochre]),
            (100, -0.15, 5, 3.5, [pale, dark]), (80, 0.9, 4, 2.0, [dark, brown]),
            (65, -1.2, 3, 2.4, [brown, dark]), (110, 0.6, 6, 2.6, [dark, dark, brown]),
            (120, 0.1, 5, 1.0, [("#6e4424", 0.28)]), (90, -0.2, 4, 1.0, [(INK, 0.28)]),
            (150, 0.16, 6, 1.0, [("#7a4c28", 0.24)]), (70, 0.4, 3, 1.0, [(RUST[2], 0.3)])]):
        img, anchor = striae(length, ang, count, spacing, tones, 1180 + i)
        add("stria", "stria%d" % i, img, anchor)

    leaves = [(G[1], G[2], G[3], G[4]), (Y[0], Y[1], Y[2], "#f8eaa0"), (E[0], E[1], E[2], E[3]),
              ("#7a3a18", "#a8521e", "#c8682a", "#dc8a40")]
    for i, ramp in enumerate(leaves):
        add("leaf", "leaf%d" % i, leaf(800 + i, ramp, length=5 + i % 2, width=3))
    for name in ("petal_w", "petal_p", "twig", "pebbles"):
        add("bits", name, small_thing(name))
    add("critter", "ladybird", small_thing("ladybird"))
    add("critter", "snail", small_thing("snail"))

    # Ground (grounded panels only).
    specs = [("tuft_xs", 7, 7, 7, (1, 4), 0, 0), ("tuft_xs", 9, 7, 9, (1, 4), 0, 0), ("tuft_xs", 6, 6, 5, (1, 3), 0, 0),
             ("tuft_s", 9, 9, 12, (2, 6), 0, 0), ("tuft_s", 8, 9, 10, (2, 6), 0, 0), ("tuft_s", 11, 9, 14, (2, 6), 0, 0),
             ("tuft_s", 10, 10, 12, (2, 7), 1, 0),
             ("tuft_m", 13, 13, 22, (3, 10), 0, 0), ("tuft_m", 15, 13, 26, (3, 10), 0, 0),
             ("tuft_m", 12, 14, 20, (3, 11), 1, 0), ("tuft_m", 16, 13, 26, (3, 10), 0, 1),
             ("tuft_l", 19, 19, 36, (4, 14), 0, 2), ("tuft_l", 18, 18, 32, (4, 13), 2, 1),
             ("tuft_l", 21, 18, 40, (4, 13), 0, 1),
             ("fringe", 22, 8, 34, (2, 5), 0, 0), ("fringe", 26, 8, 40, (2, 5), 0, 0),
             ("fringe", 18, 7, 26, (1, 4), 0, 0), ("fringe", 30, 9, 48, (2, 6), 0, 0)]
    for i, (group, w, h, count, tall, flowers, seeds) in enumerate(specs):
        img, anchor = tuft(900 + i, w, h, count, tall, flowers, seeds)
        add(group, "%s%d" % (group, i), img, anchor)
    for i, (w, h) in enumerate([(12, 6), (16, 7), (20, 8), (26, 9), (10, 5)]):
        add("soil", "soil%d" % i, soil(w, h, 950 + i))
    for i, size in enumerate([3, 4, 5]):
        img, anchor = rosette_sprite(970 + i, size)
        add("rosette", "rosette%d" % i, img, anchor)
    for i in range(3):
        img, anchor = clover(980 + i)
        add("clover", "clover%d" % i, img, anchor)

    atlas, places = pack(items, 512)
    os.makedirs(OUT, exist_ok=True)
    pixr.save(atlas, os.path.join(OUT, "stone-kit-1x.png"))
    big = np.repeat(np.repeat(atlas, UI, 0), UI, 1)
    pixr.save(big, os.path.join(OUT, "stone-kit.png"))
    shadow, spread = contact_shadow()
    pixr.save(np.repeat(np.repeat(shadow, UI, 0), UI, 1), os.path.join(OUT, "stone-shadow.png"))

    # --- the GDScript data file ---
    L = ['extends RefCounted',
         '## Generated by pixel-art/meadow/stone_kit_hd.py: where each piece of the',
         '## stone tablet kit (assets/ui/panel/stone-kit.png, x5) sits, in texels.',
         '## Don\'t edit by hand; rerun the script with --install.',
         '',
         'const ATLAS_SCALE := %d' % UI,
         '## The field tiles, one per kind of granite (%s).' % ", ".join(FIELD_KINDS),
         'const FIELDS := [%s]' % ", ".join(gd_rect(places["field_" + k_]) for k_ in FIELD_KINDS),
         'const FIELD_SIZE := %d' % FIELD,
         'const SHADOW_CORNER := %d' % SHADOW_CORNER,
         'const SHADOW_SPREAD := %d' % spread,
         '']
    for kname, k in KITS.items():
        corners, sides = meta[kname]
        L.append('const %s := {' % kname.upper())
        for n in ("border", "corner", "edge", "thick", "margin"):
            L.append('\t"%s": %d,' % (n, k[n]))
        L.append('\t"depth": %d,' % (k["border"] + 4))
        for c, keys in corners.items():
            L.append('\t"%s": [%s],' % (c, ", ".join(gd_rect(places[q]) for q in keys)))
            L.append('\t"%s_rim": [%s],' % (c, ", ".join(gd_rect(places[q + "_rim"]) for q in keys)))
        for s, keys in sides.items():
            L.append('\t"%s": [%s],' % (s, ", ".join(gd_rect(places[q]) for q in keys)))
            L.append('\t"%s_rim": [%s],' % (s, ", ".join(gd_rect(places[q + "_rim"]) for q in keys)))
        L.append('}')
        L.append('')
    L.append('## Decal groups: [[region, anchor], ...]; the anchor is the texel that')
    L.append('## goes on the spot (a tuft\'s roots, a crack\'s start, a moss clump\'s middle).')
    L.append('const DECALS := {')
    for group, entries in decals.items():
        L.append('\t"%s": [%s],' % (group, ", ".join("[%s, Vector2i(%d, %d)]" % (gd_rect(places[k_]), a[0], a[1])
                                                   for k_, a in entries)))
    L.append('}')
    gd = "\n".join(L) + "\n"
    with open(os.path.join(OUT, "stone_kit.gd"), "w") as f:
        f.write(gd)

    preview(atlas)
    if "--install" in sys.argv:
        os.makedirs(INSTALL_DIR, exist_ok=True)
        for name in ("stone-kit.png", "stone-shadow.png"):
            shutil.copy(os.path.join(OUT, name), os.path.join(INSTALL_DIR, name))
        shutil.copy(os.path.join(OUT, "stone_kit.gd"), INSTALL_GD)
        print("installed into", INSTALL_DIR, "and", INSTALL_GD)
    print("atlas", atlas.shape[1], "x", atlas.shape[0], "texels;", len(items), "pieces")


def preview(atlas):
    """The atlas over meadow grass at 3x, to eyeball the pieces."""
    grass = np.array(Image.open(os.path.join(ROOT, "assets", "meadow", "environment", "background-1.png"))
                     .convert("RGBA"))
    h, w = atlas.shape[:2]
    canvas = grass[200:200 + h, 300:300 + w].copy().astype(float)
    a = atlas[..., 3:4] / 255.0
    canvas[..., :3] = atlas[..., :3] * a + canvas[..., :3] * (1 - a)
    out = np.repeat(np.repeat(canvas.astype(np.uint8), 3, 0), 3, 1)
    pixr.save(out, os.path.join(OUT, "preview-atlas.png"))


if __name__ == "__main__":
    main()
