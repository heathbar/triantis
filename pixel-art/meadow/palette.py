"""Anchors for grade.py, not a limit: art keeps thousands of colours and the
grade pulls it into one look. New art should start from these."""

RAMPS = {
    "ink": ["#1a2019", "#2b3526"],
    "grass": ["#2c4a22", "#3e6a2a", "#548a36", "#6fa344", "#95bd5c", "#c6dc8a"],
    "sage": ["#2c4a40", "#47705a", "#78a184"],
    "earth": ["#4a3524", "#6a4c30", "#8a6a44", "#ab8c5e", "#cdb487"],
    "stone": ["#3d414c", "#5b616c", "#82888e", "#adb0aa", "#ebe7cf"],
    "bark": ["#553828", "#7c5538"],
    "sun": ["#b8862a", "#e2b33e", "#f6dc7c"],
    "sky": ["#34508c", "#5679c0", "#92b3de"],
    "rose": ["#8c2a36", "#cc4c48"],
    "violet": ["#8e5aae"],
}

INK, SHADOW = RAMPS["ink"]
TOP = RAMPS["stone"][-1]  # Warm cream, not white.
HIGHLIGHT = RAMPS["sun"][-1]
FAMILIES = ("grass", "sage", "earth", "bark", "sun", "sky", "rose", "violet")
PALETTE_NAME = "Meadow 32"


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


PALETTE = [c for ramp in RAMPS.values() for c in ramp]
PALETTE_RGB = [hex_rgb(c) for c in PALETTE]


def ramp(name, with_darks=True):
    out = list(RAMPS[name])
    return (RAMPS["ink"] + out) if with_darks and name != "ink" else out


assert len(PALETTE) == len(set(PALETTE)) == 32, len(PALETTE)
