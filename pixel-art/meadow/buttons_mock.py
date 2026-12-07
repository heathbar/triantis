"""Mock of the title screen's main menu in each button look, with labels in
the theme's font colours (Godot's default font is Open Sans SemiBold).
Second button is hovered + focused, third pressed, fourth disabled.

python3 buttons_mock.py -> previews/buttons_mock.png (run buttons_hd.py first)
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

from buttons_hd import OUT, PREV, PAD, tiled, over, HERE

SC = 3                      # screen pixels per texel in the mock
FONT = "/usr/share/fonts/open-sans/OpenSans-Semibold.ttf"
LABELS = ["New Local Game", "New Squads Game", "Controls", "Settings", "Exit"]
STATES = ["normal", "hover", "pressed", "disabled", "normal"]
LOOKS = ["plank", "slab", "bark"]


def load(look, state):
    return np.array(Image.open(os.path.join(OUT, look, "tall-%s.png" % state)).convert("RGBA"))


def main():
    grass = np.array(Image.open(os.path.join(HERE, "..", "..", "assets", "meadow", "environment",
                                             "background-1.png")).convert("RGBA"))
    W, H = 640, 220
    canvas = grass[600:600 + H, 900:900 + W].copy()
    col = W // 3
    spots = []
    for i, look in enumerate(LOOKS):
        x0 = i * col + (col - (192 + 2 * PAD)) // 2
        for j, state in enumerate(STATES):
            img = tiled(load(look, state), 192)
            y0 = 8 + j * 42
            over(canvas, img, x0, y0)
            if state == "hover":
                over(canvas, tiled(load(look, "focus"), 192), x0, y0)
            spots.append((x0 + img.shape[1] / 2, y0 + PAD + 14 + (1 if state == "pressed" else 0), LABELS[j], state))
    big = Image.fromarray(np.repeat(np.repeat(canvas, SC, 0), SC, 1), "RGBA")
    d = ImageDraw.Draw(big)
    font = ImageFont.truetype(FONT, int(80 / 5 * SC * 0.92))
    for cx, cy, text, state in spots:
        fill = {"disabled": (217, 204, 184, 128), "pressed": (255, 230, 178)}.get(state, (255, 240, 204))
        if state == "hover":
            fill = (255, 250, 230)
        layer = Image.new("RGBA", big.size)
        ImageDraw.Draw(layer).text((cx * SC, cy * SC), text, font=font, fill=fill, anchor="mm",
                                   stroke_width=int(14 / 5 * SC / 2 + 0.5), stroke_fill=(51, 28, 10, fill[3] if len(fill) > 3 else 255))
        big = Image.alpha_composite(big, layer)
    big.save(os.path.join(PREV, "buttons_mock.png"))


if __name__ == "__main__":
    main()
