"""Quick looks at out/environment/background-1.png: view.py x y w h out [scale] [--player]"""
import sys
from PIL import Image
x, y, w, h = (int(v) for v in sys.argv[1:5])
out = sys.argv[5]
scale = int(sys.argv[6]) if len(sys.argv) > 6 and not sys.argv[6].startswith("--") else 2
im = Image.open("out/environment/background-1.png").convert("RGBA").crop((x, y, x + w, y + h))
if "--player" in sys.argv:
    p = Image.open("../../assets/player/girl.png").convert("RGBA")
    im.alpha_composite(p.crop((0, 0, min(p.size[0], 32), min(p.size[1], 34))), (w // 2, h // 2))
    r = Image.open("orig/enemies/runner-1a.png").convert("RGBA")
    im.alpha_composite(r, (w // 2 + 40, h // 2 + 4))
im.resize((w * scale, h * scale), Image.NEAREST).save(out)
