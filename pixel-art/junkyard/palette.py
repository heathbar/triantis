"""The junkyard act's key colours: 32 colours in hue-shifted ramps.

Since 2026-12-03 the act isn't limited to these: art keeps thousands of
colours and grade.py pulls it all into one look, using these ramps as its
anchors (family hues, the INK floor, the bone-white ceiling, the shadow and
highlight tints). New art should still start from these ramps.

Light comes from the top left. Every ramp runs from a cool, purple-leaning
shadow to a warm, yellow-leaning highlight, and all of them share the two
darkest colours (INK for outlines, SHADOW for the deepest shade), which is
what ties the art together.

  ink     outlines and the darkest shade of everything
  earth   the ground, wood, cardboard, dirt (background-1 lives here)
  steel   bare metal, concrete, rubber highlights, bone-white enamel
  rust    rust, oxide, orange paint, warm highlights
  red     faded red paint (extinguisher, cans, gas tank)
  mustard faded yellow paint, hazard stripes, flowers
  olive   army/olive paint, the dumpster, weeds and grass
  blue    faded blue paint, glass, oil sheen
  plum    the one loud colour: the Crusher's hot-rod paint (bosses should
          stand out), purple rats, the odd thistle
"""

RAMPS = {
    "ink": ["#1e1619", "#33262b"],
    "earth": ["#4b3426", "#62462c", "#7a5a38", "#957a54", "#b39d74", "#d2c29a"],
    "steel": ["#3b3b46", "#57565e", "#7a7678", "#a19c96", "#cbc5b8", "#efe9d8"],
    "rust": ["#6b2c1e", "#9a4524", "#c66e30", "#e6a453"],
    "red": ["#8a2a2e", "#bb4438"],
    "mustard": ["#c3922f", "#e8c65e"],
    "olive": ["#2e3a24", "#4a5a2c", "#6f7f3a", "#a3ab5e"],
    "blue": ["#2f3d50", "#4d6676", "#7e9ea2"],
    "plum": ["#4b2357", "#83379a", "#b75ccb"],
}

INK, SHADOW = RAMPS["ink"]


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


# Palette order: ramp by ramp, dark to light.
PALETTE = [c for ramp in RAMPS.values() for c in ramp]
PALETTE_RGB = [hex_rgb(c) for c in PALETTE]

# Full ramps for shading, each starting from the shared darks.
def ramp(name, with_darks=True):
    out = list(RAMPS[name])
    return (RAMPS["ink"] + out) if with_darks and name != "ink" else out


assert len(PALETTE) == len(set(PALETTE)) == 32, len(PALETTE)
