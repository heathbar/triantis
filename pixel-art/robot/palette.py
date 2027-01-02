"""Anchors for grade.py, not a limit: art keeps thousands of colours and the
grade pulls it into one look. New art should start from these. Fluorescent
tubes light the works, so highlights lean a little cyan, and shadows sink
into a blue-violet black."""

RAMPS = {
    "ink": ["#12131c", "#1f2230"],
    "concrete": ["#3a3c40", "#5a5c5e", "#7e7f7e", "#a4a4a0", "#e4e6e4"],
    "steel": ["#2a3246", "#46526a", "#6c7a94", "#a2b0c4"],
    "hazard": ["#8a6a1c", "#d4a62a", "#f2d25a"],
    "rust": ["#4e261c", "#8a4226", "#c46a30", "#e8a060"],
    "red": ["#6a1a22", "#b02a34", "#e8505a"],
    "green": ["#1e4a32", "#3a8a4c", "#7cd07a"],
    "cyan": ["#1a5a70", "#36a0c0", "#8ae0ee"],
    "violet": ["#3a2c5c", "#6a4c98", "#a08ad0"],
    "olive": ["#3a3624", "#5e5638"],
}

INK, SHADOW = RAMPS["ink"]
TOP = RAMPS["concrete"][-1]  # Pale concrete, not white.
HIGHLIGHT = RAMPS["cyan"][-1]  # Fluorescent light.
FAMILIES = ("steel", "hazard", "rust", "red", "green", "cyan", "violet", "olive")
PALETTE_NAME = "Robot 32"


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


PALETTE = [c for ramp in RAMPS.values() for c in ramp]
PALETTE_RGB = [hex_rgb(c) for c in PALETTE]


def ramp(name, with_darks=True):
    out = list(RAMPS[name])
    return (RAMPS["ink"] + out) if with_darks and name != "ink" else out


assert len(PALETTE) == len(set(PALETTE)) == 32, len(PALETTE)
