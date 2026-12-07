import sys
from PIL import Image, ImageDraw, ImageFont
OUT = "/home/user/Car-Hunters/docs/renders/"
FB = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
FR = "/usr/share/fonts/opentype/inter/Inter-SemiBold.otf"
big, small = ImageFont.truetype(FB, 64), ImageFont.truetype(FR, 26)
b, a = Image.open("out/f_before.png").convert("RGB"), Image.open("out/f_after.png").convert("RGB")
W, H, HEAD = b.width, b.height, 120
im = Image.new("RGB", (2 * W + 8, H + HEAD), (24, 26, 32))
im.paste(b, (0, HEAD)); im.paste(a, (W + 8, HEAD))
d = ImageDraw.Draw(im)
for x0, title, colr, sub in ((0, "BEFORE", (235, 90, 80), "checker tiles, brick-fin garages, car meet + ~70 small props"),
                             (W + 8, "AFTER", (90, 210, 120), "radial stone plaza, ring road to RUN START, glass showrooms")):
    d.rectangle((x0, 0, x0 + W, HEAD), fill=(24, 26, 32))
    d.rectangle((x0 + 36, 28, x0 + 46, 92), fill=colr)
    d.text((x0 + 64, 20), title, font=big, fill=(255, 255, 255))
    tw = d.textlength(title, font=big)
    d.text((x0 + 64 + tw + 28, 50), sub, font=small, fill=(190, 196, 206))
im.save(OUT + "spawn_before_after.png", optimize=True)
g = Image.open("out/f_garage.png").convert("RGB")
d = ImageDraw.Draw(g)
lab = "AFTER  -  showroom garage front + hub edge"
tw = d.textlength(lab, font=ImageFont.truetype(FB, 34))
d.rounded_rectangle((24, 22, 24 + tw + 40, 82), 12, fill=(24, 26, 32))
d.text((44, 30), lab, font=ImageFont.truetype(FB, 34), fill=(255, 255, 255))
g.save(OUT + "spawn_after_garage.png", optimize=True)
print(im.size, g.size)
