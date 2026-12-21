"""Texturas de partícula dos efeitos visuais (assets/vfx/*.png).

Tudo desenhado por código (Pillow), sem pack externo — liberado como CC0
junto com o projeto. Brancas/cinza com alfa: a cor vem do efeito
(CPUParticles2D.color / Sprite2D.modulate), então uma textura serve pra
fogo, gelo, arcano, sagrado...

Uso (na raiz do repo):
    pip install pillow
    python tools/build_vfx_textures.py

Determinístico (semente fixa): rodar de novo gera os mesmos PNGs. Depois
rode o import do Godot (`godot --headless --path . --import`).
"""
import math
import os
import random

from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "vfx")


def _save(img: Image.Image, name: str) -> None:
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, name + ".png"))


def _radial(size: int, falloff, color=(255, 255, 255)) -> Image.Image:
    """Imagem quadrada onde alfa = falloff(d), d = distância normalizada 0..1."""
    img = Image.new("RGBA", (size, size))
    px = img.load()
    c = (size - 1) / 2.0
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c) / (size / 2.0)
            a = max(0.0, min(1.0, falloff(d)))
            px[x, y] = (*color, int(round(a * 255)))
    return img


def soft() -> None:
    # Ponto suave (gaussiano) — base de quase todas as partículas.
    _save(_radial(32, lambda d: math.exp(-(d * 2.2) ** 2) if d < 1 else 0.0), "soft")


def glow() -> None:
    # Brilho grande e bem difuso (flash de conjuração/impacto).
    _save(_radial(64, lambda d: (1 - d) ** 2 if d < 1 else 0.0), "glow")


def ring() -> None:
    # Anel fino com borda suave.
    _save(_radial(64, lambda d: math.exp(-((d - 0.85) / 0.07) ** 2)), "ring")


def spark() -> None:
    # Faísca alongada no eixo Y (CPUParticles2D align_y alinha Y à velocidade).
    w, h = 6, 24
    img = Image.new("RGBA", (w, h))
    px = img.load()
    for y in range(h):
        ty = abs((y - (h - 1) / 2.0) / (h / 2.0))
        for x in range(w):
            tx = abs((x - (w - 1) / 2.0) / (w / 2.0))
            a = max(0.0, 1 - tx * tx) * max(0.0, 1 - ty ** 1.5)
            px[x, y] = (255, 255, 255, int(round(a * 255)))
    _save(img, "spark")


def star() -> None:
    # Brilho de 4 pontas (sagrado/arcano/cura).
    s = 16
    img = Image.new("RGBA", (s, s))
    px = img.load()
    c = (s - 1) / 2.0
    for y in range(s):
        for x in range(s):
            dx, dy = abs(x - c) / c, abs(y - c) / c
            a = max(0.0, 1 - dx * 6) * max(0.0, 1 - dy) + max(0.0, 1 - dy * 6) * max(0.0, 1 - dx)
            a += max(0.0, 1 - math.hypot(dx, dy) * 2.5)
            px[x, y] = (255, 255, 255, int(round(min(1.0, a) * 255)))
    _save(img, "star")


def plus() -> None:
    # Cruz de cura ("+"), com borda mais clara no miolo.
    s = 11
    img = Image.new("RGBA", (s, s))
    px = img.load()
    for y in range(s):
        for x in range(s):
            if 4 <= x <= 6 or 4 <= y <= 6:
                core = (x == 5 or y == 5)
                px[x, y] = (255, 255, 255, 255 if core else 190)
    _save(img, "plus")


def shard() -> None:
    # Cristal de gelo: losango alongado com face clara.
    w, h = 10, 20
    img = Image.new("RGBA", (w, h))
    px = img.load()
    cx, cy = (w - 1) / 2.0, (h - 1) / 2.0
    for y in range(h):
        for x in range(w):
            d = abs(x - cx) / (w / 2.0) + abs(y - cy) / (h / 2.0)
            if d <= 1.0:
                face = 255 if x <= cx else 200
                edge = d > 0.75
                px[x, y] = (face, face, 255, 255 if edge else 215)
    _save(img, "shard")


def smoke() -> None:
    # Fumaça/poeira: bolha macia com ruído (vários pontos suaves somados).
    rng = random.Random(1234)
    s = 32
    acc = [[0.0] * s for _ in range(s)]
    for _ in range(9):
        bx = rng.uniform(10, 22)
        by = rng.uniform(10, 22)
        br = rng.uniform(5, 9)
        for y in range(s):
            for x in range(s):
                d = math.hypot(x - bx, y - by) / br
                acc[y][x] += math.exp(-d * d) * 0.45
    img = Image.new("RGBA", (s, s))
    px = img.load()
    c = (s - 1) / 2.0
    for y in range(s):
        for x in range(s):
            edge = max(0.0, 1 - (math.hypot(x - c, y - c) / (s / 2.0)) ** 3)
            a = min(1.0, acc[y][x]) * edge
            g = 200 + int(55 * min(1.0, acc[y][x]))
            px[x, y] = (g, g, g, int(round(a * 255)))
    _save(img, "smoke")


def rock() -> None:
    # Pedrinha/detrito (poeira do Pisão, meteoro).
    rng = random.Random(77)
    s = 8
    img = Image.new("RGBA", (s, s))
    px = img.load()
    pts = [(rng.uniform(1, 3), rng.uniform(1, 3)), (rng.uniform(5, 7), rng.uniform(1, 3)),
           (rng.uniform(5, 7), rng.uniform(5, 7)), (rng.uniform(1, 3), rng.uniform(5, 7))]
    for y in range(s):
        for x in range(s):
            inside = True
            for i in range(4):
                (x1, y1), (x2, y2) = pts[i], pts[(i + 1) % 4]
                if (x2 - x1) * (y + 0.5 - y1) - (y2 - y1) * (x + 0.5 - x1) < 0:
                    inside = False
            if inside:
                v = 255 if x + y < s else 190
                px[x, y] = (v, v, v, 255)
    _save(img, "rock")


def main() -> None:
    soft()
    glow()
    ring()
    spark()
    star()
    plus()
    shard()
    smoke()
    rock()
    print("ok:", sorted(os.listdir(OUT)))


if __name__ == "__main__":
    main()
