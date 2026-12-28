"""Photo-real pass for the meadow's hand-made props and characters (the user's
art): ../upgrade_common.py with the meadow's settings. Outlines are tinted
instead of black, and lean toward its moss ink; the sun is warm."""
import os, sys
from functools import partial

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import upgrade_common
from palette import RAMPS

DIRT = RAMPS["earth"][1]
RIM_MAX = 0.4                  # the lightest an outline gets: the meadow averages .45
WARM = (1.12, 1.0, 0.8)        # sunlight on what faces up
ADDED_LINE = (18, 20, 17)      # the extra outline round the golem, rabbit and ram (asked 2026-11-28)

photo_upgrade = partial(upgrade_common.photo_upgrade, dirt=DIRT, rim_max=RIM_MAX)
actor_upgrade = partial(upgrade_common.actor_upgrade, dirt=DIRT, rim_max=RIM_MAX, sky_tint=WARM, added_line=ADDED_LINE)
