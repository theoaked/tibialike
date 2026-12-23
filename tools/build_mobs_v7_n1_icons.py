"""Ícones dos materiais do Agente N1 (v7 parte 3), por código a partir dos
ícones PixelLab existentes (0 gerações).

    python tools/build_mobs_v7_n1_icons.py [raiz do projeto]

Entrada: assets/sprites/items/orc_tusk.png, bone.png e troll_hide.png.
Saída (sobrescreve, mesma pasta): red_fang, boar_tusk, ritual_bone,
rotten_bark, desert_silk e stolen_pouch (.png). Determinístico: rodar de
novo dá os mesmos arquivos. Requer Pillow. Ícone novo pede o `--import` do
Godot depois.
"""
import colorsys, math, os, random, sys
from PIL import Image, ImageOps

ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
D = os.path.join(ROOT, "assets", "sprites", "items")
OUTLINE = (20, 14, 12, 255)


def load(n):
    return Image.open(os.path.join(D, n + ".png")).convert("RGBA")


def save(img, n):
    a = img.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
    img.putalpha(a)
    img.save(os.path.join(D, n + ".png"))


def lum(c):
    return (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) / 255.0


def ramp(stops, t):
    t = max(0.0, min(1.0, t))
    for i in range(len(stops) - 1):
        a, b = stops[i], stops[i + 1]
        if t <= b[0]:
            k = (t - a[0]) / max(1e-6, b[0] - a[0])
            return tuple(int(a[1][j] + (b[1][j] - a[1][j]) * k) for j in range(3))
    return stops[-1][1]


def gradient_map(img, stops, keep_dark=0.12, mask=None):
    out = img.copy()
    px = out.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a == 0 or (mask and not mask(x, y)):
                continue
            l = lum((r, g, b))
            if l < keep_dark:
                continue
            px[x, y] = ramp(stops, l) + (a,)
    return out


def opaque(img, x, y):
    return 0 <= x < img.width and 0 <= y < img.height and img.getpixel((x, y))[3] > 0


def outline(img):
    out = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            if img.getpixel((x, y))[3] == 0 and any(opaque(img, x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), OUTLINE)
    return out


# ---- Presa Rubra: presa de orc, metade de baixo pintada de sangue + faixas
def red_fang():
    img = load("orc_tusk")
    bb = img.getbbox()
    w = bb[2] - bb[0]
    ivory = gradient_map(img, [(0.0, (60, 40, 30)), (0.45, (170, 140, 100)), (1.0, (235, 220, 185))])
    px = ivory.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a == 0 or lum((r, g, b)) < 0.12:
                continue
            t = (bb[2] - 1 - x) / w  # 0 = base (direita, larga) ... 1 = ponta
            # sangue na metade de baixo/esquerda; faixas diagonais vermelhas
            band = ((x + y) // 2) % 5 == 0
            if t < 0.42 or (band and t < 0.75):
                l = lum((r, g, b))
                px[x, y] = ramp([(0.0, (50, 8, 8)), (0.5, (140, 24, 18)), (1.0, (205, 60, 40))], l) + (a,)
    save(ivory, "red_fang")


# ---- Presa de Javali: presa espelhada, marfim acinzentado, raiz marrom
def boar_tusk():
    img = ImageOps.mirror(load("orc_tusk"))
    bb = img.getbbox()
    w = bb[2] - bb[0]
    out = gradient_map(img, [(0.0, (40, 36, 34)), (0.45, (170, 165, 150)), (1.0, (245, 242, 230))])
    px = out.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a == 0 or lum((r, g, b)) < 0.12:
                continue
            t = (x - bb[0]) / w  # base à esquerda depois do espelho
            if t < 0.22:
                px[x, y] = ramp([(0.0, (45, 28, 18)), (1.0, (130, 90, 55))], lum((r, g, b))) + (a,)
    save(out, "boar_tusk")


# ---- Osso Ritual: osso mais pálido com runas vermelhas ao longo da diáfise
def ritual_bone():
    img = gradient_map(load("bone"), [(0.0, (60, 50, 40)), (0.5, (190, 175, 145)), (1.0, (240, 232, 210))])
    px = img.load()
    # diáfise vai do canto inferior esquerdo ao superior direito: marca pontos
    # na diagonal central
    marks = 0
    for k in range(-14, 15, 3):
        cx, cy = 16 + k * 0.5, 16 - k * 0.5
        for dx, dy in ((0, 0), (1, 0)):
            x, y = int(cx + dx), int(cy + dy)
            if opaque(img, x, y) and lum(px[x, y][:3]) > 0.35:
                px[x, y] = (150, 22, 18, 255)
                marks += 1
    save(img, "ritual_bone")


# ---- Casca Apodrecida: rolo de couro do troll virado placa de casca
#      negra com veios e fungo pálido-esverdeado
def rotten_bark():
    img = load("troll_hide")
    out = gradient_map(img, [(0.0, (30, 24, 18)), (0.35, (72, 56, 40)), (1.0, (140, 112, 80))])
    px = out.load()
    rnd = random.Random(7)
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a == 0 or lum((r, g, b)) < 0.08:
                continue
            # veios escuros
            if (x * 3 + y * 2) % 7 == 0:
                px[x, y] = (30, 24, 18, a)
    for _ in range(9):
        x0, y0 = rnd.randrange(32), rnd.randrange(32)
        for dx, dy, c in ((0, 0, (170, 190, 120)), (1, 0, (120, 150, 80)), (0, 1, (90, 120, 60))):
            x, y = x0 + dx, y0 + dy
            if opaque(out, x, y) and lum(px[x, y][:3]) > 0.1:
                px[x, y] = c + (255,)
    save(out, "rotten_bark")


# ---- Seda das Dunas: rolo de tecido (troll_hide) cor de areia com faixas vinho
def desert_silk():
    img = load("troll_hide")
    out = gradient_map(img, [(0.0, (70, 50, 30)), (0.45, (190, 150, 95)), (1.0, (240, 215, 160))])
    px = out.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a == 0 or lum((r, g, b)) < 0.15:
                continue
            if (x - y) % 9 in (0, 1):
                px[x, y] = ramp([(0.0, (60, 10, 20)), (1.0, (150, 35, 45))], lum((r, g, b)) + 0.1) + (a,)
    save(out, "desert_silk")


# ---- Bolsa Roubada: bolsinha de couro com cordão e moedas, desenhada aqui
def stolen_pouch():
    img = Image.new("RGBA", (32, 32))
    px = img.load()
    leather = [(0.0, (48, 28, 16)), (0.5, (110, 68, 38)), (1.0, (168, 112, 64))]
    cx, cy, rx, ry = 16.0, 21.5, 11.5, 7.5
    for y in range(32):
        for x in range(32):
            nx, ny = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            if nx * nx + ny * ny <= 1.0:
                light = 0.75 - 0.45 * nx - 0.35 * ny  # luz de cima-esquerda
                if (x + y) % 6 == 0 and ny > -0.2:
                    light -= 0.18  # costura/rugas
                px[x, y] = ramp(leather, light) + (255,)
    # gargalo franzido
    for y in range(8, 13):
        half = 3 + (y - 8) // 2
        for x in range(16 - half, 16 + half + 1):
            light = 0.65 - 0.08 * (x - 16)
            if (x + y) % 2 == 0:
                light -= 0.2
            px[x, y] = ramp(leather, light) + (255,)
    # boca aberta (abas)
    for x in range(10, 23):
        y = 7 - (1 if x in (11, 21) else 0)
        px[x, y] = ramp(leather, 0.85 - 0.04 * abs(x - 16)) + (255,)
    # cordão
    for x in range(12, 21):
        px[x, 13] = (200, 170, 110, 255)
    px[20, 14] = px[21, 15] = px[21, 16] = (200, 170, 110, 255)
    # moedas aparecendo
    for x, y in ((14, 5), (15, 5), (17, 4), (18, 4), (16, 5)):
        px[x, y] = (232, 190, 60, 255)
    px[15, 4] = px[18, 3] = (255, 236, 140, 255)
    img = outline(img)
    save(img, "stolen_pouch")


for f in (red_fang, boar_tusk, ritual_bone, rotten_bark, desert_silk, stolen_pouch):
    f()
print("ícones ok")
