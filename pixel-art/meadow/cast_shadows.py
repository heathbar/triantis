"""The shadows the meadow's block pictures, fence and hedges cast on the
ground, drawn by the game under everything else (scripts/braid/braid_block.gd).

  block-shadow-2a.png ...  one for each block-2 and block-3 picture, with the
                           same letter. Its top-left corner goes on the
                           picture's; it is bigger, to hold the shadow.
  fence-shadow-1.png       the same for one length of the fence (its 32 px
                           tile): the game lays one under each length.
  fence-side-shadow-1.png  the shadow of fence-side-1.png, tiling downward
                           with it.
  wall-shadow-1.png        64x6, the leafy far edge of a hedge's shadow (the
                           shadow itself is plain rectangles).

How a shadow is worked out, and the slant it shares with the players' and
enemies', is in ../shadows_common.py.

Not baked into the pictures: a block picture fills its canvas (its block
collides as the whole of it), so there's no room for a shadow in it.

python3 cast_shadows.py -> out/environment/block-shadow-*.png,
                           fence-shadow-1.png, fence-side-shadow-1.png,
                           wall-shadow-1.png,
                           previews/cast_shadows.png
"""
import glob, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from shadows_common import SLANT, cast, clumpy_edge, opaque, preview, room, shade
from misc_hd import POST_TALL, RAIL_UP, RAIL_WIDE, SIDE_FEET, SIDE_POST, SIDE_RAIL, side_post

OUT = os.path.join(HERE, "out", "environment")
GROUND = os.path.join(HERE, "..", "..", "assets", "meadow", "environment", "background-1.png")


def save(img, name):
    Image.fromarray(img, "RGBA").save(os.path.join(OUT, name))
    return img


def picture(name):
    art, body = opaque(os.path.join(OUT, name))
    return art, save(shade(cast(body, room(body.shape[0]))), name.replace("block-", "block-shadow-"))


FENCE = {"near": 0.55, "far": 0.42, "rise": 0.0}   # cast()'s settings for the fences
FENCE_ROOM = (18, 12)


def fence():
    """One length of fence's. Its rail runs to both ends, so the next
    length's shadow carries straight on from it."""
    art, body = opaque(os.path.join(OUT, "fence-1.png"))
    return art, save(shade(cast(body, FENCE_ROOM, **FENCE)), "fence-shadow-1.png")


def fence_side():
    """fence-side-1's: each post stands on the ground by itself, and the rail
    is up in the air all along it."""
    art, body = opaque(os.path.join(OUT, "fence-side-1.png"))
    h, w = body.shape
    dark = np.zeros((h, w + FENCE_ROOM[0]))
    rail = int(round(SIDE_RAIL + RAIL_UP * SLANT[0]))
    dark[:, rail:rail + RAIL_WIDE] = FENCE["far"]
    dark = ndimage.gaussian_filter1d(dark, 0.6, axis=1)
    post = cast(side_post(0)[..., 3] == 255, FENCE_ROOM, **FENCE)
    for foot in SIDE_FEET:
        rows = np.arange(foot - POST_TALL, foot - POST_TALL + post.shape[0]) % h
        cols = slice(SIDE_POST, SIDE_POST + post.shape[1])
        dark[rows, cols] = np.maximum(dark[rows, cols], post)
    return art, save(shade(dark), "fence-side-shadow-1.png")


def main():
    save(shade(clumpy_edge()), "wall-shadow-1.png")
    pairs = [picture(os.path.basename(f)) for f in sorted(glob.glob(os.path.join(OUT, "block-[23]?.png")))]
    pairs += [fence(), fence_side()]
    preview(pairs, GROUND, os.path.join(HERE, "previews", "cast_shadows.png"))
    print("cast", len(pairs), "shadows")


if __name__ == "__main__":
    main()
