import sys
from PIL import Image, ImageDraw
S=int(sys.argv[2]) if len(sys.argv)>2 else 14
names=sys.argv[1].split(",")
ims=[Image.open(n if n.endswith('.png') else f"out/{n}.png").convert("RGBA") for n in names]
W=sum(i.width*S+40 for i in ims); H=max(i.height for i in ims)*S+20
sh=Image.new("RGBA",(W,H),(70,74,84,255)); d=ImageDraw.Draw(sh); x0=20
for im in ims:
    big=im.resize((im.width*S,im.height*S),Image.NEAREST); sh.alpha_composite(big,(x0,10))
    for y in range(im.height+1): d.line([(x0,10+y*S),(x0+im.width*S,10+y*S)],fill=(255,255,255,40) if y%4 else (255,255,0,110))
    for x in range(im.width+1): d.line([(x0+x*S,10),(x0+x*S,10+im.height*S)],fill=(255,255,255,40) if x%4 else (255,255,0,110))
    x0+=im.width*S+40
sh.save("previews/grid.png")
