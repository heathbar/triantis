"""The ocean act's key colours: 32 anchor colours in hue-shifted ramps.

These are anchors for grade.py, not a limit: art keeps thousands of colours
and the grade pulls it into one look (family hues, the INK floor, the foam
ceiling, the shadow and highlight tints). New art should start from these.

The act is a reef seen from above through deep blue water: light comes from
the top left, filtered down through the surface, so highlights lean aqua
and shadows sink into navy. Ramps run from a cool shadow to a lighter,
slightly warmer top and share the two darkest colours (INK, SHADOW): a deep
navy-black, never pure black.

  ink     the darkest shade of everything (the grade's floor)
  water   the deep blue of the act: the ground's tint, the swordfish, the
          shrimp, the sea mine, the hermit crab's shell
  teal    sea-glass cyan: fan coral, the crab's legs, caustic light, foam
  sand    the sea floor under the water, shells, the tuna's belly
  kelp    seaweed, the green tang, moss on the rocks and the shop roof
  coral   red-orange coral, the clownfish, the seahorse, the lighthouse roof
  gold    the tube sponge, the urchin, brass on the door
  violet  purple coral, the lilac rocks
  stone   the basalt wall cobbles, grey boulders; its top is sea foam
  wood    the shipwreck, the dock, the fence logs
"""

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
TOP = RAMPS["stone"][-1]        # the grade's ceiling: sea foam, not white
HIGHLIGHT = RAMPS["teal"][-1]   # split-tone tint for highlights: light through water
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
