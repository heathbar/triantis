"""Not baked into the pictures: a block picture fills its canvas (its block
collides as the whole of it), so there's no room for a shadow in it. The
Crusher's things' shadows are white: the game colours them for whichever
act it's fought in.

python3 cast_shadows.py
"""
import glob, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from garage_hd import COS, G_ANCHOR, G_H, G_W, GD, GH, GW, RIDGE, SIN
from shadows_common import CORE_ALPHA, RIM, RIM_ALPHA, SLANT, TALL, cast_apart, opaque, preview, room, shade

OUT = os.path.join(HERE, "out", "environment")
BOSS = os.path.join(HERE, "out", "boss")
GROUND = os.path.join(HERE, "..", "..", "assets", "junkyard", "environment", "background-1.png")
# Darker and browner than the act's ink, which only greys this dark ground. The
# same as ActTheme.SUNLIT "shade".
SHADE = "#140d0e"


def save(alpha, name, colour=SHADE, folder=OUT):
    img = shade(alpha, colour)
    Image.fromarray(img, "RGBA").save(os.path.join(folder, name))
    return img


def picture(name):
    art, body = opaque(os.path.join(OUT, name))
    return art, save(cast_apart(body, room(body.shape[0])), name.replace("block-", "block-shadow-"))


def sheet_edge(width=64, depth=6, steps=((0, 0), (9, 2), (24, 1), (31, 0), (43, 3), (52, 1))):
    """As with a hedge's (clumpy_edge), the first RIM rows go over the
    shadow's own paler rim, the rest past it."""
    y, x = np.mgrid[0:depth, 0:width]
    past = np.zeros(width, int)
    for at, more in steps:
        past[at:] = more
    alpha = np.where((y >= RIM) & (y < RIM + past), RIM_ALPHA, 0.0)
    # Where a sheet stands higher the darker part goes further too.
    core = (y < past) & (past > 0)
    return np.where(core, 1 - (1 - alpha) * (1 - CORE_ALPHA), alpha)


def garage(eaves=3.0, near=0.66, far=0.5, fine=4):
    """Its measures are garage_hd.py's. Nothing where the shed itself is
    drawn, nor in its doorway."""
    pad = room((GH + RIDGE) * COS)
    size = (G_H + pad[1], G_W + pad[0])
    best = np.zeros((size[0] * fine, size[1] * fine))
    for up in np.arange(0.0, GH + RIDGE + 0.5, 0.5):
        half = GW + eaves if up >= GH else GW
        if up > GH:
            half = max(half * (1 - (up - GH) / RIDGE), 0.5)
        tall = up * COS
        x = G_ANCHOR[0] + tall * SLANT[0]
        y = G_ANCHOR[1] + tall * SLANT[1]
        part = Image.new("1", (best.shape[1], best.shape[0]))
        ImageDraw.Draw(part).rectangle([(x - half) * fine, (y - GD * SIN) * fine, (x + half) * fine - 1, y * fine - 1], fill=1)
        best = np.maximum(best, np.array(part, float) * (near + (far - near) * min(tall / TALL, 1)))
    alpha = ndimage.gaussian_filter(best.reshape(size[0], fine, size[1], fine).mean((1, 3)), 0.8, mode="constant")
    front, shed = opaque(os.path.join(BOSS, "garage-front.png"))
    alpha[:G_H, :G_W][shed] = 0
    door = np.array(Image.open(os.path.join(BOSS, "garage-door.png"))).shape
    left = G_ANCHOR[0] - door[1] // 2
    alpha[G_ANCHOR[1] - door[0]:G_ANCHOR[1], left:left + door[1]] = 0
    return front, save(alpha, "garage-shadow.png", "#ffffff", BOSS)


def tank(k):
    art, body = opaque(os.path.join(BOSS, "propane-tank-%d.png" % k))
    return art, save(cast_apart(body, room(body.shape[0])), "propane-tank-shadow-%d.png" % k, "#ffffff", BOSS)


def main():
    save(sheet_edge(), "wall-shadow-1.png")
    names = sorted(os.path.basename(f) for f in glob.glob(os.path.join(OUT, "block-[23]?.png")))
    pairs = [picture(name) for name in names]
    preview(pairs, GROUND, os.path.join(HERE, "previews", "cast_shadows.png"))
    garage()
    tank(1)
    tank(3)
    print("cast", len(pairs) + 4, "shadows")


if __name__ == "__main__":
    main()
