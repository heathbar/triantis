import os, sys
from functools import partial

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import upgrade_common
from palette import RAMPS

DIRT = RAMPS["olive"][1]
RIM_MAX = 0.42  # The floor averages .52, so an outline has to be darker.
COLD = (0.92, 1.0, 1.1)

photo_upgrade = partial(upgrade_common.photo_upgrade, dirt=DIRT, rim_max=RIM_MAX)
# Their limbs are navy, nearly as dark as the outline round them, and some have
# a lamp at the end of an antenna.
actor_upgrade = partial(upgrade_common.actor_upgrade, dirt=DIRT, rim_max=RIM_MAX, sky_tint=COLD, black=0.07, lamps=True)
