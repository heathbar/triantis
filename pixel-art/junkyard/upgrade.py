"""Photo-real pass for the junkyard's hand-made props and characters (the
user's art): ../upgrade_common.py with the junkyard's settings. Outlines are
tinted instead of black, and lean toward its plum-brown ink; the sun is low,
warm and a little hazy."""
import os, sys
from functools import partial

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import upgrade_common
from palette import RAMPS

DIRT = RAMPS["earth"][1]
RIM_MAX = 0.37                 # the lightest an outline gets: the ground averages .42
WARM = (1.14, 1.0, 0.78)       # sunlight on what faces up

photo_upgrade = partial(upgrade_common.photo_upgrade, dirt=DIRT, rim_max=RIM_MAX)
actor_upgrade = partial(upgrade_common.actor_upgrade, dirt=DIRT, rim_max=RIM_MAX, sky_tint=WARM)
