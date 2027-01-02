"""Melee weapons are laid out along their own length and turned to point
up-right, as melee_swing.gd wants them. The Live Wire's post is
ray-marched, so it needs scipy and is only redrawn with --3d."""
import math
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mage-flamethrower"))
import build as mage  # noqa: E402
from build import (G_D, G_H, G_L, G_M, G_OUT, G_WOOD, G_WOOD_D, G_WOOD_L, GOLD, GOLD_D,  # noqa: E402
                   M_OUT, RED, RED_D, RED_L, WHITE, blank, from_map, hexc, outline, put)

SS = 5
STEEL = [hexc(h) for h in ("#3c4150", "#5d6474", "#838c9d", "#aab3c2", "#d0d7e0", "#f4f7fb")]
IRON = [hexc(h) for h in ("#1f212b", "#31343f", "#474b59", "#646a7a", "#8b92a3", "#c3c9d4")]
WOOD = [hexc(h) for h in ("#4a2a1a", "#6e3e22", "#94582e", "#b97a40", "#dba262")]
WRAP = [hexc(h) for h in ("#1c1a24", "#2b2833", "#403c49", "#5a5564")]
IVORY = [hexc(h) for h in ("#6c5647", "#a08a70", "#cdb994", "#ece0c2", "#fffaea")]
ROSE = {mage.A_DEEP[:3]: hexc("#7d1c63"), mage.A_MID[:3]: hexc("#cf3a9c"),
        mage.A_CYAN[:3]: hexc("#ff78c8"), mage.A_PALE[:3]: hexc("#ffc6ea"),
        WHITE[:3]: hexc("#fff2fb")}


def pick(ramp, v):
    return ramp[int(np.clip(round(v * (len(ramp) - 1)), 0, len(ramp) - 1))]


def shaped(w, h, sample, cover=0.42, line=M_OUT):
    img = blank(w, h)
    for py in range(h):
        for px in range(w):
            parts = {}
            for i in range(SS * SS):
                got = sample(px + (i % SS + 0.5) / SS, py + (i // SS + 0.5) / SS)
                if got:
                    parts.setdefault((got[2], id(got[0])), []).append(got)
            total = sum(len(p) for p in parts.values())
            if total < SS * SS * cover:
                continue
            best = max(parts, key=lambda k: (len(parts[k]) >= SS * SS * 0.3, k[0], len(parts[k])))
            ramp = parts[best][0][0]
            img.putpixel((px, py), pick(ramp, float(np.mean([p[1] for p in parts[best]]))))
    return outline(img, line) if line else img


def along(size, sample):
    def turned(x, y):
        up = size - y
        return sample((x + up) / math.sqrt(2), (x - up) / math.sqrt(2))
    return shaped(size, size, turned)


def round_shade(v, half):
    k = np.clip(v / half, -1, 1)
    return 0.62 - 0.42 * k - 0.18 * abs(k)


def pickaxe():
    def sample(u, v):
        bend = 27.5 - 0.034 * v * v
        thick = 2.3 * (1 - abs(v) / 14.5) + 0.55
        if abs(v) < 12.5 and abs(u - bend) < thick:
            rel = (u - bend) / thick
            return STEEL, 0.5 + 0.34 * rel - 0.02 * v + (0.2 if rel > 0.55 else 0), 3
        if 24.4 < u < 31.0 and abs(v) < 2.5:
            return IRON, round_shade(v, 2.5) + 0.08, 4
        if 4 < u < 30 and abs(v) < 1.25:
            if u < 11:
                return WRAP, round_shade(v, 1.3) - (0.25 if (u * 0.9) % 2 < 0.8 else 0), 1
            grain = 0.1 * math.sin(u * 1.7) + 0.05 * math.sin(u * 4.1)
            return WOOD, round_shade(v, 1.25) + grain, 1
        return None
    return along(32, sample)


def bonesaw():
    def sample(u, v):
        if 12.5 < u < 33:
            nose = 0 if u < 29 else (u - 29) * 0.8
            tooth = 2.6 + 2.6 * abs(((u - 14) / 3.4) % 1.0 - 0.5) * 2
            if -3.6 + nose < v < tooth:
                if v < -1.7 + nose:
                    return IRON, 0.8 - 0.16 * (v + 3), 3
                if v > 2.3:
                    return STEEL, 1.0, 2
                stain = 0.12 * math.sin(u * 0.9 + v) + 0.06 * math.sin(u * 3.7)
                return STEEL, 0.55 + 0.05 * v + stain, 2
        ring = math.hypot((u - 8.2) / 5.2, (v - 0.4) / 4.3)
        if 0.52 < ring < 1.0 and u < 13.6:
            return IVORY, 0.6 - 0.1 * v - 0.05 * (u - 8), 1
        if 11.4 < u < 14.4 and abs(v) < 2.6:
            return IRON, round_shade(v, 2.6), 4
        return None
    img = along(32, sample)
    put(img, 9, 22, STEEL[5])
    return img


def ball_and_chain():
    centre, r = 42.5, 5.6
    spikes = [math.radians(a) for a in (0, 45, 90, 135, 180, 225, 270, 315)]

    def sample(u, v):
        du, dv = u - centre, v
        d = math.hypot(du, dv)
        if d < r:
            lx, ly = (du + dv) / math.sqrt(2), -(du - dv) / math.sqrt(2)
            nz = math.sqrt(max(0.0, 1 - (d / r) ** 2))
            lam = max(0.0, (-0.55 * lx - 0.62 * ly) / r + 0.56 * nz)
            return IRON, 0.1 + 0.72 * lam + 0.5 * lam ** 14, 5
        for a in spikes:
            along_it = du * math.cos(a) + dv * math.sin(a)
            off = abs(-du * math.sin(a) + dv * math.cos(a))
            if r - 1 < along_it < r + 2.9 and off < 1.25 * (r + 2.9 - along_it) / 3.0:
                return STEEL, 0.85 if a > math.pi else 0.55, 4
        if 15.5 < u < centre - r + 0.8:
            k = (u - 15.5) / 3.55
            i, f = int(k), k % 1.0
            sag = 0.7 * math.sin((u - 15.5) / 21.0 * math.pi)
            vv = v - sag
            if i % 2 == 0:
                e = math.hypot((f - 0.5) / 0.66, vv / 2.1)
                if 0.45 < e < 1.0:
                    return STEEL, 0.55 - 0.16 * vv, 3
            elif abs(vv) < 0.85:
                return STEEL, 0.7 - 0.3 * vv, 2
        if 4 < u < 16 and abs(v) < 1.6:
            if u > 13.6 or u < 5.6:
                return STEEL, round_shade(v, 1.6) + 0.1, 3
            return WRAP, round_shade(v, 1.6) + (0.22 if (u * 0.8) % 2 < 0.7 else 0), 1
        return None
    return along(48, sample)


def crossbow():
    """Side on, but with the bow turned to face us so it reads as one."""
    img = blank(33, 17)
    wood = {"w": G_WOOD, "W": G_WOOD_D, "x": G_WOOD_L, "h": G_H, "l": G_L, "m": G_M, "d": G_D}
    stock = from_map([
        ".................................",
        ".................................",
        ".................................",
        ".................................",
        ".................................",
        ".................................",
        ".xxx.............................",
        ".wwxxxxx....hhlll................",
        ".wwwwwwxxxxlmmmmmxxxxxxxxxxl.....",
        ".wwwwwwwwwwmddddmwwwwwwwwwwm.....",
        ".wwWWWWWWWWdm.d.WWWWWWWWWWWd.....",
        ".WW........d..d..................",
        "...........dmmd..................",
        ".................................",
        ".................................",
        ".................................",
        ".................................",
    ], wood)
    img.alpha_composite(stock)
    for y in range(1, 16):
        t = (y - 8) / 7.0
        x = round(27.6 - 5.2 * t * t)
        put(img, x, y, G_H if y < 5 else G_L if y < 9 else G_M)
        put(img, x + 1, y, G_M if y < 9 else G_D)
        if abs(t) > 0.8:
            put(img, x + 1, y, (0, 0, 0, 0))
    out = outline(img, G_OUT)
    string = hexc("#d8d2bc")
    for k in range(0, 101):
        x = round(13.5 + 8.6 * k / 100)
        for y in (round(6.5 - 5.0 * k / 100), round(8.5 + 6.0 * k / 100)):
            if out.getpixel((x, y))[3] == 0 or out.getpixel((x, y))[:3] == G_OUT[:3]:
                put(out, x, y, string)
    for x in range(13, 31):
        put(out, x, 7, WOOD[4] if x < 27 else STEEL[5] if x < 30 else STEEL[3])
    put(out, 28, 6, STEEL[3])
    put(out, 28, 8, STEEL[2])
    for x in (13, 14, 15):
        put(out, x, 6, RED)
    put(out, 31, 7, G_OUT)
    put(out, 30, 6, G_OUT)
    put(out, 29, 5, G_OUT)
    return out


def napalm_thrower(flamethrower):
    amber = {RED_D[:3]: hexc("#a2560e"), RED[:3]: hexc("#f0961e"), RED_L[:3]: hexc("#ffd05e")}
    src = flamethrower.convert("RGBA")
    img = blank(src.width + 3, src.height + 2)
    for y in range(src.height):
        for x in range(src.width):
            c = src.getpixel((x, y))
            if c[3] == 0 or (c[2] > 200 and c[0] < 120):
                continue
            img.putpixel((x, y + 2), amber.get(c[:3], c))
    tank = [
        "..oooooooo..",
        ".oaAAAAkAao.",
        "oabbbbbkbbbo",
        ".oddddddddo.",
    ]
    key = {"o": G_OUT, "a": amber[RED[:3]], "A": amber[RED_L[:3]], "b": amber[RED[:3]],
           "d": amber[RED_D[:3]], "k": G_D}
    for y, row in enumerate(tank):
        for x, ch in enumerate(row):
            if ch != "." and img.getpixel((4 + x, y))[:3] in (blank(1, 1).getpixel((0, 0))[:3], G_OUT[:3]):
                put(img, 4 + x, y, key[ch])
    fire = [hexc("#fff6c4"), hexc("#ffce48"), hexc("#fa8c22"), hexc("#de401c")]
    mouth = src.height // 2 + 2
    for x, y, i in [(-3, -1, 1), (-3, 0, 0), (-3, 1, 1), (-2, 0, 1), (-2, 1, 2), (-1, 0, 2),
                    (-3, 2, 2), (-3, 3, 3)]:
        put(img, img.width + x, mouth + y, fire[i])
    return img


def throwing_knives():
    grips = np.array([4.0, 6.5])
    fan = [math.radians(a) for a in (-24, 24, 0)]

    def sample(x, y):
        best = None
        for rank, a in enumerate(fan):
            dx, dy = x - grips[0], y - grips[1]
            u = dx * math.cos(a) + dy * math.sin(a)
            v = -dx * math.sin(a) + dy * math.cos(a)
            if -2.6 < u < 3.6 and abs(v) < 0.95:
                best = (WRAP, 0.75 - 0.3 * v, rank * 2)
            elif 3.6 <= u < 4.7 and abs(v) < 1.6:
                best = ([GOLD_D, GOLD], 0.8 - 0.4 * v, rank * 2 + 1)
            elif 4.7 <= u < 13.6 and abs(v) < 1.35 * min(1.0, (13.6 - u) / 3.2):
                best = (STEEL, 0.95 if v < 0 else 0.5, rank * 2 + 1)
        return best
    return shaped(19, 13, sample, line=G_OUT)


def bolt():
    return outline(from_map([
        "................",
        ".rr..........s..",
        ".RwxxxxxxxxxxSW.",
        ".rr..........s..",
        "................",
    ], {"r": RED, "R": RED_L, "w": WOOD[1], "x": WOOD[4], "s": STEEL[2], "S": STEEL[4], "W": WHITE}), G_OUT)


def bolt_stuck():
    return outline(from_map([
        "..........",
        ".rr.......",
        ".Rwxxxxxxx",
        ".rr.......",
        "..........",
    ], {"r": RED, "R": RED_L, "w": WOOD[1], "x": WOOD[4]}), G_OUT)


def knife():
    return outline(from_map([
        ".............",
        "....gsssss...",
        ".hHhGSWWWWWs.",
        "....gssss....",
        ".............",
    ], {"h": WRAP[2], "H": WRAP[3], "g": GOLD_D, "G": GOLD, "s": STEEL[2], "S": STEEL[4], "W": WHITE}), G_OUT)


def knife_stuck():
    return outline(from_map([
        "........",
        "....gsss",
        ".hHhGSWW",
        "....gsss",
        "........",
    ], {"h": WRAP[2], "H": WRAP[3], "g": GOLD_D, "G": GOLD, "s": STEEL[2], "S": STEEL[4], "W": WHITE}), G_OUT)


def standard_pole():
    """battle_standard.gd goes by its foot at (4, 40) and the cloth's start at
    (6, 4)."""
    img = blank(26, 43)
    for y in range(6, 41):
        shade = [WOOD[4], WOOD[2]] if y % 7 else [WOOD[2], WOOD[1]]
        put(img, 4, y, shade[0])
        put(img, 5, y, shade[1])
    for y in (18, 19, 38, 39):
        put(img, 4, y, STEEL[4])
        put(img, 5, y, STEEL[2])
    for x in range(5, 24):
        put(img, x, 3, WOOD[3])
    for x, y, c in [(4, 0, GOLD), (4, 1, hexc("#ffe58a")), (5, 1, GOLD), (3, 2, GOLD), (4, 2, hexc("#fff4c0")),
                    (5, 2, GOLD), (6, 2, GOLD_D), (4, 3, GOLD), (5, 3, GOLD_D), (4, 4, GOLD), (5, 4, GOLD_D),
                    (4, 5, GOLD_D), (5, 5, GOLD_D), (24, 3, GOLD), (24, 2, GOLD_D), (24, 4, GOLD_D)]:
        put(img, x, y, c)
    return outline(img, M_OUT)


CLOTH_W, CLOTH_H = 19, 22


def standard_cloth():
    """Greys, light enough to take the owner's colour. Hung from the spar, so
    its foot swings most."""
    sheet = blank(CLOTH_W * 4, CLOTH_H)
    star = {(8, 6), (9, 6), (8, 7), (9, 7), (7, 8), (8, 8), (9, 8), (10, 8), (4, 9), (5, 9), (6, 9), (7, 9),
            (8, 9), (9, 9), (10, 9), (11, 9), (12, 9), (13, 9), (5, 10), (6, 10), (7, 10), (8, 10), (9, 10),
            (10, 10), (11, 10), (12, 10), (6, 11), (7, 11), (8, 11), (9, 11), (10, 11), (11, 11), (6, 12),
            (7, 12), (8, 12), (9, 12), (10, 12), (11, 12), (5, 13), (6, 13), (7, 13), (10, 13), (11, 13),
            (12, 13), (5, 14), (6, 14), (11, 14), (12, 14)}
    for f in range(4):
        phase = f * math.tau / 4
        for y in range(CLOTH_H):
            sway = 1.6 * (y / CLOTH_H) ** 1.4 * math.sin(phase - y * 0.22)
            for x in range(CLOTH_W):
                sx = x - sway
                cut = 17.5 + 3.4 * abs(sx - 8.5) / 8.5
                if not (0.5 <= sx < 17.2) or y > cut:
                    continue
                fold = math.sin(sx * 0.75 + phase - y * 0.13)
                v = 178 + 30 * fold - 1.2 * y
                edge = sx < 1.5 or sx >= 16.2 or y > cut - 1.2 or y == 0
                if edge:
                    v *= 0.66
                elif (round(sx), y) in star:
                    v = 236 + 16 * fold
                g = int(np.clip(round(v / 13) * 13, 70, 255))
                put(sheet, f * CLOTH_W + x, y, (g, g, g, 255))
        cell = sheet.crop((f * CLOTH_W, 0, (f + 1) * CLOTH_W, CLOTH_H))
        sheet.paste(outline(cell, (38, 36, 44, 255)), (f * CLOTH_W, 0))
    return sheet


def ghillie_leaves():
    rng = np.random.default_rng(12)
    w, h = 34, 40
    greens = [hexc(c) for c in ("#1c2a18", "#2f4420", "#4a662a", "#6b8a36", "#93ad4a", "#c0cf74")]
    straw = [hexc(c) for c in ("#3c3018", "#66522a", "#93793e", "#bfa35c", "#e2cc88")]
    img = np.zeros((h, w, 4), np.uint8)
    leaves = []
    for _ in range(150):
        a = rng.uniform(0, math.tau)
        r = math.sqrt(rng.uniform(0.0, 1.0))
        leaves.append((17 + 11.5 * r * math.cos(a), 20 + 13.0 * r * math.sin(a)))
    leaves.sort(key=lambda p: p[1])
    for x0, y0 in leaves:
        ang = math.atan2(y0 - 12, x0 - 17) + rng.uniform(-0.7, 0.7)
        length, width = rng.uniform(3.4, 6.0), rng.uniform(1.0, 1.7)
        ramp = straw if rng.random() < 0.22 else greens
        base = 0.62 - 0.018 * (y0 - 6) - 0.012 * (x0 - 17) + rng.uniform(-0.14, 0.14)
        for py in range(h):
            for px in range(w):
                dx, dy = px + 0.5 - x0, py + 0.5 - y0
                u = dx * math.cos(ang) + dy * math.sin(ang)
                v = -dx * math.sin(ang) + dy * math.cos(ang)
                k = u / length
                if 0 <= k <= 1 and abs(v) < width * math.sin(math.pi * min(k * 0.85 + 0.12, 1.0)):
                    side = 0.16 if (v < 0) == (math.cos(ang) > 0) else -0.12
                    img[py, px] = pick(ramp, base + side + 0.12 * k)
    for py in range(h):
        for px in range(w):
            if ((px + 0.5 - 17) / 5.2) ** 2 + ((py + 0.5 - 14.5) / 3.6) ** 2 < 1:
                img[py, px] = 0
    return outline(Image.fromarray(img, "RGBA"), hexc("#141c12"))


def flashbang():
    return outline(from_map([
        "............",
        ".....gg.....",
        "....glmpp...",
        "....mlmd.p..",
        "...hlllmdl..",
        "...bBBbbkl..",
        "...hdlmdkl..",
        "...hlldmkl..",
        "...hdlmdk...",
        "...bBBbbk...",
        "...hllmmd...",
        "............",
    ], {"g": GOLD, "p": GOLD, "h": STEEL[5], "l": STEEL[3], "m": STEEL[2], "d": IRON[1], "k": IRON[2],
        "b": hexc("#2f79c8"), "B": hexc("#7cc0f4")}), G_OUT)


def bubble_grenade():
    return outline(from_map([
        "............",
        "....llmm....",
        "...ehWEEd...",
        "..eWEEEEEd..",
        "..WEcccEEd..",
        ".gGcCWCcGGg.",
        ".gGcWCCcGGg.",
        "..EEcccEEd..",
        "..EEEEEEdd..",
        "...EEEEdd...",
        "....mddd....",
        "............",
    ], {"e": hexc("#e9eae6"), "E": hexc("#cbced2"), "W": WHITE, "h": WHITE, "d": hexc("#8d919c"),
        "l": STEEL[4], "m": STEEL[1], "c": hexc("#08702a"), "C": hexc("#2ad458"), "g": hexc("#8e1a22"),
        "G": hexc("#e65446")}), G_OUT)


def daisy_mine():
    return from_map([
        "....oooo....",
        "..oohlmdoo..",
        ".ohlllmmmdo.",
        ".ollDRRDmdo.",
        "ohllDrrDmmdo",
        "olmmmDDmmddo",
        ".ommmmmmddo.",
        ".oddmmmdddo.",
        "..oodddkoo..",
        "....oooo....",
    ], {"o": hexc("#181820"), "h": hexc("#b8b8c2"), "l": hexc("#8c8c9a"), "m": hexc("#6a6a78"),
        "d": hexc("#4a4a58"), "k": hexc("#33333f"), "D": hexc("#2a2a34"), "R": hexc("#ff5a4a"),
        "r": hexc("#a81e1e")})


def puff(size, frames, ramp, seed, spread, lobes):
    rng = np.random.default_rng(seed)
    lobe = [(rng.uniform(0, math.tau), rng.uniform(0.25, 1.0), rng.uniform(0.7, 1.15)) for _ in range(lobes)]
    grain = Image.fromarray((rng.random((size // 3 + 2, size // 3 + 2)) * 255).astype(np.uint8))
    grain = np.asarray(grain.resize((size, size), Image.BICUBIC)).astype(float) / 255
    out = []
    for f in range(frames):
        t = f / (frames - 1.0)
        img = blank(size, size)
        reach = spread * (0.55 + 0.6 * (1 - (1 - t) ** 2))
        fat = spread * (0.5 - 0.12 * t)
        for y in range(size):
            for x in range(size):
                best, shade = -1.0, 0.0
                for a, r, k in lobe:
                    cx = size / 2 + math.cos(a) * r * reach * 0.8
                    cy = size / 2 + math.sin(a) * r * reach * 0.72 - 2.5 * t
                    dx, dy = x + 0.5 - cx, y + 0.5 - cy
                    d = 1 - math.hypot(dx, dy) / (fat * k)
                    if d > best:
                        best, shade = d, 0.55 - 0.3 * (dx + dy * 1.3) / (fat * k)
                hole = 1.25 * t ** 1.5 - 0.12
                if best > 0 and grain[y, x] + best * 0.35 > hole:
                    put(img, x, y, pick(ramp, shade - 0.2 * t + 0.2 * (grain[y, x] - 0.5))[:3] + (230,))
        out.append(img)
    return out


FIRE_W, FIRE_H = 30, 24
FIRE_BASE = 16


def scorch(frames):
    """Small enough to see who's standing in it."""
    rng = np.random.default_rng(21)
    grit = rng.random((FIRE_H, FIRE_W))
    tongues = [(-8, -1, 6), (0, -4, 6), (8, -2, 6), (-4, 3, 7), (4, 2, 8), (0, 5, 5)]
    fire = [hexc(c) for c in ("#fff2b0", "#ffd24a", "#fb9a26", "#e8541c", "#a32a14")]
    out = []
    for f in range(frames):
        img = blank(FIRE_W, FIRE_H)
        for y in range(FIRE_H):
            for x in range(FIRE_W):
                d = math.hypot((x + 0.5 - FIRE_W / 2) / 13.0, (y + 0.5 - FIRE_BASE) / 7.0)
                if d + 0.25 * grit[y, x] > 1.05:
                    continue
                glow = grit[y, x] + 0.25 * math.sin(f * math.pi / 2 + grit[y, x] * 40) - 0.35 * d
                if glow > 0.72:
                    c = (232, 96, 32, 235)
                elif glow > 0.45:
                    c = (142, 44, 22, 215)
                else:
                    c = (38, 24, 24, 175)
                put(img, x, y, c)
        for i, (tx, ty, tall) in enumerate(sorted(tongues, key=lambda t: t[1])):
            beat = math.sin(f * math.pi / 2 + i * 2.1)
            h = tall + round(1.6 * beat)
            lean = 0.9 * math.sin(f * math.pi / 2 + i * 1.3)
            for k in range(h):
                t = k / h
                half = 1.6 * (1 - t) ** 0.7 * (0.75 + 0.5 * math.sin(math.pi * min(t + 0.25, 1)))
                cx = FIRE_W / 2 + tx + lean * t * t * 2
                for x in range(round(cx - half - 0.5), round(cx + half + 0.5)):
                    edge = abs(x + 0.5 - cx) / max(half, 0.4)
                    put(img, x, FIRE_BASE + ty - k, fire[min(4, int(t * 3.2 + edge * 1.3))])
        out.append(img)
    return out


SMOKE = [hexc(c) for c in ("#2c2440", "#473c60", "#6c5f86", "#978aae", "#c3b8d4", "#eee8f6")]
STEAM = [hexc(c) for c in ("#6d93ad", "#93b8cc", "#b9d6e2", "#d9edf3", "#f3fbfd")]


def art(assets, recolour):
    out = {
        "weapons/guns/crossbow.png": crossbow(),
        "weapons/guns/napalm_thrower.png": napalm_thrower(Image.open(assets / "weapons/guns/flamethrower.png")),
        "weapons/guns/throwing_knives.png": throwing_knives(),
        "weapons/guns/echo_staff.png": recolour(Image.open(assets / "weapons/guns/arcane_staff.png"), ROSE),
        "weapons/melee/echo_staff.png": recolour(Image.open(assets / "weapons/melee/staff.png"), ROSE),
        "weapons/melee/pickaxe.png": pickaxe(),
        "weapons/melee/bonesaw.png": bonesaw(),
        "weapons/melee/ball_and_chain.png": ball_and_chain(),
        "weapons/bolt_stuck.png": bolt_stuck(),
        "weapons/knife_stuck.png": knife_stuck(),
        "class_mods/bolt-1.png": bolt(),
        "class_mods/knife-1.png": knife(),
        "weapons/equipment/standard_pole.png": standard_pole(),
        "weapons/equipment/standard_cloth.png": standard_cloth(),
        "weapons/equipment/ghillie_leaves.png": ghillie_leaves(),
        "weapons/equipment/flashbang.png": flashbang(),
        "weapons/equipment/bubble_grenade.png": bubble_grenade(),
        "weapons/equipment/daisy_mine.png": daisy_mine(),
    }
    for k in range(1, 5):
        out["class_mods/echo_orb-%d.png" % k] = recolour(
            Image.open(assets / ("class_mods/arcane_orb-%d.png" % k)), ROSE)
    for k in range(1, 6):
        out["class_mods/echo_pop-%d.png" % k] = recolour(
            Image.open(assets / ("class_mods/arcane_pop-%d.png" % k)), ROSE)
    for i, img in enumerate(puff(44, 6, SMOKE, 4, 14.0, 13)):
        out["class_mods/smoke_puff-%d.png" % (i + 1)] = img
    for i, img in enumerate(puff(18, 5, STEAM, 9, 5.8, 7)):
        out["class_mods/steam-%d.png" % (i + 1)] = img
    for i, img in enumerate(scorch(4)):
        out["class_mods/scorch-%d.png" % (i + 1)] = img
    return out


def wire_post(path):
    """live_wire.gd goes by its foot at (7, 26)."""
    sys.path.insert(0, os.path.join(ROOT, "pixel-art", "junkyard"))
    sys.path.insert(0, os.path.join(ROOT, "pixel-art", "equipment"))
    from equipment_hd import CHROME, COPPER, CRYSTAL, GUNMETAL, STEEL as POST_STEEL, _mats, emissive, glow, render
    from pixr import Scene, Shape, sd_capsule, sd_cyl, sd_torus
    sc = Scene(_mats(
        dark=(GUNMETAL, dict(albedo=0.95, ks=0.45, shin=18)),
        steel=(POST_STEEL, dict(albedo=0.95, ks=0.5, shin=22)),
        copper=(COPPER, dict(albedo=1.0, ks=0.6, shin=22)),
        chrome=(CHROME, dict(albedo=0.9, ks=0.8, shin=30)),
        glass=(CRYSTAL, dict(albedo=1.0, ks=0.9, shin=36))))
    for k in range(3):
        a = math.tau * k / 3 + 0.5
        foot = np.array([4.6 * math.cos(a), 0.5, 4.6 * math.sin(a)])
        sc.add(Shape(lambda p, f=foot: sd_capsule(p, f, (0, 5.0, 0), 0.75), "dark", obj=1 + k))
    sc.add(Shape(lambda p: sd_cyl(p, 1.9, 1.5, 0.4), "steel", at=(0, 5.6, 0), obj=5))
    sc.add(Shape(lambda p: sd_cyl(p, 0.95, 11.5, 0.2), "steel", at=(0, 15.0, 0), obj=6))
    for i, y in enumerate((12.6, 17.0, 21.4)):
        sc.add(Shape(lambda p, r=2.8 - 0.3 * i: sd_cyl(p, r, 0.95, 0.7), "glass", at=(0, y, 0), obj=7 + i))
    sc.add(Shape(lambda p: sd_torus(p, 2.2, 0.85), "copper", at=(0, 26.4, 0), obj=11))
    sc.add(Shape(lambda p: np.linalg.norm(p, axis=-1) - 1.9, "chrome", at=(0, 27.9, 0), obj=12))

    def overlay(img, buf, project):
        light = buf["light"]
        emissive(img, buf, sc, "glass", CRYSTAL, lambda x, y: 0.12 + 0.78 * min(light[y, x], 1.0))
        x, y = project((0, 27.9, 0))
        glow(img, x, y, 4.0, "#8ad8ff", 0.4)

    img, _, project = render(sc, 18, 36, "wire_post", os.path.dirname(path), overlay=overlay, margin=2)
    foot = project((0, 0, 0))
    src = Image.open(os.path.join(os.path.dirname(path), "wire_post.png")).convert("RGBA")
    moved = Image.new("RGBA", (15, 30))
    moved.alpha_composite(src.crop((max(0, round(foot[0]) - 7), max(0, round(foot[1]) - 26), src.width, src.height)),
                          (max(0, 7 - round(foot[0])), max(0, 26 - round(foot[1]))))
    moved.save(path)
    print("wire_post: foot was", foot, "crown", project((0, 27.9, 0)))
