"""The robot act's colour grade: one look shared by every asset in the act.

Same formula as pixel-art/junkyard/grade.py (ActTheme._apply_grade mirrors
it); only the anchors (palette.py) and the strengths (STRENGTHS) differ.
The robot works are mostly grey concrete and gunmetal with loud robots and
LEDs on top, so it keeps the meadow's chroma and hue pull, and tones
shadows blue-violet and highlights faintly cyan (fluorescent tubes).

Art keeps its full colour depth (thousands of colours); what makes it
cohesive is that every pixel goes through the same grade:
  - lightness keeps its contrast; only the ends bend softly: nothing goes
    darker than about INK (blue-black), nothing brighter than pale concrete
  - hues are pulled toward the act's colour families (palette.FAMILIES)
  - chroma gets a soft knee so neon paint calms down but stays vivid
  - split toning: shadows lean toward SHADOW's blue, highlights toward cyan

All in OKLab. grade(rgb) takes and returns float RGB 0-255, any shape (..., 3).
"""
import numpy as np

from palette import RAMPS, INK, SHADOW, TOP, HIGHLIGHT, FAMILIES, hex_rgb


def srgb_to_linear(c):
    c = np.asarray(c, np.float64) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def linear_to_srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055) * 255.0


M1 = np.array([[0.4122214708, 0.5363325363, 0.0514459929],
               [0.2119034982, 0.6806995451, 0.1073969566],
               [0.0883024619, 0.2817188376, 0.6299787005]])
M2 = np.array([[0.2104542553, 0.7936177850, -0.0040720468],
               [1.9779984951, -2.4285922050, 0.4505937099],
               [0.0259040371, 0.7827717662, -0.8086757660]])
M2_INV = np.linalg.inv(M2)
M1_INV = np.linalg.inv(M1)


def to_oklab(rgb):
    return np.cbrt(srgb_to_linear(rgb) @ M1.T) @ M2.T


def from_oklab(lab):
    lms = lab @ M2_INV.T
    return linear_to_srgb((lms ** 3) @ M1_INV.T)


def _lch(hexes):
    lab = to_oklab(np.array([hex_rgb(h) for h in hexes], float))
    return lab[:, 0], np.hypot(lab[:, 1], lab[:, 2]), np.arctan2(lab[:, 2], lab[:, 1])


# The act's colour families: the hue of each ramp's mid-tones.
FAMILY_HUES = []
for name in FAMILIES:
    ramp = RAMPS[name]
    _, c, h = _lch(ramp[len(ramp) // 3: len(ramp) - len(ramp) // 3 or None])
    FAMILY_HUES.append(float(np.angle(np.sum(c * np.exp(1j * h)))))
FAMILY_HUES = np.array(FAMILY_HUES)

L_INK = float(_lch([INK])[0][0])
L_TOP = float(_lch([TOP])[0][0])
SHADOW_TINT = to_oklab(np.array([hex_rgb(SHADOW)], float))[0, 1:]       # blue-violet
HIGHLIGHT_TINT = to_oklab(np.array([hex_rgb(HIGHLIGHT)], float))[0, 1:]  # fluorescent

# The act's strengths (ActTheme.GRADES copies them; the junkyard's are the
# defaults there: 0.35, 0.92, 0.1, 0.55).
STRENGTHS = dict(hue_pull=0.25, chroma_scale=0.95, chroma_knee=0.12, tone=0.45)


def grade(rgb, hue_pull=STRENGTHS["hue_pull"], chroma_scale=STRENGTHS["chroma_scale"],
          chroma_knee=STRENGTHS["chroma_knee"], tone=STRENGTHS["tone"]):
    rgb = np.asarray(rgb, np.float64)
    shape = rgb.shape
    lab = to_oklab(rgb.reshape(-1, 3))
    L, a, b = lab[:, 0], lab[:, 1], lab[:, 2]
    C = np.hypot(a, b)
    h = np.arctan2(b, a)
    # Lightness: a mild S-curve, then only the very ends are bent: a soft
    # floor at INK (nothing goes pure black) and a soft ceiling at bone
    # white. Mid-tones keep their contrast.
    t = np.clip(L, 0, 1)
    t = t - 0.025 * np.sin(2 * np.pi * t)
    floor = L_INK * 0.92
    L2 = (t + floor + np.sqrt((t - floor) ** 2 + 0.08 ** 2)) / 2
    L2 = (L2 + L_TOP - np.sqrt((L2 - L_TOP) ** 2 + 0.06 ** 2)) / 2
    # Hue toward the nearest family (weaker for greys, whose hue means little).
    diff = np.angle(np.exp(1j * (FAMILY_HUES[None, :] - h[:, None])))
    nearest = diff[np.arange(len(h)), np.abs(diff).argmin(1)]
    pull = hue_pull * np.clip(C / 0.04, 0, 1)
    h2 = h + nearest * pull
    # Chroma: scaled, soft knee above `chroma_knee`.
    C2 = C * chroma_scale
    over = C2 > chroma_knee
    C2[over] = chroma_knee + (C2[over] - chroma_knee) * 0.6
    a2, b2 = C2 * np.cos(h2), C2 * np.sin(h2)
    # Split toning: shadows blue, highlights cyan; less on strong colours.
    w = tone * np.clip(1 - C2 / 0.12, 0.2, 1)
    shadow_w = np.clip((0.55 - L2) / 0.35, 0, 1) * w * 0.5
    light_w = np.clip((L2 - 0.6) / 0.3, 0, 1) * w * 0.4
    a2 = a2 + (SHADOW_TINT[0] - a2) * shadow_w * 0.5 + (HIGHLIGHT_TINT[0] - a2) * light_w * 0.5
    b2 = b2 + (SHADOW_TINT[1] - b2) * shadow_w * 0.5 + (HIGHLIGHT_TINT[1] - b2) * light_w * 0.5
    out = from_oklab(np.stack([L2, a2, b2], -1))
    return out.reshape(shape)


def grade_image(img, **kw):
    """Grade an RGB or RGBA uint8 array, keeping alpha (kw: grade() strengths)."""
    out = img.copy()
    out[..., :3] = np.clip(np.round(grade(img[..., :3].astype(np.float64), **kw)), 0, 255).astype(np.uint8)
    return out
