"""Showcase GIFs for review (not game assets)."""
import os
from PIL import Image
import build as b

BG = (102, 103, 103, 255)
SC = 3


def flat(layer):
    im = Image.new("RGBA", (b.W, b.H), BG)
    im.alpha_composite(layer.image())
    return im


def save(frames, ms, path):
    ims = [f.convert("RGB").resize((f.width * SC, f.height * SC), 0) for f in frames]
    ims[0].save(path, save_all=True, append_images=ims[1:], duration=ms, loop=0)


closed = [b.vault_closed(t) for t in range(4)]
rise, rms = b.rise_frames()
stand = [b.standing("S", k) for k in range(4)]
walk = {fc: b.walk_cycle(fc) for fc in "SNE"}

# 1. story: closed -> stand up -> breathe -> walk toward us
seq, ms = [], []
for _ in range(3):
    seq += closed; ms += [160] * 4
seq += rise; ms += rms
seq += stand; ms += [220] * 4
for _ in range(3):
    seq += walk["S"]; ms += [130] * 8
save([flat(f) for f in seq], ms, os.path.join(b.HERE, "previews", "showcase_story.gif"))

# 2. all four walk directions together (W = E flipped, as the game would)
row = []
for k in range(8):
    im = Image.new("RGBA", (b.W * 4, b.H), BG)
    for i, fc in enumerate("SENW"):
        f = flat(walk["E" if fc == "W" else fc][k])
        if fc == "W":
            f = f.transpose(Image.FLIP_LEFT_RIGHT)
        im.paste(f, (i * b.W, 0))
    row.append(im)
save(row, [130] * 8, os.path.join(b.HERE, "previews", "showcase_walk4.gif"))
print("ok")
