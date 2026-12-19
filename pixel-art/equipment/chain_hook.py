"""Chain Hook (the Tank's equipment, 2026-12-19): a steel grapnel head, an
eye at the back for the chain, a shank, and two prongs curving back from
the nose with their points turned out like an anchor's.

Drawn from shapes per frame, so every angle is crisp pixel art with the
light staying top-left while the head turns. Writes
assets/weapons/equipment/chain_hook.png: FRAMES frames side by side, each
SIZE x SIZE, turning a full circle from pointing right
(scripts/equipment/chain_hook.gd picks the frame for the throw's angle),
and previews/chain_hook.png (zoomed, with a throw mocked up on grass).

    python3 pixel-art/equipment/chain_hook.py
"""
import math
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets", "weapons", "equipment", "chain_hook.png")
PREVIEW = os.path.join(HERE, "previews", "chain_hook.png")

SIZE = 17
FRAMES = 16
SS = 6

OUTLINE = (26, 24, 42, 255)
# Steel, darkest -> lightest (as the grenade's cap and the chain in the game).
STEEL = [(60, 64, 86, 255), (98, 104, 124, 255), (146, 152, 168, 255), (204, 208, 216, 255)]
GLINT = (240, 244, 250, 255)
# The chain drawn in the game (for the mock-up): outline, dark, light.
CHAIN = [(26, 24, 42, 255), (98, 104, 124, 255), (204, 208, 216, 255)]

# Shapes in hook space (pointing +x, y down, origin the cell centre):
# capsules (polyline, radius) and the eye (ring).
EYE = ((-5.4, 0.0), 2.3, 1.05)            # centre, outer r, inner r
SHANK = ([(-3.2, 0.0), (5.4, 0.0)], 0.95)
PRONGS = [
    ([(4.6, 0.0), (3.4, s * 2.6), (1.4, s * 4.4), (-1.0, s * 5.1)], 0.8)
    for s in (-1, 1)
]
TIPS = []
NOSE = ([(5.4, 0.0), (7.0, 0.0)], 0.6)


def _seg_dist(p, a, b):
    ax, ay = a
    bx, by = b
    px, py = p
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def _in_capsule(p, poly, r):
    return any(_seg_dist(p, poly[i], poly[i + 1]) <= r for i in range(len(poly) - 1))


def _inside(p):
    (cx, cy), ro, ri = EYE
    d = math.hypot(p[0] - cx, p[1] - cy)
    if ri <= d <= ro:
        return True
    for poly, r in [SHANK, NOSE] + PRONGS + TIPS:
        if _in_capsule(p, poly, r):
            return True
    return False


def frame(angle):
    """The head turned `angle` radians (clockwise on screen, y down)."""
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    c = (SIZE - 1) / 2.0
    ca, sa = math.cos(-angle), math.sin(-angle)
    mask = [[False] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        for x in range(SIZE):
            hits = 0
            for sy in range(SS):
                for sx in range(SS):
                    wx = x + (sx + 0.5) / SS - 0.5 - c
                    wy = y + (sy + 0.5) / SS - 0.5 - c
                    hx = wx * ca - wy * sa
                    hy = wx * sa + wy * ca
                    if _inside((hx, hy)):
                        hits += 1
            mask[y][x] = hits >= SS * SS * 0.36
    filled = lambda x, y: 0 <= x < SIZE and 0 <= y < SIZE and mask[y][x]
    # Light from the top left: lit rims up-left, shade down-right.
    for y in range(SIZE):
        for x in range(SIZE):
            if not mask[y][x]:
                continue
            lit = not filled(x - 1, y) or not filled(x, y - 1)
            dark = not filled(x + 1, y) or not filled(x, y + 1)
            if lit and not dark:
                col = STEEL[3]
            elif dark and not lit:
                col = STEEL[1]
            else:
                col = STEEL[2]
            img.putpixel((x, y), col)
    # One glint on the shank where the light catches it.
    gx = c + math.cos(angle) * 1.5 - 0.5
    gy = c + math.sin(angle) * 1.5 - 0.5
    for x, y in [(round(gx), round(gy))]:
        if filled(x, y):
            img.putpixel((x, y), GLINT)
    # 1 px outline outside.
    src = img.copy()
    for y in range(SIZE):
        for x in range(SIZE):
            if src.getpixel((x, y))[3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if 0 <= x + dx < SIZE and 0 <= y + dy < SIZE and src.getpixel((x + dx, y + dy))[3]:
                    img.putpixel((x, y), OUTLINE)
                    break
    return img


def mock_throw(frames):
    """A Tank on grass with the hook thrown up-right, the chain drawn the way
    the game draws it (a 3 px dark line, 2 light / 2 dark pixels along it)."""
    img = Image.new("RGBA", (110, 70), (63, 107, 58, 255))
    tank = os.path.join(ROOT, "assets", "player", "army.png")
    hand = (22, 46)
    if os.path.exists(tank):
        fig = Image.open(tank).convert("RGBA")
        bb = fig.getbbox()
        img.alpha_composite(fig, (14 - bb[0] + 0, 46 - (bb[1] + bb[3]) // 2))
        hand = (24, 46)
    angle = -0.45
    head = (hand[0] + math.cos(angle) * 70, hand[1] + math.sin(angle) * 70)
    length = math.hypot(head[0] - hand[0], head[1] - hand[1])
    ux, uy = (head[0] - hand[0]) / length, (head[1] - hand[1]) / length
    nx, ny = -uy, ux
    for k in range(int(length)):
        for w in (-1, 0, 1):
            px = round(hand[0] + ux * k + nx * w)
            py = round(hand[1] + uy * k + ny * w)
            img.putpixel((px, py), CHAIN[0])
    for k in range(int(length)):
        px = math.floor(hand[0] + ux * k)
        py = math.floor(hand[1] + uy * k)
        img.putpixel((px, py), CHAIN[2] if k % 4 < 2 else CHAIN[1])
    f = round(angle / (math.tau / FRAMES)) % FRAMES
    img.alpha_composite(frames[f], (round(head[0]) - SIZE // 2, round(head[1]) - SIZE // 2))
    return img


def main():
    frames = [frame(i * math.tau / FRAMES) for i in range(FRAMES)]
    sheet = Image.new("RGBA", (SIZE * FRAMES, SIZE), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.alpha_composite(f, (i * SIZE, 0))
    sheet.save(OUT)
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    scale = 8
    grass = (63, 107, 58, 255)
    strip = Image.new("RGBA", ((SIZE + 2) * 8 + 2, (SIZE + 2) * 2 + 2), grass)
    for i, f in enumerate(frames):
        strip.alpha_composite(f, (2 + (i % 8) * (SIZE + 2), 2 + (i // 8) * (SIZE + 2)))
    mock = mock_throw(frames)
    w = max(strip.width, mock.width)
    out = Image.new("RGBA", (w, strip.height + mock.height + 2), grass)
    out.alpha_composite(strip, (0, 0))
    out.alpha_composite(mock, (0, strip.height + 2))
    out.resize((out.width * scale, out.height * scale), Image.NEAREST).save(PREVIEW)
    print("wrote", os.path.relpath(OUT, ROOT), "and", os.path.relpath(PREVIEW, ROOT))


if __name__ == "__main__":
    main()
