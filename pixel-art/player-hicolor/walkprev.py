import sys
from PIL import Image
from shaderport import swap
names = sys.argv[1].split(","); S = int(sys.argv[2]) if len(sys.argv) > 2 else 6
col = (0.2, 0.45, 1.0)
rows = []
for n in names:
    st = swap(Image.open(f"out/{n}_walk.png").convert("RGBA"), col)
    idle = swap(Image.open(f"out/{n}.png").convert("RGBA"), col)
    rows.append((idle, st))
cw = max(i.width for i, _ in rows) * S + 12
ch = max(i.height for i, _ in rows) * S + 12
sheet = Image.new("RGBA", (cw * 5, ch * len(rows)), (70, 74, 84, 255))
frames_gif = []
for r, (idle, st) in enumerate(rows):
    sheet.alpha_composite(idle.resize((idle.width * S, idle.height * S), Image.NEAREST), (0, r * ch))
    w = idle.width
    for f in range(4):
        fr = st.crop((f * w, 0, (f + 1) * w, st.height))
        sheet.alpha_composite(fr.resize((w * S, fr.height * S), Image.NEAREST), ((f + 1) * cw, r * ch))
sheet.save("previews/walk.png")
