from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path("art/units")
INK = "#272738"

def frame(role, pose, step=0):
    im = Image.new("RGBA", (16,20))
    d = ImageDraw.Draw(im)
    if role == "hunter":
        # Hood, profile, cloak, bow, and little quiver.
        bob = 1 if pose == "idle" and step else 0
        leg = (0,1,-1,0)[step] if pose == "walk" else 0
        d.ellipse((3,16,12,19), fill=(18,22,28,90))
        d.line((6,14,5+leg,18), fill=INK, width=2)
        d.line((10,14,11-leg,18), fill=INK, width=2)
        d.line((6,14,5+leg,17), fill="#68503b", width=1)
        d.line((10,14,11-leg,17), fill="#97704a", width=1)
        d.polygon([(4,8+bob),(8,6+bob),(12,9+bob),(12,15),(4,15)], fill=INK)
        d.polygon([(5,9+bob),(8,8+bob),(11,10+bob),(10,14),(5,14)], fill="#46684b")
        d.line((6,10,9,9), fill="#87a96c")
        d.rectangle((5,2+bob,11,9+bob), fill=INK)
        d.polygon([(6,4+bob),(8,2+bob),(11,4+bob),(10,8+bob),(6,8+bob)], fill="#e2ad76")
        d.polygon([(5,4+bob),(8,1+bob),(12,4+bob),(10,6+bob),(6,6+bob)], fill="#32523e")
        d.line((6,4+bob,9,2+bob),fill="#79975a")
        d.rectangle((10,5+bob,12,6+bob),fill="#daad72")
        d.line((4,11,2,15), fill="#53392f", width=1)
        d.arc((0,5,7,14),270,90,fill="#d7b575",width=1)
        d.line((3,6,3,14),fill="#ede1ba")
        d.line((4,7,8,12),fill="#e1c98b")
        d.point((7,11),fill="#f3e5b7")
        d.rectangle((11,10+bob,12,13+bob),fill="#946141")
        d.point((6,5+bob), fill=INK)
    else:
        bob = 1 if pose=="idle" and step else 0
        leg=(0,1,-1,0)[step] if pose=="walk" else 0
        d.ellipse((3,16,12,19), fill=(15,13,28,105))
        d.line((6,14,5+leg,18),fill=INK,width=2)
        d.line((10,14,11-leg,18),fill=INK,width=2)
        d.line((6,14,5+leg,17),fill="#81748f")
        d.line((10,14,11-leg,17),fill="#aa94bd")
        d.polygon([(4,8+bob),(8,7+bob),(12,9+bob),(13,15),(3,15)],fill=INK)
        d.polygon([(5,9+bob),(8,8+bob),(11,10+bob),(12,14),(4,14)],fill="#61406f")
        d.polygon([(4,13),(6,12),(7,15),(9,13),(10,16),(12,13),(12,16),(4,16)],fill="#835995")
        d.line((6,10,10,9),fill="#a67db5")
        d.rectangle((5,3+bob,11,9+bob),fill=INK)
        d.rectangle((6,4+bob,10,8+bob),fill="#d3c7b2")
        d.polygon([(5,4+bob),(7,2+bob),(11,4+bob),(10,6+bob),(6,6+bob)],fill="#b5a68e")
        d.line((7,5+bob,8,5+bob),fill="#a643ec",width=1)
        d.point((7,5+bob),fill="#fff1ff")
        d.point((9,5+bob),fill="#fff1ff")
        d.line((6,7+bob,8,8+bob,10,7+bob),fill="#635b63")
        d.line((12,9,14,15),fill=INK,width=2)
        d.line((13,9,15,14),fill="#a9a0a9")
        d.line((12,9,14,13),fill="#eee0bf")
        d.line((4,9,2,13),fill="#4e3158",width=2)
    return im

for role in ("hunter","undead"):
    for pose,count in (("idle",2),("walk",4)):
        for i in range(count):
            frame(role,pose,i).save(OUT/f"{role}_{pose}_{i}.png")
