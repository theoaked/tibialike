"""Sprites da forma de corvo e ícones de transmutação. Rode com Pillow instalado."""
import json
from pathlib import Path

from PIL import Image, ImageDraw

from build_icons_v9_t2 import background, canvas, outline

ROOT = Path(__file__).resolve().parents[1]
CHARS = ROOT / 'assets/chars'
SPELLS = ROOT / 'assets/sprites/spells'
SIZE = 56
# Paleta de penas e bico. O contorno da boca é sempre opaco.
INK, DEEP, BASE, TOP, RIM = '#0c0c19', '#18182d', '#282e49', '#414f76', '#738db1'
BEAK, SHEEN, EYE = '#677587', '#b4c3d2', '#ffcf51'


def raven(row, frame, action):
    im = Image.new('RGBA', (SIZE, SIZE))
    d = ImageDraw.Draw(im)
    wing = [-.54, -.99, -.2, .94, .14, -.96, -.17, .91, .16][frame]
    bob = [0, 1, 0, -2, -1, 1, 0, -2, -1][frame]
    jab = [0, -1, 0, 3, 5, 3, 1, 0][frame] if action == 'slash' else 0
    if action == 'hurt':
        wing = .1 - .12*frame
        bob = frame * 2
    side = row in (1, 3)
    ox = 28 - jab if side else 28
    oy = 26 + bob + (0 if side else jab*(1 if row == 2 else -1))

    def pts(points):
        return [(ox+round(x), oy+round(y)) for x, y in points]

    def p(color, *points):
        d.polygon(pts(points), fill=color)

    def line(color, *points):
        d.line(pts(points), fill=color)

    def oval(color, a, b):
        d.ellipse(pts([a, b]), fill=color)

    def feather_fan(direction, far=False):
        # Ombro fixo, asa dobra no cotovelo e as rêmiges abrem em leque.
        y = 15*wing
        def pos(x, dy):
            if side:
                return (x*.69 + dy*.51 + (4 if far else -3), dy + y*x/18 - 2)
            return (x*direction, dy + y*x/23 - 2)
        def patch(c, *points):
            p(c, *(pos(*pair) for pair in points))
        patch(INK, (1,-1),(10,-4),(18,-3),(24,0),(18,2),(8,7),(1,4))
        for i in range(5):
            f = 25 - 2*i
            h = i*2
            patch(INK, (8-i*.45,0), (f-3,h-2), (f,h+1), (f-5,h+1), (7-i,6))
            patch(DEEP if far else BASE, (8-i*.45,0), (f-4,h-1), (f-1,h), (8-i,4))
        patch(DEEP, (2,1),(11,-3),(19,0),(11,5),(6,5),(2,3))
        patch(BASE, (1,-1),(10,-3),(17,-2),(12,1),(7,2))
        patch(BASE if far else TOP, (2,-1),(9,-3),(15,-2),(8,0),(6,0))
        line(TOP if far else RIM, pos(3,-1),pos(9,-3),pos(13,-2))
        for i in range(3):
            line(BASE if far else TOP, pos(10,1+i),pos(13-i,2+i))
    if side:
        feather_fan(1, True)
        p(INK, (2,0),(17,0),(22,3),(19,4),(21,6),(15,6),(16,8),(1,6))
        p(BASE,(4,1),(17,1),(20,3),(15,3),(8,5))
        line(TOP,(14,4),(19,5))
        for k in (0,4):
            line(INK, (k,4),(k+1,8),(k-2,8),(k-2,9))
            line(BEAK, (k+1,6),(k+1,7))
        oval(INK,(-10,-6),(12,7))
        oval(DEEP,(-9,-5),(10,6))
        p(BASE,(-8,-3),(1,-5),(9,0),(-3,5),(-9,2))
        feather_fan(1)
        oval(INK,(-14,-10),(-3,1))
        oval(BASE,(-13,-9),(-4,0))
        p(DEEP,(-13,-3),(-10,2),(-5,5),(-6,2),(-3,3),(-5,-3))
        line(RIM,(-12,-7),(-10,-9),(-8,-9))
        line(TOP,(-8,-9),(-5,-7),(-4,-5))
        p(INK,(-13,-6),(-18,-5),(-21,-2),(-21,0),(-18,-1),(-12,-1),(-10,-3))
        p(BEAK,(-13,-5),(-18,-4),(-20,-2),(-12,-3))
        line(SHEEN,(-19,-3),(-17,-4),(-14,-4))
        line(BASE,(-17,-2),(-12,-2))
        oval(INK,(-13,-7),(-9,-4))
        line(EYE,(-12,-5),(-11,-5))
        line(TOP,(-12,-7),(-9,-6))
        if row == 3:
            im = im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    else:
        for s in (-1,1):
            p(INK,(0,2),(s*9,13),(s*6,12),(s*6,15),(s*2,13),(0,16))
            p(BASE,(0,3),(s*7,12),(s*4,10),(s*4,13),(0,11))
            feather_fan(s)
        oval(INK,(-7,-8),(7,10))
        oval(DEEP,(-6,-7),(6,9))
        for s in (-1,1):
            p(BASE,(0,-7),(6*s,-4),(5*s,2),(s,8),(0,6))
            line(TOP,(6*s,-2),(5*s,2),(3*s,4))
        oval(INK,(-6,-11),(6,2))
        oval(BASE,(-5,-10),(5,1))
        line(RIM,(-4,-8),(-2,-10),(1,-10))
        line(TOP,(1,-10),(4,-8))
        if row == 2:
            for s in (-1,1):
                p(INK,(s,-4),(5*s,-6),(4*s,-2),(s,-2))
                line(EYE,(2*s,-4),(3*s,-4))
                line(BEAK,(3*s,7),(4*s,9),(2*s,9))
            p(INK,(-3,-3),(0,-5),(3,-3),(2,2),(0,5),(-2,2))
            p(BEAK,(-2,-2),(0,-4),(2,-2),(0,3))
            line(SHEEN,(0,-3),(0,1))
        else:
            for s in (-1,1):
                line(TOP,(4*s,-5),(3*s,-1),(s,0))
                line(TOP,(4*s,4),(2*s,6))
    return im


def build_raven():
    sheet = Image.new('RGBA', (SIZE*9, SIZE*9))
    anims = {}
    for name, offset, cols, rows in [('walk',0,9,4),('slash',4,8,4),('hurt',8,8,1)]:
        anims[name] = [0, offset*SIZE, SIZE, cols, rows]
        for row in range(rows):
            for col in range(cols):
                im = raven(2 if name == 'hurt' else row, col, name)
                sheet.paste(im, (col*SIZE, (offset+row)*SIZE))
    sheet.save(CHARS/'druid_raven.png')
    manifest = {'foot': 15, 'layers': [{'z':0,'texture':'res://assets/chars/druid_raven.png','anims':anims}]}
    (CHARS/'druid_raven.json').write_text(json.dumps(manifest, indent='\t')+'\n', encoding='utf8')

def emblem(name):
    plate, im = canvas(), canvas()
    background(plate, 'nature')
    d = ImageDraw.Draw(im)
    p, line, dot = d.polygon, d.line, d.point
    white = '#fff5c3'
    black = '#19172a'
    if name == 'spider_form':
        for s in (-1,1):
            for x, y, h in [(10,6,10),(12,12,14),(10,19,23),(8,24,27)]:
                line([(16,15),(16+s*x,y),(16+s*(x-2),h)], '#e3bb8e', 2)
        d.ellipse((11,6,20,18),'#372447')
        p([(16,7),(19,11),(16,16),(13,11)],'#ed6847')
        d.ellipse((11,15,20,22),'#6a4868')
        for x in (13,15,17,19):
            dot((x,18),white)
        for x in (13,18):
            line([(x,21),(x,24)],white)
    if name in ('boar_form','jackal_form','hellhound_form'):
        boar = name == 'boar_form'
        flame = name == 'hellhound_form'
        base = '#9d6246' if boar else ('#4c2840' if flame else '#ce8137')
        light = '#de9c69' if boar else ('#ea4c26' if flame else '#ffcd78')
        for s in (-1,1):
            tip = 9 if boar else 4
            p([(16,15),(16+s*11,tip),(16+s*8,16),(16+s*11,19),(16,25)], base)
            p([(16+s*4,13),(16+s*9,tip+3),(16+s*6,15)], black)
        p([(8,14),(12,10),(19,10),(23,14),(20,21),(16,26),(12,21)], light)
        p([(12,10),(19,10),(16,17)], base)
        for s in (-1,1):
            line([(16+s*3,16),(16+s*6,14)],black,2)
            dot((16+s*4,15),white)
            if boar:
                p([(16+s*5,23),(16+s*9,18),(16+s*8,23)],white)
            if flame:
                p([(16,12),(16+s*4,9),(16+s*2,8),(16+s*2,5)],'#ffa529')
        if boar:
            d.ellipse((10,18,21,25),'#692d29')
            d.ellipse((11,18,20,23),'#eea48e')
            for x in (14,17):
                line([(x,20),(x,22)],black)
        else:
            p([(13,21),(19,21),(16,25)],black)
            if flame:
                p([(16,4),(18,10),(16,15),(14,10)],'#ffea61')
    if name == 'frost_slime_form':
        p([(5,23),(8,14),(13,11),(16,6),(23,13),(27,24),(21,26),(11,26)],'#79d4ef')
        p([(6,23),(13,20),(20,21),(24,16),(27,24),(21,26),(11,26)],'#4592c9')
        line([(10,15),(15,11),(16,8)],white,2)
        for x in (13,19):
            line([(x,17),(x,20)],black,2)
        line([(21,5),(21,11)],white)
        line([(18,8),(24,8)],white)
    if name == 'scorpion_form':
        line([(16,20),(10,23),(6,19),(7,11),(11,7),(17,6),(20,10)],'#f69731',3)
        p([(20,7),(22,12),(17,14)],white)
        for s in (-1,1):
            line([(17,19),(17+s*8,15),(17+s*9,11)],'#da622f',2)
            p([(17+s*5,16),(17+s*9,13),(17+s*8,18)],'#ffdb72')
        d.ellipse((13,16,22,24),'#ab452e')
        line([(15,18),(20,18)],'#ffb437',2)
        dot((16,21),white)
        dot((20,21),white)
    if name in ('treant_form','elder_root_form'):
        elder = name == 'elder_root_form'
        for s in (-1,1):
            line([(16,16),(16+s*8,11),(16+s*9,6)],'#c59058',3)
            line([(16+s*6,11),(16+s*4,5)],'#dfae6c',2)
            if elder:
                for x,y in [(8,6),(10,11),(4,6),(1,8)]:
                    d.ellipse((16+s*x-2,y-2,16+s*x+2,y+2),'#b1e44e')
            line([(16+s*3,17),(16+s*6,25),(16+s*9,26)],'#d8965a',2)
        p([(9,11),(22,11),(20,19),(16,26),(11,20)],'#845452')
        for s in (-1,1):
            line([(16+s*2,17),(16+s*5,15)],'#fcff82',2)
        line([(16,14),(16,21)],'#e89a58')
        if elder:
            p([(16,3),(18,9),(16,13),(14,9)],'#72fdde')
    if name == 'wraith_form':
        p([(5,24),(10,12),(16,5),(22,12),(26,24),(20,21),(16,27),(11,21)],'#93e3fa')
        p([(9,18),(16,8),(22,18),(16,24)],'#384177')
        p([(12,17),(16,12),(20,17),(16,22)],black)
        for s in (-1,1):
            line([(16+s,17),(16+s*3,16)],'#52fff2')
    if name == 'wyrm_form':
        p([(5,19),(12,13),(14,9),(18,10),(25,4),(22,14),(27,13),(22,18),(25,26),(18,24),(16,19),(7,23)],'#6fb9e4')
        p([(6,19),(15,13),(18,12),(25,7),(19,15),(16,17)],white)
        p([(13,17),(18,15),(16,18)],black)
        dot((16,16),'#f99a2d')
        line([(7,21),(13,20)],'#3b4b6a')
        dot((8,19),black)
        p([(19,19),(21,16),(26,17)],'#c3f6ff')
    assert im.getbbox(), name
    plate.alpha_composite(outline(im))
    return plate


if __name__ == '__main__':
    build_raven()
    for sid in json.loads((ROOT/'data/spells/druid_forms.json').read_text(encoding='utf8')):
        emblem(sid).save(SPELLS/(sid+'.png'))
