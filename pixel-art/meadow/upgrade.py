import os, sys
from functools import partial

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import upgrade_common
from palette import RAMPS

DIRT = RAMPS["earth"][1]
RIM_MAX = 0.4  # The meadow averages .45, so an outline has to be darker.
WARM = (1.12, 1.0, 0.8)
ADDED_LINE = (18, 20, 17)

photo_upgrade = partial(upgrade_common.photo_upgrade, dirt=DIRT, rim_max=RIM_MAX)
actor_upgrade = partial(upgrade_common.actor_upgrade, dirt=DIRT, rim_max=RIM_MAX, sky_tint=WARM, added_line=ADDED_LINE)
