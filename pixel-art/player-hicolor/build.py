"""Higher-colour player skins.

Reads the original two-green art (orig/), keeps every silhouette, outline and
pixel position, and reshades each material with a 4-5 step ramp:
  - armour -> the 5-level key ramp that armor_swap.gdshader recolours
  - every other material -> a hue-shifted ramp built from its own colour
Light comes from the top left. Shading = global body form (distance from the
silhouette edge) + local material form + a top-to-bottom falloff, then
quantised to ramp steps. Per-skin overrides at the bottom hand-fix pixels.

python3 build.py            -> out/*.png, previews/
python3 build.py --install  -> also copies out/*.png into assets/player/
"""
import colorsys, os, shutil, sys
import numpy as np
from PIL import Image
from scipy import ndimage

from shaderport import key_color, swap, KEY_G0, KEY_GSTEP
import walk

HERE = os.path.dirname(os.path.abspath(__file__))
ORIG = os.path.join(HERE, "orig")
OUT = os.path.join(HERE, "out")
PREV = os.path.join(HERE, "previews")
ASSETS = os.path.join(HERE, "..", "..", "assets", "player")

BATCH3 = ["chef", "lumberjack", "beekeeper", "diver", "hazmat", "penguin", "owl", "axolotl",
         "traffic_cone", "cardboard_box", "rubber_duck", "snowman", "tin_robot",
          "firefighter", "sensei", "warrior", "mariachi"]
SKINS = ["master_chief", "princess", "chicken", "mario", "pickle", "minion",
         "darth_vader", "harry_potter", "spiderman", "spongebob", "pacman",
         "bluey", "astronaut", "girl",
         "pirate", "bunny", "cat", "hedgehog", "anime_girl", "raccoon",
         "knight", "trooper", "rogue", "adventurer", "army", "biker"] + BATCH3
# Skins that get a drawn walk strip (<name>_walk.png). The rest are based on
# existing franchise characters: the game gives those a code-side bounce
# instead, and picks up a <name>_walk.png if one is dropped in later.
WALK_SKINS = ["chicken", "pickle", "astronaut", "girl", "pirate", "bunny", "cat",
              "hedgehog", "anime_girl", "raccoon",
              "knight", "trooper", "rogue", "adventurer", "army", "biker"] + BATCH3
# Regions smaller than this (px) stay flat instead of being shaded.
MIN_SHADE = {"cat": 16}
# Colours (RGB) that stay flat on a skin: small faces smudge when shaded.
SKIN = (240, 188, 150)
FLAT_TONES = {"pirate": {SKIN, (120, 76, 46)},   # skin, beard
              "rogue": {SKIN}, "adventurer": {SKIN}, "army": {SKIN}, "biker": {SKIN},
              "chef": {(89, 54, 29)}, "lumberjack": {SKIN}, "hazmat": {SKIN}, "diver": {SKIN},
              "beekeeper": {(139, 101, 75)},
              "firefighter": {(112, 72, 50)}, "sensei": {(222, 172, 128)},
              "warrior": {(244, 202, 168)}, "mariachi": {(192, 134, 94)}}
FLAT = {"mario"}
ALL_BASE3 = {"pacman", "harry_potter"}    # only dark green in the art, but it's the main colour
FORM_CAP = {"pacman": 11.0}   # big round body: shade as one sphere          # flat colours on purpose: only rekey the green

OLD_LIGHT_G, OLD_DARK_G = 154, 123
LIGHT = np.array([-1.0, -1.3])        # light direction (x, y): from top-left
LIGHT /= np.linalg.norm(LIGHT)


# ---------------------------------------------------------------- helpers
def is_armor(c):
    r, g, b = c[:3]
    return g - max(r, b) >= 25


def is_outline(c):
    return max(c[:3]) < 40


def lum(c):
    r, g, b = c[:3]
    return 0.3 * r + 0.59 * g + 0.11 * b


def ramp_of(rgb, n_dark=2, n_light=1):
    """Hue-shifted ramp around `rgb` (which sits at index n_dark)."""
    h, s, v = colorsys.rgb_to_hsv(*(c / 255 for c in rgb))
    out = []
    for i in range(-n_dark, n_light + 1):
        if i == 0:
            out.append(tuple(rgb))
            continue
        hh, ss, vv = h, s, v
        if i < 0:
            k = -i
            d = ((0.68 - h + 0.5) % 1.0) - 0.5
            hh = (h + max(-0.03 * k, min(0.03 * k, d))) % 1.0 if s > 0.12 else 0.66
            ss = min(1.0, s + 0.08 * k) if s > 0.12 else s + 0.06 * k
            vv = v * (1 - 0.2 * k) if v > 0.25 else v * (1 - 0.12 * k) + 0.0
        else:
            k = i
            d = ((0.13 - h + 0.5) % 1.0) - 0.5
            hh = (h + max(-0.025 * k, min(0.025 * k, d))) % 1.0 if s > 0.12 else h
            ss = s * (1 - 0.25 * k)
            vv = min(1.0, v + (0.16 if v > 0.25 else 0.12) * k)
            if v > 0.9:
                ss = s * (1 - 0.45 * k)
        r, g, b = colorsys.hsv_to_rgb(hh, ss, vv)
        out.append((round(r * 255), round(g * 255), round(b * 255)))
    return out


def dedupe(img, tol=14):
    """Merge near-identical colours (the originals have noisy near-blacks)."""
    a = np.array(img).astype(int)
    cols, counts = np.unique(a.reshape(-1, 4), axis=0, return_counts=True)
    order = np.argsort(-counts)
    keep = []
    for i in order:
        c = cols[i]
        if c[3] == 0:
            continue
        for k in keep:
            if np.abs(k[:3] - c[:3]).max() <= tol:
                m = (a == c).all(-1)
                a[m] = k
                break
        else:
            keep.append(c)
    return a


def clean_levels(idx, mask, iters=2):
    """Despeckle quantised levels inside `mask`: a pixel none of whose 4
    neighbours share its level takes the most common neighbouring level."""
    H, W = idx.shape
    for _ in range(iters):
        new = idx.copy()
        for y in range(H):
            for x in range(W):
                if not mask[y, x]:
                    continue
                me = idx[y, x]
                four = [(x+1,y),(x-1,y),(x,y+1),(x,y-1)]
                same = sum(1 for (i,j) in four if 0<=i<W and 0<=j<H and mask[j,i] and idx[j,i]==me)
                if same:
                    continue
                cnt = {}
                for j in range(y-1, y+2):
                    for i in range(x-1, x+2):
                        if (i,j)!=(x,y) and 0<=i<W and 0<=j<H and mask[j,i]:
                            cnt[idx[j,i]] = cnt.get(idx[j,i], 0) + (2 if (i==x or j==y) else 1)
                if cnt:
                    new[y, x] = max(cnt, key=cnt.get)
        idx = new
    return idx


def form_light(mask, cap):
    """Lambert-ish light (-1..1) from the 'inflated' shape of `mask`."""
    if not mask.any():
        return np.zeros(mask.shape)
    dist = ndimage.distance_transform_edt(mask)
    h = np.sqrt(np.clip(dist, 0, cap) / cap)          # rounded profile
    h = ndimage.gaussian_filter(h * mask, 1.0)
    gy, gx = np.gradient(h)
    # surface normal (-gx, -gy, z); light also comes a bit from the viewer
    nz = 0.55
    n = np.stack([-gx, -gy, np.full_like(gx, nz)])
    n /= np.linalg.norm(n, axis=0) + 1e-6
    L = np.array([LIGHT[0] * 0.8, LIGHT[1] * 0.8, 0.6])
    L /= np.linalg.norm(L)
    lit = n[0] * L[0] + n[1] * L[1] + n[2] * L[2]
    return (lit - L[2]) * 2.2                          # 0 = facing viewer


# ---------------------------------------------------------------- shading
def shade(name, a):
    H, W = a.shape[:2]
    opaque = a[..., 3] > 0
    body = opaque.copy()
    glob = form_light(body, cap=FORM_CAP.get(name, 5.0))
    rows = np.where(opaque.any(1))[0]
    top, bot = rows.min(), rows.max()
    yfall = ((np.arange(H)[:, None] - top) / max(1, bot - top)) * np.ones((1, W))

    out = a.copy()
    colors = {tuple(c) for c in a[opaque].tolist()}
    for c in colors:
        cmask = (a == np.array(c)).all(-1)
        if is_outline(c):
            continue
        armor = is_armor(c)
        if armor:
            continue  # handled together below (both old greens are one material)
        labels, n = ndimage.label(cmask)
        for i in range(1, n + 1):
            reg = labels == i
            size = reg.sum()
            if size < MIN_SHADE.get(name, 7):  # eyes, buttons, muzzles: keep crisp
                continue
            if tuple(c[:3]) in FLAT_TONES.get(name, ()):
                continue
            loc = form_light(reg, cap=2.0 if size < 40 else 3.0)
            val = 0.55 * glob + 0.45 * loc - 0.35 * (yfall - 0.5)
            rmp = ramp_of(c[:3], 2, 1)       # idx 0,1 shadow, 2 base, 3 light
            idx = np.full((H, W), 2)
            idx[val < -0.18] = 1
            idx[val < -0.62] = 0
            idx[val > 0.42] = 3
            idx = clean_levels(idx, reg)
            for k in range(4):
                out[reg & (idx == k)] = list(rmp[k]) + [255]

    # armour: old light green = base level 3, old dark green = level 2;
    # form light moves each pixel up to one step up or two down.
    amask = np.zeros((H, W), bool)
    base = np.zeros((H, W))
    for c in colors:
        if is_armor(c):
            m = (a == np.array(c)).all(-1)
            amask |= m
            base[m] = 3 if c[1] >= 140 or name in ALL_BASE3 else 2
    if amask.any():
        loc = np.zeros((H, W))
        labels, n = ndimage.label(amask)
        for i in range(1, n + 1):
            reg = labels == i
            loc[reg] = form_light(reg, cap=3.0)[reg]
        val = 0.55 * glob + 0.45 * loc - 0.35 * (yfall - 0.5)
        off = np.zeros((H, W))
        off[val > 0.42] = 1
        off[val < -0.18] = -1
        off[val < -0.62] = -2
        lvl = np.clip(base + off, 0, 4)
        light_m = amask & (base == 3)
        dark_m = amask & (base == 2)
        # despeckle each tone separately so the art's light/dark design stays
        lvl = np.where(light_m, clean_levels(lvl, light_m), lvl)
        lvl = np.where(dark_m, clean_levels(np.minimum(lvl, 2), dark_m), lvl)
        # small dark-green areas are drawn details (logos, seams, folds):
        # one fixed step below the light green so they always read
        dl, dn = ndimage.label(dark_m)
        for i in range(1, dn + 1):
            reg = dl == i
            if reg.sum() < 25 and name not in ALL_BASE3:
                lvl[reg] = 1
        for k in range(5):
            out[amask & (lvl == k)] = key_color(k)
    return out


def rekey_flat(a):
    out = a.copy()
    for c in {tuple(c) for c in a[a[..., 3] > 0].tolist()}:
        if is_armor(c):
            m = (a == np.array(c)).all(-1)
            out[m] = key_color(3 if c[1] >= 140 else 2)
    return out


# ---------------------------------------------------------------- overrides
def px(a, pts, col):
    for x, y in pts:
        a[y, x] = col if len(col) == 4 else list(col) + [255]


def overrides(name, a):
    pass


# ---------------------------------------------------------------- main
TEST_COLORS = [(0.2, 0.45, 1.0), (0.2, 0.8, 0.25), (0.6, 0.3, 0.9), (1.0, 0.85, 0.15),
               (1.0, 0.55, 0.1), (0.2, 0.9, 0.95), (1.0, 0.5, 0.8), (0.7, 1.0, 0.2),
               (0.6, 0.38, 0.2), (0.95, 0.95, 0.95), (0.95, 0.35, 0.3)]


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(PREV, exist_ok=True)
    if not os.path.isdir(ORIG):
        os.makedirs(ORIG)
        for n in SKINS:
            shutil.copy(os.path.join(ASSETS, n + ".png"), os.path.join(ORIG, n + ".png"))
    results = {}
    for n in SKINS:
        img = Image.open(os.path.join(ORIG, n + ".png")).convert("RGBA")
        a = dedupe(img)
        a = rekey_flat(a) if n in FLAT else shade(n, a)
        overrides(n, a)
        if n in WALK_SKINS:
            a, frs, cfg = walk.frames(n, a)
            Image.fromarray(walk.strip(frs).astype(np.uint8), "RGBA").save(
                os.path.join(OUT, n + "_walk.png"))
            print(f"   walk {cfg}")
        im = Image.fromarray(a.astype(np.uint8), "RGBA")
        im.save(os.path.join(OUT, n + ".png"))
        results[n] = (img, im)
        ncol = len({tuple(c) for c in a[a[..., 3] > 0].tolist()})
        print(f"{n:14s} {img.size}  colours {len(img.getcolors(9999))-1:3d} -> {ncol}")

    # previews: row 1 originals (old shader look in Blue), rows below new art in class colours
    S = 6
    cellw = max(i.width for i, _ in results.values()) * S + 8
    cellh = 34 * S
    for chunk_i, chunk in enumerate([SKINS[:7], SKINS[7:]]):
        rows = 2 + len(TEST_COLORS)
        sheet = Image.new("RGBA", (cellw * len(chunk), cellh * rows), (70, 74, 84, 255))
        for ci, n in enumerate(chunk):
            orig, new = results[n]
            imgs = [orig, new] + [swap(new, col) for col in TEST_COLORS]
            for ri, im in enumerate(imgs):
                big = im.resize((im.width * S, im.height * S), Image.NEAREST)
                sheet.alpha_composite(big, (ci * cellw, ri * cellh))
        sheet.save(os.path.join(PREV, f"sheet{chunk_i}.png"))

    if "--install" in sys.argv:
        for n in SKINS:
            shutil.copy(os.path.join(OUT, n + ".png"), os.path.join(ASSETS, n + ".png"))
            if n in WALK_SKINS:
                shutil.copy(os.path.join(OUT, n + "_walk.png"), os.path.join(ASSETS, n + "_walk.png"))
        print("installed into assets/player/")


if __name__ == "__main__":
    main()
