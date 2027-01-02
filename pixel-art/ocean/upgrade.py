"""Some of the water's own colour goes over the result, so the art stands in
the same water as the sea floor. Characters get less of it than props, so
they stand out from the ground. Sunlight comes down through the water, so
it's aqua."""
import os, sys
import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import upgrade_common
from grade import to_oklab
from palette import RAMPS
from water import veil

DIRT = RAMPS["sand"][1]
RIM_MAX = 0.34  # The sea floor averages .38, so an outline has to be darker.
AQUA = (0.82, 1.04, 1.14)


def photo_upgrade(img, water=0.2, calm=0.0, **kw):
    img = upgrade_common.photo_upgrade(img, dirt=DIRT, rim_max=RIM_MAX, **kw)
    return _in_water(_calmed(img, calm) if calm else img, water)


def actor_upgrade(img, water=0.1, rim_ink=0.3, **kw):
    return _in_water(upgrade_common.actor_upgrade(img, dirt=DIRT, rim_max=RIM_MAX, sky_tint=AQUA, rim_ink=rim_ink, **kw),
                     water)


def _calmed(img, amount):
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
    solid = img[..., 3] == 255
    img[..., :3][solid] = np.clip(np.round(veil(img[..., :3][solid], strength)), 0, 255)
    return img
