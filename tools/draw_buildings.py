"""Оригинальные спрайты города 96×104, центр основания (48, 86)."""
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw

out = Path("art/buildings")
out.mkdir(parents=True, exist_ok=True)
rng = Random(23)
ink = "#292436"


def poly(pts, fill, border=ink):
    d.polygon(pts, fill, border)


def line(pts, fill=ink, width=1):
    d.line(pts, fill, width)


def box(x, y, w, h, fill, border=None):
    d.rectangle((x, y, x+w-1, y+h-1), fill, border)


def flag(x, y):
    line((x, y, x, y-15))
    box(x, y-16, 2, 2, "#f7cd63")
    poly([(x+1, y-14), (x+7, y-14), (x+13, y-12), (x+16, y-13),
          (x+12, y-9), (x+15, y-7), (x+7, y-8), (x+1, y-7)], "#bd3230")
    line((x+1, y-13, x+7, y-13, x+11, y-11), "#ff7d43")
    line((x+4, y-12, x+4, y-9), "#ffda77")


def window(x, y):
    box(x-1, y-1, 5, 9, "#fae7ad")
    box(x-1, y, 5, 7, ink)
    box(x, y-1, 3, 7, ink)
    box(x, y, 2, 5, "#f17c2d")
    box(x, y, 1, 4, "#ffe587")
    line((x-2, y+7, x+4, y+7), "#735147")


def masonry(x, y, w, h, dark=False):
    base, mid, light = ("#79738a", "#92899a", "#b8a5a1") if dark else ("#c1aa91", "#d5bea1", "#f7deaf")
    box(x, y, w, h, base, ink)
    for k in range(1, h-2, 4):
        for j in range(1+(k//4 % 2)*3, w-3, 6):
            box(x+j, y+k, min(w-j-1, 5), 3, rng.choice([light, mid, mid, base]))
    line((x+1, y+1, x+1, y+h-2), light)
    box(x+1, y+h-4, w-2, 3, "#615569")
    line((x+1, y+h-4, x+w-2, y+h-4), mid)


def spire(x, y, r, h):
    poly([(x-r-1, y), (x-4, y-h//2), (x, y-h), (x+5, y-h//2), (x+r+1, y), (x, y+3)], "#203660")
    poly([(x-r, y-1), (x, y-h+2), (x+2, y+1)], "#3268a0", None)
    for k in range(3, h-2, 4):
        u = int((h-k)*r/h)
        line((x-u+1, y-k, x, y-k+2, x+u-1, y-k), "#172b51")
        line((x-u+1, y-k-1, x-1, y-k+1), "#59b2d2")
    line((x-r, y-1, x-3, y-h//2, x, y-h+2), "#97e2e4")
    line((x-r, y, x, y+3, x+r, y), "#df9a43")
    box(x-1, y-h, 3, 3, "#ffcb5b", ink)


def tower(x, y, w, h, roof=True):
    r = w//2
    masonry(x-r, y, w, h)
    masonry(x+2, y, r-1, h, True)
    masonry(x-r-1, y-1, w+3, 7)
    line((x-r, y+6, x+r, y+6), "#514251", 2)
    if roof:
        spire(x, y, r+3, w+5)
    else:
        for i in range(-r, r, 5):
            box(x+i-1, y-4, 5, 7, "#ddcca6", ink)
            box(x+i, y-3, 3, 2, "#ffedae")
    window(x-3, y+10)
    if h > 29:
        window(x-3, y+23)


def gate(x, y):
    d.ellipse((x-9, y-22, x+9, y-5), "#f0d7a1", ink)
    box(x-9, y-13, 19, 14, "#f0d7a1", ink)
    d.ellipse((x-7, y-20, x+7, y-6), ink)
    box(x-7, y-14, 15, 15, ink)
    for k in range(-5, 6, 2):
        line((x+k, y-17+abs(k)//2, x+k, y-1), "#8f452c")
    for j in [-12, -6]:
        line((x-6, y+j, x+6, y+j), "#372632")
        for i in [-5, 5]:
            d.point((x+i, y+j), "#e8b94f")


def castle():
    d.ellipse((9, 75, 90, 99), (26, 34, 37, 115))
    poly([(8, 84), (47, 67), (88, 85), (48, 103)], "#736461")
    poly([(10, 82), (47, 66), (86, 82), (48, 100)], "#bdaa8c")
    tower(31, 48, 14, 36)
    tower(69, 48, 14, 36)
    flag(46, 19)
    tower(46, 39, 20, 45)
    masonry(23, 65, 50, 23)
    for i in range(25, 72, 6):
        box(i, 61, 5, 8, "#dec6a6", ink)
        box(i+1, 62, 3, 2, "#fff4c4")
    for x in [20, 75]:
        flag(x, 43)
        tower(x, 62, 14, 27)
    masonry(29, 70, 38, 23)
    tower(33, 72, 12, 21, False)
    tower(63, 72, 12, 21, False)
    gate(48, 96)
    for x in [28, 67]:
        poly([(x-2, 72), (x+3, 72), (x+3, 85), (x, 89), (x-2, 85)], "#ab292a")
        line((x, 74, x, 84), "#ffc85b")
        line((x-1, 78, x+1, 78), "#ffcf5d")
    for i in range(3):
        box(41-i*2, 96+2*i, 15+i*4, 2, "#a18f7e", ink)


def house(kind):
    red = kind == "barracks"
    farm = kind == "farm"
    hunting = kind == "hunting_lodge"
    d.ellipse((14, 74, 84, 98), (26, 34, 37, 100))
    poly([(14, 84), (48, 68), (81, 84), (48, 100)], "#856032")
    poly([(23, 65), (45, 54), (74, 66), (74, 82), (48, 95), (23, 82)], "#7b4330")
    poly([(23, 65), (35, 44), (48, 76), (48, 94), (23, 82)], "#e7b577")
    for i in range(4):
        line((49, 77+i*4, 73, 65+i*4), "#ac693c", 2)
    for i in [24, 35, 46, 60, 72]:
        y = 93-abs(i-47)//2
        line((i, y, i, y-18), "#492b29", 3)
    line((23, 72, 47, 84, 74, 71), "#4c2b26", 2)
    box(30, 71, 9, 15, "#59322b", ink)
    box(31, 72, 2, 11, "#8f5838")
    box(36, 79, 2, 2, "#ffd172")
    window(52, 77)
    window(65, 71)
    window(34, 59)
    a, b, c = ("#8b2828", "#ca4331", "#fd7941") if red else (
        ("#955125", "#d5872e", "#ffcb62") if farm else ("#63342b", "#9d5032", "#db8844"))
    if hunting:
        a, b, c = "#123e37", "#1a7354", "#7dbf76"
        box(64, 30, 7, 18, "#987572", ink)
        box(63, 28, 9, 4, "#dcb285", ink)
    poly([(16, 66), (33, 43), (60, 31), (79, 66), (47, 81), (33, 50)], a)
    for i in range(7):
        x, y = 34+i*2, 44+i*5
        line((x, y, x+27, y-12), b, 4)
        line((x, y-1, x+27, y-13), c)
        for j in range(i%2+1, 27, 5):
            line((x+j, y-j//2, x+j+1, y-j//2+2), a)
    line((17, 66, 33, 44, 48, 79, 78, 65), "#3f292a", 3)
    line((17, 64, 33, 42, 48, 77, 78, 63), c)
    line((33, 42, 60, 30, 78, 64), ink, 2)
    line((33, 43, 60, 31), c)
    if farm:
        for i in range(9):
            x = 43+i*4
            y = 98-abs(48-x)//2
            for j in range(3):
                line((x+j, y, x+j, y-6), "#724329")
                box(x+j, y-rng.randint(7, 10), 2, 5, rng.choice(["#ffdf55", "#dd8122", "#f2ae3d"]))
        box(67, 39, 10, 38, "#e1c391", ink)
        poly([(64, 41), (72, 28), (80, 41)], "#be4931")
        for sx, sy in [(1, 1), (-1, 1), (1, -1), (-1, -1)]:
            line((72, 47, 72+sx*14, 47+sy*14), ink, 3)
            line((72+sx*5, 47+sy*5, 72+sx*14, 47+sy*14), "#fff0bc", 4)
            line((72, 47, 72+sx*14, 47+sy*14), "#79452a")
        box(70, 45, 5, 5, "#ffd251", ink)
    elif hunting:
        # Резная вывеска с рогами и мишень для лучников у входа.
        poly([(50, 54), (59, 49), (68, 54), (66, 65), (59, 71), (52, 65)], "#e2a853")
        poly([(52, 55), (59, 51), (66, 55), (64, 64), (59, 68), (54, 64)], "#74392e")
        for side in (-1, 1):
            x = 59 + side*8
            line((59, 60, x, 55, x+side*2, 48), ink, 4)
            line((59, 60, x, 55, x+side*2, 48), "#ffe2a0", 2)
            line((x, 55, x-side*3, 50, x-side*3, 47), "#ffe2a0", 2)
            line((x, 54, x+side*5, 51, x+side*6, 48), "#fff2c8")
        poly([(55, 57), (63, 57), (61, 64), (59, 66), (57, 64)], "#f4d396")
        box(58, 63, 3, 2, ink)
        line((14, 89, 20, 72, 26, 89), ink, 3)
        line((14, 89, 20, 72, 26, 89), "#d9984b")
        for r, color in [(8, ink), (7, "#ceb07a"), (6, "#a3342d"), (4, "#ffeda7"), (2, "#e25832")]:
            d.ellipse((20-r, 73-r, 20+r, 73+r), color)
        line((20, 73, 8, 63), ink, 2)
        line((20, 72, 8, 62), "#ffba5c")
        poly([(6, 59), (12, 62), (13, 66), (8, 65)], "#e0592b")
    elif red:
        flag(57, 34)
        for x in (22, 27):
            line((x, 86, x, 54), ink, 2)
            poly([(x-3, 58), (x, 48), (x+3, 58)], "#c6d6d9")
        poly([(51, 61), (59, 57), (67, 61), (65, 72), (59, 77), (53, 72)], "#e6ad50")
        poly([(53, 62), (59, 59), (65, 62), (63, 70), (59, 74), (55, 70)], "#a32930")
        line((59, 61, 59, 71), "#fce494", 2)
        line((55, 65, 63, 65), "#fce494", 2)
    else:
        for x, y in [(55, 93), (63, 89), (59, 86)]:
            line((x, y, x+16, y-7), ink, 9)
            line((x, y-1, x+16, y-8), "#90512b", 6)
            line((x, y-3, x+16, y-10), "#c37b40")
            d.ellipse((x-4, y-4, x+4, y+4), "#fbd482", ink)
            d.ellipse((x-2, y-2, x+2, y+2), "#b06633")
        line((20, 86, 15, 60), ink, 4)
        line((20, 86, 15, 60), "#a86637", 2)
        poly([(11, 61), (23, 55), (27, 66), (12, 66)], "#bcc9c3")


for name in ["castle", "farm", "lodge", "barracks", "hunting_lodge"]:
    im = Image.new("RGBA", (96, 104))
    d = ImageDraw.Draw(im)
    if name == "castle":
        castle()
    else:
        house(name)
    im.save(out/f"{name}.png")
