"""The meadow act's key colours: 32 anchor colours in hue-shifted ramps.

These are anchors for grade.py, not a limit: art keeps thousands of colours
and the grade pulls it into one look (family hues, the INK floor, the cream
ceiling, the shadow and highlight tints). New art should start from these.

Light comes from the top left: a warm summer sun. Ramps run from a cool,
blue-green shadow to a warm, yellow-leaning highlight and share the two
darkest colours (INK, SHADOW): a deep moss-black, never pure black.

  ink     the darkest shade of everything (the grade's floor)
  grass   the meadow itself: blades, bushes, frogs, beetles, cabbage leaves
  sage    cooler blue-green: clover, deep leaf shade, moss on the golem
  earth   bare dirt paths, soil, the rabbit, ram and mole, cantaloupe rind
  stone   the wall bricks, boulders, pebbles; its top is the warm cream
  bark    tree trunks, roots, fence posts, the scarecrow's stake
  sun     sunflowers, buttercups, straw, wasps, the warm highlight
  sky     the Fruit Bowl's glaze, the spray water, the odd forget-me-not
  rose    poppies, watermelon flesh, the scarecrow's scarf
  violet  thistle, clover flowers
"""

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
TOP = RAMPS["stone"][-1]        # the grade's ceiling: warm cream, not white
HIGHLIGHT = RAMPS["sun"][-1]    # split-tone tint for highlights: sunlight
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
