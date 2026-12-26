"""Pixel art das cinco poções regionais. Execute com Python e Pillow."""
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1]/"assets/sprites/items"
OUTLINE = "#191224"
POTIONS = {
    "pine": ("215051 248265 4ecc69 bcff85", [(11,11),(7,17),(7,24),(10,28)]),
    "tide": ("2d3572 1165b2 1dd1ed c8fff6", [(12,10),(5,18),(5,22),(12,28)]),
    "sun": ("8d3624 c86723 ffaf30 ffff98", [(12,12),(5,16),(5,23),(9,28)]),
    "rime": ("423179 6554ce 88acf9 eafaff", [(12,12),(8,14),(8,25),(13,29)]),
    "altar": ("741742 af2457 fa4462 ffa59d", [(11,12),(6,16),(6,24),(10,28)]),
}


def flask(name, palette, side):
    shade, base, bright, light = ["#"+c for c in palette.split()]
    im = Image.new("RGBA",(32,32))
    d = ImageDraw.Draw(im)
    edge = [(12,6)] + side
    d.polygon(edge + [(31-x,y) for x,y in reversed(edge)], "#587084", OUTLINE, width=2)
    d.rectangle((14,7,17,13),"#b4ddec")
    for y in range(14,29):
        row = [x for x in range(32) if im.getpixel((x,y))[:3] == (88,112,132)]
        if len(row) < 2:
            continue
        x0,x1 = row[0],row[-1]
        d.line((x0,y,x1,y),shade)
        if x1-x0 > 2 and y < side[-1][1]-3:
            d.line((x0+1,y,x1-1,y),light if y==14 else base)
            d.line((x0+1,y,15,y),bright)
    d.rectangle((12,2,19,7),"#984535",OUTLINE)
    d.rectangle((13,3,16,5),"#e19745")
    d.rectangle((10,6,21,10),"#a86039",OUTLINE)
    d.line((11,7,20,7),"#ffd779")
    d.rectangle((13,8,15,9),"#ffeaa8")
    d.line((12,12,10,15),"#ecffff",2)
    d.rectangle((10,17,11,18),light)
    # Selo de ouro com a cor da poção.
    x,y=18,20
    d.polygon([(x,y-5),(x+4,y),(x,y+5),(x-4,y)],"#ffcd60",OUTLINE)
    d.polygon([(x,y-3),(x+2,y),(x,y+3),(x-2,y)],shade)
    d.point((x,y-1),light)
    im.save(OUT/f"{name}_elixir.png")


if __name__=="__main__":
    for name,args in POTIONS.items():
        flask(name,*args)
