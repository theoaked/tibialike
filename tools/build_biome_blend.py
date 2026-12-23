"""Monta `assets/tiles/biome_blend.png` + `biome_blend.json`: tiles de
TRANSIÇÃO entre biomas, feitos só por código (0 gerações PixelLab) a partir
dos tiles cheios que já existem (v9, Agente P).

Uso (na raiz do repo):
    python tools/build_biome_blend.py
    godot --headless --path . --import
    godot --headless --path . --script res://tools/build_overworld.gd

Como funciona: cada tile é a textura de UM bioma ("família") recortada por
uma máscara com borda irregular e pontilhado (dithering ordenado), com o
resto transparente. O gerador do overworld pinta esses tiles numa camada
POR CIMA do chão (`BlendEdges` / `BlendCorners`, sem colisão), na célula do
bioma de menor prioridade, invadindo a partir do(s) lado(s) onde está o
vizinho de maior prioridade:

    neve > gelo > deserto > terra rachada > mata fechada > floresta > planície

(também vale DENTRO do bioma: manchas de terra rachada no deserto, mata
fechada na floresta e gelo na neve deixam de ter borda reta.)

- `blend_<família>_e<m>`: bordas; `m` = bits dos lados com o vizinho
  "mais forte" (1 = N, 2 = L, 4 = S, 8 = O), 1..15.
- `blend_<família>_k<m>`: cantos (vizinho só na diagonal); bits 1 = NE,
  2 = SE, 4 = SO, 8 = NO, 1..15.

A borda é uma função periódica de período 32 px ao longo do lado, então
tiles vizinhos com a mesma borda emendam sem degrau. Determinístico.
"""
from __future__ import annotations

import json
import math
import os

from PIL import Image

T = 32
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TILES = os.path.join(ROOT, "assets", "tiles")
OUT_PNG = os.path.join(TILES, "biome_blend.png")
OUT_JSON = os.path.join(TILES, "biome_blend.json")

# família -> (atlas png, coluna, linha) do tile-base da textura
FAMILIES = {
    "snow": ("biome_tiles.png", 0, 4),          # snow_0
    "ice": ("biome_tiles.png", 3, 4),           # ice_0 (placas de gelo na neve)
    "desert": ("biome_tiles.png", 0, 2),        # desert_sand_0
    "cracked": ("biome_tiles.png", 5, 2),       # cracked_earth (manchas no deserto)
    "forest_floor": ("biome_tiles.png", 0, 7),  # forest_floor_0 (mata fechada)
    "forest": ("world_tiles.png", 0, 0),        # grass_0 (source 0)
    "plains": ("biome_tiles.png", 0, 0),        # plains_grass_0
}
ORDER = ["snow", "ice", "desert", "cracked", "forest_floor", "forest", "plains"]

# Bayer 4x4 (limiar 0..1) para o pontilhado.
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]

# Profundidade média da invasão (px) e amplitude da ondulação.
DEPTH = 11.0
WAVE = 3.5
DITHER = 5.0  # px de faixa pontilhada depois da borda


def edge_depth(t: float, phase: float) -> float:
    """Profundidade da borda na posição t (0..32) ao longo do lado. Período 32."""
    a = 2.0 * math.pi * t / T
    return DEPTH + WAVE * math.sin(a + phase) + 1.6 * math.sin(2.0 * a + 2.1 * phase + 0.7) \
        + 0.9 * math.sin(3.0 * a + phase * 0.5 + 1.9)


def side_alpha(x: int, y: int, side: int) -> float:
    """Cobertura (0..1) do pixel para a borda vinda de um lado (0 N, 1 L, 2 S, 3 O)."""
    # Distância do pixel até o lado e posição ao longo dele.
    if side == 0:
        d, t = y + 0.5, x + 0.5
    elif side == 1:
        d, t = T - x - 0.5, y + 0.5
    elif side == 2:
        d, t = T - y - 0.5, x + 0.5
    else:
        d, t = x + 0.5, y + 0.5
    # Mesma fase para lados opostos garante emenda N/S e L/O entre vizinhos.
    e = edge_depth(t, 0.0 if side in (0, 2) else 1.3)
    if d <= e:
        return 1.0
    if d <= e + DITHER:
        return 1.0 - (d - e) / (DITHER + 1.0)
    return 0.0


def corner_alpha(x: int, y: int, corner: int) -> float:
    """Cobertura para um canto (0 NE, 1 SE, 2 SO, 3 NO): bolha de raio ~9."""
    cx = T if corner in (0, 1) else 0
    cy = 0 if corner in (0, 3) else T
    dx = x + 0.5 - cx
    dy = y + 0.5 - cy
    r = math.hypot(dx, dy)
    ang = math.atan2(dy, dx)
    rad = 9.0 + 1.8 * math.sin(3.0 * ang + corner)
    if r <= rad:
        return 1.0
    if r <= rad + DITHER * 0.8:
        return 1.0 - (r - rad) / (DITHER * 0.8 + 1.0)
    return 0.0


def dithered(a: float, x: int, y: int) -> bool:
    if a >= 1.0:
        return True
    if a <= 0.0:
        return False
    return a * 16.0 > BAYER[y % 4][x % 4] + 0.5


def make_tile(base: Image.Image, mask_fn) -> Image.Image:
    out = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    src = base.load()
    dst = out.load()
    for y in range(T):
        for x in range(T):
            if dithered(mask_fn(x, y), x, y):
                dst[x, y] = src[x, y]
    return out


def main() -> None:
    bases = {}
    for fam, (png, col, row) in FAMILIES.items():
        im = Image.open(os.path.join(TILES, png)).convert("RGBA")
        bases[fam] = im.crop((col * T, row * T, col * T + T, row * T + T))
    cols = 15
    rows = len(ORDER) * 2
    atlas = Image.new("RGBA", (cols * T, rows * T), (0, 0, 0, 0))
    tiles = {}
    for fi, fam in enumerate(ORDER):
        for m in range(1, 16):
            sides = [s for s in range(4) if m & (1 << s)]
            tile = make_tile(bases[fam], lambda x, y, s=sides: max(side_alpha(x, y, k) for k in s))
            col, row = m - 1, fi * 2
            atlas.paste(tile, (col * T, row * T))
            tiles["blend_%s_e%d" % (fam, m)] = [col, row, ""]
            corners = [c for c in range(4) if m & (1 << c)]
            tile = make_tile(bases[fam], lambda x, y, c=corners: max(corner_alpha(x, y, k) for k in c))
            row = fi * 2 + 1
            atlas.paste(tile, (col * T, row * T))
            tiles["blend_%s_k%d" % (fam, m)] = [col, row, ""]
    atlas.save(OUT_PNG)
    doc = {
        "_doc": "Atlas assets/tiles/biome_blend.png (source id 2 do TileSet): "
                "tiles de transição entre biomas, gerados por tools/build_biome_blend.py "
                "(sem colisão). e<m> = bordas (1 N, 2 L, 4 S, 8 O); k<m> = cantos "
                "(1 NE, 2 SE, 4 SO, 8 NO). Prioridade: " + " > ".join(ORDER) + ".",
        "tile_size": T,
        "columns": cols,
        "rows": rows,
        "order": ORDER,
        "tiles": tiles,
    }
    with open(OUT_JSON, "w", encoding="utf-8", newline="\n") as f:
        json.dump(doc, f, ensure_ascii=False, indent="\t")
        f.write("\n")
    print("biome_blend: %d tiles em %s" % (len(tiles), OUT_PNG))


if __name__ == "__main__":
    main()
