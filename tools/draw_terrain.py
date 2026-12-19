"""Исходник пиксельной графики ландшафта. Запуск из корня проекта с Pillow."""
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw

out = Path("art/terrain")
out.mkdir(parents=True, exist_ok=True)
rng = Random(501)
pick = rng.choice
ri = rng.randint


def tint(hexval, shift=0):
    return tuple(max(0, min(255, int(hexval[i:i+2], 16)+shift)) for i in (0, 2, 4))


atlas = Image.new("RGBA", (512, 32))
for j in range(8):
    im = Image.new("RGBA", (64, 32))
    d = ImageDraw.Draw(im)
    field = j < 4
    offset = [-1, 0, 3, 5, -2, 3, 0, 7][j]
    base = "96b750" if field else "45754a"
    d.rectangle((0, 0, 63, 31), tint(base, offset))
    for k in range(115):
        x, y = ri(0, 63), ri(0, 31)
        w = ri(1, 8) if k < 18 else ri(1, 3)
        tone = tint(base, offset+ri(-12, 12))
        d.line((x, y, x+w, y), tone)
        if w > 3:
            d.line((x+1, y+1, x+w-2, y+1), tone)
    for k in range(15):
        x, y = ri(2, 61), ri(1, 30)
        d.line((x-1, y, x+1, y), tint(base, -23))
        d.point((x, y-1), tint(base, 29))
        d.point((x+2, y-1), tint(base, 16))
    for k in range(pick([2, 4, 6])):
        x, y = ri(9, 55), ri(7, 24)
        d.point((x, y), pick(["#ffdf67", "#fff4c4", "#e8d34e"] if field else ["#8cb960", "#b2cb6a"]))
    for y in range(32):
        width = 1+2*min(y, 31-y)
        for x in range(32-width):
            im.putpixel((x, y), (0, 0, 0, 0))
            im.putpixel((63-x, y), (0, 0, 0, 0))
    atlas.paste(im, (64*j, 0))
atlas.save(out/"atlas.png")

evergreen = ["#122f35", "#164237", "#1a553b", "#277044", "#3f8847", "#70a54b", "#b0c951"]
blue = ["#0f2c37", "#123e40", "#195548", "#246c56", "#38865d", "#55a365", "#86bd62"]
gold = ["#523e30", "#874731", "#ae642e", "#d0842b", "#e6a438", "#ffd258", "#ffe795"]
leaf = ["#213e30", "#285237", "#397338", "#599238", "#7eaa39", "#abcd46", "#d9e868"]


def trunk(x, y, h, r):
    d.ellipse((x-r, y-2, x+int(r*1.35), y+4), (13, 37, 38, 125))
    d.polygon([(x-4, y+1), (x-2, y-5), (x-1, y-h), (x+1, y-h), (x+2, y-3), (x+4, y)], "#282e2b")
    d.line((x-1, y-1, x-1, y-h+5), "#936336")
    d.line((x, y-1, x, y-h+3), "#624032")


def fir(x, y, h, pal):
    r = int(h*0.26)
    trunk(x, y, h, r)
    for tier in range(5, 0, -1):
        cy = y-h+int(h*(0.14*tier+0.12))
        span = int(r*(0.19*tier+0.1))
        top = max(y-h, cy-int(h*0.36))
        for side in [1, -1]:
            pts = [(x, top), (x+side*(span-4), cy-6), (x+side*span, cy-2)]
            for a in range(span, -1, -2):
                pts.append((x+a*side, cy+int((span-a)*0.27)+ri(-2, 1)))
            d.polygon(pts, pal[0])
            d.polygon([(a, b-2) for a, b in pts], pal[2 if side == 1 else 3])
            for i in range(0, span, 2):
                tx = x+side*i
                ty = cy-4+int((span-i)*0.22)+ri(-2, 0)
                color = pal[ri(2, 4) if side > 0 else ri(3, 5)]
                d.line((tx-side*2, ty-3, tx, ty, tx+side*2, ty+1), color, 2)
                d.line((tx-1, ty, tx, ty+2), color)
                if side < 0:
                    d.point((tx-1, ty-2), pal[ri(4, 6)])
    d.line((x, y-h-2, x, y-h+5), pal[4])


def crown(x, y, r, pal):
    for k in range(30):
        a = ri(-r, r)
        b = ri(-r+abs(a)//2, r-abs(a)//2)
        cx, cy = x+a, y+b
        rad = ri(3, max(4, r//2+2))
        tone = max(1, min(4, 2-(a+b)//max(2, r)))
        d.ellipse((cx-rad, cy-rad, cx+rad, cy+rad), pal[0])
        d.ellipse((cx-rad, cy-rad-1, cx+rad-1, cy+rad-2), pal[tone])
        d.ellipse((cx-rad, cy-rad-2, cx+1, cy+1), pal[tone+1])
        for i in range(5):
            u, v = cx+ri(-rad, 0), cy+ri(-rad-1, 0)
            d.line((u, v, u+1, v), pal[tone+ri(0, 2)])


def oak(x, y, h, pal):
    trunk(x, y, h, 14)
    crown(x, y-int(h*0.54), int(0.26*h), pal)
    crown(x-2, y-int(h*0.77), int(0.18*h), pal)


def rock(x, y, r):
    d.polygon([(x-r, y), (x-r+2, y-r//2), (x, y-r), (x+r-2, y-r+2), (x+r, y-1),
               (x+1, y+1)], "#344243")
    d.polygon([(x-r+1, y-1), (x-r+3, y-r//2), (x, y-r), (x+1, y-r//2), (x, y)], "#819084")
    d.line((x-r+3, y-r//2, x, y-r, x+r-2, y-r+2), "#b6bc9d")


for i in range(8):
    im = Image.new("RGBA", (80, 96))
    d = ImageDraw.Draw(im)
    d.ellipse((16, 71, 68, 87), (15, 41, 31, 78))
    if i == 0:
        fir(43, 78, 71, evergreen)
        fir(26, 81, 37, blue)
    elif i == 1:
        fir(26, 78, 57, evergreen)
        fir(54, 80, 62, blue)
        crown(39, 78, 5, leaf)
    elif i == 2:
        fir(38, 70, 65, blue)
        fir(23, 80, 51, evergreen)
        fir(55, 81, 44, evergreen)
    elif i == 3:
        fir(50, 76, 62, evergreen)
        oak(27, 80, 44, gold)
    elif i == 4:
        oak(22, 75, 43, leaf)
        fir(48, 80, 60, blue)
    elif i == 5:
        rock(43, 77, 12)
        rock(51, 82, 6)
        crown(31, 76, 6, leaf)
    elif i == 6:
        oak(40, 78, 56, leaf)
    else:
        crown(32, 76, 5, evergreen)
        rock(45, 80, 4)
    for j in range(12):
        x, y = ri(19, 62), ri(80, 86)
        d.line((x, y, x-1, y-2), pick(leaf[1:5]))
        d.point((x+1, y-1), pick(leaf[3:]))
    im.save(out/f"tree_{i}.png")
