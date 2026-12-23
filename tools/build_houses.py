"""Casas em projeção oblíqua. Uso na raiz do projeto: python tools/build_houses.py.

Cada painel tem duas coordenadas locais: distância ao longo da parede e
altura sobre a fundação. Projetar o mesmo painel nos eixos X e Y mantém
soleiras, janelas e vigas alinhadas nas quatro orientações.
"""
from pathlib import Path
from random import Random

from PIL import Image, ImageColor, ImageDraw

OUT = Path(__file__).resolve().parents[1] / "assets" / "tiles" / "houses.png"
# Formatos produzidos por build_overworld e build_town_tiles. A porta
# é a própria célula transitável, medida a partir do canto noroeste.
PLANS = [(5, 4, (0, 1)), (5, 4, (0, 2)), (5, 6, (4, 2)), (5, 4, (4, 2)),
         (6, 4, (2, 0)), (6, 4, (3, 0)), (6, 4, (2, 3)), (6, 4, (3, 3))]
# Reboco, luz, madeiramento, pedra, piso e tecido por região.
COLORS = [
    ("#e4c896", "#fff0c7", "#83462b", "#897669", "#bb854f", "#983435"),
    ("#f1bd7b", "#ffe2a3", "#954c30", "#b27249", "#cf985c", "#207375"),
    ("#c5d3d2", "#f1fbff", "#734332", "#60687b", "#a67951", "#335a87"),
]
INK = "#382328"
HEIGHT = 26
BEAM = 6


def tint(color, value):
    return tuple(min(255, max(0, c + value)) for c in ImageColor.getrgb(color))


def panel(surface, wood, stone, kind, rng):
    """Face plana. A linha zero fica junto à viga superior."""
    im = Image.new("RGBA", (32, HEIGHT), surface)
    d = ImageDraw.Draw(im)
    for _ in range(130):
        x, y = rng.randrange(32), rng.randrange(HEIGHT)
        d.line((x,y,x+rng.randrange(3),y),tint(surface, rng.randint(-9, 9)))
    for j in range(2):
        y = 18 + j*4
        for x in range(-6*j, 32, 12):
            c = rng.randint(-12, 9)
            d.rectangle((x,y,x+11,y+3),tint(stone,c-49))
            d.line((x+1,y,x+10,y),tint(stone,c+30))
            d.rectangle((x+1,y+1,x+10,y+2),tint(stone,c))
    d.line((0,0,31,0),tint(wood,-22))
    d.line((0,1,31,1),tint(surface,-26))
    d.line((0,17,31,17),tint(wood,-16))
    if kind == "window":
        d.rectangle((6,3,25,18),tint(wood,-32))
        d.rectangle((7,2,24,16),wood,INK)
        d.rectangle((9,4,22,15),"#251e28")
        for x in (10,16):
            for y in (5,11):
                d.rectangle((x,y,x+4,y+3),"#8a4927")
                d.rectangle((x+1,y+1,x+4,y+3),"#db8538")
                d.line((x+2,y+1,x+4,y+1),"#ffdf84")
                d.point((x+3,y+2),"#ffe7a0")
        d.line((8,3,23,3),tint(wood,53))
        d.line((15,4,15,15),tint(wood,30))
        d.line((9,10,22,10),tint(wood,16))
        d.rectangle((5,16,26,18),INK)
        d.line((5,16,26,16),"#f1b566")
        d.line((6,17,25,17),wood)
    if kind == "lamp":
        d.rectangle((14,7,17,15),INK)
        d.line((15,12,15,6),"#a46535",2)
        d.polygon([(10,7),(12,4),(19,4),(21,7),(19,11),(12,11)],INK)
        d.rectangle((12,6,19,9),"#d6521e")
        d.rectangle((13,5,18,8),"#ff9a22")
        d.rectangle((14,6,17,8),"#ffec8b")
        d.line((12,4,19,4),"#87472a")
        d.point((13,12),"#fc9d35")
    return im


def room(w, h, floor, textile, rng):
    im = Image.new("RGBA", (w,h))
    d = ImageDraw.Draw(im)
    for i,y in enumerate(range(26,h,8)):
        for x in range(26-16*(i%2),w,32):
            a = max(26,x)
            shade = rng.randint(-9,8)
            d.rectangle((a,y,x+31,y+7),tint(floor,-53))
            d.rectangle((a,y,x+30,y+6),tint(floor,shade))
            d.line((a,y,x+30,y),tint(floor,shade+33))
            for _ in range(13):
                u, v = rng.randint(a,x+28), rng.randint(y+1,y+6)
                d.line((u,v,min(u+rng.randint(1,9),x+30),v),tint(floor,shade+rng.randint(-17,16)))
            d.point((a+2,y+3),tint(floor,-44))
    # Tapete com franja e bordado, centralizado na parte livre do cômodo.
    x,y = w//2,64
    for k in range(-11,12,2):
        d.line((x-22,y+k,x+22,y+k),"#e2ba74")
    for n,col in enumerate((INK,textile,"#e6b565",textile,tint(textile,-21),textile)):
        d.rectangle((x-19+n,y-12+n,x+19-n,y+12-n),col)
    for u in (-10,0,10):
        d.polygon([(x+u,y-5),(x+u+5,y),(x+u,y+5),(x+u-5,y)],outline="#e6b565")
        d.point((x+u,y),"#ffdb8a")
    shade = Image.new("RGBA",im.size)
    d = ImageDraw.Draw(shade)
    for i in range(11):
        d.rectangle((31+i,31+i,w-1-i,h-1-i),outline=(30,10,24,90-8*i))
    im.alpha_composite(shade)
    return im


def house(width, height, door, material):
    surface,light,wood,stone,floor,textile = COLORS[material]
    rng = Random(183+material*27+width)
    w,h = width*32,height*32
    im = room(w,h,floor,textile,rng)
    d = ImageDraw.Draw(im)
    wing = height == 6
    if wing:
        d.rectangle((0,128,89,h-1),(0,0,0,0))
        # Sombra interna da parede do anexo.
        for x in range(8):
            d.line((96+x,120,96+x,164),tint(floor,-39+x*4))

    def wall(side, end, start, stop):
        # Projeção comum (x-z, y-z). As juntas são verticais no espaço
        # da construção e diagonais no desenho. Cada extremidade inclui
        # o mesmo pilar de 6 x 6, até nas portas de canto.
        def project(u,z):
            return (end-z,u-z) if side else (u-z,end-z)

        for i in range(start,stop):
            cell = (end//32,i+1) if side else (i+1,end//32)
            if cell == door:
                continue
            elif i == 0 and (side or end == 31):
                kind = "lamp"
            elif i == stop-1 and (end == 31 or (wing and end in (95,127))):
                kind = "plain"
            elif i%2 or side:
                kind = "window"
            else:
                kind = "plain"
            tile = panel(surface,wood,stone,kind,rng)
            u = 32*(i+1)
            for y in range(HEIGHT):
                z = HEIGHT-1-y
                if side:
                    for x in range(32):
                        r,g,b,_ = tile.getpixel((x,y))
                        im.putpixel(project(u+x,z),(int(r*.81),int(g*.81),int(b*.85),255))
                else:
                    im.paste(tile.crop((0,y,32,y+1)),project(u,z))

        for i in range(start,stop+1):
            u = 32*i+31
            for j in range(BEAM):
                c = [INK,tint(wood,28),wood,tint(wood,-5),tint(wood,-17),INK][j]
                d.line((project(u-j,0),project(u-j,HEIGHT)),c)
        # Aresta superior contínua. A madeira fica exposta sobre os pilares.
        for j in range(BEAM):
            c = [tint(surface,-41),light,tint(light,-9),light,light,tint(wood,-10)][j]
            d.line((project(start*32+26+j,HEIGHT+j),project(stop*32+31+j,HEIGHT+j)),c)
        for i in range(start,stop+1):
            a,b = project(32*i+31,HEIGHT)
            d.rectangle((a-5,b-5,a,b),wood)
            d.line((a-5,b-5,a,b-5),tint(wood,47))
            d.line((a-5,b-4,a-5,b),tint(wood,18))
            d.point((a-2,b-2),tint(wood,-21))

    wall(False,31,0,width-1)
    wall(True,31,0,3)
    wall(True,w-1,0,height-1)
    if wing:
        wall(False,127,0,2)
        wall(True,95,3,5)
    wall(False,h-1,2 if wing else 0,width-1)

    # Todo o vão usa o mesmo deslocamento da parede, inclusive os degraus
    # e as ombreiras. Assim ele nunca recorta a janela do painel vizinho.
    side = door[0] in (0,width-1)
    u = (door[1] if side else door[0])*32
    v = (door[0] if side else door[1])*32
    def entry(s,t):
        a,b = u+s+max(0,t-5)-26,v+t
        return (b,a) if side else (a,b)
    # Recorte da parede que passa à frente de quem atravessa o vão.
    # A mesma projeção dos degraus determina a borda pixel a pixel.
    mask = Image.new("L", im.size)
    front = ImageDraw.Draw(mask)
    for t in range(32):
        front.line((entry(26,t),entry(57,t)),255)
        color = tint(floor,[-28,20,0,6,2,-3][t%6]-max(0,12-t)*3)
        if 14 <= t:
            color = tint(stone,[92,67,59,50,-28,-49][(t-14)%6])
        d.line((entry(0,t),entry(25,t)),color)
        for s in (0,24):
            d.point(entry(s,t),INK)
            d.point(entry(s+1,t),tint(wood,21))
    for s in (-2,28):
        x,y = entry(s,7)
        if s > 0:
            front.rectangle((x-3,y-4,x+3,y+4),255)
        d.rectangle((x-3,y-4,x+3,y+4),INK)
        d.rectangle((x-2,y-3,x+2,y+3),wood)
        d.rectangle((x-2,y-2,x+2,y+1),"#ef7625")
        d.rectangle((x-1,y-2,x+1,y),"#fff3a4")
    x,y = door[0]*32,door[1]*32
    box = (x,y,x+32,y+32)
    jamb = Image.new("RGBA",(32,32))
    jamb.paste(im.crop(box),mask=mask.crop(box))
    return im,jamb


def main():
    atlas = Image.new("RGBA",(192*len(PLANS),192*len(COLORS)))
    for j in range(len(COLORS)):
        for i,(width,height,door) in enumerate(PLANS):
            sprite,jamb = house(width,height,door,j)
            # A silhueta pode recuar nas quinas, mas nenhuma fileira pode
            # deixar o tile de baixo aparecer entre os painéis.
            alpha = sprite.getchannel("A")
            for y in range(sprite.height):
                strip = alpha.crop((0,y,sprite.width,y+1))
                bounds = strip.getbbox()
                if not bounds or strip.crop(bounds).getextrema() != (255,255):
                    raise ValueError(f"Fresta na planta {i}, material {j}, linha {y}")
            atlas.paste(sprite,(192*i,192*j))
            # Faixa livre sob as duas primeiras casas de cada material.
            atlas.paste(jamb,(32*i,192*j+160))
    # Na área livre sob a primeira planta, lajes de acesso (N, L, S, O).
    step = Image.new("RGBA",(32,32))
    d = ImageDraw.Draw(step)
    for x,y,w in [(3,25,12),(16,25,12),(8,19,14),(17,12,9),(6,9,10)]:
        d.rounded_rectangle((x,y+1,x+w,y+6),2,(36,24,26,122))
        d.rounded_rectangle((x,y,x+w-1,y+5),1,"#65584a")
        d.rounded_rectangle((x,y,x+w-2,y+3),1,"#b4a17c")
        d.line((x+1,y,x+w-3,y),"#e5cea4")
        d.point((x+3,y+2),"#887763")
    for i in range(4):
        atlas.paste(step.rotate(-90*i),(i*32,128))
    atlas.save(OUT)


if __name__ == "__main__":
    main()
