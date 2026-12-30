"""Siege's stand-in skybox (scripts/siege/siege_sky.gd): the meadow's ground at a
quarter of its size, so it looks far below the map while its pixels stay the
size of everything else's. That makes it exactly one view (640 x 360), so it
never shows twice on screen.

    python3 pixel-art/siege/skybox.py
"""
import os

from PIL import Image

ASSETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets")

ground = Image.open(os.path.join(ASSETS, "meadow", "environment", "background-1.png")).convert("RGB")
ground.reduce(4).save(os.path.join(ASSETS, "siege", "skybox-1.png"))
