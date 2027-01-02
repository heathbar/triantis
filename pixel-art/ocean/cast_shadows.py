"""The Lighthouse is seen from above, like the shop, so its shadow falls as a
building's does. It's white: the game colours it with the act's ink and
fades it as the Lighthouse sinks. Not baked into the pictures: a block
picture fills its canvas (its block collides as the whole of it), so
there's no room for a shadow in it.

python3 cast_shadows.py
"""
import glob, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from shadows_common import cast_apart, clumpy_edge, opaque, preview, room, shade

OUT = os.path.join(HERE, "out", "environment")
BOSS = os.path.join(HERE, "out", "boss")
GROUND = os.path.join(HERE, "..", "..", "assets", "ocean", "environment", "background-1.png")
# As dark as the act's ink, but as blue as the sea floor: the ink itself turns
# the shaded floor grey. The same as ActTheme.SUNLIT "shade".
SHADE = "#051535"


def save(alpha, name, colour=SHADE, folder=OUT):
    img = shade(alpha, colour)
    Image.fromarray(img, "RGBA").save(os.path.join(folder, name))
    return img


def picture(name):
    art, body = opaque(os.path.join(OUT, name))
    return art, save(cast_apart(body, room(body.shape[0])), name.replace("block-", "block-shadow-"))


def slid(ground, reach, near=0.62, far=0.4):
    best = np.zeros(ground.shape)
    for t in np.arange(0, reach + 1):
        moved = ndimage.shift(ground.astype(float), (t, t), order=0)
        best = np.maximum(best, moved * (near + (far - near) * t / reach))
    return best


def lighthouse():
    """The tower stands on the ground its roof covers, WALL px lower in the
    picture."""
    art, body = opaque(os.path.join(BOSS, "lighthouse.png"))
    WALL = 20
    size = (160, 160)
    solid = np.zeros(size, bool)
    solid[:art.shape[0], :art.shape[1]] = body

    def shape(points, down=0):
        im = Image.new("1", size[::-1])
        ImageDraw.Draw(im).polygon([(x, y + down) for x, y in points], fill=1)
        return np.array(im, bool)

    roof = shape([(48, 16), (78, 16), (93, 32), (93, 61), (78, 77), (48, 77), (32, 61), (32, 32)], WALL)
    lantern = shape([(57, 38), (70, 38), (76, 45), (76, 55), (70, 61), (57, 61), (51, 55), (51, 45)], WALL)
    y, x = np.mgrid[0:size[0], 0:size[1]]
    rocks = solid & ((x < 33) | (x > 92) | (y > 97)) & ~((x >= 50) & (x <= 77))
    steps = solid & (y > 99) & (x >= 50) & (x <= 77)
    alpha = np.max([slid(roof, 26), slid(lantern, 46), slid(rocks, 9), slid(steps, 4)], axis=0)
    soft = ndimage.gaussian_filter(alpha, 0.8, mode="constant")
    return art, save(soft, "lighthouse-shadow.png", "#ffffff", BOSS)


def main():
    save(clumpy_edge(seed=8), "wall-shadow-1.png")
    names = sorted(os.path.basename(f) for f in glob.glob(os.path.join(OUT, "block-[23]?.png")))
    pairs = [picture(name) for name in names]
    preview(pairs, GROUND, os.path.join(HERE, "previews", "cast_shadows.png"))
    lighthouse()
    print("cast", len(pairs) + 2, "shadows")


if __name__ == "__main__":
    main()
