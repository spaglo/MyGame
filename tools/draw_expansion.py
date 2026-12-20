"""Дополнение 0.4. Рисует с чистого холста новые пиксельные здания, жетоны и отряды."""
from pathlib import Path
from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[1]
ink, gold, snow, leather, bright = "#231e30", "#f7b342", "#fff3c0", "#683426", "#ffe473"
stone, shale, dark = "#c9b698", "#817d89", "#45415a"
colors = {
    "house": ("#913323", "#d45937", "#ffc16b"),
    "tavern": ("#642641", "#a42c4d", "#fa7250"),
    "storage": ("#714035", "#b1783f", "#e7ae56"),
    "forge": ("#453548", "#72586c", "#b6a2a3"),
    "chapel": ("#72491c", "#d8912c", "#ffed76"),
    "infirmary": ("#1c5054", "#228a79", "#8ad899"),
    "library": ("#352d74", "#435cae", "#8cb9e9"),
    "tower": ("#572334", "#b33729", "#ff9159")
}


def begin(size):
    global image, draw
    image = Image.new("RGBA", size)
    draw = ImageDraw.Draw(image)


def save(path):
    dest = root / "art" / path
    dest.parent.mkdir(parents=True, exist_ok=True)
    image.save(dest)


def rect(x, y, w, h, color, edge=None):
    draw.rectangle((x, y, x+w-1, y+h-1), color, edge)


def poly(pts, color, edge=ink):
    draw.polygon(pts, color, edge)


def line(pts, color=ink, width=1):
    draw.line(pts, color, width)


def disk(x, y, r, color, edge=ink):
    draw.ellipse((x-r, y-r, x+r, y+r), color, edge)


def masonry(x, y, w, h):
    rect(x, y, w, h, "#a38572", ink)
    for j in range(1, h-2, 4):
        for i in range(1, w-1, 7):
            a = i + (3 if (j//4) % 2 else 0)
            if a < w-1:
                rect(x+a, y+j, min(w-a-1, 6), min(h-1-j, 3),
                     (stone, "#ead0a3", "#e1bc8e")[(i+j) % 3] if a < w*.6 else shale)
    line((x+1, y+1, x+w-2, y+1), snow)


def window(x, y, h=9):
    rect(x-3, y, 7, h, ink)
    rect(x-2, y+1, 4, h-3, "#e16227")
    rect(x-2, y+1, 2, h-4, bright)
    line((x-3, y+4, x+3, y+4), leather)
    line((x-4, y+h-1, x+3, y+h-1), gold)


def spire(x, y, w, h, theme):
    a, b, c = colors[theme]
    poly([(x-w, y), (x, y-h), (x+w, y), (x, y+6)], a)
    poly([(x-w+2, y-1), (x, y-h+3), (x, y+4)], b, None)
    for j in range(4, h-1, 4):
        d = (w-1) * (h-j)//h
        line((x-d, y-j, x, y-j+4, x+d, y-j), ink)
        line((x-d, y-j-1, x, y-j+3), c)
    line((x-w, y-1, x, y-h, x+w, y), ink, 2)
    line((x-w+1, y, x, y+5, x+w-1, y), gold, 2)
    disk(x, y-h, 2, gold)


def hall(kind, wall, roof):
    a, b, c = colors[kind]
    x, y = 33, 75 - wall
    poly([(20, y), (46, y-13), (75, y), (75, 82), (47, 96), (20, 82)], "#7c4c3b")
    poly([(20, y), (x, y-roof), (47, y+10), (47, 95), (20, 82)], "#edd096")
    for j in range(0, wall+3, 5):
        line((47, y+10+j, 74, y-3+j), "#a76947", 3)
    for i in (21, 46, 60, 74):
        v = 95-abs(47-i)//2
        line((i, v-10-wall, i, v-2), leather, 3)
        line((i+1, v-10-wall, i+1, v-2), "#b97446")
    line((21, y+6, 46, y+18, 74, y+4), leather, 3)
    line((19, 82, 47, 96, 76, 82), ink, 3)
    line((21, 81, 47, 94, 74, 81), "#d2965c")
    rect(x-5, 72, 10, 15, leather, ink)
    rect(x-4, 73, 2, 10, "#b3663a")
    rect(x+1, 79, 2, 2, gold)
    window(54, 77)
    window(67, 70)
    if wall >= 20:
        window(54, 63)
        window(67, 56)
    poly([(14, y+1), (x, y-roof-2), (60, y-roof-15), (81, y-1),
          (48, y+15), (x, y-roof+6), (19, y+4)], a)
    for j in range(0, roof+12, 4):
        u = 34 + j*15//(roof+12)
        v = y-roof+j
        line((u, v, u+27, v-13), b, 3)
        line((u, v-1, u+27, v-14), c)
        for k in range(2+j % 3, 27, 6):
            line((u+k, v-k//2, u+k+1, v-k//2+2), a)
    line((14, y+2, x, y-roof-2, 48, y+14, 81, y-2), ink, 3)
    line((15, y+1, x, y-roof-3, 48, y+12, 80, y-3), c)
    line((x, y-roof-3, 60, y-roof-16, 81, y-2), ink, 2)
    line((x+1, y-roof-2, 60, y-roof-15), c, 2)
    line((x, y-roof+4, x, y+6), leather, 3)
    window(x, y-5)


def barrel(x, y):
    rect(x-5, y-11, 12, 13, "#a65b2d", ink)
    rect(x-3, y-9, 3, 10, "#dd9146")
    for i in (-8, -3):
        line((x-5, y+i, x+6, y+i), "#393545", 2)
    draw.ellipse((x-5, y-13, x+6, y-9), gold, ink)


def building(kind):
    begin((96, 104))
    if kind in ("wall", "gate"):
        gate = kind == "gate"
        poly([(6, 85), (48, 69), (90, 85), (48, 102)], "#685148")
        poly([(6, 82), (6, 51), (48, 64), (48, 99)], "#bf9675")
        poly([(48, 99), (48, 64), (90, 49), (90, 83)], "#6d5261")
        for i in range(10, 90, 9):
            y = 95-abs(i-48)*2//5
            v = y - 41 + ((i//9) % 3)*3
            poly([(i-4, y-1), (i-4, v+9), (i, v), (i+5, v+8), (i+5, y+1)], "#b57140" if i < 48 else "#7c4331")
            rect(i-2, v+9, 3, y-v-11, "#ffcb7a" if i < 48 else "#ba6c39")
        line((6, 68, 48, 85, 90, 68), "#372838", 6)
        line((6, 66, 48, 83, 90, 66), "#dc9660", 2)
        if gate:
            rect(29, 52, 38, 44, ink)
            for x in (21, 66):
                masonry(x, 30, 13, 61)
                rect(x-2, 25, 17, 9, "#af3534", ink)
            rect(18, 32, 63, 24, "#812a34", ink)
            line((19, 33, 79, 33), "#ffba56", 4)
            poly([(36, 40), (60, 40), (48, 52)], gold)
            line((35, 91, 48, 98, 65, 92), snow, 3)
    else:
        draw.ellipse((14, 75, 81, 97), (25, 26, 34, 128))
        poly([(13, 84), (46, 68), (82, 84), (48, 101)], "#956336")
        if kind == "tower":
            for i in (33, 56):
                masonry(i, 41, 10, 48)
            for y in (46, 67):
                for a, b in ((32, 64), (64, 32)):
                    line((a, y, b, y+19), ink, 6)
                    line((a, y, b, y+19), "#ab633d", 3)
            masonry(26, 29, 44, 21)
            for x in (32, 45, 59):
                window(x, 34, 14)
            rect(24, 47, 48, 6, "#91422e", ink)
            spire(48, 30, 27, 22, kind)
            line((48, 9, 48, 1))
            poly([(49, 1), (66, 3), (49, 7)], "#e4452c")
            line((31, 90, 41, 52), gold, 2)
            line((41, 93, 51, 53), leather, 2)
            for j in range(8):
                line((32+j, 87-5*j, 41+j, 89-5*j), "#cd8d54", 2)
        else:
            if kind in ("house", "tavern"):
                masonry(58, 24, 9, 30)
                masonry(56, 22, 13, 5)
            hall(kind, 21 if kind in ("house", "tavern", "library") else 10, 21 if kind != "storage" else 14)
        if kind == "house":
            for x in (18, 25, 32, 39):
                y = 87 + (x-18)//2
                rect(x, y-7, 4, 10, "#fad18b", ink)
                disk(x, y-8, 3, "#407649")
                rect(x, y-9, 3, 2, "#f36a56")
            line((14, 85, 46, 99), "#fac07a", 2)
        elif kind == "storage":
            rect(22, 65, 22, 22, "#80472c", ink)
            line((23, 66, 42, 85), "#d89954", 3)
            line((42, 66, 23, 85), "#d89954", 3)
            for x, y in ((51, 85), (66, 78), (60, 69)):
                rect(x, y, 14, 13, "#9d592f", ink)
                line((x+2, y+2, x+11, y+10), "#f6b750", 2)
                line((x+11, y+2, x+2, y+10), "#f6b750", 2)
            barrel(16, 89)
        elif kind == "library":
            masonry(57, 35, 20, 48)
            spire(67, 35, 17, 26, kind)
            window(65, 46, 14)
            for sign in (-1, 1):
                poly([(48, 70), (48+sign*16, 64), (48+sign*16, 79), (48, 84)], gold)
                poly([(48, 68), (48+sign*13, 63), (48+sign*13, 77), (48, 81)], snow)
                for j in range(3):
                    line((48+sign*3, 70+j*3, 48+sign*10, 67+j*3), "#996043")
        elif kind == "forge":
            masonry(57, 22, 15, 44)
            masonry(55, 20, 20, 6)
            for i in range(9):
                rect(62+(i*7)%11, 17-i*2, 3, 3, "#ff6d2d" if i % 2 == 0 else gold)
            masonry(51, 60, 27, 26)
            disk(64, 73, 10, ink)
            rect(54, 73, 20, 12, ink)
            for r, color in [(8, "#ee4020"), (5, "#ff9735"), (3, "#fff25c")]:
                poly([(64-r, 81), (64, 83-r*2), (64+r, 81)], color, None)
            poly([(17, 73), (44, 73), (36, 82), (28, 82), (32, 88), (18, 88), (22, 81)], dark)
            line((16, 73, 43, 73), snow, 2)
        elif kind == "chapel":
            masonry(24, 39, 20, 36)
            spire(34, 39, 15, 23, kind)
            line((34, 16, 34, 1), ink, 5)
            line((27, 7, 41, 7), ink, 5)
            line((34, 16, 34, 2), gold, 3)
            line((28, 7, 40, 7), bright, 3)
            window(34, 49, 15)
            for x in (52, 61, 70):
                window(x, 74-(x-52)//2, 14)
        elif kind == "infirmary":
            rect(49, 39, 24, 26, snow, ink)
            rect(58, 42, 6, 19, "#33835d")
            rect(52, 48, 18, 6, "#33835d")
            for x in range(16, 42, 4):
                line((x, 84, x-4, 74), "#507f42", 2)
                disk(x-2, 76+(x % 3), 2, "#b7ed69")
        elif kind == "tavern":
            rect(19, 64, 29, 5, "#d8753b", ink)
            for x in range(18, 46, 7):
                rect(x, 65, 5, 6, snow, ink)
            barrel(54, 95)
            barrel(66, 89)
            line((64, 42, 85, 42, 85, 51), ink, 3)
            disk(76, 57, 13, "#65322c")
            rect(78, 53, 7, 8, "#652e2a", gold)
            rect(70, 52, 10, 13, gold, ink)
            rect(69, 51, 12, 4, snow)
            rect(72, 56, 2, 7, "#f38526")
    save(f"buildings/{kind}.png")


uniforms = {
    "smith": ("#573734", "#d48338", "#663327"),
    "priest": ("#fff3d3", "#edbc34", "#e7bb67"),
    "medic": ("#178371", "#fcf2c5", "#f7e2bb"),
    "archer": ("#b73537", "#d69e58", "#57819d"),
    "scholar": ("#474191", "#9dbeed", "#443378"),
    "host": ("#ad3543", "#ffda8b", "#d57936"),
}


def unit(kind, phase):
    begin((26, 22))
    walk = phase > 1
    step = (0, 0, 1, 0, -1, 0)[phase]
    y = (0, -1, -1, 0, -1, 0)[phase]
    draw.ellipse((6, 16, 20, 20), (20, 18, 30, 95))
    if kind == "beetle":
        for i in range(3):
            x = 7+i*5
            line((x, 13+y, x-2+step, 15, x-4+step, 18), ink, 2)
        poly([(5, 14+y), (6, 8+y), (12, 4+y), (17, 7+y), (20, 14+y)], "#8c314b")
        poly([(4, 12+y), (6, 7+y), (11, 5+y), (14, 8+y), (8, 13+y)], "#d85737")
        line((6, 10+y, 10, 7+y, 14, 7+y), gold)
        disk(18, 11+y, 4, "#42223a")
        rect(19, 9+y, 2, 2, "#f5ff8b")
        line((21, 12+y, 24, 11+y, 24, 9+y), ink, 2)
        line((19, 9+y, 21+step, 4+y), ink)
    elif kind == "beast":
        for x in (6, 9, 15, 18):
            stride = step * (2 if x % 2 else -2)
            line((x, 13+y, x+stride, 18, x+stride+1, 18), ink, 3)
        line((8, 12+y, 3, 10+y, 1, 6+step), ink, 3)
        poly([(4, 13+y), (6, 9+y), (12, 5+y), (13, 7+y), (16, 3+y), (17, 6+y),
              (20, 2+y), (20, 8+y), (25, 10+y), (23, 14+y), (13, 15+y)], "#3e3048")
        line((6, 11+y, 12, 7+y, 15, 9+y), "#b36350", 2)
        rect(19, 9+y, 3, 2, "#ff6d43")
        rect(22, 13+y, 1, 2, snow)
    else:
        body, trim, cap = uniforms[kind]
        for x, u in ((11, step), (15, -step)):
            rect(x-1+u, 13+y, 3, 6 if u >= 0 else 5, ink)
            rect(x+u, 15+y, 1, 2, leather)
        rect(8, 8+y, 10, 8, body, ink)
        rect(10, 9+y, 5, 5, trim)
        rect(9, 13+y, 8, 2, leather)
        rect(14, 13+y, 2, 2, gold)
        rect(9, 3+y, 9, 7, "#f2ae6f", ink)
        rect(9, 3+y, 2, 5, "#a45334")
        rect(15, 6+y, 1, 2, ink)
        rect(8, 2+y, 10, 4, cap, ink)
        rect(10, 2+y, 6, 2, cap)
        rect(10, 3+y, 4, 1, snow)
        rect(7+step, 10+y, 4, 5, body, ink)
        rect(8+step, 13+y, 2, 2, "#ffca84")
        rect(17-step, 11+y, 2, 3, "#ffd284")
        if kind == "smith":
            u = 1 if phase == 1 else 0
            line((17, 15+y, 20+u, 8+y+u), ink, 2)
            rect(17, 6+y+u, 7, 4, shale, ink)
            rect(11, 9+y, 6, 2, "#73392a")
        elif kind == "priest":
            rect(19, 4+y, 2, 14, leather)
            line((20, 2+y, 20, 8+y), gold, 2)
            line((17, 5+y, 23, 5+y), bright, 2)
            rect(10, 13+y, 6, 4, snow)
        elif kind == "medic":
            rect(13, 2+y, 1, 3, "#258157")
            rect(12, 3+y, 3, 1, "#258157")
            rect(17, 12+y, 6, 5, snow, leather)
            rect(19, 13+y, 1, 3, "#258157")
            rect(18, 14+y, 3, 1, "#258157")
        elif kind == "archer":
            rect(7, 4+y, 12, 2, "#a8cee4", ink)
            line((18, 4+y, 22, 8+y, 22, 13+y, 18, 17+y), leather, 2)
            line((18, 5+y, 18, 16+y), snow)
            line((15, 11+y, 24, 11+y), gold)
        elif kind == "scholar":
            poly([(7, 5+y), (11, 1+y), (16, 1+y), (19, 5+y)], "#51428d")
            rect(15, 10+y, 7, 6, gold, ink)
            rect(16, 11+y, 4, 3, snow)
        elif kind == "host":
            rect(11, 12+y, 5, 5, snow, ink)
            rect(18, 9+y, 4, 5, gold, leather)
            rect(18, 9+y, 4, 2, snow)
    frame = f"walk_{phase-2}" if walk else f"idle_{phase}"
    save(f"units/{kind}_{frame}.png")


def sigil(name, dark_color, mid, light):
    begin((32, 32))
    poly([(10, 0), (21, 0), (31, 10), (31, 21), (21, 31), (10, 31), (0, 21), (0, 10)], dark_color)
    poly([(10, 2), (21, 2), (29, 10), (29, 21), (21, 29), (10, 29), (2, 21), (2, 10)], dark_color, mid)
    if name == "necromancer":
        disk(15, 13, 9, light)
        rect(10, 17, 12, 8, light, ink)
        rect(10, 16, 12, 3, light)
        for x in (9, 17):
            rect(x, 12, 5, 5, dark_color)
            rect(x+1, 13, 2, 2, mid)
        for x in (13, 17):
            rect(x, 21, 2, 4, ink)
        rect(15, 17, 2, 2, ink)
    elif name == "cult":
        poly([(15, 4), (27, 24), (5, 24)], mid, light)
        poly([(5, 16), (15, 10), (26, 16), (15, 22)], light)
        disk(15, 16, 4, dark_color)
        rect(15, 14, 2, 4, mid)
    elif name == "predator":
        for x in (5, 11, 17):
            poly([(x+9, 5), (x+5, 17), (x-1, 26), (x+2, 15)], light)
    elif name == "plague":
        for x, y in ((5, 9), (24, 6), (9, 25), (25, 22), (26, 13), (16, 4), (4, 18), (18, 26)):
            line((15, 16, x, y), mid, 2)
            disk(x, y, 2, light)
        disk(15, 15, 7, mid)
        disk(13, 13, 3, light)
        disk(17, 18, 2, light)
    elif name == "swarm":
        for x, y in ((15, 10), (9, 20), (21, 20)):
            poly([(x, y-6), (x+5, y-3), (x+5, y+3), (x, y+6), (x-5, y+3), (x-5, y-3)], mid, light)
            disk(x, y, 2, ink)
    elif name == "witch":
        disk(15, 16, 11, light)
        disk(19, 12, 10, dark_color, None)
        line((20, 6, 20, 18), mid, 2)
        line((15, 12, 25, 12), light, 2)
        disk(20, 12, 2, light, None)
    save(f"sigils/{name}.png")


def scene(group, base, name):
    folder = root / "actors" / group
    source = (folder/f"{base}.tscn").read_text(encoding="utf-8")
    text = source.replace(base, name).replace(base.title(), name.title())
    if group == "units":
        text = text.replace("Vector2(0, -8)", "Vector2(0, -7)")
    (folder/f"{name}.tscn").write_text(text, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    for kind in (*colors, "wall", "gate"):
        building(kind)
        scene("buildings", "farm", kind)
    for kind in (*uniforms, "beetle", "beast"):
        for frame in range(6):
            unit(kind, frame)
        scene("units", "hunter", kind)
    sigil("necromancer", "#33263e", "#a57dd3", "#eadbfd")
    sigil("cult", "#431d2d", "#b93446", "#ffd199")
    sigil("predator", "#42262b", "#e87749", "#ffc89d")
    sigil("plague", "#1a3b33", "#69b075", "#d3f49b")
    sigil("swarm", "#472e24", "#bd6032", "#ffd476")
    sigil("witch", "#302961", "#9d91ee", "#d9caff")
