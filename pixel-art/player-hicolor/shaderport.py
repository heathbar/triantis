"""A port of game/player/armor_swap.gdshader, for previews: keep them in step."""
import colorsys

# Red and blue stay at 35% of green so the shader's greenness test catches every
# step.
KEY_LEVELS = 5
KEY_G0, KEY_GSTEP, KEY_RB = 60, 45, 0.35


def key_color(k):
    g = KEY_G0 + KEY_GSTEP * k
    rb = round(g * KEY_RB)
    return (rb, g, rb, 255)


BASE_LEVEL = 3.0
SHADOW_HUE = 0.70
LIGHT_HUE = 0.14
HUE_STEP = 0.02
VALUE_STEP = 0.22
SAT_STEP = 0.10
WHITE_TINT = 0.09


def _toward(h, target, amount):
    d = (target - h + 0.5) % 1.0 - 0.5
    step = min(abs(d), amount)
    return (h + step * (1 if d >= 0 else -1)) % 1.0


def ramp_color(armor, level):
    h, s, v = colorsys.rgb_to_hsv(*armor)
    d = level - BASE_LEVEL
    if d < 0:
        n = -d
        # Grey and white armour has no hue: give its shadows a cool tint
        # instead.
        if s < 0.15:
            h = SHADOW_HUE - 0.08
            s = s + WHITE_TINT * n
        else:
            h = _toward(h, SHADOW_HUE, HUE_STEP * n)
            s = min(1.0, s + SAT_STEP * n)
        v = v * (1.0 - VALUE_STEP * n)
        return colorsys.hsv_to_rgb(h, s, v)
    # Bright colours can't gain value, so they mix toward a warm white instead.
    h2 = _toward(h, LIGHT_HUE, HUE_STEP * d) if s >= 0.15 else h
    s2 = s * (1.0 - 0.35 * d)
    v2 = min(1.0, v + 0.25 * d)
    r, g, b = colorsys.hsv_to_rgb(h2, s2, v2)
    w = max(0.0, (v + 0.25 * d) - 1.0) * 1.6
    return tuple(c + (wc - c) * min(1.0, w) for c, wc in zip((r, g, b), (1.0, 0.98, 0.88)))


def swap(img, armor):
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if g - max(r, b) >= 30:
                level = max(0.0, min(4.0, (g - KEY_G0) / KEY_GSTEP))
                c = ramp_color(armor, level)
                px[x, y] = tuple(round(255 * t) for t in c) + (a,)
    return out
