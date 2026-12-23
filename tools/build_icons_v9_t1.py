"""Ícones das habilidades físicas da v9 (Agente T1), desenhados por código.

Gera assets/sprites/spells/<spell_id>.png (32x32, RGBA, pixel art com
contorno escuro, fundo transparente — mesmo estilo dos ícones da v8) para
todas as magias de data/spells/physical.json.

Uso (na raiz do projeto):  python tools/build_icons_v9_t1.py
Sem PixelLab: 0 gerações.
"""
import json
import math
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sprites", "spells")
OUTLINE = (20, 18, 24, 255)

STEEL = (205, 212, 222, 255)
STEEL_HI = (245, 248, 252, 255)
STEEL_D = (130, 138, 152, 255)
WOOD = (122, 80, 46, 255)
WOOD_D = (84, 54, 32, 255)
GOLD = (222, 176, 66, 255)
GOLD_D = (150, 108, 40, 255)
SKIN = (226, 178, 132, 255)
SKIN_D = (176, 126, 92, 255)

EL = {
    "fire": ((255, 140, 40, 255), (255, 220, 120, 255)),
    "ice": ((120, 210, 255, 255), (225, 248, 255, 255)),
    "lightning": ((150, 165, 255, 255), (240, 240, 255, 255)),
    "poison": ((120, 220, 70, 255), (210, 255, 160, 255)),
    "blood": ((200, 24, 40, 255), (255, 110, 110, 255)),
    "holy": ((255, 214, 110, 255), (255, 250, 210, 255)),
    "shadow": ((150, 80, 230, 255), (215, 170, 255, 255)),
    "red": ((230, 70, 40, 255), (255, 190, 90, 255)),
    "wind": ((190, 235, 250, 255), (250, 255, 255, 255)),
}


def canvas():
    return Image.new("RGBA", (32, 32), (0, 0, 0, 0))


def put(im, x, y, c):
    x, y = int(round(x)), int(round(y))
    if 0 <= x < 32 and 0 <= y < 32:
        im.putpixel((x, y), c)


def line(im, x0, y0, x1, y1, c, w=1):
    n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
    for i in range(n + 1):
        t = i / max(1, n)
        x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
        for dx in range(w):
            for dy in range(w):
                put(im, x + dx - w // 2, y + dy - w // 2, c)


def disc(im, cx, cy, r, c):
    for y in range(32):
        for x in range(32):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                put(im, x, y, c)


def ring(im, cx, cy, r, c, w=1, a0=0.0, a1=math.tau):
    steps = int(abs(a1 - a0) * r * 2) + 4
    for i in range(steps + 1):
        a = a0 + (a1 - a0) * i / steps
        for k in range(w):
            put(im, cx + math.cos(a) * (r - k), cy + math.sin(a) * (r - k), c)


def rect(im, x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(im, x, y, c)


def outline(im):
    src = im.copy()
    for y in range(32):
        for x in range(32):
            if src.getpixel((x, y))[3] > 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < 32 and 0 <= ny < 32 and src.getpixel((nx, ny))[3] > 160:
                    im.putpixel((x, y), OUTLINE)
                    break
    return im


def glow(im, cx, cy, r, c):
    """Brilho suave (alfa baixo) atrás do desenho."""
    for y in range(32):
        for x in range(32):
            d = math.hypot(x - cx, y - cy)
            if d <= r and im.getpixel((x, y))[3] == 0:
                a = int(110 * (1 - d / r))
                if a > 8:
                    im.putpixel((x, y), (c[0], c[1], c[2], a))


# --- peças -------------------------------------------------------------------

def sword(im, x0=6, y0=26, length=18, blade=STEEL, edge=STEEL_HI, dark=STEEL_D):
    for i in range(length):
        x, y = x0 + 4 + i, y0 - 4 - i
        put(im, x, y, blade)
        put(im, x + 1, y, edge)
        put(im, x, y + 1, dark)
    line(im, x0, y0 - 6, x0 + 6, y0, GOLD)
    line(im, x0 + 1, y0 - 6, x0 + 7, y0, GOLD_D)
    line(im, x0 - 2, y0 + 2, x0 + 2, y0 - 2, WOOD, 2)
    put(im, x0 - 3, y0 + 3, GOLD)


def dagger(im, x0=8, y0=24, blade=STEEL, edge=STEEL_HI):
    for i in range(11):
        put(im, x0 + 3 + i, y0 - 3 - i, blade)
        put(im, x0 + 4 + i, y0 - 3 - i, edge)
    line(im, x0, y0 - 4, x0 + 4, y0, GOLD_D)
    line(im, x0 - 3, y0 + 3, x0 + 1, y0 - 1, WOOD, 2)


def shield(im, cx=16, cy=15, w=9, h=12, face=(70, 110, 190, 255), rim=GOLD, boss=STEEL_HI):
    for y in range(-h, h + 1):
        half = w if y < h * 0.3 else int(w * (1 - (y - h * 0.3) / (h * 0.7 + 0.01)))
        for x in range(-half, half + 1):
            put(im, cx + x, cy + y, rim if abs(x) >= half - 1 or y <= -h + 1 else face)
    disc(im, cx, cy - 2, 2, boss)


def arrow(im, x0, y0, x1, y1, shaft=WOOD, head=STEEL_HI, fletch=(230, 230, 230, 255)):
    line(im, x0, y0, x1, y1, shaft)
    ang = math.atan2(y1 - y0, x1 - x0)
    for s in (-1, 1):
        line(im, x1, y1, x1 - math.cos(ang + s * 0.6) * 3.5, y1 - math.sin(ang + s * 0.6) * 3.5, head)
        line(im, x0, y0, x0 + math.cos(ang + s * 2.4) * -3, y0 + math.sin(ang + s * 2.4) * -3, fletch)
    put(im, x1, y1, head)


def fist(im, cx, cy, c=SKIN, d=SKIN_D):
    rect(im, cx - 5, cy - 4, cx + 5, cy + 4, c)
    for k in range(4):
        line(im, cx - 4 + k * 3, cy - 4, cx - 4 + k * 3, cy - 1, d)
    rect(im, cx - 5, cy + 3, cx + 5, cy + 4, d)
    rect(im, cx - 3, cy + 5, cx + 3, cy + 8, (120, 90, 70, 255))


def bolt(im, pts, c, hi):
    for a, b in zip(pts, pts[1:]):
        line(im, a[0], a[1], b[0], b[1], c, 2)
        line(im, a[0], a[1], b[0], b[1], hi)


def drop(im, cx, cy, r, c, hi):
    disc(im, cx, cy + 2, r, c)
    for k in range(r + 2):
        w = int(r * k / (r + 2))
        line(im, cx - w, cy + 2 - (r + 2) + k, cx + w, cy + 2 - (r + 2) + k, c)
    put(im, cx - 1, cy + 1, hi)
    put(im, cx - 2, cy + 2, hi)


def sparks(im, cx, cy, r, c, n=6, start=0.3):
    for i in range(n):
        a = start + math.tau * i / n
        line(im, cx + math.cos(a) * (r - 3), cy + math.sin(a) * (r - 3), cx + math.cos(a) * r, cy + math.sin(a) * r, c)


def figure(im, cx, cy, c, alpha=255):
    col = (c[0], c[1], c[2], alpha)
    disc(im, cx, cy - 8, 3, col)
    rect(im, cx - 3, cy - 4, cx + 3, cy + 4, col)
    line(im, cx - 2, cy + 5, cx - 3, cy + 10, col, 2)
    line(im, cx + 2, cy + 5, cx + 3, cy + 10, col, 2)


# --- ícones --------------------------------------------------------------------

def enchant_icon(element, weapon="sword"):
    im = canvas()
    c, hi = EL[element]
    if weapon == "dagger":
        dagger(im, 7, 25)
    elif weapon == "fist":
        fist(im, 15, 17)
    elif weapon == "bow":
        ring(im, 14, 16, 11, WOOD, 2, -1.2, 1.2)
        line(im, 14 + math.cos(-1.2) * 11, 16 + math.sin(-1.2) * 11, 14 + math.cos(1.2) * 11, 16 + math.sin(1.2) * 11, (230, 230, 230, 255))
        arrow(im, 6, 16, 26, 16, head=hi)
    else:
        sword(im)
    outline(im)
    glow(im, 18, 13, 13, c)
    sparks(im, 18, 13, 13, hi, 5)
    if element == "lightning":
        bolt(im, [(23, 2), (19, 9), (24, 10), (18, 18)], c, hi)
    elif element in ("blood", "poison"):
        drop(im, 24, 23, 3, c, hi)
    elif element == "fire":
        for k in range(4):
            line(im, 20 + k * 2, 12 - k, 21 + k * 2, 5 - k, c if k % 2 else hi)
    return im


def charge():
    im = canvas()
    for k, y in enumerate((10, 16, 22)):
        line(im, 3 + k * 2, y, 12 + k * 2, y, EL["wind"][0])
    sword(im, 12, 24, 12)
    outline(im)
    return im


def counter(im=None, palm=False):
    im = canvas()
    if palm:
        fist(im, 16, 18, SKIN, SKIN_D)
    else:
        sword(im, 6, 26, 16)
        for i in range(16):
            x, y = 26 - 4 - i, 26 - 4 - i
            put(im, x, y, STEEL)
            put(im, x - 1, y, STEEL_HI)
    outline(im)
    ring(im, 16, 16, 14, EL["holy"][1], 1, -2.6, -0.5)
    ring(im, 16, 16, 14, EL["holy"][1], 1, 0.5, 2.6)
    return im


def execution():
    im = canvas()
    line(im, 7, 27, 22, 8, WOOD, 2)
    for y in range(-6, 7):
        w = 6 - abs(y) // 2
        line(im, 20, 8 + y, 20 + w, 6 + y, STEEL)
        put(im, 20 + w, 6 + y, STEEL_HI)
    outline(im)
    drop(im, 10, 9, 3, EL["blood"][0], EL["blood"][1])
    return im


def shout(color, waves=3):
    im = canvas()
    disc(im, 9, 16, 6, SKIN)
    rect(im, 11, 15, 15, 18, (90, 30, 30, 255))
    outline(im)
    for k in range(waves):
        ring(im, 12, 16, 8 + k * 5, color, 2, -0.8, 0.8)
    return im


def shield_wall():
    im = canvas()
    shield(im, 16, 15, 10, 13)
    outline(im)
    ring(im, 16, 15, 15, EL["ice"][1], 1, -2.8, -0.3)
    return im


def shield_bash():
    im = canvas()
    shield(im, 13, 16, 8, 11)
    outline(im)
    sparks(im, 24, 9, 7, EL["holy"][1], 6)
    put(im, 24, 9, EL["holy"][1])
    return im


def aura(color, hi):
    im = canvas()
    figure(im, 16, 17, (240, 230, 200, 255))
    outline(im)
    ring(im, 16, 17, 13, color, 2)
    sparks(im, 16, 17, 15, hi, 8)
    return im


def hammer():
    im = canvas()
    line(im, 8, 27, 19, 12, WOOD, 2)
    rect(im, 15, 4, 27, 11, STEEL)
    rect(im, 15, 4, 27, 5, STEEL_HI)
    rect(im, 15, 10, 27, 11, STEEL_D)
    outline(im)
    glow(im, 21, 8, 12, EL["holy"][0])
    sparks(im, 21, 8, 13, EL["holy"][1], 6)
    return im


def divine_shield():
    im = canvas()
    figure(im, 16, 18, (240, 230, 200, 255))
    outline(im)
    ring(im, 16, 16, 13, EL["holy"][0], 2)
    ring(im, 16, 16, 11, EL["holy"][1], 1, -2.4, -1.2)
    ring(im, 16, 5, 4, GOLD, 1)
    return im


def whirl():
    im = canvas()
    for k in range(3):
        ring(im, 16, 16, 13 - k * 4, STEEL if k % 2 == 0 else STEEL_HI, 2, k * 1.2, k * 1.2 + 4.2)
    line(im, 16, 16, 27, 7, STEEL_HI, 2)
    outline(im)
    return im


def leap():
    im = canvas()
    ring(im, 16, 24, 12, EL["wind"][0], 1, math.pi, math.tau)
    arrow(im, 23, 14, 27, 24, shaft=EL["wind"][1], head=STEEL_HI, fletch=(0, 0, 0, 0))
    for x in range(6, 28, 3):
        line(im, x, 28, x + 1, 26, (150, 120, 90, 255))
    rect(im, 4, 28, 28, 29, (110, 90, 70, 255))
    outline(im)
    return im


def flurry():
    im = canvas()
    fist(im, 11, 18)
    fist(im, 21, 12)
    outline(im)
    for y in (6, 10, 14):
        line(im, 2, y + 8, 5, y + 8, EL["wind"][1])
    return im


def wind_step():
    im = canvas()
    figure(im, 20, 17, (210, 230, 240, 255), 255)
    outline(im)
    for k in range(4):
        ring(im, 14, 16, 6 + k * 2, EL["wind"][0], 1, 1.8, 4.4)
    return im


def multishot():
    im = canvas()
    for a in (-0.45, 0.0, 0.45):
        x1, y1 = 16 + math.cos(a - 0.8) * 13, 16 + math.sin(a - 0.8) * 13
        arrow(im, 16 - math.cos(a - 0.8) * 10, 16 - math.sin(a - 0.8) * 10, x1, y1)
    outline(im)
    return im


def arrow_rain():
    im = canvas()
    for x, y in ((7, 4), (15, 9), (23, 3), (11, 15), (21, 14)):
        arrow(im, x, y, x + 2, y + 10)
    rect(im, 3, 28, 28, 29, (110, 90, 70, 255))
    outline(im)
    return im


def snare():
    im = canvas()
    ring(im, 16, 18, 10, (180, 140, 90, 255), 2)
    ring(im, 16, 18, 6, (120, 90, 60, 255), 1)
    for i in range(8):
        a = math.tau * i / 8
        line(im, 16 + math.cos(a) * 6, 18 + math.sin(a) * 6, 16 + math.cos(a) * 9, 18 + math.sin(a) * 9, STEEL_HI)
    line(im, 26, 18, 29, 4, (180, 140, 90, 255))
    outline(im)
    return im


def vanish():
    im = canvas()
    figure(im, 16, 17, (120, 120, 150, 255), 140)
    for i in range(10):
        a = math.tau * i / 10
        put(im, 16 + math.cos(a) * 12, 16 + math.sin(a) * 12, (170, 170, 200, 200))
    ring(im, 16, 16, 14, (90, 90, 120, 170), 1, 0.3, 2.2)
    return im


def pickpocket():
    im = canvas()
    disc(im, 15, 19, 8, (150, 110, 70, 255))
    rect(im, 12, 9, 18, 12, (120, 85, 50, 255))
    line(im, 11, 12, 19, 12, GOLD_D)
    outline(im)
    disc(im, 24, 9, 4, GOLD)
    put(im, 23, 8, (255, 240, 170, 255))
    ring(im, 24, 9, 4, GOLD_D)
    return im


def caltrops():
    im = canvas()
    for cx, cy in ((9, 20), (19, 23), (22, 13), (12, 11)):
        line(im, cx - 3, cy + 2, cx + 3, cy - 2, STEEL)
        line(im, cx - 3, cy - 2, cx + 3, cy + 2, STEEL_D)
        line(im, cx, cy - 4, cx, cy + 1, STEEL_HI)
    outline(im)
    drop(im, 26, 25, 3, EL["poison"][0], EL["poison"][1])
    return im


def shadow_step():
    im = canvas()
    figure(im, 21, 17, (60, 30, 90, 255))
    outline(im)
    figure(im, 9, 17, (150, 80, 230, 255), 90)
    for k in range(3):
        line(im, 12, 9 + k * 6, 16, 9 + k * 6, EL["shadow"][1])
    return im


def backstab():
    im = canvas()
    figure(im, 11, 16, (90, 80, 100, 255))
    dagger(im, 14, 27)
    outline(im)
    sparks(im, 25, 13, 6, EL["blood"][1], 5)
    return im


def hemorrhage():
    im = canvas()
    dagger(im, 6, 26)
    outline(im)
    drop(im, 22, 20, 5, EL["blood"][0], EL["blood"][1])
    outline(im)
    return im


ICONS = {
    "warrior_charge": charge,
    "warrior_flame_blade": lambda: enchant_icon("fire"),
    "warrior_riposte": counter,
    "warrior_execution": execution,
    "knight_taunt": lambda: shout(EL["red"][0]),
    "knight_shield_wall": shield_wall,
    "knight_shield_bash": shield_bash,
    "paladin_consecrate": lambda: enchant_icon("holy"),
    "paladin_devotion_aura": lambda: aura(EL["holy"][0], EL["holy"][1]),
    "paladin_hammer": hammer,
    "paladin_divine_shield": divine_shield,
    "barbarian_war_cry": lambda: shout(EL["fire"][0], 3),
    "barbarian_whirl": whirl,
    "barbarian_blood_rage": lambda: enchant_icon("blood"),
    "barbarian_leap": leap,
    "monk_flurry": flurry,
    "monk_wind_step": wind_step,
    "monk_thunder_fists": lambda: enchant_icon("lightning", "fist"),
    "monk_counter_palm": lambda: counter(palm=True),
    "archer_multishot": multishot,
    "archer_arrow_rain": arrow_rain,
    "archer_frost_arrows": lambda: enchant_icon("ice", "bow"),
    "archer_snare_trap": snare,
    "thief_vanish": vanish,
    "thief_poison_blade": lambda: enchant_icon("poison", "dagger"),
    "thief_pickpocket": pickpocket,
    "thief_caltrops": caltrops,
    "assassin_shadow_step": shadow_step,
    "assassin_backstab": backstab,
    "assassin_hemorrhage": hemorrhage,
    "assassin_shadow_blade": lambda: enchant_icon("shadow", "dagger"),
}


def main():
    with open(os.path.join(ROOT, "data", "spells", "physical.json"), encoding="utf-8") as f:
        spells = json.load(f)
    missing = [s for s in spells if s not in ICONS]
    if missing:
        raise SystemExit("sem desenho: %s" % missing)
    os.makedirs(OUT, exist_ok=True)
    for sid in spells:
        ICONS[sid]().save(os.path.join(OUT, sid + ".png"))
    print("ícones:", len(spells))


if __name__ == "__main__":
    main()
