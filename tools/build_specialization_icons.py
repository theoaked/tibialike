"""Gera os emblemas das técnicas e a ampulheta das passivas com Pillow."""
import json
from math import cos, sin, pi

from PIL import Image, ImageDraw, ImageEnhance
from build_icons_v9_t2 import SCHOOL, background, canvas, drop, eye, flame, outline, skull
from build_specializations import TECH, ART, ROOT

OUT = ROOT / 'assets/sprites/spells'
SCHOOL.update({
    'blades': ((40, 56, 79), (79, 122, 166)),
    'defense': ((31, 54, 88), (73, 119, 174)),
    'heavy': ((76, 33, 25), (144, 60, 31)),
    'unarmed': ((74, 41, 23), (172, 99, 39)),
    'archery': ((14, 53, 62), (46, 112, 117)),
    'stealth': ((43, 22, 65), (116, 60, 131)),
})
LIGHT, GOLD, DARK, WHITE = '#fff4ae', '#f6a531', '#241837', '#f0fbff'
ICE, STEEL, RED, TEAL = '#91e4ff', '#6c8ecc', '#ef3b4f', '#53ffdd'


def portrait(sp):
    summon = sp['summon']
    path = ROOT / 'assets/chars' / ('pl_mob_' + summon['mob'] + '.json')
    layer = json.loads(path.read_text(encoding='utf8'))['layers'][0]
    x, y, w, _, _ = layer['anims']['walk']
    y += w * (1 if summon['mob'] in ['hellhound', 'snow_wolf'] else 2)
    sheet = Image.open(ROOT / layer['texture'].removeprefix('res://')).convert('RGBA')
    body = sheet.crop((x, y, x+w, y+w))
    body = body.crop(body.getbbox())
    # Preserva a paleta da invocação e realça o rosto na escala do ícone.
    if body.height > body.width:
        body = body.crop((0, 0, body.width, min(body.height, round(1.16*body.width))))
    body = ImageEnhance.Brightness(body).enhance(1.35)
    rgb = body.split()
    channels = [rgb[i].point(lambda v: round(v*k)) for i,k in enumerate(summon['tint'][:3])]
    body = Image.merge('RGBA', (*channels, rgb[3]))
    body.thumbnail((23,22), Image.Resampling.NEAREST)
    im = canvas()
    im.alpha_composite(body, ((32-body.width)//2, (32-body.height)//2))
    return im


def icon(art, spell):
    plate = canvas()
    background(plate, spell['skill'])
    im = canvas()
    d = ImageDraw.Draw(im)
    line, poly, oval = d.line, d.polygon, d.ellipse

    def shine(x, y, r, color):
        poly([(x,y-r),(x+1,y-1),(x+r,y),(x+1,y+1),(x,y+r),(x-1,y+1),(x-r,y),(x-1,y-1)],color)
        d.point((x,y),WHITE)

    def sun(x, y, r):
        for i in range(8):
            a = i*pi/4
            line([(x,y),(x+round(cos(a)*(r+2)),y+round(sin(a)*(r+2)))],GOLD,2 if r>5 else 1)
        oval((x-r,y-r,x+r,y+r),LIGHT)
        oval((x-r+1,y-r+1,x+r-1,y+r-1),GOLD)
        shine(x,y,r-1,WHITE)

    if art == 'ally':
        im = portrait(spell)
        # Mantém uma silhueta legível em fundos de cor próxima à do aliado.
        halo = outline(im.copy())
        for x in range(32):
            for y in range(32):
                if halo.getpixel((x,y))[3] and not im.getpixel((x,y))[3]:
                    im.putpixel((x,y), tuple(round(220*c) for c in spell['summon']['tint'][:3]) + (255,))
    elif art in ('rend', 'sunblade', 'coin', 'spear'):
        if art == 'sunblade':
            sun(12,11,6)
        if art == 'spear':
            line([(7,25),(19,13)],GOLD,3)
            poly([(13,14),(25,5),(23,13),(16,17)],ICE)
            line([(14,15),(25,5)],WHITE)
            poly([(14,16),(16,18),(24,19),(20,23),(13,19)],RED)
        else:
            poly([(9,20),(20,7),(26,5),(24,11),(13,23)],STEEL)
            poly([(9,20),(20,7),(26,5),(11,21)],WHITE)
            line([(7,25),(13,19)],GOLD,3)
            line([(7,16),(16,25)],LIGHT,2)
            if art == 'rend':
                for x in (15,19,23):
                    line([(x,15),(x-2,21)],RED,2)
            elif art == 'coin':
                oval((15,14,26,25),GOLD, LIGHT,2)
                line([(20,17),(20,22)],LIGHT,2)
    elif art == 'orbit':
        d.arc((5,8,26,23),198,345,ICE,3)
        d.arc((5,8,26,23),18,165,WHITE,3)
        poly([(5,12),(12,13),(7,18)],WHITE)
        poly([(26,19),(19,18),(24,13)],WHITE)
        shine(16,16,4,RED)
    elif art == 'shield':
        poly([(7,7),(16,5),(24,7),(23,18),(16,25),(8,18)],LIGHT)
        poly([(9,9),(16,7),(22,9),(21,17),(16,22),(10,17)],STEEL)
        poly([(15,8),(19,13),(15,16),(19,20),(13,16),(16,13)],WHITE)
        for y in (20,23):
            line([(5,y),(11,y+3)],ICE)
            line([(27,y),(21,y+3)],ICE)
    elif art == 'sun':
        sun(16,15,8)
        d.arc((7,19,24,27),0,180,WHITE,2)
    elif art == 'axes':
        for s in (-1,1):
            line([(16+s*7,24),(16-s*7,9)],GOLD,3)
            poly([(16-s*2,10),(16-s*7,5),(16-s*12,11),(16-s*11,16),(16-s*8,11)],STEEL)
            line([(16-s*7,5),(16-s*11,10),(16-s*11,15)],WHITE,2)
    elif art == 'quake':
        for s in (-1,1):
            poly([(16+s*3,6),(16+s*7,13),(16+s*4,16),(16+s*7,24),(16+s,17),(16+s*3,13)],GOLD)
            line([(16+s*7,17),(16+s*11,13)],LIGHT,2)
        shine(16,12,5,WHITE)
    elif art == 'palm':
        for i,h in enumerate((10,7,5,8)):
            line([(9+i*3,15),(9+i*3,h)],'#efb371',2)
        poly([(8,14),(20,14),(23,11),(25,12),(19,21),(19,25),(11,25)],'#fbc276')
        shine(15,17,4,WHITE)
    elif art == 'lotus':
        for s in (-1,1):
            poly([(16,24),(16+s*8,20),(16+s*12,12),(16+s*6,14)],'#fb79aa')
            poly([(16,22),(16+s*6,16),(16+s*6,8),(16+s,12)],'#ffb7d5')
        poly([(16,22),(12,14),(16,5),(20,14)],WHITE)
        shine(16,17,4,GOLD)
    elif art in ('arrows','venom'):
        for s in (-1,0,1):
            x,y = 16+s*9, 5+abs(s)*4
            line([(16+s*3,24),(x,y)],WHITE if art=='arrows' else '#d5ff78',2)
            poly([(x,y),(x-3-s*2,y+6),(x+3-s*2,y+6)],ICE if art=='arrows' else '#67db53')
        shine(16,21,4,TEAL if art=='arrows' else '#93ff26')
    elif art == 'fang':
        for s in (-1,1):
            poly([(16+s*10,8),(16+s*3,10),(16+s*2,23),(16+s*7,17)],WHITE)
            line([(16+s*3,10),(16+s*2,22)],'#aa82ce',2)
            line([(16+s*2,23),(16+s*2,25)],RED,2)
    elif art == 'moon':
        oval((6,5,25,25),RED)
        oval((12,3,27,18),DARK)
        d.arc((6,5,25,25),105,225,'#ffcd99',2)
        shine(22,11,4,WHITE)
    elif art == 'crystals':
        for s,c in [(-1,TEAL),(1,'#f9a6ff'),(0,ICE)]:
            x,y = 16+s*8,4+abs(s)*6
            poly([(x,y),(x-4,y+6),(16+s*4,25),(x+4,y+6)],c)
            poly([(x,y),(x-4,y+6),(16+s*4,25)],WHITE)
    elif art == 'flame':
        flame(im)
        d.arc((5,9,26,24),0,180,LIGHT,2)
    elif art == 'forge':
        poly([(4,14),(26,14),(24,19),(20,19),(20,23),(24,25),(10,25),(13,22),(13,19),(8,18)],STEEL)
        line([(5,14),(26,14)],WHITE,2)
        line([(23,6),(15,13)],GOLD,3)
        line([(12,6),(19,13)],ICE,5)
        shine(12,14,5,LIGHT)
    elif art == 'suns':
        for x,y in [(16,9),(9,20),(23,20)]:
            sun(x,y,4)
    elif art == 'eye':
        eye(im)
        d.arc((7,5,24,25),194,346,TEAL)
        d.arc((7,6,24,26),10,164,TEAL)
    elif art == 'bones':
        for s in (-1,1):
            line([(16+s*9,23),(16-s*9,10)],WHITE,3)
            for x,y in [(16+s*9,23),(16-s*9,10)]:
                oval((x-2,y-2,x+2,y+2),LIGHT)
        skull(im)
    elif art == 'blood':
        drop(im)
        d.arc((5,11,26,26),0,180,'#ff7998',2)
    elif art == 'roots':
        for s in (-1,1):
            line([(16,11),(16+s*3,18),(16+s*9,20),(16+s*10,24)],GOLD,2)
            line([(16,15),(16+s,21),(16+s*4,25)],LIGHT,2)
            poly([(16,14),(16+s*9,12),(16+s*10,7),(16+s*3,8)],'#90df4b')
            line([(16,13),(16+s*7,9)],LIGHT)
    elif art == 'star':
        for x,y,r in [(15,14,9),(24,19,4),(11,24,3)]:
            shine(x,y,r,LIGHT)
    elif art == 'plus':
        line([(16,6),(16,22)],TEAL,5)
        line([(8,14),(24,14)],TEAL,5)
        shine(16,14,4,WHITE)
        d.arc((5,11,26,26),0,180,ICE,2)
    elif art == 'hourglass':
        poly([(9,7),(23,7),(18,16),(23,24),(9,24),(14,16)],ICE)
        poly([(11,9),(21,9),(16,15)],GOLD)
        poly([(11,23),(16,19),(21,23)],GOLD)
        line([(16,13),(16,19)],LIGHT)
        for y in [6,24]:
            line([(8,y),(24,y)],'#bf652c',3)
            line([(8,y-1),(24,y-1)],LIGHT)
    else:
        raise ValueError(art)
    plate.alpha_composite(outline(im))
    return plate


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    for sid, data in TECH.items():
        icon(ART[sid], data).save(OUT / (sid+'.png'))
    icon('hourglass', {'skill':'defense'}).save(OUT/'quick_recovery.png')
