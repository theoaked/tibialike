"""Ícones das habilidades mágicas da v9 (Agente T2), desenhados por código.

Gera assets/sprites/spells/<id>.png (32x32, RGBA, pixel art com contorno
escuro) para cada magia de data/spells/arcane.json: fundo redondo na cor da
escola (skill) + um símbolo (chama, raio, caveira, pata, pena, totem...).
Sem PixelLab: 0 gerações.

Uso (na raiz do projeto):  python tools/build_icons_v9_t2.py
"""
import json
import math
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sprites", "spells")
OUTLINE = (20, 18, 24, 255)

SCHOOL = {  # fundo (escuro, claro)
    "elemental": ((52, 44, 92), (96, 92, 170)),
    "shadow": ((40, 22, 52), (92, 50, 118)),
    "nature": ((30, 58, 30), (70, 120, 58)),
    "holy": ((92, 76, 30), (176, 150, 72)),
}


def canvas():
    return Image.new("RGBA", (32, 32), (0, 0, 0, 0))


def put(im, x, y, c):
    x, y = int(round(x)), int(round(y))
    if 0 <= x < 32 and 0 <= y < 32:
        im.putpixel((x, y), c)


def disc(im, cx, cy, r, c):
    for y in range(32):
        for x in range(32):
            if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r:
                im.putpixel((x, y), c)


def line(im, x0, y0, x1, y1, c, w=1):
    n = int(max(abs(x1 - x0), abs(y1 - y0))) * 2 + 1
    for i in range(n + 1):
        t = i / n
        x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
        for dx in range(w):
            for dy in range(w):
                put(im, x + dx - w // 2, y + dy - w // 2, c)


def poly(im, pts, c):
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    for y in range(int(min(ys)), int(max(ys)) + 1):
        for x in range(int(min(xs)), int(max(xs)) + 1):
            px, py = x + 0.5, y + 0.5
            inside = False
            j = len(pts) - 1
            for i in range(len(pts)):
                xi, yi = pts[i]
                xj, yj = pts[j]
                if (yi > py) != (yj > py) and px < (xj - xi) * (py - yi) / (yj - yi + 1e-9) + xi:
                    inside = not inside
                j = i
            if inside:
                put(im, x, y, c)


def outline(im):
    src = im.copy()
    for y in range(im.height):
        for x in range(im.width):
            if src.getpixel((x, y))[3] > 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < im.width and 0 <= ny < im.height and src.getpixel((nx, ny))[3] > 160:
                    im.putpixel((x, y), OUTLINE)
                    break
    return im


def background(im, school):
    dark, light = SCHOOL.get(school, SCHOOL["elemental"])
    for y in range(32):
        for x in range(32):
            d = math.hypot(x + 0.5 - 16, y + 0.5 - 16)
            if d <= 14.5:
                t = min(1.0, max(0.0, (y - 2) / 28.0))
                c = tuple(int(light[i] * (1 - t) + dark[i] * t) for i in range(3))
                if d > 13.2:
                    c = tuple(min(255, v + 40) for v in c)
                im.putpixel((x, y), c + (255,))


# --- símbolos --------------------------------------------------------------------
def flame(im, col=(255, 140, 40, 255), core=(255, 230, 120, 255)):
    poly(im, [(16, 5), (22, 14), (23, 21), (19, 26), (13, 26), (9, 21), (10, 14), (13, 17)], col)
    poly(im, [(16, 13), (19, 19), (18, 24), (14, 24), (13, 20)], core)


def bolt(im, col=(200, 215, 255, 255)):
    poly(im, [(18, 4), (10, 17), (15, 17), (12, 28), (22, 13), (17, 13), (21, 4)], col)
    line(im, 18, 6, 13, 15, (255, 255, 255, 255))


def sword(im, col=(210, 220, 240, 255)):
    line(im, 9, 23, 22, 8, col, 2)
    line(im, 22, 8, 24, 6, (255, 255, 255, 255))
    line(im, 8, 18, 14, 25, (214, 168, 64, 255), 2)
    line(im, 6, 26, 9, 23, (112, 72, 44, 255), 2)


def shield(im, col=(120, 160, 255, 255)):
    poly(im, [(9, 7), (23, 7), (23, 16), (16, 26), (9, 16)], col)
    poly(im, [(12, 10), (20, 10), (20, 15), (16, 21), (12, 15)], (200, 220, 255, 255))


def skull(im, col=(230, 228, 210, 255)):
    disc(im, 16, 14, 7.5, col)
    poly(im, [(11, 18), (21, 18), (20, 25), (12, 25)], col)
    disc(im, 13, 14, 2, OUTLINE)
    disc(im, 19, 14, 2, OUTLINE)
    for x in (13, 16, 19):
        line(im, x, 22, x, 25, OUTLINE)


def ghost(im, col=(190, 150, 255, 230)):
    disc(im, 16, 13, 7, col)
    poly(im, [(9, 13), (23, 13), (23, 25), (20, 22), (16, 26), (12, 22), (9, 25)], col)
    disc(im, 13, 13, 1.5, OUTLINE)
    disc(im, 19, 13, 1.5, OUTLINE)


def drop(im, col=(210, 40, 80, 255)):
    poly(im, [(16, 5), (22, 17), (16, 26), (10, 17)], col)
    disc(im, 16, 19, 6, col)
    disc(im, 14, 17, 1.5, (255, 170, 190, 255))


def eye(im, col=(170, 90, 230, 255)):
    poly(im, [(5, 16), (16, 9), (27, 16), (16, 23)], (235, 220, 245, 255))
    disc(im, 16, 16, 4.5, col)
    disc(im, 16, 16, 2, OUTLINE)


def spiral(im, col=(150, 110, 230, 255)):
    for i in range(140):
        a = i * 0.11
        r = 1 + i * 0.075
        put(im, 16 + math.cos(a) * r, 16 + math.sin(a) * r, col)
        put(im, 16 + math.cos(a) * r + 0.5, 16 + math.sin(a) * r, col)


def wolf(im, col=(150, 140, 125, 255)):
    poly(im, [(8, 6), (13, 12), (19, 12), (24, 6), (24, 16), (20, 24), (16, 27), (12, 24), (8, 16)], col)
    disc(im, 13, 16, 1.4, (255, 220, 80, 255))
    disc(im, 19, 16, 1.4, (255, 220, 80, 255))
    poly(im, [(14, 22), (18, 22), (16, 25)], OUTLINE)


def paw(im, col=(120, 80, 50, 255)):
    disc(im, 16, 20, 5.5, col)
    for cx, cy in ((9, 13), (14, 9), (19, 9), (24, 13)):
        disc(im, cx, cy, 2.6, col)


def feather(im, col=(60, 60, 80, 255)):
    poly(im, [(22, 5), (25, 9), (14, 24), (10, 22)], col)
    line(im, 23, 6, 8, 27, (170, 170, 200, 255))


def crows(im):
    for cx, cy in ((11, 12), (20, 10), (16, 20)):
        poly(im, [(cx - 5, cy), (cx, cy - 2), (cx + 5, cy), (cx, cy + 2)], (40, 40, 55, 255))
        poly(im, [(cx - 5, cy), (cx - 2, cy - 4), (cx, cy - 1)], (70, 70, 95, 255))


# Metade esquerda e eixo central. Luz fria no alto e madeira mais escura
# do outro lado. As faixas de bronze separam o entalhe das penas.
TOTEM = """
                    #
                   #w
                  #wi
                  #wi
                 #wiC
                 #wCC
          #      #iCb
          #g#  # #iCb
          #hg##w##CbB
          #ghh#wC#bgH
           #gl#iCHHHg
           #ll#gHgggm
            #BbwCCCbB
#            #CbiwiCb
#GG##       #BgHCiCHg
#hGGGG##   #HHgmgGgmg
 #GhhhGG####mmlgggggl
 #mbbhhGGGGHghllmmmll
  #ibBbhhGGgghhlllmmm
  #CiCbBbhhgl#HHhlmlH
  #bCiCbBmlgB#lnHhlHn
   #bCiCBlmgl#bwwbllb
  #G#bCbBmmlm#BiiBmlB
  #b##bB#llmlm#BB#HgH
  #C# ##m#Glhlmll#Hgl
  #b#  #g##gmhlm#lHgl
 #iB#  #C##Blmhml#ggm
 #wb#  #b# #bBbGl#lml
 #iB# #ib# #BCblGHHHG
 #C#  #wB#  #bB#llmll
 #b#  #iB#  #GlgHhhhg
 #B#  #b#  #HHlgwwhww
  #   #B#  #glmmHHHHH
       #   #lgglmlmml
          #gHhglmlmlm
          #lhhhHGgggG
          #ghgglggmml
           #mlmBbbCbb
           #ghlBbiwwi
           #ghlBbbCbb
          #gGglmlHHHl
         #HhhgGllllll
        #GghggGGghHhg
        #ggggmmlmgggl
       #lgmmllmlmllmm
       #mllm#lllllmlm
        ###  ##lll###
               ###
"""
BLADE = """
       w
       wi
      iwi
      iwCb
      iwCb
      iwCb
     biwCbB
     biwCbB
     biwCbB
     biwCbB
     biwCbB
     biwCbB
     biwCbB
     biwCbB
     biwCbB
     biwCbB
     biwCbB
      iwCb
      ibbb
     bbiibB
 H    BiB    H
 gH  gHCHg  Hg
 mghHgiwigHhgm
  mgghbCbhggm
    mmghgmm
      lgl
      bCb
      BbB
      bCb
      BbB
      bCb
      lgl
     ghHhg
     gCiCb
      gbg
       g
"""

def summon_art(rows, mirror=False):
    palette = dict(zip("#mlghHGnBbCiw", [
        "171422", "372133", "64373a", "ac5b32", "cd8748", "ffdd97",
        "eeaf64", "281835", "1b2454", "2b4e9e", "26abec", "77eaff", "eeffff"
    ]))
    lines = rows.strip("\n").splitlines()
    width = max(map(len, lines))
    result = Image.new("RGBA", (width * 2 - 1 if mirror else width, len(lines)))
    for y, row in enumerate(lines):
        for x, key in enumerate(row):
            if key == " ":
                continue
            col = bytes.fromhex(palette[key])
            result.putpixel((x, y), (*col, 255))
            if mirror and x < width - 1:
                side = .77 if key in "mlghHG" else 1
                result.putpixel((result.width - x - 1, y), (*[round(c * side) for c in col], 255))
    return result


def totem(im):
    small = summon_art(TOTEM, True).resize((23, 27), Image.Resampling.NEAREST)
    im.alpha_composite(small, (5, 2))


def blades(im):
    sword = summon_art(BLADE).resize((9, 25), Image.Resampling.NEAREST)
    for angle in [38, -38]:
        blade = sword.rotate(angle, expand=True)
        im.alpha_composite(blade, ((32-blade.width)//2, (32-blade.height)//2))


def build_summons():
    fx = os.path.join(ROOT, "assets", "sprites", "fx")
    summon_art(TOTEM, True).save(os.path.join(fx, "storm_totem.png"))
    sword = Image.new("RGBA", (17, 38))
    sword.alpha_composite(summon_art(BLADE), (1, 1))
    outline(sword)
    sword.save(os.path.join(fx, "spectral_blade.png"))


def plus(im, col=(110, 240, 130, 255)):
    poly(im, [(13, 6), (19, 6), (19, 13), (26, 13), (26, 19), (19, 19), (19, 26), (13, 26), (13, 19), (6, 19), (6, 13), (13, 13)], col)
    line(im, 14, 8, 14, 12, (220, 255, 220, 255))


def leaf_cycle(im):
    for i in range(3):
        a = i * 2.1 + 0.3
        cx, cy = 16 + math.cos(a) * 6, 16 + math.sin(a) * 6
        disc(im, cx, cy, 3.6, (130, 230, 90, 255))
    disc(im, 16, 16, 2.5, (230, 255, 200, 255))


def sun(im, col=(255, 228, 120, 255)):
    for i in range(8):
        a = i * math.pi / 4
        line(im, 16 + math.cos(a) * 7, 16 + math.sin(a) * 7, 16 + math.cos(a) * 12, 16 + math.sin(a) * 12, col, 2)
    disc(im, 16, 16, 6, col)
    disc(im, 16, 16, 3.5, (255, 250, 210, 255))


def portal(im):
    for y in range(32):
        for x in range(32):
            d = math.hypot((x + 0.5 - 16) / 0.75, y + 0.5 - 16)
            if 6 <= d <= 11:
                im.putpixel((x, y), (110, 160, 255, 255) if d > 8.5 else (200, 225, 255, 255))
            elif d < 6:
                im.putpixel((x, y), (30, 40, 90, 255))


def gargoyle(im, col=(140, 140, 150, 255)):
    poly(im, [(5, 10), (11, 14), (16, 9), (21, 14), (27, 10), (24, 20), (20, 26), (12, 26), (8, 20)], col)
    disc(im, 13, 17, 1.4, (255, 120, 60, 255))
    disc(im, 19, 17, 1.4, (255, 120, 60, 255))


def mask(im, col=(220, 200, 255, 255)):
    poly(im, [(8, 8), (24, 8), (24, 18), (16, 27), (8, 18)], col)
    poly(im, [(10, 12), (15, 12), (14, 15), (10, 15)], OUTLINE)
    poly(im, [(17, 12), (22, 12), (22, 15), (18, 15)], OUTLINE)


def explosion(im):
    pts = []
    for i in range(16):
        a = i * math.pi / 8
        r = 12 if i % 2 == 0 else 6
        pts.append((16 + math.cos(a) * r, 16 + math.sin(a) * r))
    poly(im, pts, (255, 130, 40, 255))
    disc(im, 16, 16, 4, (255, 235, 140, 255))


def chain(im):
    pts = [(6, 22), (12, 10), (16, 18), (21, 7), (26, 15)]
    for a, b in zip(pts, pts[1:]):
        line(im, a[0], a[1], b[0], b[1], (200, 215, 255, 255), 2)
    for p in pts:
        disc(im, p[0], p[1], 1.8, (255, 255, 255, 255))


def shadow(im):
    disc(im, 16, 12, 5, (40, 30, 60, 230))
    poly(im, [(9, 17), (23, 17), (25, 27), (7, 27)], (40, 30, 60, 230))
    disc(im, 14, 12, 1.2, (200, 120, 255, 255))
    disc(im, 18, 12, 1.2, (200, 120, 255, 255))


def bear(im, col=(130, 90, 55, 255)):
    disc(im, 16, 17, 9, col)
    disc(im, 9, 9, 3.5, col)
    disc(im, 23, 9, 3.5, col)
    disc(im, 16, 21, 4, (190, 150, 110, 255))
    disc(im, 16, 19, 1.5, OUTLINE)
    disc(im, 12, 15, 1.3, OUTLINE)
    disc(im, 20, 15, 1.3, OUTLINE)


ICONS = {
    "fire_form": flame, "arcane_strike": lambda im: (sword(im), bolt_small(im)), "mana_shield": shield,
    "spellblade": lambda im: sword(im, (200, 170, 255, 255)), "spectral_blades": blades,
    "chain_lightning": chain, "mimic": mask, "cataclysm": explosion, "gargoyle_form": gargoyle,
    "raise_skeleton": skull, "life_drain": drop, "summon_spectre": ghost,
    "weakness_curse": eye, "slowing_hex": spiral, "mana_theft": lambda im: drop(im, (80, 120, 255, 255)),
    "shadow_form": shadow, "summon_wolf": wolf, "wolf_form": lambda im: (wolf(im, (190, 180, 160, 255)),),
    "bear_form": bear, "summon_bear": paw, "storm_totem": totem, "lightning_call": bolt,
    "raven_form": feather, "spirit_crows": crows, "healing_circle": plus, "renew": leaf_cycle,
    "guardian_aura": sun, "town_portal": portal,
}


def bolt_small(im):
    poly(im, [(24, 14), (20, 21), (23, 21), (21, 27), (27, 19), (24, 19), (26, 14)], (255, 240, 120, 255))


def main():
    build_summons()
    spells = json.load(open(os.path.join(ROOT, "data", "spells", "arcane.json"), encoding="utf-8"))
    os.makedirs(OUT, exist_ok=True)
    n = 0
    for sid, sp in spells.items():
        fn = ICONS.get(sid)
        if fn is None:
            print("sem ícone:", sid)
            continue
        im = canvas()
        background(im, sp.get("skill", "elemental"))
        sym = canvas()
        fn(sym)
        outline(sym)
        im.alpha_composite(sym)
        im.save(os.path.join(OUT, sid + ".png"))
        n += 1
    print("ícones:", n)


if __name__ == "__main__":
    main()
