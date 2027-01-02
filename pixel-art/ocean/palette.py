"""Anchors for grade.py, not a limit: art keeps thousands of colours and the
grade pulls it into one look. New art should start from these. The reef is
seen through deep blue water, so highlights lean aqua and shadows sink into
navy, never pure black."""

RAMPS = {
    "ink": ["#0f1726", "#1b2b44"],
    "water": ["#163a70", "#2456a0", "#3a78c4", "#6ea4dc"],
    "teal": ["#1e5c64", "#3a9494", "#82d0c0"],
    "sand": ["#5c5442", "#8a7c5e", "#b4a47e", "#dcd0a8"],
    "kelp": ["#2c4c2e", "#4a7a38", "#86b45a"],
    "coral": ["#7c2632", "#ba3c38", "#e8663e", "#f6a274"],
    "gold": ["#a8722e", "#e0aa4a", "#f4d68a"],
    "violet": ["#46346a", "#7c50a2", "#b282d2"],
    "stone": ["#3a4456", "#64707e", "#9aa4ac", "#e8f0ee"],
    "wood": ["#4c3626", "#7c5438"],
}

INK, SHADOW = RAMPS["ink"]
TOP = RAMPS["stone"][-1]  # Sea foam, not white.
HIGHLIGHT = RAMPS["teal"][-1]  # Light through water.
FAMILIES = ("water", "teal", "sand", "kelp", "coral", "gold", "violet", "wood")
PALETTE_NAME = "Ocean 32"


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


PALETTE = [c for ramp in RAMPS.values() for c in ramp]
PALETTE_RGB = [hex_rgb(c) for c in PALETTE]


def ramp(name, with_darks=True):
    out = list(RAMPS[name])
    return (RAMPS["ink"] + out) if with_darks and name != "ink" else out


assert len(PALETTE) == len(set(PALETTE)) == 32, len(PALETTE)
