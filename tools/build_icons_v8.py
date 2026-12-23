"""Ícones dos ataques básicos da v8 (Agente K), desenhados por código.

Gera (32x32, RGBA, pixel art com contorno escuro):
  assets/sprites/spells/melee_strike.png  — Golpe (espada + corte)
  assets/sprites/spells/arrow_basic.png   — Flecha Simples
  assets/sprites/spells/wind_spark.png    — Faísca do Vento (ícone da barra)
  assets/sprites/fx/wind_spark.png        — projétil da Faísca (aponta pra +X)

Uso (na raiz do projeto):  python tools/build_icons_v8.py
Sem PixelLab: 0 gerações.
"""
import math
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTLINE = (20, 18, 24, 255)


def canvas():
    return Image.new("RGBA", (32, 32), (0, 0, 0, 0))


def put(im, x, y, c):
    if 0 <= x < 32 and 0 <= y < 32:
        im.putpixel((int(x), int(y)), c)


def line(im, x0, y0, x1, y1, c):
    n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
    for i in range(n + 1):
        t = i / max(1, n)
        put(im, round(x0 + (x1 - x0) * t), round(y0 + (y1 - y0) * t), c)


def outline(im):
    """Contorno de 1 px em volta de tudo que é opaco."""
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


def arc(im, cx, cy, r, a0, a1, c, width=1):
    steps = int(abs(a1 - a0) * r * 1.5) + 2
    for i in range(steps + 1):
        a = a0 + (a1 - a0) * i / steps
        for w in range(width):
            put(im, round(cx + math.cos(a) * (r - w)), round(cy + math.sin(a) * (r - w)), c)


def melee_strike():
    im = canvas()
    # Lâmina na diagonal (baixo-esquerda -> cima-direita).
    blade = (205, 212, 222, 255)
    edge = (245, 248, 252, 255)
    dark = (140, 148, 162, 255)
    for i in range(15):
        x, y = 11 + i, 20 - i
        put(im, x, y, blade)
        put(im, x + 1, y, edge)
        put(im, x, y + 1, dark)
    put(im, 26, 5, edge)
    put(im, 27, 4, edge)
    # Guarda (dourada) perpendicular.
    gold = (214, 168, 64, 255)
    gold_d = (150, 108, 40, 255)
    line(im, 7, 18, 13, 24, gold)
    line(im, 8, 18, 14, 24, gold_d)
    # Cabo + pomo.
    grip = (112, 72, 44, 255)
    line(im, 5, 26, 9, 22, grip)
    line(im, 6, 26, 9, 23, grip)
    put(im, 4, 27, gold)
    put(im, 5, 27, gold)
    put(im, 4, 28, gold_d)
    outline(im)
    # Arco do corte (por cima, sem contorno).
    arc(im, 14, 16, 13, -2.6, -0.9, (255, 255, 255, 220), 2)
    arc(im, 14, 16, 10, -2.3, -1.2, (200, 225, 255, 150), 1)
    return im


def arrow_basic():
    im = canvas()
    shaft = (150, 104, 62, 255)
    shaft_l = (186, 136, 86, 255)
    for i in range(18):
        put(im, 7 + i, 24 - i, shaft)
        put(im, 8 + i, 24 - i, shaft_l)
    # Ponta de ferro.
    tip = (200, 206, 214, 255)
    tip_d = (130, 136, 148, 255)
    for (x, y, c) in [(25, 6, tip), (26, 5, tip), (27, 4, tip), (24, 6, tip_d), (25, 7, tip_d),
                      (26, 6, tip), (25, 5, tip), (27, 5, tip_d), (26, 4, tip_d), (23, 6, tip_d), (25, 8, tip_d),
                      (24, 5, tip), (26, 7, tip)]:
        put(im, x, y, c)
    # Penas.
    fe = (230, 226, 214, 255)
    fe_d = (176, 60, 52, 255)
    for k in range(4):
        put(im, 6 + k, 22 + k - 3, fe)
        put(im, 5 + k, 23 + k - 3, fe_d)
        put(im, 9 + k, 25 + k - 3, fe)
        put(im, 10 + k, 26 + k - 3, fe_d)
    outline(im)
    return im


def wind_spark_icon():
    im = canvas()
    # Rajada de ar: 3 arcos claros saindo da esquerda.
    for r, a, col in [(12, 0.0, (235, 245, 255, 255)), (9, 0.5, (190, 220, 240, 255)), (6, 1.0, (150, 195, 225, 255))]:
        arc(im, 12, 18, r, math.pi * 0.55 + a, math.pi * 1.55 + a, col, 2)
    line(im, 4, 22, 14, 22, (220, 236, 250, 255))
    line(im, 6, 25, 13, 25, (170, 205, 230, 255))
    # Faísca: estrela de 4 pontas ciano com miolo branco.
    cx, cy = 22, 11
    cyan = (90, 220, 255, 255)
    for d in range(1, 7):
        put(im, cx + d, cy, cyan)
        put(im, cx - d, cy, cyan)
        put(im, cx, cy + d, cyan)
        put(im, cx, cy - d, cyan)
    for d in range(1, 3):
        for (sx, sy) in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
            put(im, cx + sx * d, cy + sy * d, (160, 235, 255, 255))
    for (dx, dy) in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
        put(im, cx + dx, cy + dy, (255, 255, 255, 255))
    outline(im)
    return im


def wind_spark_fx():
    im = canvas()
    # Miolo da faísca à direita (aponta pra +X), rastro de vento à esquerda.
    cx, cy = 21, 16
    for x in range(4, 20):
        f = (x - 4) / 16.0
        a = int(60 + 150 * f)
        put(im, x, cy - 3 + (1 if x % 5 == 0 else 0), (210, 235, 250, int(a * 0.7)))
        put(im, x, cy + 3 - (1 if x % 4 == 0 else 0), (210, 235, 250, int(a * 0.7)))
        put(im, x + 2, cy, (150, 225, 255, a))
    for r in range(5, 0, -1):
        t = r / 5.0
        col = (int(90 + 165 * (1 - t)), int(210 + 45 * (1 - t)), 255, int(120 + 135 * (1 - t)))
        for yy in range(-r, r + 1):
            for xx in range(-r, r + 1):
                if abs(xx) + abs(yy) <= r:
                    put(im, cx + xx, cy + yy, col)
    for d in range(6, 9):
        put(im, cx + d, cy, (150, 230, 255, 220))
    put(im, cx, cy, (255, 255, 255, 255))
    return im


def main():
    out = {
        "assets/sprites/spells/melee_strike.png": melee_strike(),
        "assets/sprites/spells/arrow_basic.png": arrow_basic(),
        "assets/sprites/spells/wind_spark.png": wind_spark_icon(),
        "assets/sprites/fx/wind_spark.png": wind_spark_fx(),
    }
    for rel, im in out.items():
        path = os.path.join(ROOT, rel)
        im.save(path)
        print("ok", rel)


if __name__ == "__main__":
    main()
