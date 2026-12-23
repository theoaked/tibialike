"""Arte local, determinística. python tools/build_relief.py (Pillow)."""
import math
import json
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw, ImageColor, ImageEnhance, ImageChops
import build_tiles_v6 as world
import build_biome_tiles as biomes
import build_biome_blend as blend

OUT = Path(world.OUT).parent
rng = Random(483)
pick = rng.choice
rand = rng.randint


def tone(color, n):
    return tuple(max(0, min(255, v+n)) for v in ImageColor.getrgb(color))


def stones(base, width=16, height=8, mortar="#413d42"):
    im = Image.new("RGBA", (32, 32), mortar)
    d = ImageDraw.Draw(im)
    for y in range(0, 32, height):
        for x in range(-width//2 if y//height % 2 else 0, 32, width):
            c = rand(-11, 10)
            r, b = x+width-2, y+height-2
            d.rounded_rectangle((x, y, r, b), 1, tone(base, c-27))
            d.rounded_rectangle((x, y, r-1, b-1), 1, tone(base, c))
            d.line((x+1, y, r-2, y), tone(base, c+24))
            d.line((x, y+1, x, b-2), tone(base, c+12))
            for _ in range(width//2):
                a, h = rand(x+1, r-1), rand(y+1, b-1)
                d.line((a, h, min(a+rand(0, 2), r-1), h), tone(base, c+rand(-13, 12)))
    return im


def meadow(plains=False):
    colors = (["#495629","#677737","#74853d","#849044","#a5a953","#c6be67"] if plains else
              ["#233d2c","#335534","#3c6036","#466a37","#5b813e","#89a64b"])
    im = Image.new("RGBA", (32,32), colors[2])
    d = ImageDraw.Draw(im)
    for _ in range(105):
        x, y = rand(0,31), rand(0,31)
        c = pick(colors[1:4])
        d.ellipse((x-2,y-1,x+2,y+1), c)
        d.point((x+3,y), c)
    for _ in range(21):
        x, y = rand(1,30), rand(1,30)
        d.line((x-1,y,x+1,y), colors[0 if rand(0,3)==0 else 1])
        d.point((x-1,y-1), colors[4])
        d.line((x+1,y-rand(1,2),x,y-1), pick(colors[3:]))
    return im


def ground(t):
    for prefix in ["grass_", "plains_grass_"]:
        if prefix+"0" not in t:
            continue
        for i in range(3):
            t[prefix+str(i)] = meadow(prefix.startswith("plains"))
        flower = "plains_flowers" if prefix.startswith("plains") else "grass_flowers_"
        for key in t:
            if key.startswith(flower):
                im = meadow(prefix.startswith("plains"))
                d = ImageDraw.Draw(im)
                col = {"red":"#ee6850","yellow":"#ffcf49","blue":"#88bdff"}.get(key.split("_")[-1],"#fff2c0")
                for _ in range(7):
                    x,y = rand(3,28),rand(4,29)
                    d.line((x-1,y,x+2,y), "#233729")
                    d.line((x,y,x+1,y-2), "#91a835")
                    d.line((x-1,y-2,x+1,y-2),col)
                    d.point((x,y-3),"#fff6ce")
                t[key] = im
    for i in range(2):
        if "paving_0" in t:
            t[f"paving_{i}"] = flags("#92897a", "#60594f")
            t[f"wood_{i}"] = boards()
            t[f"crypt_floor_{i}"] = flags("#51515b", "#2e2b38")
            t[f"dungeon_floor_{i}"] = sediment("#49362c", "#77593b")
        else:
            t[f"road_cobble_{i}"] = flags("#968b79","#64584b",cobbles=True)
            t[f"dock_wood_{i}"] = boards().rotate(90)
            t[f"sand_{i}"] = sediment("#dfbb82","#f2dbac")
            t[f"forest_floor_{i}"] = sediment("#3b4227","#7a7632")
            t[f"scorched_earth_{i}"] = sediment("#3e2c32","#b05f3e")
        for prefix in ["dirt_", "road_dirt_"]:
            k = prefix+str(i)
            if k in t:
                t[k] = sediment("#976740","#ca9760")
    if "snow_0" in t:
        t["sandstone_floor"] = flags("#d5aa76","#9b6c4b")
        t["snow_path"] = flags("#8993a1","#596775",cobbles=True)
        t["ash_0"] = sediment("#5d4c52","#80666a")
        t["beach_sand"] = sediment("#be9964","#ecc888")
        for i in range(3):
            t[f"desert_sand_{i}"] = sediment("#d69e59","#efbd77",dunes=True)
            t[f"snow_{i}"] = sediment("#c0d5e3","#f8ffff",snow=True)
        t["dune_ridge"] = biomes.dune(t["desert_sand_0"])
        t["ice_0"] = sediment("#a4c5db","#edfaff",snow=True)
        t["frozen_water"] = biomes.cracks(sediment("#669ebe","#aff6f8",snow=True),
                                           rng, 3, (5,10),color=(180,224,235,255))
        t["obsidian_0"] = flags("#443653","#20172c")
        for name in ["mountain_wall","ruin_wall_0","ruin_wall_1","cracked_earth","obsidian_wall"]:
            t[name] = ImageEnhance.Brightness(t[name]).enhance(1.18)
        lava = sediment("#dc4820","#fbaa20")
        d = ImageDraw.Draw(lava)
        for _ in range(15):
            x,y = rand(0,29),rand(0,29)
            d.line((x,y,x+2,y,x+3,y-1),"#ffdb5d")
        t["lava"] = lava
    else:
        t["limestone"] = flags("#887f68","#574e41")
        t["crypt_wall_0"] = stones("#56515a")
        for i in range(2):
            t[f"brick_gray_{i}"] = stones("#5b5558",16,8,"#312935")
            t[f"stone_wall_{i}"] = stones("#6c6c71",16,8,"#373338")
            t[f"dungeon_wall_{i}"] = ImageEnhance.Brightness(t[f"dungeon_wall_{i}"]).enhance(1.26)
    for key in ("deep_water", "deep_water_1", "shallow_water", "sea_shallow", "sea_deep_0", "sea_deep_1", "oasis_water"):
        if key in t:
            shallow = "shallow" in key or "oasis" in key
            im = Image.new("RGBA",(32,32),"#237d89" if shallow else "#194962")
            d = ImageDraw.Draw(im)
            for _ in range(55):
                x,y = rand(0,31),rand(0,31)
                d.ellipse((x-4,y-1,x+5,y+2),tone("#237d89" if shallow else "#194962",rand(-7,6)))
            for _ in range(11):
                x,y = rand(1,30),rand(1,30)
                d.line((x,y,x+rand(1,4),y),pick(["#64c1bc","#3ca3a6"] if shallow else ["#276782","#225673"]))
                d.point((x-2,y+1),"#42a09f" if shallow else "#23687a")
            t[key] = im


def flags(base, joint, cobbles=False):
    """Lajes irregulares. Juntas nas bordas coincidem entre variantes."""
    im = Image.new("RGBA",(32,32),joint)
    d = ImageDraw.Draw(im)
    # Alterna a posição das juntas e mantém as alturas nas bordas.
    rows = [(0,8),(8,8),(16,8),(24,8)] if cobbles else [(0,10),(10,12),(22,10)]
    for y,h in rows:
        widths = pick([[9,12,11],[7,9,8,8],[11,11,10]]) if cobbles else pick([[13,19],[20,12],[10,13,9],[17,15]])
        x = 0
        for w in widths:
            c = rand(-10,10)
            r,b = x+w-2,y+h-2
            cut = rand(1,2)
            d.rounded_rectangle((x,y,r,b),cut,tone(base,c-19))
            d.rounded_rectangle((x,y,r-1,b-1),cut,tone(base,c))
            d.line((x+cut,y,r-cut,y),tone(base,c+19))
            d.line((x,y+cut,x,b-cut),tone(base,c+9))
            for _ in range(w):
                a,q = rand(x+1,r-1),rand(y+1,b-1)
                d.line((a,q,min(a+rand(0,3),r-1),q),tone(base,c+rand(-11,10)))
            if rand(0,5)==0:
                d.line((x+3,y,x+4,y+1,x+3,y+2,x+5,y+4),tone(base,c-27))
            x += w
        # Quebra a junta vertical sem variar a altura de uma laje na emenda.
        if y in (8,10,24):
            strip = im.crop((0,y,32,y+h))
            im.paste(ImageChops.offset(strip, 5, 0), (0,y))
    return im


def sediment(base, fleck, dunes=False, snow=False):
    im = Image.new("RGBA",(32,32),base)
    d = ImageDraw.Draw(im)
    for _ in range(95):
        x,y = rand(0,31),rand(0,31)
        d.ellipse((x-3,y-1,x+rand(1,5),y+2),tone(base,rand(-6,6)))
    for _ in range(7 if dunes or snow else 3):
        x,y = rand(1,20),rand(3,29)
        for i in range(rand(5,12)):
            h = y+round(1.2*math.sin(i*.36))
            d.point((x+i,h),tone(base,rand(10,16)))
            d.point((x+i,h+1),tone(base,-10))
    for _ in range(18):
        x,y = rand(1,29),rand(1,29)
        d.point((x,y),pick([fleck,tone(base,-12),tone(base,12)]))
    if not snow and not dunes:
        for _ in range(rand(2,5)):
            x,y = rand(1,27),rand(2,28)
            w = rand(1,3)
            d.line((x,y+1,x+w,y+1),tone(base,-29))
            d.line((x,y,x+w-1,y),tone(base,18))
            d.point((x,y-1),fleck)
    return im


def daylight():
    """Manchas contínuas de luminosidade em três escalas, período de 16 tiles."""
    size = 512
    fields = []
    for n in (7,17,49):
        grid = Image.new("L",(n+4,n+4))
        values = [rand(0,255) for _ in range(n*n)]
        grid.putdata([values[x%n+(y%n)*n] for y in range(n+4) for x in range(n+4)])
        fields.append(grid.resize((size,size), Image.Resampling.BICUBIC, box=(2,2,n+2,n+2)))
    im = Image.new("RGBA",(size,size))
    def shade(a,b,c):
        level = round((a*.17+b*.11+c*.08-46)/5)*5
        return (255,218,132,level) if level>0 else (13,18,43,-level)
    im.putdata([shade(*v) for v in zip(*(f.tobytes() for f in fields))])
    return im


def boards():
    im = Image.new("RGBA",(32,32),"#452c29")
    d = ImageDraw.Draw(im)
    for y in range(0,32,8):
        off = rand(-24,0)
        for x in (off, off+32):
            base = rand(-8,7)
            d.rectangle((x,y,x+30,y+6),tone("#905534",base))
            d.line((x,y,x+30,y),tone("#c28652",base))
            for _ in range(10):
                a,b = x+rand(1,26),y+rand(1,6)
                d.line((a,b,min(a+rand(2,10),x+30),b),tone("#905534",base+rand(-18,14)))
            d.point((x+1,y+3),"#432629")
    return im


def panel():
    im = Image.new("RGBA", (64,64))
    return im, ImageDraw.Draw(im)


def architecture(row):
    # 32 px de base, beiral 8 px a oeste / 14 ao norte.
    stone, cap = [("#756f71","#b6a99a"),("#9c7050","#ce5933"),
                  ("#ae8052","#ecc384"),("#c58d58","#d58e4c"),
                  ("#65748a","#d6eaf0"),("#775342","#a9c5db")][row]
    house = row%2
    for variant in range(2):
        im,d = panel()
        im.paste(stones(stone, 16, 8), (16,16))
        if house:
            d.rectangle((16,15,47,39),"#c99761" if row==1 else "#e5b777" if row==3 else "#785042")
            for _ in range(55):
                x,y = rand(16,46),rand(16,38)
                d.line((x,y,x+1,y),tone("#c99761" if row==1 else "#e5b777" if row==3 else "#785042",rand(-16,16)))
            for x in [16,44]:
                d.rectangle((x,14,x+3,40),"#422628")
                d.line((x+1,15,x+1,39),"#955033")
                d.point((x+1,36),"#e3b678")
            d.rectangle((16,38,47,40),"#49262a")
            d.line((16,38,47,38),"#965031")
            if variant:
                d.rounded_rectangle((23,18,40,36),5,"#75442c")
                d.rounded_rectangle((24,17,39,35),5,"#311f26")
                for x in [26,32]:
                    d.rounded_rectangle((x,20,x+5,33),2,"#ca5727")
                    d.rectangle((x+1,22,x+4,32),"#ffad39")
                    d.rectangle((x+1,27,x+4,32),"#ffe783")
                d.line((31,19,31,34),"#44252a")
                d.line((25,26,38,26),"#49272a")
                d.rectangle((22,34,41,36),"#603422")
                d.line((22,34,41,34),"#efb568")
                for x in [20,40]:
                    d.rectangle((x,22,x+3,33),"#5d352a")
                    d.line((x+1,22,x+1,32),"#a66034")
            else:
                for a,b in [(20,31),(43,32)]:
                    d.line((a,16,b,30),"#502b27",3)
                    d.line((a,16,b,30),"#84452b")
        elif variant:
            d.rectangle((28,24,34,37),"#4a4146")
            d.rectangle((29,25,32,36),"#211d2a")
            d.line((28,38,35,38),tone(stone,40))
        d.rectangle((16,14,47,17),"#392327" if house else "#47404a")
        d.line((16,47,47,47),"#2a2027")
        yield im
    # Lateral sombreada, remate do topo, e beiral corrido
    im,d = panel()
    for y in range(32):
        d.line((8,2+y,16,16+y),tone(stone,-40 if y%8 else -69))
    d.line((8,2,8,33),"#332735")
    d.line((8,33,16,47),"#291e29")
    yield im
    im,d = panel()
    for y in range(14):
        x = 8+(y+1)*8//14
        d.line((x,2+y,x+31,2+y),tone(cap, -43 if y in [0,7,13] else 14 if y in [1,8] else -7))
        step = 8 if house else 16
        for a in range(0,32,step):
            xx = x+(a+(step//2 if y<7 else 0))%32
            d.point((xx,2+y),tone(cap,-56))
            d.point((xx+1,2+y),tone(cap,29))
    if not house:
        for x in [10,26]:
            d.rectangle((x,0,x+10,7),"#443f46")
            d.rectangle((x+1,1,x+9,6),stone)
            d.rectangle((x,0,x+9,3),cap)
            d.line((x,0,x+9,0),tone(cap,41))
    yield im
    im,d = panel()
    # Faixa vertical inteira. O topo e o pé coincidem com a grade de
    # 32 px. A quina inferior é recoberta pelo próximo beiral.
    for x in (8,40):
        d.rectangle((x,16,x+7,47),tone(stone,-42))
        for y in range(16,48,8):
            d.line((x,y,x+7,y),tone(stone,-69))
            d.line((x,y+1,x+6,y+1),tone(stone,-14))
    if house:
        for x in range(8,40,8):
            for y in range(16,48,8):
                d.rectangle((x,y,x+7,y+7),tone(cap,-93))
                d.rectangle((x+1,y,x+6,y+6),tone(cap,rand(-30,-16)))
                d.line((x+1,y+1,x+1,y+6),tone(cap,13))
                d.line((x+2,y,x+6,y),tone(cap,-47))
        d.rectangle((20,16,27,47),tone(cap,-65))
        for y in range(16,48,8):
            d.rectangle((21,y,26,y+6),tone(cap,-5))
            d.line((22,y,22,y+5),tone(cap,26))
    else:
        im.paste(stones(cap,16,8),(8,16))
        for x in (8,34):
            d.rectangle((x,16,x+5,47),tone(cap,-62))
            for y in range(16,48,16):
                d.rectangle((x,y,x+5,y+10),tone(cap,4))
                d.line((x,y,x,y+10),tone(cap,34))
                d.line((x,y+11,x+5,y+11),tone(cap,-80))
    d.line((8,16,8,47),"#402531")
    d.line((39,16,39,47),tone(stone,-60))
    d.line((47,16,47,47),"#392637")
    yield im
    # Panos de telhado com telhas de barro / ardósia
    im,d = panel()
    for y in range(16,48,8):
        for x in range(12 if y%16 else 16,48,8):
            c = rand(-10,10)
            d.rectangle((x,y,x+7,y+7),tone(cap,c-75))
            d.rounded_rectangle((x,y,x+6,y+6),2,tone(cap,c-42))
            d.rounded_rectangle((x,y,x+5,y+4),1,tone(cap,c-8))
            d.line((x+1,y+1,x+1,y+4),tone(cap,c+30))
    yield im.crop((16,16,48,48))
    im,d = panel()
    d.rectangle((8,16,15,47),tone(stone,-48))
    d.line((8,16,8,47),"#311f2a")
    for y in range(16,48,8):
        d.line((9,y,15,y),tone(stone,-72))
        d.line((9,y+1,15,y+1),tone(stone,-22))
    yield im
    im,d = panel()
    d.polygon([(8,2),(8,15),(16,15)],tone(stone,-48))
    d.line((8,2,8,15),"#311f2a")
    yield im


def tree(pine, snow=False):
    im,d = panel()
    bark = ["#281d26","#57352b","#965738","#d18a4b"]
    for x in [19,25,33,43]:
        d.line((29,30,x,rand(41,45)),bark[0],4)
        d.line((29,30,x,42),bark[2],2)
    d.polygon([(24,19),(35,22),(34,40),(38,43),(23,43),(26,39)],bark[0])
    for x in range(25,34):
        d.line((x,20,x+1,rand(38,42)),pick(bark[1:3]) if x<30 else bark[1])
    d.line((26,30,27,39),bark[3])
    if pine:
        colors = ["#142631","#1a3939","#245344","#337055","#5d925b","#96bd66"]
        if snow:
            colors = ["#172839","#274256","#447085","#78a2b4","#badbe4","#ebffff"]
        for tier in range(4):
            y,w = 37-tier*8, 21-tier*5
            for k in range(4):
                outline = []
                for dx in range(-w,w+1):
                    h = y-k*2-abs(dx)*5//w-abs((dx+3)%7-3)//2
                    outline.append((28+dx,h))
                d.polygon([(28,y-14),*outline],colors[k])
                d.polygon([(28,y-14),*outline[:w+2]],colors[k+1])
            for dx in range(-w+1,w,3):
                h = y-abs(dx)*5//w-rand(4,7)
                d.line((28+dx,h,28+dx-dx//4,h-2),colors[5 if dx<0 else 3])
                d.point((28+dx,h+1),colors[4 if dx<0 else 2])
    else:
        colors = ["#12292a","#1b3c32","#255535","#39733c","#57943c","#80ae43","#b7cc57"]
        for x,y,r in [(16,26,10),(38,26,12),(28,30,10),(44,19,9),(11,18,9),(24,20,13),(35,13,11),(20,11,10)]:
            d.ellipse((x-r,y-r,x+r,y+r),colors[0])
            for _ in range(105):
                dx,dy = rand(-r,r),rand(-r,r)
                if dx*dx+dy*dy>r*r:
                    continue
                c = max(1,min(5, int(3-(dx+dy)*1.8/r)+rand(-1,0)))
                a,b = x+dx,y+dy
                d.ellipse((a-2,b-1,a+2,b+2),colors[c])
                d.line((a-1,b-1,a,b-1),colors[c+1])
                d.point((a+2,b+1),colors[c-1])
    return im


def fountain():
    im,d = panel()
    def basin(x,y,w,h):
        for j,c in [(5,"#252435"),(4,"#494459"),(2,"#787684"),(0,"#ded0ae")]:
            d.ellipse((x-w,y-h+j,x+w,y+h+j),c)
        d.ellipse((x-w+3,y-h+2,x+w-3,y+h-2),"#424759")
        d.ellipse((x-w+4,y-h+4,x+w-4,y+h-2),"#21899b")
        d.arc((x-w+6,y-h+4,x+w-6,y+h-3),0,165,"#85ece4")
    basin(32,33,24,11)
    d.rectangle((27,18,37,34),"#484558")
    d.rectangle((28,18,33,34),"#a8a399")
    d.line((29,18,29,33),"#eee1c1")
    basin(30,18,13,7)
    for x in [19,24,36,40]:
        d.line((x,22,x+1,34),"#5399af",2)
        d.line((x,23,x,30),"#a7f4ff")
        d.arc((x-4,31,x+5,35),10,190,"#d4ffff")
    for dx in [-9,-4,4,9]:
        for t in range(16):
            d.point((30+dx*t//16,16-int(math.sin(math.pi*t/16)*(14-abs(dx)//2))),"#adfaff")
    return im


def stall(blue):
    # O comerciante ocupa a célula de trás, visível entre a lona e o balcão.
    im = Image.new("RGBA", (64,96))
    d = ImageDraw.Draw(im)
    ink,wood,light = "#331e25","#764027","#c88745"
    for x in (11,48):
        d.rectangle((x,14,x+5,90),ink)
        d.rectangle((x+1,15,x+4,88),wood)
        d.line((x+1,15,x+1,86),light)
        for y in (34,36,82,84):
            d.line((x,y,x+5,y),"#dcad61")
    d.rectangle((9,62,55,89),ink)
    for x in range(11,52,6):
        d.rectangle((x,70,x+4,87),wood)
        d.line((x,71,x,87),light)
    for y in [73,85]:
        d.rectangle((9,y,55,y+4),ink)
        d.rectangle((10,y,54,y+2),"#95552f")
        d.line((11,y,53,y),light)
        for x in [12,51]:
            d.point((x,y+1),"#f4c273")
    d.rectangle((7,59,56,70),ink)
    d.rectangle((8,60,55,66),"#ac6c39")
    d.line((8,67,55,67),"#e6ad60")
    if blue:
        # Ramos de ervas e vidros coloridos na botica.
        for x in (15,48):
            for dx in (-5,-3,0,3,5):
                d.line((x,61,x+dx,51+abs(dx)),"#23352b",3)
                d.line((x,60,x+dx,51+abs(dx)),"#91bc43")
            d.rectangle((x-4,59,x+4,64),"#a34025",ink)
            d.line((x-4,59,x+4,59),"#ffc977")
        for x,c in [(24,"#cd3251"),(32,"#3498bb"),(40,"#9459b4")]:
            d.rectangle((x-1,54,x+1,58),"#fac275",ink)
            d.ellipse((x-3,57,x+3,64),c,ink)
            d.line((x-1,58,x-2,60),"#f6edca")
    else:
        # Bigorna e lingotes sobre o balcão da forja.
        d.polygon([(10,53),(29,53),(28,57),(22,59),(22,61),(26,64),
                   (12,64),(16,60),(12,58)],"#60627a",ink)
        d.line((11,54,28,54),"#ddd9bf")
        d.line((13,55,25,55),"#9699ad")
        for x,y in [(30,60),(42,60),(36,55)]:
            d.polygon([(x,y+4),(x+2,y),(x+9,y),(x+11,y+4)],"#7b8199",ink)
            d.line((x+2,y+1,x+8,y+1),"#e9e6cf")
    d.polygon([(10,9),(53,9),(60,23),(60,28),(3,28),(3,23)],ink)
    for i in range(7):
        c = ("#297782" if blue else "#bb3630") if i%2==0 else "#f7cf8e"
        x = 4+8*i
        d.polygon([(11+i*6,10),(16+i*6,10),(x+7,23),(x,23)],c)
        d.line((11+i*6,10,x,23),tone(c,-28))
        d.rounded_rectangle((x,22,x+7,30),3,ink)
        d.rounded_rectangle((x,22,x+6,29),2,tone(c,-35))
        d.line((x,23,x+6,23),tone(c,23))
        d.line((x+1,28,x+5,28),"#eeb952")
    d.line((11,10,52,10),"#f6ca77")
    return im


def borders(kind, variant):
    # Um lado por vez para combinar as margens nos cantos.
    im = Image.new("RGBA",(32,32))
    d = ImageDraw.Draw(im)
    for x in range(32):
        phase = x*math.pi/16
        y = round(5+math.sin(phase)*(1+variant)+math.sin(phase*2+variant)*1.3)+rand(-1,1)
        if kind in (0,1,2,5,6,7):
            c = {1:"#74853d",5:"#c0d5e3",6:"#d69e59",7:"#d8b57f"}.get(kind,"#3c6036")
            d.line((x,0,x,y),tone(c,rand(-8,7)))
            if kind in (2,7):
                d.line((x,y,x,y+4),tone("#694635",rand(-10,10)))
                d.point((x,y+1),tone("#b28a58",rand(-10,10)))
                d.point((x,y+5),"#1e535f")
                if rand(0,3):
                    d.point((x,y+6),"#83dbcb")
            elif kind in (5,6):
                d.line((x,y,x,y+1),tone(c,-24))
                d.point((x,y-1),tone(c,19))
            else:
                d.point((x,y+1),pick(["#574632","#70603b","#844f33"]))
            if rand(0,1):
                d.line((x,y-1,x+1,y-3),tone(c,30))
            if not rand(0,3):
                d.point((x,y+rand(2,7)),tone(c,-6))
        elif kind == 3:
            for i in range(y+7):
                d.point((x,i),(35,125,137,min(255,(y+7-i)*23)))
            if not rand(0,3):
                d.point((x,y),"#3b929a")
        else:
            d.line((x,0,x,4),"#413937")
            if x%8:
                d.line((x,1,x,3),tone("#a89072",rand(-8,8)))
                d.point((x,1),"#d6bf93")
    return im


def accent(kind):
    im = Image.new("RGBA",(32,32))
    d = ImageDraw.Draw(im)
    if kind in (0,1):
        for x,y in [(9,18),(16,21),(21,14)]:
            d.ellipse((x-3,y-1,x+4,y+1),(20,29,22,116))
            for dx in (-4,-2,0,3):
                h = y-rand(3,7)
                d.line((x,y,x+dx,h),"#294627",2)
                d.line((x,y-1,x+dx,h),pick(["#a7b754","#81a43f","#668633"]))
            if kind:
                d.line((x-1,y-6,x+1,y-6),"#ffbb30")
                d.point((x,y-7),"#ffed94")
    elif kind == 2:
        for _ in range(8):
            x,y = rand(6,22),rand(9,22)
            r = rand(1,3)
            d.ellipse((x-r,y-1,x+r,y+2),"#5b3f33")
            d.ellipse((x-r,y-2,x+r-1,y),"#a88358")
            d.line((x-r,y-1,x,y-2),"#dcb078")
    elif kind == 3:
        for x,y in [(6,12),(15,11),(19,15),(12,19)]:
            d.line((x,y,x+3,y-2,x+2,y-3),(58,46,35,115))
            d.point((x+3,y-3),(235,205,150,142))
    elif kind == 4:
        for x,y in [(12,10),(19,14),(9,20)]:
            d.ellipse((x-5,y-2,x+5,y+4),"#175451")
            d.pieslice((x-5,y-3,x+4,y+2),50,355,"#76a345")
            d.line((x-3,y-2,x,y-2),"#bfd466")
        d.line((15,11,19,11),"#fcb9b0",2)
        d.point((17,10),"#fff3be")
    else:
        for x,y in [(11,10),(18,13),(13,19),(20,22)]:
            d.ellipse((x-1,y-2,x+1,y+2),(47,74,105,104))
            d.line((x-1,y+2,x+1,y+2),(236,252,255,180))
    return im


def well():
    im,d = panel()
    ink = "#282332"
    d.ellipse((10,26,53,47),ink)
    d.rectangle((10,24,53,38),ink)
    for y in (24,30,36):
        for x in range(10,53):
            h = y+int(6*math.sqrt(1-((x-31)/22)**2))
            if (x+y)%12:
                c = 20-(x-10)+rand(-5,5)
                d.line((x,h,x,h+4),tone("#817675",c))
                d.point((x,h),tone("#b2a08c",c))
    d.ellipse((10,15,53,34),"#bba586",ink)
    d.ellipse((14,18,49,31),ink)
    d.ellipse((16,22,47,30),"#175569")
    d.line((21,25,35,25),"#50afac")
    for x in (12,46):
        d.rectangle((x,4,x+5,28),ink)
        d.rectangle((x+1,6,x+4,27),"#78402c")
        d.line((x+1,8,x+1,26),"#ca8750")
    d.rectangle((9,11,54,15),ink)
    d.line((10,12,53,12),"#aa7649")
    for x in range(25,37,2):
        d.line((x,10,x,16),"#dbab64")
    d.line((34,15,34,23),"#c7955e")
    d.polygon([(28,20),(40,20),(38,28),(30,28)],"#a56339",ink)
    d.line((29,22,39,22),"#ffc479")
    d.arc((29,13,39,25),180,360,"#dbb98b")
    return im


def signpost():
    im,d = panel()
    ink = "#331e23"
    d.rectangle((28,9,34,46),ink)
    d.rectangle((29,10,32,44),"#8b4a29")
    d.line((29,13,29,42),"#d99956")
    for y,side in [(13,1),(24,-1)]:
        a,b = 31-side*13,31+side*11
        d.polygon([(a,y),(b,y),(b+5*side,y+5),(b,y+10),(a,y+10)],"#9a5f34",ink)
        d.line((a+side,y+1,b,y+1),"#e4af66")
        d.line((a+3*side,y+5,b-3*side,y+5),"#583019")
        d.line((b-4*side,y+3,b,y+5,b-4*side,y+7),"#f5d390")
        d.point((31,y+4),"#ffc97b")
    return im


def shrub(berries):
    im,d = panel()
    for x,y,r in [(24,34,8),(38,34,9),(30,29,9),(29,37,7)]:
        d.ellipse((x-r,y-r,x+r,y+r),"#162b29")
        for _ in range(75):
            a,b = rand(-r,r),rand(-r,r)
            if a*a+b*b >= r*r:
                continue
            color = rand(-12,9)-3*(a+b)
            d.line((x+a,y+b,x+a+2,y+b-1),tone("#466934",color))
            d.point((x+a,y+b-1),tone("#6b8831",color))
    if berries:
        for _ in range(10):
            x,y = rand(21,40),rand(27,38)
            d.rectangle((x,y,x+1,y+2),"#952634")
            d.point((x,y),"#ff9674")
    return im


def portal():
    im,d = panel()
    d.rounded_rectangle((14,6,49,47),12,"#36242a")
    d.rectangle((14,24,49,47),"#392730")
    d.rounded_rectangle((16,8,47,46),11,"#b18964")
    d.rectangle((16,23,47,46),"#9f7652")
    d.rounded_rectangle((21,12,42,44),10,"#291e25")
    d.rectangle((21,26,42,46),"#261b24")
    for x in [15,42]:
        for y in range(21,46,6):
            d.rectangle((x,y,x+6,y+5),"#563739")
            d.rectangle((x,y,x+5,y+3),"#b58f6d")
            d.line((x,y,x+5,y),"#dabc83")
        d.rectangle((x-1,26,x+6,34),"#36202b")
        d.rectangle((x+1,27,x+4,32),"#fd9034")
        d.rectangle((x+2,28,x+3,31),"#fff2a2")
    for a in range(180,361,30):
        angle = math.radians(a)
        d.line([(32+int(math.cos(angle)*r),22+int(math.sin(angle)*r)) for r in (10,15)],"#583836")
    d.polygon([(28,6),(35,6),(34,14),(29,14)],"#d9b47a","#74452f")
    for y in range(39,48,4):
        w = y//3
        d.rectangle((32-w,y,31+w,y+2),"#876655")
        d.line((32-w,y,31+w,y),"#c6a67c")
    return im


def compass():
    # Rosácea de pedra embutida na praça do Bastião.
    im = Image.new("RGBA",(128,128))
    d = ImageDraw.Draw(im)
    for radius, color in [(63,"#4d4140"),(61,"#c9ad7d"),(59,"#695044"),(57,"#947054"),
                          (49,"#d3b279"),(47,"#423941"),(44,"#526069"),(36,"#435158")]:
        d.ellipse((64-radius,64-radius,64+radius,64+radius),color)
    def polar(i,r):
        return (64+round(r*math.cos(i*math.pi/16)),64+round(r*math.sin(i*math.pi/16)))
    for i in range(32):
        d.line((polar(i,50),polar(i,58)),"#503f3c")
        d.line((polar(i+.13,51),polar(i+.13,57)),"#be9f6e")
        d.point(polar(i+.5,54),"#f2cf85")
    for i in range(0,32,4):
        tip = polar(i,54 if i%8 == 0 else 39)
        for sign,color in [(-1,"#ebc889"),(1,"#a2754c")]:
            d.polygon([(64,64),polar(i+2*sign,16),tip],color,"#513d38")
    for r,c in [(9,"#4d3836"),(7,"#fed88e"),(5,"#835635"),(4,"#a6442c")]:
        d.ellipse((64-r,64-r,64+r,64+r),c)
    for _ in range(2500):
        x,y = rand(0,127),rand(0,127)
        r,g,b,a = im.getpixel((x,y))
        n = rand(-15,12)
        if a:
            im.putpixel((x,y),(r+n,g+n,b+n,228))
    return im


def banner():
    im,d = panel()
    d.polygon([(23,15),(42,15),(42,42),(33,49),(23,42)],"#301a29")
    d.polygon([(24,16),(40,16),(40,40),(32,46),(24,40)],"#9d2d29","#e4b457")
    d.line((26,16,26,40),"#c4452c")
    d.line((38,16,38,40),"#711d2c",2)
    d.polygon([(32,21),(36,30),(32,37),(28,30)],"#ffe491")
    d.polygon([(32,26),(34,30),(32,33),(30,30)],"#7a3323")
    d.rectangle((20,14,44,17),"#43272a")
    d.line((20,14,44,14),"#f5c574")
    return im


def chimney():
    im,d = panel()
    d.polygon([(22,11),(31,20),(31,42),(22,33)],"#563737")
    d.rectangle((31,20,45,42),"#362329")
    im.paste(stones("#99563d", 8, 8).crop((0,0,13,21)),(32,21))
    d.rectangle((27,15,48,22),"#482f32")
    d.rectangle((28,15,47,20),"#91553b")
    d.polygon([(20,8),(40,8),(48,16),(27,16)],"#d7a069","#4b2b25")
    d.polygon([(26,10),(38,10),(42,14),(30,14)],"#291e29")
    d.polygon([(20,8),(27,16),(27,22),(20,14)],"#623332")
    return im


def main():
    layout = {name: (x,y) for y,row in enumerate(world.LAYOUT) for x,name in enumerate(row)}
    biome_layout = json.loads(Path(biomes.LAYOUT_JSON).read_text(encoding="utf8"))["tiles"]
    for source, coords, rows in [(world, layout, 6), (biomes, biome_layout, 9)]:
        tiles = source.build()
        ground(tiles)
        for name, tile in tiles.items():
            if name != "chest" and tile.getextrema()[3][0] == 0:
                tile = ImageEnhance.Color(tile).enhance(1.12)
                tiles[name] = ImageEnhance.Brightness(tile).enhance(1.17)
        sheet = Image.new("RGBA", (256, rows*32))
        for key, (x,y,*_) in coords.items():
            sheet.paste(tiles[key], (32*x,32*y))
        sheet.save(source.OUT)
    blend.main()
    atlas = Image.new("RGBA",(8*64,24*64))
    for row in range(6):
        for i, spr in enumerate(architecture(row)):
            atlas.paste(spr,(i*64+(16 if i==5 else 0),row*64+(16 if i==5 else 0)))
    for i,spr in enumerate([tree(False),tree(True),tree(False),tree(True),tree(True,True),tree(True,True),fountain()]):
        atlas.paste(spr,(64*i,384))
    # Sombras projetadas e sombra de contato
    for i in range(4):
        im,d = panel()
        if i==0:
            d.rectangle((25,25,56,56),(21,12,34,86))
            d.rectangle((25,25,47,47),(21,12,34,112))
        else:
            w = [0,21,14,10][i]
            d.ellipse((38-w,43-w//2,38+w,43+w//2),(14,12,30,89))
            d.ellipse((32-w//2,38,32+w//2,46),(14,12,30,127))
        atlas.paste(im,(64*i,448))
    atlas.paste(portal(),(448,384))
    atlas.paste(compass(),(384,512))
    atlas.paste(banner(),(256,448))
    atlas.paste(chimney(),(320,448))
    for i in range(2):
        atlas.paste(stall(i),(384+64*i,640))
    for i,spr in enumerate([well(),signpost(),shrub(False),shrub(True)]):
        atlas.paste(spr,(i*64,640))
    for i in range(6):
        atlas.paste(accent(i),(i*32,512))
    for v in range(4):
        for kind in range(8):
            edge = borders(kind,v)
            for direction in range(4):
                atlas.paste(edge.rotate(-90*direction),((v%2)*256+kind*32,1280+(v//2)*128+direction*32))
    atlas.paste(daylight(),(0,768))
    atlas.save(OUT/"relief.png")


if __name__ == "__main__":
    main()
