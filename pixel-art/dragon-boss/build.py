import sys; sys.path.insert(0, "/home/hp/.claude/skills/pixel-art-studio/scripts")
from pixelstudio import Sprite, ramp, mix

OUT   = "#1a0d14"
RED   = ["#3d0f1e", "#6e1628", "#a3232c", "#d4412f", "#f07a45"]
WING  = ["#2a0f24", "#4a1634", "#6e2241", "#93304c"]
BELLY = ["#8a4a1c", "#c47a2a", "#e8b04a", "#f8e08a"]
HORN  = ["#5c5048", "#9a8c78", "#d8cdb4"]
EYE   = ["#ffe14a", "#ffffff"]
FIRE  = ["#ff7a1a", "#ffd23a"]

s = Sprite(64, 64)

def half():
    s.polygon([(27,24),(8,9),(1,14),(2,26),(5,34),(10,31),(13,38),(18,35),(21,42),(27,36)], WING[1])
    s.polygon([(24,27),(9,13),(4,20),(5,30),(9,28),(12,34),(16,32),(19,38),(24,33)], WING[2], only="opaque")
    s.polygon([(22,27),(10,15),(7,21),(10,25),(15,29),(20,31)], WING[3], only="opaque")
    s.line(27,24,8,9, RED[1]); s.line(26,25,8,10, RED[2])
    s.line(8,10,2,24, RED[1]); s.line(8,10,10,30, RED[1]); s.line(9,11,17,34, RED[1])
    s.px(8,8, HORN[2]); s.px(7,9, HORN[1])
    s.ellipse(17,40,29,55, RED[1])
    s.ellipse(18,40,28,53, RED[2], only=RED[1])
    s.ellipse(19,41,26,48, RED[3], only=RED[2])
    s.rect(18,54,25,57, RED[1])
    for x in (18,21,24): s.px(x,58, HORN[2]); s.px(x,57, HORN[1])
    s.polygon([(25,30),(21,36),(20,42),(23,43),(26,36)], RED[2])
    s.line(24,31,21,40, RED[3])
    for x in (19,21,23): s.px(x,44, HORN[2])
    s.ellipse(22,22,32,52, RED[1])
    s.ellipse(23,22,32,50, RED[2], only=RED[1])
    s.ellipse(25,25,32,46, RED[3], only=RED[2])
    s.rect(27,15,32,25, RED[2])
    s.rect(28,15,32,23, RED[3])
    s.ellipse(22,5,32,17, RED[2])
    s.ellipse(23,5,32,14, RED[3], only=RED[2])
    s.rect(26,6,29,8, RED[4], only=RED[3])
    s.rect(26,14,32,21, RED[2]); s.rect(27,14,32,18, RED[3])
    s.px(26,14, RED[3])
    s.px(29,17, OUT); s.px(29,16, RED[1])
    s.line(23,9,28,11, RED[0]); s.line(23,10,27,12, RED[1])
    s.rect(25,11,27,12, EYE[0]); s.px(25,11, EYE[1])
    s.polygon([(25,7),(27,6),(23,2),(20,0),(21,3)], HORN[1])
    s.line(26,6,22,2, HORN[2]); s.px(20,0, HORN[2])
    s.line(25,8,22,4, HORN[0])
    s.polygon([(23,12),(18,13),(17,16),(23,15)], RED[1])
    s.line(18,14,22,14, RED[2])
    s.polygon([(24,22),(21,19),(25,21)], HORN[1])

half()
s.mirror_x("left")

for i, y in enumerate(range(27, 50, 3)):
    w = 4 if 30 < y < 46 else 3
    s.rect(32-w, y, 31+w, y+1, BELLY[2])
    s.line(32-w, y+2, 31+w, y+2, BELLY[0])
    s.px(32-w+1, y, BELLY[3])
s.rect(27,19,36,22, OUT)
s.rect(28,20,35,21, FIRE[0]); s.rect(30,20,33,20, FIRE[1])
for x in (27,29,34,36): s.px(x,19, HORN[2])
s.px(28,22, HORN[2]); s.px(35,22, HORN[2])
s.rect(28,23,35,23, RED[1])
s.rect(29,23,34,23, RED[2])

for y in range(64):
    for x in range(36, 64):
        c = s.get(x, y)
        if c is None or c[3] == 0: continue
        from pixelstudio import rgba2hex
        h = rgba2hex(c)[:7].lower()
        shade = {RED[4]:RED[3], RED[3]:RED[2], WING[3]:WING[2]}
        if h in shade: s.px(x, y, shade[h])

tail = [(40,52),(44,56),(49,58),(54,57),(58,53),(60,49),(61,45)]
for (x0,y0),(x1,y1) in zip(tail, tail[1:]):
    s.line(x0,y0,x1,y1, RED[1]); s.line(x0,y0-1,x1,y1-1, RED[2]); s.line(x0,y0+1,x1,y1+1, RED[1])
s.polygon([(60,46),(63,42),(58,43)], HORN[1])
s.px(62,42,HORN[2])
for x,y in ((46,55),(51,56),(56,54)): s.px(x,y-2, HORN[1])

s.outline(OUT, where="outside")

s.preview("preview.png", scale=8)
s.save_silhouette("silhouette.png")
s.save_png("dragon.png")
s.save_png("dragon_x6.png", scale=6)
s.stats()
