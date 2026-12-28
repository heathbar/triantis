"""Photo-real pass for the ocean's hand-made props and characters (the user's
art): ../upgrade_common.py with the ocean's settings, and a little of the
water's own colour over the result (water.py), so they stand in the same water
as the sea floor. Outlines are tinted instead of black, and lean toward the
act's navy ink; the sun comes down through the water, so its light is aqua.

`water`: how much of the water's veil (0..1). Characters get less than props,
so they stand out from the ground. `calm` (props): how much of the white
glitter in the art to take out (0..1).
"""
import os, sys
import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import upgrade_common
from grade import to_oklab
from palette import RAMPS
from water import veil

DIRT = RAMPS["sand"][1]        # silt
RIM_MAX = 0.34                 # the lightest an outline gets: the sea floor averages .38
AQUA = (0.82, 1.04, 1.14)      # sunlight on what faces up


def photo_upgrade(img, water=0.2, calm=0.0, **kw):
    img = upgrade_common.photo_upgrade(img, dirt=DIRT, rim_max=RIM_MAX, **kw)
    return _in_water(_calmed(img, calm) if calm else img, water)


def actor_upgrade(img, water=0.1, rim_ink=0.3, **kw):
    return _in_water(upgrade_common.actor_upgrade(img, dirt=DIRT, rim_max=RIM_MAX, sky_tint=AQUA, rim_ink=rim_ink, **kw),
                     water)


def _calmed(img, amount):
    """Pixels clearly paler than the art round them (white glints on a
    coloured coral) pulled toward its colour."""
    solid = img[..., 3] == 255
    rgb = img[..., :3].astype(float)
    here = to_oklab(rgb)
    round_it = to_oklab(upgrade_common._near_mean(rgb, solid, 1.6)[0])
    chroma, usual = (np.hypot(c[..., 1], c[..., 2]) for c in (here, round_it))
    pale = solid & (here[..., 0] > round_it[..., 0] + 0.08) & (chroma < usual * 0.75)
    colour, _ = upgrade_common._near_mean(rgb, solid & ~pale, 1.2)
    rgb[pale] = rgb[pale] * (1 - amount) + colour[pale] * 1.1 * amount
    img[..., :3] = np.clip(np.round(rgb), 0, 255)
    return img


def _in_water(img, strength):
    """The solid pixels of `img` seen through the water."""
    solid = img[..., 3] == 255
    img[..., :3][solid] = np.clip(np.round(veil(img[..., :3][solid], strength)), 0, 255)
    return img
