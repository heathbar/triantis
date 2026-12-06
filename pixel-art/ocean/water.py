"""The water between the camera and the sea floor, for art that lies on the
floor (decals): the same veil ground.py puts over the sand, at its average
depth, so a decal melts into the ground instead of looking pasted on top.

veil(rgb, strength): (..., 3) float sRGB 0-255, before the grade. strength
1 = the ground's full veil; less keeps more of the decal's own colour (the
anemones, a colour accent, use about 0.6).
"""
import numpy as np

from grade import to_oklab, from_oklab
from palette import RAMPS, hex_rgb

WA = RAMPS["water"]
ATTEN = np.array([0.2, 0.52, 1.08])           # ground.py water(): red goes first
TRANS = 0.6                                   # its transmission at middling depth
LIGHT = 1.03                                  # its light at middling patches


def _rgb(h):
    return np.array(hex_rgb(h), float)


HAZE = 0.5 * (_rgb(WA[0]) * 0.4 + _rgb(WA[1]) * 0.6) + 0.5 * (_rgb(WA[1]) * 0.5 + _rgb(WA[2]) * 0.5)


def saturate(rgb):
    """ground.py saturate(): chroma x1.38, hue +5 degrees (no contrast
    change: a decal is too small to have its own mean)."""
    shape = rgb.shape
    lab = to_oklab(rgb.reshape(-1, 3))
    C = np.hypot(lab[:, 1], lab[:, 2]) * 1.38
    h = np.arctan2(lab[:, 2], lab[:, 1]) + np.radians(5)
    lab[:, 1], lab[:, 2] = C * np.cos(h), C * np.sin(h)
    return from_oklab(lab).reshape(shape)


def veil(rgb, strength=1.0):
    rgb = np.asarray(rgb, float)
    under = saturate(rgb * LIGHT * ATTEN * TRANS + HAZE * (1 - TRANS) * 0.95)
    return np.clip(rgb * (1 - strength) + under * strength, 0, 255)
