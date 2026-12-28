"""Photo-real pass for the robot act's hand-made props and characters (the
user's art): ../upgrade_common.py with the robot act's settings. Outlines are
tinted instead of navy black, and lean toward its blue-black ink; the light is
the hall's: cold and white."""
import os, sys
from functools import partial

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import upgrade_common
from palette import RAMPS

DIRT = RAMPS["olive"][1]       # oily grime
RIM_MAX = 0.42                 # the lightest an outline gets: the floor averages .52
COLD = (0.92, 1.0, 1.1)        # the light on what faces up

photo_upgrade = partial(upgrade_common.photo_upgrade, dirt=DIRT, rim_max=RIM_MAX)
# Their limbs are navy, nearly as dark as the outline round them, and some have
# a lamp at the end of an antenna.
actor_upgrade = partial(upgrade_common.actor_upgrade, dirt=DIRT, rim_max=RIM_MAX, sky_tint=COLD, black=0.07, lamps=True)
