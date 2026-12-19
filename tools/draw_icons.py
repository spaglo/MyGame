"""Пиксельные знаки для панелей управления."""
from pathlib import Path
from PIL import Image, ImageDraw

out = Path("art/icons")
out.mkdir(parents=True, exist_ok=True)
ink = "#151a2b"
gold = "#e9ab4e"
sun = "#ffe698"


def icon(name):
    global im, d
    im = Image.new("RGBA", (24, 24))
    d = ImageDraw.Draw(im)
    globals()["key"] = name


def save():
    im.save(out/f"{key}.png")


def poly(pts, fill, border=ink):
    d.polygon(pts, fill, border)


def box(x, y, w, h, color, stroke=None):
    d.rectangle((x, y, x+w-1, y+h-1), color, stroke)


def line(pts, color, w=1):
    d.line(pts, color, w)


icon("crest")
poly([(2, 4), (7, 4), (12, 1), (17, 4), (22, 4), (21, 14), (19, 18), (12, 23), (5, 18), (3, 14)], gold)
poly([(4, 6), (12, 3), (20, 6), (19, 14), (17, 17), (12, 21), (6, 16)], "#194c60")
poly([(12, 4), (19, 7), (18, 14), (12, 20)], "#1b374f", None)
poly([(12, 4), (8, 10), (10, 10), (7, 13), (10, 13), (6, 17), (17, 17), (14, 13), (17, 13),
      (14, 10), (16, 10)], sun, None)
line((12, 6, 12, 18), gold)
line((4, 5, 8, 4, 12, 2, 17, 5), sun)
save()

icon("food")
for x, y in [(10, 12), (16, 17), (5, 17)]:
    d.ellipse((x-3, y-4, x+5, y+5), "#b53727", ink)
    d.ellipse((x-2, y-3, x+3, y+2), "#f05d34")
    box(x-1, y-2, 2, 2, "#ffd788")
    line((x, y-3, x+1, y-6), "#70472c")
    line((x+1, y-5, x+4, y-7), "#b0cf5a", 2)
for i in range(3):
    line((8+i*2, 21, 16+i*2, 3+i), "#884728", 3)
    line((8+i*2, 20, 16+i*2, 3+i), gold)
    for k in range(3):
        x, y = 16+i*2-k, 3+i+k*3
        line((x-1, y+1, x-2, y-1), sun, 2)
        line((x, y+1, x+2, y), "#ffba3a", 2)
save()

icon("wood")
for x, y in [(5, 14), (11, 18), (9, 10)]:
    line((x, y, x+9, y-5), ink, 10)
    line((x, y, x+9, y-5), "#87422a", 8)
    line((x, y-2, x+9, y-7), "#c36c35", 3)
    line((x, y-3, x+8, y-7), "#f1a855")
    d.ellipse((x-4, y-4, x+4, y+4), "#ffe495", ink)
    d.ellipse((x-2, y-2, x+2, y+2), "#d98039", "#aa512a")
    d.point((x, y), "#ffe39b")
save()

icon("people")
for x, y, coat in [(6, 8, "#6a9368"), (17, 8, "#a3473a"), (12, 12, "#388ea8")]:
    box(x-5, y+3, 11, 7, coat, ink)
    box(x-3, y+4, 7, 1, sun)
    box(x-4, y-5, 9, 10, "#743d2b", ink)
    box(x-3, y-2, 7, 5, "#e29c5c")
    box(x-2, y-2, 4, 5, "#ffcf85")
    box(x-2, y-1, 1, 2, ink)
    box(x+2, y-1, 1, 2, ink)
save()

icon("castle")
for x, y in [(2, 9), (15, 9), (8, 4)]:
    box(x, y, 7, 22-y, "#89899b", ink)
    box(x+1, y+1, 3, 20-y, "#e2cfad")
    box(x+2, y+3, 2, 4, ink)
    for i in [0, 3, 6]:
        box(x+i-1, y-2, 2, 3, sun)
box(6, 14, 12, 8, "#e8c599", ink)
box(10, 16, 4, 6, "#473334")
box(11, 2, 7, 3, "#e45b31")
save()

icon("warrior")
poly([(1, 4), (11, 1), (21, 4), (19, 16), (11, 23), (3, 16)], gold)
poly([(4, 6), (11, 3), (18, 6), (17, 15), (11, 20), (5, 15)], "#a2352a")
line((11, 4, 11, 18), "#ffbf5d", 2)
line((5, 9, 16, 9), sun, 2)
save()

icon("lumberjack")
line((5, 21, 17, 3), ink, 5)
line((5, 21, 17, 3), "#e58d43", 3)
poly([(6, 3), (10, 1), (20, 6), (23, 12), (17, 17), (14, 10), (9, 8)], "#94aab6")
line((8, 3, 17, 6, 20, 12, 17, 15), "#f3efd0", 2)
save()

icon("hunter")
line((3, 20, 8, 16, 10, 11, 8, 6, 3, 2), "#d29d58", 3)
line((3, 2, 13, 11, 3, 20), "#f1d294")
line((6, 17, 21, 3), ink, 3)
line((6, 17, 21, 3), "#e8ac63", 2)
poly([(22, 2), (15, 3), (20, 9)], "#dce5d2")
line((12, 11, 15, 15), "#fff0c1")
save()

icon("farmer")
for i in [0, 1, 2]:
    line((8+i, 22, 5+i*7, 3), "#a86432", 2)
    for j in range(3):
        x, y = 5+i*7+(1-i)*j, 3+j*4
        line((x, y+2, x-2, y), gold, 3)
        line((x+1, y+1, x+3, y-1), sun, 2)
save()

icon("book")
box(1, 5, 22, 16, "#824339", ink)
for x, end, page in [(2, 11, "#ffebaf"), (21, 12, "#eace89")]:
    poly([(x, 3), (end, 5), (end, 19), (x, 17)], page, "#b0713d")
    for y in [7, 10, 13]:
        line((x, y, end, y+2), "#b47b4a")
box(13, 4, 3, 12, "#bd4529")
save()

icon("sun")
for x, y in [(1, 12), (12, 1), (4, 4), (20, 4)]:
    line((x, y, 23-x, 23-y), gold, 2)
d.ellipse((3, 3, 20, 20), ink)
d.ellipse((5, 5, 18, 18), "#f69434", sun)
d.ellipse((7, 6, 16, 14), "#ffdb54")
box(8, 8, 4, 2, "#fff5c3")
save()
