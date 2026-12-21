"""Texturas do tema medieval da UI (rodada v4), desenhadas por código.

Uso (na raiz do repo):
    python tools/build_ui_textures.py
    godot --headless --path . --import
    godot --headless --path . --script res://tools/build_ui_theme.gd

Requer Pillow. Sobrescreve assets/ui/textures/*.png (determinístico: a
semente do ruído é fixa). Tudo é desenhado numa grade "base" e ampliado 2x
com vizinho mais próximo, pra combinar com o pixel art do jogo.

As texturas são 9-slice: as margens (em px já ampliados) ficam no
tools/build_ui_theme.gd e precisam bater com a borda desenhada aqui.
Liberadas como CC0 junto com o projeto.
"""
import os
import random

from PIL import Image

SCALE = 2
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "ui", "textures")

# Paleta (RGB)
OUTLINE = (30, 19, 11)
WOOD_DARK = (74, 46, 23)
WOOD = (107, 68, 35)
WOOD_LIGHT = (138, 90, 48)
WOOD_HI = (167, 113, 63)
GOLD = (212, 166, 64)
GOLD_LIGHT = (255, 215, 90)
PARCH = (232, 213, 166)
PARCH_EDGE = (214, 189, 133)
PARCH_DARK = (196, 168, 110)


def _clamp(c):
    return tuple(max(0, min(255, int(v))) for v in c)


def _shade(c, d):
    return _clamp((c[0] + d, c[1] + d, c[2] + d))


def _noise(rng, c, amp):
    return _shade(c, rng.randint(-amp, amp))


def _save(img: Image.Image, name: str) -> None:
    img = img.resize((img.width * SCALE, img.height * SCALE), Image.NEAREST)
    img.save(os.path.join(OUT, name + ".png"))
    print(name, img.size)


def _rect(px, x0, y0, x1, y1, color):
    for y in range(y0, y1):
        for x in range(x0, x1):
            px[x, y] = color


def _wood_fill(px, rng, x0, y0, x1, y1, base, alpha=255):
    """Tábuas horizontais com veios."""
    for y in range(y0, y1):
        row_shift = rng.randint(-6, 6)
        plank = ((y - y0) % 6) == 5
        for x in range(x0, x1):
            c = _shade(base, row_shift)
            if plank:
                c = _shade(base, -28)
            elif rng.random() < 0.12:
                c = _shade(c, -14)
            elif rng.random() < 0.05:
                c = _shade(c, 12)
            px[x, y] = c + (alpha,)


def parchment_panel(size=40, border=5):
    rng = random.Random(1)
    img = Image.new("RGBA", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            d = min(x, y, size - 1 - x, size - 1 - y)
            if d == 0:
                c = OUTLINE
            elif d < border - 1:
                # moldura de madeira com bisel (claro em cima/esquerda)
                if x < y and x + y < size - 1:
                    c = WOOD_LIGHT if d == 1 else WOOD  # esquerda
                elif x >= y and x + y < size - 1:
                    c = WOOD_HI if d == 1 else WOOD_LIGHT  # topo
                elif x > y:
                    c = WOOD_DARK  # direita
                else:
                    c = WOOD_DARK if d == 1 else WOOD  # base
                c = _noise(rng, c, 6)
            elif d == border - 1:
                c = OUTLINE
            else:
                inner = d - border
                base = PARCH_DARK if inner == 0 else (PARCH_EDGE if inner == 1 else PARCH)
                c = _noise(rng, base, 7)
                if rng.random() < 0.03:
                    c = _shade(c, -18)
            px[x, y] = c + (255,)
    # rebites dourados nos cantos
    for (cx, cy) in [(2, 2), (size - 3, 2), (2, size - 3), (size - 3, size - 3)]:
        px[cx, cy] = GOLD_LIGHT + (255,)
        for dx, dy in [(1, 0), (0, 1), (-1, 0), (0, -1)]:
            px[cx + dx, cy + dy] = GOLD + (255,)
    return img


def wood_panel(size=32, border=3, alpha=225):
    rng = random.Random(2)
    img = Image.new("RGBA", (size, size))
    px = img.load()
    _wood_fill(px, rng, 0, 0, size, size, (58, 37, 20), alpha)
    for y in range(size):
        for x in range(size):
            d = min(x, y, size - 1 - x, size - 1 - y)
            if d == 0:
                px[x, y] = OUTLINE + (255,)
            elif d == 1:
                px[x, y] = (_shade(GOLD, -40) if (y == 1 or x == 1) else _shade(GOLD, -80)) + (255,)
            elif d == 2:
                px[x, y] = OUTLINE + (240,)
    for (cx, cy) in [(1, 1), (size - 2, 1), (1, size - 2), (size - 2, size - 2)]:
        px[cx, cy] = GOLD_LIGHT + (255,)
    return img


def inset(size=16, base=(222, 199, 147)):
    """Área rebaixada (lista, painel de detalhes) sobre o pergaminho."""
    rng = random.Random(3)
    img = Image.new("RGBA", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            d = min(x, y, size - 1 - x, size - 1 - y)
            if d == 0:
                c = (120, 88, 50) if (x == 0 or y == 0) else (236, 220, 180)
            elif d == 1 and (x == 1 or y == 1):
                c = _shade(base, -22)
            else:
                c = _noise(rng, base, 5)
            px[x, y] = c + (255,)
    return img


def button(state: str, w=24, h=14):
    rng = random.Random(4)
    body = {"normal": WOOD, "hover": WOOD_LIGHT, "pressed": WOOD_DARK, "disabled": (104, 96, 86)}[state]
    img = Image.new("RGBA", (w, h))
    px = img.load()
    _wood_fill(px, rng, 0, 0, w, h, body)
    hi = _shade(body, 34)
    lo = _shade(body, -32)
    if state == "pressed":
        hi, lo = lo, hi
    for x in range(w):
        px[x, 1] = hi + (255,)
        px[x, h - 2] = lo + (255,)
    for y in range(1, h - 1):
        px[1, y] = hi + (255,)
        px[w - 2, y] = lo + (255,)
    for x in range(w):
        px[x, 0] = OUTLINE + (255,)
        px[x, h - 1] = OUTLINE + (255,)
    for y in range(h):
        px[0, y] = OUTLINE + (255,)
        px[w - 1, y] = OUTLINE + (255,)
    # cantos arredondados (1 px transparente)
    for (cx, cy) in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        px[cx, cy] = (0, 0, 0, 0)
    if state == "disabled":
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                px[x, y] = (r, g, b, int(a * 0.75))
    return img


def focus_frame(size=12):
    """Moldura dourada (centro transparente) desenhada por cima do botão
    focado — bem visível pra quem navega no gamepad."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    for y in range(size):
        for x in range(size):
            d = min(x, y, size - 1 - x, size - 1 - y)
            if d == 0:
                px[x, y] = OUTLINE + (255,)
            elif d == 1:
                px[x, y] = GOLD_LIGHT + (255,)
            elif d == 2:
                px[x, y] = GOLD + (200,)
    for (cx, cy) in [(0, 0), (size - 1, 0), (0, size - 1), (size - 1, size - 1)]:
        px[cx, cy] = (0, 0, 0, 0)
    return img


def frame_wood(size=16):
    """Só a moldura (centro transparente): borda do minimapa no HUD."""
    rng = random.Random(6)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    for y in range(size):
        for x in range(size):
            d = min(x, y, size - 1 - x, size - 1 - y)
            if d == 0 or d == 3:
                px[x, y] = OUTLINE + (255,)
            elif d == 1:
                px[x, y] = _noise(rng, WOOD_LIGHT, 6) + (255,)
            elif d == 2:
                px[x, y] = _noise(rng, WOOD_DARK, 6) + (255,)
    for (cx, cy) in [(1, 1), (size - 2, 1), (1, size - 2), (size - 2, size - 2)]:
        px[cx, cy] = GOLD_LIGHT + (255,)
    return img


def tooltip(size=16):
    rng = random.Random(5)
    img = Image.new("RGBA", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            d = min(x, y, size - 1 - x, size - 1 - y)
            if d == 0:
                c = OUTLINE
            elif d == 1:
                c = WOOD
            else:
                c = _noise(rng, (240, 225, 186), 5)
            px[x, y] = c + (250,)
    for (cx, cy) in [(0, 0), (size - 1, 0), (0, size - 1), (size - 1, size - 1)]:
        px[cx, cy] = (0, 0, 0, 0)
    return img


def scroll_track(w=6, h=12):
    img = Image.new("RGBA", (w, h))
    px = img.load()
    for y in range(h):
        for x in range(w):
            edge = x == 0 or x == w - 1 or y == 0 or y == h - 1
            px[x, y] = ((90, 64, 36) if edge else (176, 148, 98)) + (255,)
    return img


def scroll_grabber(state: str, w=6, h=12):
    body = {"normal": WOOD, "hover": WOOD_LIGHT, "pressed": WOOD_DARK}[state]
    img = Image.new("RGBA", (w, h))
    px = img.load()
    for y in range(h):
        for x in range(w):
            edge = x == 0 or x == w - 1 or y == 0 or y == h - 1
            c = OUTLINE if edge else (_shade(body, 30) if x == 1 else body)
            px[x, y] = c + (255,)
    # "pegador" no meio
    for x in range(2, w - 2):
        px[x, h // 2 - 1] = GOLD + (255,)
        px[x, h // 2 + 1] = GOLD + (255,)
    return img


def progress_bg(w=12, h=6):
    img = Image.new("RGBA", (w, h))
    px = img.load()
    for y in range(h):
        for x in range(w):
            edge = x == 0 or x == w - 1 or y == 0 or y == h - 1
            px[x, y] = (OUTLINE if edge else ((40, 28, 18) if y == 1 else (58, 42, 28))) + (255,)
    return img


def progress_fill(w=12, h=6):
    """Branco com bisel: a cor vem do `modulate` das barras do HUD."""
    img = Image.new("RGBA", (w, h))
    px = img.load()
    for y in range(h):
        for x in range(w):
            v = 255 if y <= 1 else (230 if y < h - 2 else 185)
            px[x, y] = (v, v, v, 255)
    return img


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    _save(parchment_panel(), "panel_parchment")
    _save(wood_panel(), "panel_wood")
    _save(inset(), "inset")
    for st in ["normal", "hover", "pressed", "disabled"]:
        _save(button(st), "button_" + st)
    _save(focus_frame(), "focus_frame")
    _save(tooltip(), "tooltip")
    _save(frame_wood(), "frame_wood")
    _save(scroll_track(), "scroll_track")
    for st in ["normal", "hover", "pressed"]:
        _save(scroll_grabber(st), "scroll_grabber_" + st)
    _save(progress_bg(), "progress_bg")
    _save(progress_fill(), "progress_fill")


if __name__ == "__main__":
    main()
