"""Copper bead necklace: inventory icon and dropped voxel loop."""
import json
from pathlib import Path
from math import sin, cos, tau
from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[2]
item = "copper_bead_necklace"
im = Image.new("RGBA", (64,64))
pen = ImageDraw.Draw(im)
boxes = []
for i in range(84):
    a = tau*i/84
    x, z = 20*sin(a), 23*cos(a)
    u, v = round(32+x), round(29+z)
    pen.rectangle((u-2,v-1,u+2,v+3), "#543821")
    pen.rectangle((u-1,v-1,u+1,v+1), "#c8a069")
    boxes.append([round(f/200,4) for f in (x-1.4,0,z-1.4,x+1.4,2,z+1.4)]+[135,90,49])
for u,v in [(20,47),(44,47),(32,53)]:
    pen.rectangle((u-5,v-6,u+5,v+6),"#612b20")
    pen.rectangle((u-6,v-4,u+6,v+4),"#783a24")
    pen.rectangle((u-5,v-4,u+5,v+3),"#ba5e34")
    pen.rectangle((u-4,v-5,u+3,v+1),"#e58d50")
    pen.rectangle((u-3,v-4,u-1,v),"#ffd18c")
    pen.rectangle((u+3,v-3,u+4,v+2),"#893d26")
    x,z=u-32,v-29
    boxes.append([f/200 for f in (x-5,0,z-5,x+5,8,z+5)]+[192,92,49])
    boxes.append([f/200 for f in (x-4,8,z-4,x+4,10,z+4)]+[229,140,78])
im.save(root/"assets/textures/items"/(item+".png"))
(root/"assets/models/voxel_items_necklace.json").write_text(json.dumps({item:boxes})+"\n")
