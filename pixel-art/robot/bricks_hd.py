"""The robot act's walls, photo-real.

block-1a..f.png (24x24, mixed per 24px cell on the world grid): the user's
dark grid tile (a black square with a frame and faint specks) as heavy
steel floor grates over a dark service void: a bevelled gunmetal frame
round each tile (so any mix of letters lines up), bars casting shadows into
the dark, cables, pipes and dust glints far below (the user's specks).
No outline; much darker than the floor.
All but one run their bars the same way, so a wall of them reads as one
grating (a mix of directions looked like a patchwork):
  a  bar grate, a pipe below       d  bar grate, cable bundle + a status LED below
  b  bar grate, a pipe the other   e  diamond tread hatch, bolted
     way                           f  bar grate, rusty, oil, one bar bent
  c  bar grate, nothing below but dust

wall-1a..e.png (64x16, the lane walls; tiled along the wall, one pick per
tile, turned 90 degrees for walls running up and down): the user's steel
beams at photo-real detail: a lit top bevel, a brushed gunmetal body with
grime, a shaded lower bevel, a plate seam at each tile's ends, and each
variant's own detail from the user's art (a: small plate and seam, b: plain
with bolts, c: rusty inset hatch, d: slot and bolts, e: vent bracket).

python3 bricks_hd.py -> out/environment/block-1a..f.png, wall-1a..e.png,
                        previews/hd_bricks.png
"""
import os
import numpy as np

import pixr
from palette import RAMPS, INK, hex_rgb
from misc_hd import lin, noise, render, save, brushed, PREV

C, S, RU, O, CY, RD = (RAMPS[k] for k in ("concrete", "steel", "rust", "olive", "cyan", "red"))


def grate(letter, seed):
    rng = np.random.default_rng(seed)
    n = 24
    y, x = np.mgrid[0:n, 0:n].astype(float)
    edge = np.minimum(np.minimum(x, n - 1 - x), np.minimum(y, n - 1 - y))
    frame = edge < 2
    inner = ~frame
    # The void: far below, nearly black; faint structure.
    height = np.where(frame, 1.2, -3.0)
    void = lin(INK) * (0.55 + 0.25 * noise(rng, (n, n), 2.5))[..., None]
    albedo = np.broadcast_to(void, (n, n, 3)).copy()
    # A pipe or conduit crossing far below (dim, a soft highlight).
    if letter in "abf":
        horiz = letter != "b"
        p = rng.integers(6, 17)
        d = np.abs((y if horiz else x) - p)
        pipe = inner & (d <= 1.5)
        albedo[pipe] = lin(S[0]) * (0.55 - 0.15 * d[pipe])[..., None]
    # Dust glints down there (the user's specks).
    specks = inner & (rng.random((n, n)) < 0.03)
    albedo[specks] = lin(S[1]) * (0.5 + 0.4 * rng.random((specks.sum(), 1)))
    if letter == "d":
        # A cable bundle snaking below, and a status LED.
        t = np.linspace(0, 1, 60)
        cx = 4 + 16 * t
        cy = 12 + 4 * np.sin(t * 5 + rng.random())
        for k, col in enumerate(["#1c1c22", RD[0], "#6a5a1c", "#1c1c22"]):
            for xx, yy in zip(cx, cy + (k - 1.5) * 1.1):
                xi, yi = int(round(xx)), int(round(yy))
                if inner[yi, xi]:
                    albedo[yi, xi] = lin(col) * 0.7
        lx, ly = 17, 6
        albedo[ly, lx] = lin(CY[2]) * 2.2
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            albedo[ly + dy, lx + dx] = albedo[ly + dy, lx + dx] * 0.4 + lin(CY[1]) * 0.6
    # Bars over the void.
    bars = np.zeros((n, n), bool)
    if letter != "e":
        bars = inner & (np.mod(y - 2, 3) == 0)
    if letter == "f":
        # One bar bent down (lower, darker) and a gap where one's missing.
        gone = inner & (y == 14)
        bars &= ~gone
        bent = inner & (y == 8) & (x > 9) & (x < 16)
        height[bent] = 0.2
    height[bars] = 0.9 + 0.08 * noise(rng, (n, n), (0.4, 3.0))[bars]
    steel = lin(S[1]) * 0.7 * brushed(rng, (n, n), (0.4, 3.0), 0.06)[..., None]
    albedo[bars] = steel[bars]
    # The frame: gunmetal, a dark joint at the very edge, bolts.
    fr = lin(S[0]) * 1.05 * brushed(rng, (n, n), (2.0, 2.0), 0.08)[..., None]
    albedo[frame] = fr[frame]
    joint = edge < 1
    albedo[joint] *= 0.55
    height[joint] = 0.6
    for bx, by in ((1, 1), (22, 1), (1, 22), (22, 22)):
        albedo[by, bx] = lin(S[2]) * 0.75
        height[by, bx] = 1.6
    if letter == "e":
        # A solid hatch: diamond tread plate, a lifting slot, 4 bolts.
        plate = inner
        height[plate] = 0.9
        dia = plate & (np.mod(x + y, 4) == 0) & (np.mod(x - y, 4) == 0)
        dia |= plate & (np.mod(x + y + 2, 4) == 0) & (np.mod(x - y + 2, 4) == 0) & False
        height[dia] += 0.35
        tp = lin(S[0]) * 0.95 * brushed(rng, (n, n), (1.5, 1.5), 0.07)[..., None]
        albedo[plate] = tp[plate]
        albedo[dia] *= 1.25
        slot = plate & (y == 11) & (x >= 9) & (x <= 14)
        albedo[slot] = lin(INK) * 0.6
        height[slot] = 0.3
        for bx, by in ((4, 4), (19, 4), (4, 19), (19, 19)):
            albedo[by, bx] = lin(S[2]) * 0.8
            height[by, bx] = 1.4
        seam = plate & (edge == 2)
        albedo[seam] = lin(INK) * 0.9
        height[seam] = 0.3
    if letter == "f":
        rust = (frame | bars) & (noise(rng, (n, n), 1.2) > 0.6)
        albedo[rust] = albedo[rust] * 0.5 + lin(RU[1]) * 0.45
        oil = frame & (noise(rng, (n, n), 2.0) > 0.9)
        albedo[oil] = albedo[oil] * 0.6 + lin(O[0]) * 0.15
    # Grime on the frame, more at the bottom.
    g = np.clip(noise(rng, (n, n), 1.5) * 0.5 + (y / n - 0.5), 0, 1) * frame
    albedo = albedo * (1 - 0.3 * g[..., None]) + lin(O[0]) * 0.3 * g[..., None]
    shine = np.where(frame | bars, 0.35, 0.0)
    return save(render(height, albedo, wrap=True, shine=shine, exposure=1.0, shadow_len=4, ambient=0.18), "block-1" + letter)


def wall(letter, seed):
    rng = np.random.default_rng(seed)
    h, w = 16, 64
    y, x = np.mgrid[0:h, 0:w].astype(float)
    # Profile across the wall: dark edge, lit top bevel, body, shaded lower
    # bevel, dark edge.
    prof = np.array([0.0, 1.2, 1.9, 2.2, 2.3, 2.3, 2.3, 2.3, 2.3, 2.3, 2.3, 2.3, 2.2, 1.8, 1.1, 0.0])
    height = np.repeat(prof[:, None], w, 1) + 0.06 * noise(rng, (h, w), (1.0, 3.0))
    body = lin(S[1]) * 0.6 + lin(C[1]) * 0.4
    albedo = body * brushed(rng, (h, w), (0.3, 7.0), 0.04)[..., None]
    albedo = np.broadcast_to(albedo, (h, w, 3)).copy()
    # Slow mottling, grime pooling toward the lower edge, drips down the face.
    mott = noise(rng, (h, w), (3.0, 10.0))
    albedo *= (1 + 0.08 * mott)[..., None]
    grime = np.clip((y - 9) / 6, 0, 1) * np.clip(0.6 + 0.5 * noise(rng, (h, w), (1.0, 4.0)), 0, 1)
    albedo = albedo * (1 - 0.35 * grime[..., None]) + lin(O[0]) * 0.35 * grime[..., None]
    albedo[0] = lin(S[0]) * 0.6
    albedo[15] = lin(S[0]) * 0.45
    # Plate seam at the tile's ends (so tiles join plate to plate).
    seam = (x == 0)
    albedo[seam & (y > 0) & (y < 15)] = lin(INK) * 1.2
    height[seam] -= 0.6

    def rect(x0, y0, x1, y1, col, h_add, bevel=True):
        m = (x >= x0) & (x <= x1) & (y >= y0) & (y <= y1)
        albedo[m] = col * brushed(rng, (h, w), (0.3, 3.0), 0.05)[m][..., None] if np.ndim(col) == 1 else col[m]
        height[m] += h_add
        if bevel:
            rim = m & ((x == x0) | (x == x1) | (y == y0) | (y == y1))
            albedo[rim] *= 0.75
        return m

    def bolt(bx, by):
        height[by, bx] += 0.7
        albedo[by, bx] = lin(S[3]) * 0.7

    def vseam(sx, y0, y1):
        m = (x == sx) & (y >= y0) & (y <= y1)
        albedo[m] = lin(INK) * 1.3
        height[m] -= 0.5

    if letter == "a":
        rect(30, 10, 50, 13, lin(RU[0]) * 0.8 + lin(S[0]) * 0.4, 0.5)
        vseam(46, 1, 6)
        height[3, 46:58] -= 0.4
        albedo[3, 46:58] *= 0.7
        bolt(31, 11), bolt(49, 11)
    elif letter == "b":
        vseam(32, 1, 4)
        bolt(6, 4), bolt(6, 11), bolt(58, 4), bolt(58, 11)
    elif letter == "c":
        m = rect(38, 6, 58, 13, lin(RU[0]) * 0.7 + lin(O[1]) * 0.35, -0.5)
        rust = m & (noise(rng, (h, w), 1.0) > 0.4)
        albedo[rust] = albedo[rust] * 0.6 + lin(RU[1]) * 0.35
        bolt(39, 7), bolt(57, 7), bolt(39, 12), bolt(57, 12)
    elif letter == "d":
        slot = (x >= 30) & (x <= 46) & (y == 2)
        albedo[slot] = lin(INK) * 0.9
        height[slot] -= 0.8
        vseam(7, 1, 14)
        bolt(4, 4), bolt(4, 11), bolt(10, 4), bolt(10, 11)
    elif letter == "e":
        vseam(30, 1, 14)
        vseam(33, 1, 14)
        vent = (x >= 31) & (x <= 32) & (y >= 4) & (y <= 11)
        albedo[vent & (np.mod(y, 2) == 0)] = lin(INK) * 1.0
        rect(8, 11, 12, 13, lin(S[2]) * 0.65, 0.4)
        bolt(28, 3), bolt(35, 12)
    # Rust weeping from a bolt or two.
    for by, bx in zip(*np.nonzero((height > 2.6) & (rng.random((h, w)) < 0.5))):
        for k in range(1, int(rng.integers(2, 5))):
            if by + k < 15:
                albedo[by + k, bx] = albedo[by + k, bx] * 0.65 + lin(RU[1]) * 0.3
    shine = 0.3
    return save(render(height, albedo, wrap=True, shine=shine, exposure=1.0, ambient=0.24), "wall-1" + letter)


def main():
    grates = [grate(l, 300 + i) for i, l in enumerate("abcdef")]
    walls = [wall(l, 400 + i) for i, l in enumerate("abcde")]
    # Preview: the grates in a 3x2 block mixed, and the walls in a row, 4x.
    sc = 4
    big = np.zeros((48 * sc + 16 + 16 * sc * 3 + 24, 64 * 3 * sc + 8, 4), np.uint8)
    big[..., :3] = hex_rgb(C[1])
    big[..., 3] = 255
    mix = np.concatenate([np.concatenate(grates[:3], 1), np.concatenate(grates[3:], 1)], 0)
    big[4:4 + 48 * sc, 4:4 + 72 * sc] = np.repeat(np.repeat(mix, sc, 0), sc, 1)
    row = np.concatenate(walls[:3], 1)
    y0 = 48 * sc + 12
    big[y0:y0 + 16 * sc, 4:4 + 192 * sc] = np.repeat(np.repeat(row, sc, 0), sc, 1)
    row = np.concatenate(walls[3:] + [walls[0]], 1)
    y0 += 16 * sc + 6
    big[y0:y0 + 16 * sc, 4:4 + 192 * sc] = np.repeat(np.repeat(row, sc, 0), sc, 1)
    os.makedirs(PREV, exist_ok=True)
    pixr.save(big, os.path.join(PREV, "hd_bricks.png"))
    print("drew block-1a..f, wall-1a..e")


if __name__ == "__main__":
    main()
