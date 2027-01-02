"""The stat icons in the player HUD's augment strip (game/ui/augment_strip.gd).

python3 pixel-art/augments/build.py [--install]
"""
import shutil
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
OUT = HERE / "out"
ASSETS = ROOT / "assets" / "ui" / "augments"

sys.path.insert(0, str(HERE.parent / "mage-flamethrower"))
from build import from_map, hexc, outline  # noqa: E402

SIZE = 13
INK = hexc("#181425")
BRASS = {"Y": hexc("#fff0a0"), "y": hexc("#fec043"), "o": hexc("#d9822b"), "b": hexc("#8a4a1f")}
STEEL = {"W": hexc("#ffffff"), "s": hexc("#c0cbdc"), "g": hexc("#8b9bb4"), "d": hexc("#5a6988")}
WOOD = {"h": hexc("#b86f50"), "H": hexc("#733e39")}
FLAME = {"R": hexc("#ff6a3d"), "r": hexc("#c43a1a")}
BLUE = {"C": hexc("#9be7ff"), "c": hexc("#3fa7e8"), "k": hexc("#1f62b0")}
GREEN = {"L": hexc("#d6ff9e"), "l": hexc("#7be04a"), "m": hexc("#3a9a3c")}

ICONS = {
    "fire_rate": ([
        "............",
        "......YYs...",
        "..r.RRyyyW..",
        "......oos...",
        "............",
        "...YYs......",
        ".rRyyyW.....",
        "...oos......",
        "............",
        "......YYs...",
        "..r.RRyyyW..",
        "......oos...",
    ], {**BRASS, **STEEL, **FLAME}),
    "ranged_damage": ([
        "............",
        "........sW..",
        ".......ssWs.",
        "......dgssW.",
        ".....YYdgss.",
        "....YyyYdg..",
        "...YyyyoY...",
        "..Yyyyoo....",
        ".byyyoo.....",
        ".bbyoo......",
        "..bbo.......",
        "............",
    ], {**BRASS, **STEEL}),
    "melee_damage": ([
        "............",
        "........sWW.",
        ".......sWsW.",
        "......sWsg..",
        ".....sWsg...",
        "....sWsg....",
        ".yosWsg.....",
        "..yosg......",
        "...yo.......",
        "..hHyo......",
        ".hH..y......",
        "............",
    ], {**BRASS, **STEEL, **WOOD}),
    "armor": ([
        "............",
        ".....ss.....",
        ".ssssCCssss.",
        ".sCCCCccccg.",
        ".sCcccccckg.",
        ".sCcccccckg.",
        ".sCcccccckg.",
        ".sCccccckkg.",
        "..sccccckg..",
        "...scckkg...",
        "....sggg....",
        "............",
    ], {**STEEL, **BLUE}),
    "speed": ([
        "............",
        ".LL...LL....",
        ".lLL..lLL...",
        "..lLL..lLL..",
        "...lLL..lLL.",
        "....lLL..lLL",
        "....mll..mll",
        "...mll..mll.",
        "..mll..mll..",
        ".mll..mll...",
        ".mm...mm....",
        "............",
    ], GREEN),
}



def main():
    OUT.mkdir(exist_ok=True)
    made = {}
    for name, (rows, key) in ICONS.items():
        made[name] = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        made[name].paste(from_map(rows, key))
        made[name] = outline(made[name], INK)
    sheet = Image.new("RGBA", ((SIZE + 1) * len(made) + 1, SIZE + 2), (70, 90, 60, 255))
    for i, (name, img) in enumerate(made.items()):
        img.save(OUT / f"{name}.png")
        sheet.alpha_composite(img, (1 + (SIZE + 1) * i, 1))
        if "--install" in sys.argv:
            ASSETS.mkdir(exist_ok=True)
            shutil.copy(OUT / f"{name}.png", ASSETS / f"{name}.png")
    sheet.resize((sheet.width * 16, sheet.height * 16), Image.NEAREST).save(HERE / "preview.png")


main()
