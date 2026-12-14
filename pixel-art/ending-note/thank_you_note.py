"""The note in the Vault (scripts/ui/ending_note.gd): beaten, the Vault blows
apart and a hand-written note flies out of it and ends up filling the screen.

  thank_you_note.png       a page torn out of a ruled notebook (ragged left
                           edge, blue rules, red margin), folded in four
                           (creases), its bottom-right corner scorched by the
                           blast, with "Thank you for playing our game!"
                           written on it in blue ballpoint
  thank_you_note_back.png  the same page from behind (the writing showing
                           faintly through, mirrored), for when it flips over
                           in the air

UI art, not pixel art: drawn smooth at 2x and scaled down. The handwriting is
Caveat (Caveat.ttf, SIL Open Font License: Caveat-OFL.txt), each letter
nudged a little so no two look stamped.

    python3 pixel-art/ending-note/thank_you_note.py

Writes into assets/ui/, a preview into previews/.
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets", "ui")
PREV = os.path.join(HERE, "previews")
FONT = os.path.join(HERE, "Caveat.ttf")

LINES = ["Thank you", "for playing", "our game!"]

W, H = 1600, 1150  # Final size.
SS = 2  # Drawn at this many times the size, then scaled down.
EDGE = 24  # Transparent border round the page.
PAPER = np.array([247, 243, 231], float)
RULE = (128, 165, 215)
RULE_ALPHA = 0.55
MARGIN = (218, 108, 112)
MARGIN_X = 250
RULE_TOP = 230
RULE_GAP = 78
INK = np.array([26, 36, 108], float)
TEXT_SIZE = 260
TEXT_WEIGHT = 520
TEXT_X = 340
# Rules the three lines sit on (each line spans a few).
TEXT_RULES = [3, 6, 9]
LINE_INDENT = [0, 90, 200]
BURN_CORNER = np.array([W - EDGE, H - EDGE], float)
BURN_REACH = 290.0

rng = random.Random(20261213)
np_rng = np.random.default_rng(20261213)


def noise(w, h, scale, seed):
    """Smooth value noise in -1..1, features about `scale` px across."""
    r = np.random.default_rng(seed)
    gw, gh = w // scale + 3, h // scale + 3
    small = Image.fromarray(((r.random((gh, gw)) * 255)).astype(np.uint8), "L")
    big = small.resize((gw * scale, gh * scale), Image.BICUBIC).crop((scale, scale, scale + w, scale + h))
    return np.asarray(big, float) / 127.5 - 1.0


def page_mask(w, h):
    """The page's shape (0..255): torn along the left, the rest a straight
    cut with a little wobble, a bite burnt out of the bottom-right corner."""
    s = SS
    pts = []
    x0, y0, x1, y1 = EDGE * s, EDGE * s, (w - EDGE) * s, (h - EDGE) * s
    # Top edge, right edge (straight cuts, wobbling a hair).
    for i in range(0, 41):
        pts.append((x0 + 40 * s + (x1 - x0 - 40 * s) * i / 40, y0 + rng.uniform(-1, 1) * s))
    for i in range(1, 41):
        pts.append((x1 + rng.uniform(-1, 1) * s, y0 + (y1 - y0) * i / 40))
    # Bottom edge back to the left.
    for i in range(1, 41):
        pts.append((x1 - (x1 - x0 - 40 * s) * i / 40, y1 + rng.uniform(-1, 1) * s))
    # The torn left edge: ragged, wandering in and out, with now and then a
    # tongue of paper left where it tore round a spiral hole.
    n = 260
    depth = 16.0
    tongue = 0
    for i in range(n + 1):
        y = y1 - (y1 - y0) * i / n
        depth = min(max(depth + rng.uniform(-2.2, 2.2), 8.0), 26.0)
        if tongue == 0 and rng.random() < 0.06:
            tongue = rng.randint(2, 4)
        tear = depth + rng.uniform(-3.5, 3.5)
        if tongue > 0:
            tear -= rng.uniform(8, 14)
            tongue -= 1
        pts.append((x0 + tear * s, y))
    img = Image.new("L", (w * s, h * s), 0)
    ImageDraw.Draw(img).polygon(pts, fill=255)
    return img


def handwriting(w, h):
    """The words (0..255 ink coverage), each letter nudged and turned a hair."""
    s = SS
    img = Image.new("L", (w * s, h * s), 0)
    font = ImageFont.truetype(FONT, int(TEXT_SIZE * s))
    font.set_variation_by_axes([TEXT_WEIGHT])
    for line_i, text in enumerate(LINES):
        baseline = (RULE_TOP + RULE_GAP * TEXT_RULES[line_i]) * s - 10 * s
        x = (TEXT_X + LINE_INDENT[line_i] + rng.uniform(-8, 8)) * s
        drift = rng.uniform(-0.012, 0.012)  # Lines wander a little off level.
        ascent = font.getmetrics()[0]
        for ch in text:
            adv = font.getlength(ch)
            if ch != " ":
                size = int(font.size * 2.2)
                glyph = Image.new("L", (size, size), 0)
                gx, gy = size // 4, size // 4
                ImageDraw.Draw(glyph).text((gx, gy), ch, font=font, fill=255)
                glyph = glyph.rotate(rng.uniform(-3.0, 3.0), resample=Image.BICUBIC,
                                     center=(gx + adv / 2, gy + ascent))
                dy = rng.uniform(-5, 5) * s + drift * (x - TEXT_X * s)
                img.paste(255, (int(x - gx), int(baseline - ascent - gy + dy)), glyph)
            x += adv + rng.uniform(-2, 3) * s
    return img


def build():
    s = SS
    ws, hs = W * s, H * s
    mask = np.asarray(page_mask(W, H), float) / 255.0
    yy, xx = np.mgrid[0:hs, 0:ws].astype(float) / s

    # The paper: off-white, faintly blotchy, with a fine grain.
    col = np.ones((hs, ws, 3)) * PAPER
    col += noise(ws, hs, 160 * s, 1)[..., None] * 4.0
    col += noise(ws, hs, 3 * s, 2)[..., None] * 3.0

    def lay(color, alpha):
        nonlocal col
        a = np.clip(alpha, 0.0, 1.0)[..., None]
        col = col * (1.0 - a) + np.array(color, float) * a

    # Rules and the margin line.
    rules = np.zeros((hs, ws))
    for i in range(30):
        y = RULE_TOP + RULE_GAP * i
        if y > H - EDGE:
            break
        rules = np.maximum(rules, np.clip(1.6 - np.abs(yy - y) * 1.4, 0, 1))
    lay(RULE, rules * RULE_ALPHA * (0.85 + 0.15 * noise(ws, hs, 40 * s, 3)))
    margin = np.clip(1.8 - np.abs(xx - MARGIN_X) * 1.2, 0, 1)
    lay(MARGIN, margin * 0.6)

    # Folded in four: a crease down the middle and across, each a dark line
    # with a lit edge beside it, and the quarters shaded a touch differently.
    cx, cy = W / 2 + 6, H / 2 - 4
    shade = np.where(xx < cx, 1.0, -1.0) * 3.0 + np.where(yy < cy, 1.5, -1.5)
    col += shade[..., None]
    for d, (coord, at) in enumerate([(xx, cx), (yy, cy)]):
        wob = noise(ws, hs, 90 * s, 10 + d) * 1.5
        dist = coord - at - wob
        lay((150, 142, 128), np.clip(1.0 - np.abs(dist) / 1.6, 0, 1) * 0.55)
        lay((255, 253, 246), np.clip(1.0 - np.abs(dist - 2.6) / 1.4, 0, 1) * 0.6)
        # A soft valley either side of the fold.
        col -= (np.exp(-(dist / 22.0) ** 2) * 6.0)[..., None]

    # Ink: blue ballpoint, heavier and lighter where the pen pressed.
    ink = np.asarray(handwriting(W, H), float) / 255.0
    pressure = 0.82 + 0.18 * noise(ws, hs, 25 * s, 4)
    ink_layer = ink * pressure
    front = col.copy()
    a = np.clip(ink_layer, 0, 1)[..., None]
    front = front * (1.0 - a) + INK * a

    # The back: the same page, the writing showing through mirrored.
    back = col[:, ::-1].copy()
    back_ink = (ink_layer * 0.12)[:, ::-1][..., None]
    back = back * (1.0 - back_ink) + INK * back_ink

    # The blast scorched one corner: browning, then charred black at the
    # very edge, with a bite burnt out. (The back's is on the other side.)
    def scorch(img, alpha, flip):
        bx = (W - BURN_CORNER[0]) if flip else BURN_CORNER[0]
        d = np.hypot(xx - bx, yy - BURN_CORNER[1])
        ragged = noise(ws, hs, 18 * s, 7)[:, ::-1] if flip else noise(ws, hs, 18 * s, 7)
        reach = d / BURN_REACH + ragged * 0.12
        brown = np.clip(1.0 - reach, 0, 1) ** 1.6
        img = img * (1.0 - brown[..., None] * 0.7) + np.array([112, 64, 26], float) * brown[..., None] * 0.7
        char = np.clip((0.42 - reach) / 0.12, 0, 1)
        img = img * (1.0 - char[..., None]) + np.array([30, 22, 18], float) * char[..., None]
        alpha = alpha * np.clip((reach - 0.3) / 0.03, 0, 1)
        return img, alpha

    front, a_front = scorch(front, mask, False)
    back, a_back = scorch(back, mask[:, ::-1], True)

    os.makedirs(OUT, exist_ok=True)
    os.makedirs(PREV, exist_ok=True)
    out = []
    for name, img, alpha in [("thank_you_note.png", front, a_front),
                             ("thank_you_note_back.png", back, a_back)]:
        rgba = np.dstack([np.clip(img, 0, 255), np.clip(alpha, 0, 1) * 255]).astype(np.uint8)
        im = Image.fromarray(rgba, "RGBA").resize((W, H), Image.LANCZOS)
        im.save(os.path.join(OUT, name))
        out.append(im)
    prev = Image.new("RGBA", (W, H * 2 + 20), (60, 62, 70, 255))
    prev.alpha_composite(out[0], (0, 0))
    prev.alpha_composite(out[1], (0, H + 20))
    prev.convert("RGB").resize((W // 2, (H * 2 + 20) // 2), Image.LANCZOS).save(
        os.path.join(PREV, "thank_you_note.png"))


if __name__ == "__main__":
    build()
