"""New skins, drawn as flat colour maps in the old two-green convention
(A = light armour green, a = dark armour detail). build.py shades them like
every other skin. Writes orig/<name>.png.

Original characters: pirate, bunny (sporty, hoodie), cat, hedgehog
(goggles + scarf), anime girl (school uniform, long skirt), raccoon (mechanic).
"""
import os
import sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))

LEGEND = {
    ".": None,
    "K": (24, 20, 28),          # outline
    "A": (62, 154, 84),         # armour (class colour)
    "a": (40, 123, 62),         # armour dark detail
    "c": (240, 188, 150),       # skin
    "w": (238, 236, 230),       # white
    "e": (26, 30, 46),          # eye / nose dark (just under outline)
    "y": (236, 184, 56),        # gold / amber
    "h": (46, 38, 48),          # hat (black felt tricorn)
    "r": (96, 58, 38),          # brown hair
    "m": (120, 76, 46),         # beard
    "l": (128, 78, 42),         # leather belt
    "f": (66, 62, 98),          # dark trousers / shorts / skirt
    "o": (104, 64, 40),         # boots / shoes
    "p": (236, 146, 168),       # pink
    "R": (204, 52, 56),         # red
    "g": (156, 154, 166),       # grey fur
    "G": (82, 80, 96),          # dark grey fur / mask
    "n": (246, 224, 186),       # cream
    "b": (130, 186, 236),       # light blue (lens)
    "v": (136, 88, 196),        # violet iris
    "N": (48, 50, 92),          # navy hair
    "k": (56, 50, 66),          # dark stockings
    "S": (176, 182, 196),       # steel
    "t": (112, 118, 134),       # dark steel
    "u": (64, 66, 82),          # undersuit (dark grey-blue)
    "H": (172, 74, 46),         # auburn hair
    "T": (198, 164, 112),       # tan (bush hat)
    "q": (150, 126, 92),        # khaki trousers
    "L": (54, 48, 58),          # black leather
    "d": (72, 98, 150),         # denim
    "D": (74, 56, 70),          # shadow inside a hood
    "z": (190, 146, 116),       # stubble
    "Z": (150, 150, 156),       # grey whiskers
    "j": (78, 92, 128),         # mirrored sunglass lens
}

SKINS = {}

SKINS["pirate"] = [
    ".K................K.",
    "KhK.....KKKK.....KhK",
    "KhhK..KKhhhhKK..KhhK",
    "KhhhKKhhhwwwhhKKhhhK",
    ".KhhhhhhwewewhhhhhK.",
    ".KhhhhhhhwhwhhhhhhK.",
    "..KyyyyyyyyyyyyyyK..",
    "...KrrKccccccccccK..",
    "...KrrcKccccccccK...",
    "...KrrccKKKccweccK..",
    "...KrrccKKKcccccccK.",
    "...KrrcccccccccccK..",
    "...KrrmmmmmKKmmmmK..",
    "....KrKmmmmmmmmmK...",
    "....KKAwmmmmmwAK....",
    "...KAAAwwwwwwwAAK...",
    "..KAAAawwwwwwwaAAK..",
    "..KAKAawwwwwwwaKAK..",
    "..KAKAawwwwwwwaKAK..",
    "..KAKAllllyllllKAK..",
    "..KcKAaAAAAAAAaKcK..",
    "..KKKAaAfffffAaKKK..",
    "....KAaKfffffKaK....",
    "....KAaKfffffKaK....",
    "....KKKKffKfffKK....",
    "......KfffKfffK.....",
    "......KfffKfffK.....",
    "......KfffKfffK.....",
    "......KoooKoooK.....",
    ".....KooooKooooK....",
    ".....KooooKoooooK...",
    ".....KKKKKKKKKKKK...",
]

SKINS["bunny"] = [
    ".....KK.KK........",
    "....KwwKwwK.......",
    "....KwpKwpK.......",
    "....KwpKwpK.......",
    "....KwpKwpK.......",
    "....KwpKwpK.......",
    "....KwwKwwK.......",
    "...KKwwwwwwKK.....",
    "..KwwwwwwwwwwK....",
    ".KwwwwwwwwwwwwK...",
    ".KwwwwwwwKewwwK...",
    ".KwwwwwwwKewwwwK..",
    ".KwwwwwwppwwwwpK..",
    "..KwwwwwwwwwKwK...",
    "...KKwwwwwwwwK....",
    "....KAAAAAAAAK....",
    "...KAAAAaAAAAAK...",
    "..KAKAAAaAAAAKAK..",
    "..KAKAAAaAAAAKAK..",
    "..KAKAAAAAAAAKAK..",
    "..KwKAaaaaaaAKwK..",
    "..KKKaaaaaaaaKKK..",
    "....KffffffffK....",
    "....KfffKKfffK....",
    "....KwwwK.KwwK....",
    ".....KwwK.KwwK....",
    ".....KwwK.KwwK....",
    ".....KwwK.KwwK....",
    "....KRRRK.KRRRK...",
    "....KRwwwKKRwwwK..",
    "....KKKKKKKKKKKK..",
]

SKINS["cat"] = [
    "..KK........KK....",
    ".KAAK......KAAK...",
    ".KApAKKKKKKApAK...",
    ".KAAAAAAAAAAAAAK..",
    "KAAAAAAAAAAAAAAAK.",
    "KAAAAAAAAAAAAAAAK.",
    "KAAAAAAweAAAAweAK.",
    "KAAAAAAeeAAAAeeAK.",
    "KAAAAAAAAAnppnAAK.",
    "KAAAAAAAAnnenennK.",
    ".KAAAAAAAAnnnnAK..",
    "..KKAAAAAAAAAAKK..",
    "....KAAAAAAAAK....",
    "...KAAAnnnnAAAK...",
    "..KAAKAnnnnAKAAK..",
    "..KAAKAnnnnAKAAK..",
    "..KAAKAnnnnAKAAK..",
    "..KnnKAAnnAAKnnK..",
    "KKKKKKAAAAAAKKKK..",
    "KAAK.KAAAAAAK.....",
    "KAAK.KAAAAAAAK....",
    "KAAAKKAAAKAAAK....",
    ".KAAAAKAAKAAAK....",
    "..KKKKKAAKAAK.....",
    "......KAAKAAK.....",
    ".....KnnnKnnnK....",
    ".....KnnnKnnnnK...",
    ".....KKKKKKKKKK...",
]

SKINS["hedgehog"] = [
    "........K..K........",
    ".....K.KAKKAK.......",
    "....KAKAAAAAAK......",
    "...KAAAAaAAAaAK.....",
    "..KAAaAAAaAAAAAK....",
    "KKAAAAaAAAAaAKKKK...",
    ".KAaAAAaAaAAKSSSgK..",
    "..KAAaAAAAAKSbbSbSK.",
    "KKAAAAaAaAKSbbSbbSK.",
    ".KAaAAAaAAKnSSSSSnK.",
    "..KAAaAAAAKnnnwennnK",
    "KKAAAAaAaAKnnnwenneK",
    ".KAaAAAAAAKnnnnnneeK",
    "..KAAaAaAAAKnnnnnnK.",
    "KKAAAAAAaAKRRRRRRRK.",
    ".KAaAaAAAKRRRRRRRRRK",
    "..KAAAAaAAKKRRKnnnRK",
    "KKAAaAAAAKnnRKnnnnK.",
    ".KAAAAaAaKnnnnnnKnK.",
    "..KAaAAAAKnnnnnnKnK.",
    "KKAAAAaAAKnnnnnnKK..",
    ".KAAaAAAAAKnnnnnK...",
    "..KKAAAaAAKnnnnK....",
    "....KKKKKKKKnnK.....",
    "......KnnK.KnnK.....",
    ".....KooooK.KooooK..",
    ".....KoooooKKoooooK.",
    ".....KKKKKKKKKKKKKK.",
]

SKINS["anime_girl"] = [
    "......KKKKKK......",
    "....KKNNNNNNKK....",
    "...KNNNNNNNNNNK...",
    "..KNNNNNNNNNNNNK..",
    "..KNNNNNNNNNNNNK..",
    ".KNNNcNNNNcNNNNNK.",
    ".KNNccNNNccNcNNNK.",
    ".KNNcccccccccNNNK.",
    ".KNNcKKccccKKcNNK.",
    ".KNNcevccccevcNNK.",
    ".KNNcwvccccwvcNNK.",
    ".KNNcccccccccNNNK.",
    ".KNNccpcccpccNNNK.",
    ".KNNNccccKcccNNNK.",
    ".KNNNKcccccKNNNNK.",
    ".KNNKwwccccwwKNNK.",
    ".KNKAAwwRRwwAAKNK.",
    ".KNKAAAwRRwAAAKNK.",
    ".KNKAKAAaAAAKAKNK.",
    "..KKAKAAaAAAKAKK..",
    "...KAKAAaAAAKAK...",
    "...KcKAAaAAAKcK...",
    "...KKKffffffKKK...",
    "....KffffffffK....",
    "....KfffffffffK...",
    "...KffffffffffK...",
    "...KfffffffffffK..",
    "...KKKKkkKkkKKKK..",
    ".....KkkK.KkkK....",
    ".....KkkK.KkkK....",
    ".....KkkK.KkkK....",
    "....KoooK.KoooK...",
    "....KooooKKooooK..",
    "....KKKKKKKKKKKK..",
]

SKINS["raccoon"] = [
    "....KK.....KK.......",
    "...KGgK...KgGK......",
    "...KgRRRRRRRggK.....",
    "..KRRRRRRRRRRRK.....",
    ".KRRRRRRRRRRRRRKK...",
    "..KKggggggggggRRRK..",
    "..KgwwwggggggwwwK...",
    ".KgGGGGGgggGGGGGgK..",
    ".KGGGweGGgGGGweGGK..",
    ".KgGGweGGgGGGweGgK..",
    ".KggGGGgggwwGGGwwwK.",
    "..KgggggwwwwwwwwweK.",
    "...KKgggwwwwKKwwKK..",
    "....KwAAwwwwAAwK....",
    "...KgwKAAAAAAKwgK...",
    "..KggKAAyAAyAAKggK..",
    "..KggKAAAAAAAAKggKK.",
    "..KggKAAaAAaAAKGGKSK",
    "..KGGKAAaAAaAAKKSSSK",
    "KKKKKKAAAAAAAAK.KSK.",
    "KgGgK.KAAAAAAAK.KSK.",
    "KGgGgKKAAAKAAAK.KSK.",
    ".KgGgGKAAAKAAAK.KSK.",
    "..KKGgKAAAKAAAK.KSSK",
    "....KKKAAKKAAAK.KKK.",
    "......KGGK.KGGK.....",
    ".....KGGGK.KGGGK....",
    ".....KGGGGKKGGGGK...",
    ".....KKKKKKKKKKKK...",
]


SKINS["knight"] = [
    "......KKK...........",
    ".....KAAAK..........",
    "....KAAaAAK.........",
    "...KAAaKKKKKK.......",
    "..KAAaKSSSSSSKK.....",
    "..KAaKSSSSSSSSSK....",
    "..KAKSSSSSSSSSSSK...",
    "...KSSSSSSttttttttK.",
    "...KSSSSSSSKeeeeeK..",
    "...KSSSSSSSttttttK..",
    "...KSSSSSSSSSeSeSK..",
    "...KSSSSSSSSSSSSSK..",
    "....KSSSSSSSSSSSK...",
    "....KKKSSSSSSSKKK...",
    "...KSSSKKKKKKKSSSK..",
    "..KSSSSKAAAAAKSSSSK.",
    "..KSSSKAAAyAAAKSSSK.",
    "..KgKAAAyyyyyAAAKgK.",
    "..KgKAAAAAyAAAAAKgK.",
    "..KgKAAAAAyAAAAAKgK.",
    "..KSKlllllyllllllKSK",
    "..KSKAAAAAAAAAAAKSK.",
    "..KKKAAAAAKAAAAAKKK.",
    "....KAAAAKgKAAAAK...",
    "....KKAAAKgKAAAKK...",
    "......KSSSKSSSK.....",
    "......KSSSKSSSK.....",
    "......KStSKStSK.....",
    "......KSSSKSSSK.....",
    ".....KSSSSKSSSSK....",
    ".....KttttKtttttK...",
    ".....KKKKKKKKKKKK...",
]

SKINS["trooper"] = [
    "...K................",
    "...SK..KKKKK........",
    "...SKKKAAAAAKK......",
    "...KAAAAAAAAAAK.....",
    "...KAAAAAAAAAAAK....",
    "..KAAaAAAAAAAAAAK...",
    "..KAAaAAAKKKKKKKKK..",
    "..KAAaAAKbbbbbbwbK..",
    "..KAAaAAKbbbbbbbbK..",
    "..KSSaAAAKKKKKKKKK..",
    "..KSSaAAAAAAAAAAK...",
    "...KAAaAAAAAAuuuK...",
    "...KAAAaAAAAAuSuK...",
    "....KKAAAAAAAKKK....",
    "...KKKKuuuuuKKKK....",
    "..KAAAAKAAAAAKAAAAK.",
    "..KAAAaKAAbAAKaAAAK.",
    "..KuKKAAAbbbAAAKKuK.",
    "..KuKaAAAAAAAAAaKuK.",
    "..KuKuaAAAAAAAauKuK.",
    "..KuKSSSSSySSSSSKuK.",
    "..KGKuuuuuuuuuuuKGK.",
    "..KKKAAAAAKAAAAAKKK.",
    "....KAAAAKuKAAAAK...",
    "....KKaAAKuKAAaKK...",
    "......KuuuKuuuK.....",
    "......KAAAKAAAK.....",
    "......KuuuKuuuK.....",
    "......KuuuKuuuK.....",
    ".....KSSSSKSSSSK....",
    ".....KGGGGKGGGGGK...",
    ".....KKKKKKKKKKKK...",
]

SKINS["rogue"] = [
    "......KKKK..........",
    "....KKAAAAKK........",
    "...KAAAAAAAAKK......",
    "..KAAaAAAAAAAAK.....",
    "..KAaAAAAAAAAAAK....",
    ".KAaAAAAAAAAAAAAK...",
    ".KAaAAAAKKKKKKKAAK..",
    ".KAaAAAKHHHHHHHDKAK.",
    ".KAaAAKHHHHHHHccDKK.",
    ".KAaAAKHHcccKKcccK..",
    ".KAaAAKHHcccweccccK.",
    ".KAaAAKHHccccccccK..",
    ".KAaAAKHHcccccpcK...",
    "..KAaAKHHKcccccK....",
    "..KAaAKHHHKKKKK.....",
    "..KAAAKHHLLLLLKAK...",
    "..KAAKHHLLLLLLLKAK..",
    "..KAKLKHLLLwLLLLKLK.",
    "..KAKLKLLLLwLLLLKLK.",
    "..KAKLKLLLLwLLLLKLK.",
    "..KAKcKllllllySlKcK.",
    "..KAKKKffffffffSKKK.",
    "..KAAAKffffffffKK...",
    "...KAAKffffKfffK....",
    "....KKKkkkKkkkK.....",
    "......KkkkKkkkK.....",
    "......KoooKoooK.....",
    "......KoooKoooK.....",
    "......KoooKoooK.....",
    ".....KooooKooooK....",
    ".....KooooKoooooK...",
    ".....KKKKKKKKKKKK...",
]

SKINS["adventurer"] = [
    "......KKKKKK........",
    ".....KTTTTTTK.......",
    ".....KTTTTTTTK......",
    "....KllllllllK......",
    "..KKTTTTTTTTTTKKK...",
    ".KTTTTTTTTTTTTTTTK..",
    "..KKKrrrKKKKKKKKKKK.",
    "....KrrcccccccccK...",
    "....KrrccccccweccK..",
    "....KrcKcccccwecccK.",
    "....KrcccccccccccK..",
    "....KrrcccccczzzK...",
    ".....KKccccczzzK....",
    ".......KKKKKKKK.....",
    "....KKARRRRRRAKK....",
    "...KAAAKRRRRKAAAK...",
    "..KAAAaAlAAAAaAAAK..",
    "..KAKAaAAlAAAaKAK...",
    "..KcKAaAAAlAAaKcK...",
    "..KcKAaAAAAlAaKcK...",
    "..KcKlllllllllKcK...",
    "..KKKqqqqqqlolKKK...",
    "....KqqqqqqlllK.....",
    "....KqqqqqqqqqK.....",
    "....KKqqqqKqqqKK....",
    "......KqqqKqqqK.....",
    "......KqqqKqqqK.....",
    "......KqqqKqqqK.....",
    "......KoooKoooK.....",
    ".....KooooKooooK....",
    ".....KooooKoooooK...",
    ".....KKKKKKKKKKKK...",
]

SKINS["army"] = [
    "......KKKKKKK.......",
    "....KKAAAAAAAKK.....",
    "...KAAaAAAAaAAAK....",
    "..KAAAAAAaAAAAAAK...",
    "..KAaAAAAAAAAaAAAK..",
    ".KAAAAAaAAAAAAAAAAK.",
    ".KKKKKKKKKKKKKKKKKK.",
    "...KrlccccccccccK...",
    "...KrlccccccweccK...",
    "...KclcccccceeccccK.",
    "...KcclccccccccccK..",
    "....KclcccczzzzcK...",
    "....KKclczzKKzzK....",
    "......KKzzzzzzK.....",
    "....KKAaKcccKaAKK...",
    "...KAAAaAKcKAAaAAK..",
    "..KAAaAAAAaSAAAAAAK.",
    "..KAKaAAaAASAaAAKAK.",
    "..KAKAAAAaAAAAaAKAK.",
    "..KAKaaAAAAaaAAAKAK.",
    "..KcKllllllyllllKcK.",
    "..KKKAAaAAAAAaAAKKK.",
    "....KAAAAaKAAAAK....",
    "....KaAAAAKAaAAK....",
    "....KKAAaKKAAAKK....",
    "......KAAAKaAAK.....",
    "......KAaAKAAaK.....",
    "......KAAAKAAAK.....",
    "......KLLLKLLLK.....",
    ".....KLLLLKLLLLK....",
    ".....KLLLLKLLLLLK...",
    ".....KKKKKKKKKKKK...",
]

SKINS["biker"] = [
    ".......KKKKKK.......",
    ".....KKAAAAAAKK.....",
    "....KAAAAAAAAAAK....",
    "...KAAAAAAAAAAAK....",
    "...KAAAAAAAAAAAAK...",
    "..KAAAAAAAAAAAAAAKK.",
    "..KaKKKKKKKKKKKKAaK.",
    "..KaKcccccccccccKaK.",
    "..KAKccccccccccccK..",
    "...KccccKjjjKwjjK...",
    "...KcKccKKKKKKKcccK.",
    "...KcccccccccccccK..",
    "....KccccZZZZZZZK...",
    "....KcccZZZKKZZZK...",
    ".....KKKZZZZZZZK....",
    "...KLLLLKKZZZKLLLK..",
    "..KLLLLLLAAAAALLLLK.",
    ".KLLLLLLAAAAAAALLLLK",
    ".KLLKLLLAAAAAAALKLLK",
    ".KLLKLLLAAAAAAALKLLK",
    ".KLLKLLLllllyllKLLK.",
    ".KccKLLLddddddLKccK.",
    ".KKKKKKKddddddKKKKK.",
    "......KddddKdddK....",
    "......KddddKdddKS...",
    "......KddddKdddKS...",
    "......KddddKdddK....",
    "......KddddKdddK....",
    ".....KLLLLLKLLLLK...",
    ".....KLLLLLKLLLLLK..",
    ".....KLLLLLKLLLLLLK.",
    ".....KKKKKKKKKKKKKK.",
]


def main():
    out = os.path.join(HERE, "orig")
    os.makedirs(out, exist_ok=True)
    only = set(sys.argv[1].split(",")) if len(sys.argv) > 1 else None
    for name, rows in SKINS.items():
        if only and name not in only:
            continue
        w = max(len(r) for r in rows)
        im = Image.new("RGBA", (w, len(rows)), (0, 0, 0, 0))
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                col = LEGEND[ch]
                if col:
                    im.putpixel((x, y), col + (255,))
        im.save(os.path.join(out, name + ".png"))
        print(name, im.size)


if __name__ == "__main__":
    main()
