"""The three face-on pictures look like posters stuck to the floor on their
own, so they're made into solid cases lying on it. Some plain rows are left
out to make room for the case's front.

python3 cases_hd.py
"""
import os
import numpy as np
from PIL import Image

import pixr
from grade import grade, srgb_to_linear, linear_to_srgb
from misc_hd import brushed, lin, noise, save, PREV
from palette import RAMPS, INK, hex_rgb
from upgrade import photo_upgrade

HERE = os.path.dirname(os.path.abspath(__file__))
ORIG = os.path.join(HERE, "orig", "environment")
C, S, RU, O = (RAMPS[k] for k in ("concrete", "steel", "rust", "olive"))
SIZE, FRONT = 64, 8
# As on the walls: ActTheme.SUNLIT "robot".
SUN = np.array([0.84, 0.93, 1.0]) * 255
TOP, LEFT, RIGHT = 0.4, 0.22, 0.28

DROP = {"a": [22, 23, 24, 40, 41, 61, 62, 63], "b": [1, 23, 24, 25, 43, 48, 49, 61], "c": list(range(52, 60))}
PHOTO = {"a": {"grain": 0.05, "grain_sigma": (0.4, 2.0), "relief": 0.36},
         "b": {"grain": 0.05, "grain_sigma": (0.4, 2.0), "relief": 0.36},
         "c": {"grain": 0.06, "grain_sigma": (0.5, 0.5)}}
STEEL = {"a": lin(C[3]) * 0.7, "b": lin("#33353f"), "c": lin(S[2]) * 0.65}


def front(letter, rng):
    h, w = FRONT, SIZE
    y, x = np.mgrid[0:h, 0:w].astype(int)
    shade = np.array([1.35, 0.3, 0.46, 0.5, 0.48, 0.44, 0.32, 0.12])[:, None]
    albedo = STEEL[letter] * (shade * brushed(rng, (h, w), (1.5, 1.0), 0.06))[..., None]
    dark = lin(INK) * 0.6

    def put(mask, colour):
        albedo[mask] = colour

    feet = ((x >= 5) & (x <= 11)) | ((x >= 52) & (x <= 58))
    if letter == "a":
        put((y == 7) & ~feet, dark)
        put((y >= 6) & feet, lin(INK) * 1.4)
        put((y >= 3) & (y <= 5) & (x >= 24) & (x <= 40) & (x % 2 == 0), dark)
        for at in (14, 48):
            put((abs(x - at) <= 1) & (abs(y - 4) <= 1), STEEL["a"] * 0.75)
            put((x == at) & (y == 4), dark)
    elif letter == "b":
        put((y == 7) & ~feet, dark)
        put((y >= 3) & (y <= 5) & (x >= 8) & (x <= 55) & (x % 4 < 2), dark)
    else:
        put(((x >= 9) & (x <= 21) | (x >= 42) & (x <= 54)) & (y >= 3), dark)
        rust = (noise(rng, (h, w), 1.0) > 1.0) & (y >= 1) & (y <= 6)
        albedo[rust] = albedo[rust] * 0.6 + lin(RU[1]) * 0.12
    for at in (2, 61):
        put((x == at) & (y == 3), STEEL[letter] * 0.9)
    g = np.clip((y - 3) / 5 + 0.3 * noise(rng, (h, w), (0.8, 2.0)), 0, 1) * 0.25
    albedo = albedo * (1 - g[..., None]) + lin(O[0]) * 0.4 * g[..., None]
    return linear_to_srgb(albedo)


def case(letter):
    name = "block-2" + letter
    picture = np.array(Image.open(os.path.join(ORIG, name + ".png")).convert("RGBA"))
    picture = np.delete(picture, DROP[letter], axis=0)
    face = photo_upgrade(picture, seed=sum(map(ord, name)), base_dirt=0.05, **PHOTO[letter])[..., :3].astype(float)
    # As the game puts it on the walls'.
    face[0] += (SUN - face[0]) * TOP
    face[1:, 0] += (SUN - face[1:, 0]) * LEFT
    face[:, -2:] += (np.array(hex_rgb(INK), float) - face[:, -2:]) * RIGHT
    rgb = np.concatenate([face, front(letter, np.random.default_rng(ord(letter)))])
    img = np.full((SIZE, SIZE, 4), 255, np.uint8)
    img[..., :3] = np.clip(np.round(grade(rgb.reshape(-1, 3)).reshape(SIZE, SIZE, 3)), 0, 255)
    return save(img, name)


def main():
    cases = [case(letter) for letter in "abc"]
    pixr.save(np.repeat(np.repeat(np.concatenate(cases, 1), 6, 0), 6, 1), os.path.join(PREV, "hd_cases.png"))
    print("drew block-2a..c")


if __name__ == "__main__":
    main()
