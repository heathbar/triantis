"""The robot act's key colours: 32 anchor colours in hue-shifted ramps.

These are anchors for grade.py, not a limit: art keeps thousands of colours
and the grade pulls it into one look (family hues, the INK floor, the
ceiling, the shadow and highlight tints). New art should start from these.

The act is a cold underground robot works: poured concrete floors under
fluorescent tubes, gunmetal machines, hazard paint, rust bleeding from
bolts, and the robots' LEDs and paintwork. Light comes from the top left;
shadows sink into a blue-violet black (the user's wall outline, #262854,
was this hue), highlights lean a little cyan (fluorescent light).

  ink       the darkest shade of everything (the grade's floor)
  concrete  the floor slabs and lane walls: neutral grey, a touch cool
  steel     slate-blue gunmetal: the Vault, grates, doors, hatches
  hazard    hazard-stripe yellow, the vault's trim, the pineapple rocket
  rust      rust bleeding from bolts, copper pipes, the vault's furnace eye
  red       LEDs, the shooter robot, the apple walker
  green     CRT phosphor, the golem, the apple's eye
  cyan      status LEDs, the drone, the triangle walker's screen, coolant
  violet    the swarm bugs, the shop roof
  olive     oil and grime: what collects in corners
"""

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
TOP = RAMPS["concrete"][-1]     # the grade's ceiling: pale concrete, not white
HIGHLIGHT = RAMPS["cyan"][-1]   # split-tone tint for highlights: fluorescent light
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
