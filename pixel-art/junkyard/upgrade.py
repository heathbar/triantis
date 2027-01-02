import os, sys
from functools import partial

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import upgrade_common
from palette import RAMPS

DIRT = RAMPS["earth"][1]
RIM_MAX = 0.37  # The ground averages .42, so an outline has to be darker.
WARM = (1.14, 1.0, 0.78)

photo_upgrade = partial(upgrade_common.photo_upgrade, dirt=DIRT, rim_max=RIM_MAX)
actor_upgrade = partial(upgrade_common.actor_upgrade, dirt=DIRT, rim_max=RIM_MAX, sky_tint=WARM)
