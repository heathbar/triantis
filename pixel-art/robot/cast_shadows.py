"""The shadows the robot act's block pictures cast on the ground, drawn by the
game under everything else (scripts/braid/braid_block.gd).

  block-shadow-2a.png ...  one for each block-2 and block-3 picture, with the
                           same letter. Its top-left corner goes on the
                           picture's; it is bigger, to hold the shadow.

The cases lying on the floor (cases_hd.py) cast one like the machine housings
beside them, which the game draws: as long as their front is high. The rest
stand on it: how theirs is worked out, and the slant it shares with the
players' and enemies', is in ../shadows_common.py. (The lane walls are steel
beams, whose shadows end in the straight line the game draws; the Vault's are
vault_hd.py's.)

Not baked into the pictures: a block picture fills its canvas (its block
collides as the whole of it), so there's no room for a shadow in it.

python3 cast_shadows.py -> out/environment/*-shadow-*.png,
                           previews/cast_shadows.png
"""
import glob, os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from palette import INK
from shadows_common import cast, cast_apart, cast_low, opaque, preview, room, shade

OUT = os.path.join(HERE, "out", "environment")
GROUND = os.path.join(HERE, "..", "..", "assets", "robot", "environment", "background-1.png")
SHADE = INK                # (the game's: ActTheme.SUNLIT "shade")
CASES = ("block-2a.png", "block-2b.png", "block-2c.png")
CASE_REACH = 11            # px: a stone wall's in the game (SunShadows.STONE_REACH)
ON_A_FOOT = ("block-3b.png", "block-3c.png")       # held up off the floor by a narrower one


def picture(name):
    art, body = opaque(os.path.join(OUT, name))
    if name in CASES:
        alpha = cast_low(np.pad(body, (0, CASE_REACH + 1)), CASE_REACH)
    elif name in ON_A_FOOT:
        alpha = cast(body, room(body.shape[0]), rise=0.0)
    else:
        alpha = cast_apart(body, room(body.shape[0]))
    img = shade(alpha, SHADE)
    Image.fromarray(img, "RGBA").save(os.path.join(OUT, name.replace("block-", "block-shadow-")))
    return art, img


def main():
    names = sorted(os.path.basename(f) for f in glob.glob(os.path.join(OUT, "block-[23]?.png")))
    pairs = [picture(name) for name in names]
    preview(pairs, GROUND, os.path.join(HERE, "previews", "cast_shadows.png"))
    print("cast", len(pairs), "shadows")


if __name__ == "__main__":
    main()
