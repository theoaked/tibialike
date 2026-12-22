"""Monta `assets/tiles/world_tiles.png` (atlas 8x6 de tiles 32x32) a partir
da arte PixelLab baixada em `assets/tiles/src_v6/` (rodada v6).

Uso (na raiz do repo):
    pip install pillow
    python tools/build_tiles_v6.py
    godot --headless --path . --import

Determinístico (semente fixa). NÃO precisa de rede: as fontes já estão no
repositório. O layout (nome -> coluna, linha) é o MESMO de `TILES` em
`tools/build_town_tiles.gd` e de `T` em `tools/build_dungeons.gd`; mapas e
colisão continuam valendo sem repintar.

Fontes em `assets/tiles/src_v6/` (todas geradas com PixelLab na conta do
dono do projeto, 2026-12-22):

- `ts_<nome>.png` + `ts_<nome>.json`: tilesets Wang `create_topdown_tileset`
  modo standard, 32 px, sem transição (1 geração cada). Daqui só usamos os
  tiles "cheios" (os 4 cantos do mesmo terreno), que repetem sem emenda.
  O PixelLab às vezes troca os terrenos de lugar (lower/upper): por isso a
  tabela TERRAINS abaixo diz explicitamente qual lado usar, conferido a olho.
- `objects/frame_NN.png`: 64 candidatos 32x32 de UMA chamada
  `create_1_direction_object` (vista top-down, 10 gerações), objeto
  `59174239-44c0-46c4-8320-a0f1167251a3`. OBJECTS diz qual candidato vira
  qual tile.

As variações `_1`/`_2` (e as gramas com flores) são feitas aqui por código:
detalhes pintados no MEIO do tile (tufos, pedrinhas, rachaduras, musgo,
reflexos) por cima do tile cheio, sem mexer nas bordas — assim toda
variação continua emendando com as outras.
"""
from __future__ import annotations

import json
import os
import random

from PIL import Image, ImageDraw

T = 32
COLS, ROWS = 8, 6
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "tiles", "src_v6")
OUT = os.path.join(ROOT, "assets", "tiles", "world_tiles.png")

# terreno -> (tileset, lado). "lower"/"upper" = qual tile cheio do sheet
# mostra de fato esse terreno (conferido; ver nota sobre troca acima).
TERRAINS = {
    "grass": ("grass_dirt", "upper"),
    "dirt": ("grass_dirt", "lower"),
    "shallow": ("water", "upper"),
    "deep": ("water", "lower"),
    "paving": ("paving_wood", "lower"),
    "wood": ("paving_wood", "upper"),
    "crypt_floor": ("crypt_limestone", "lower"),
    "limestone": ("crypt_limestone", "upper"),
    # Pedido: lower = rocha de caverna, upper = muralha de tijolo. Veio
    # trocado (o tile todo-lower é a muralha).
    "town_wall": ("cave_townwall", "lower"),
    "cave_rock": ("cave_townwall", "upper"),
    # Pedido: lower = catacumba, upper = tijolo marrom. Veio trocado e o
    # marrom saiu liso; usamos só o tijolo cinza (todo-upper).
    "brick_gray": ("catacomb_house", "upper"),
    "stone_wall": ("stone_crypt", "lower"),
    "crypt_wall": ("stone_crypt", "upper"),
}

# tile -> índice do candidato em src_v6/objects/frame_NN.png
OBJECTS = {
    "tree_0": 4, "tree_1": 9, "bush_0": 11, "bush_1": 14,
    "fountain": 17, "statue": 21, "crate": 25, "stump": 29,
    "torch": 33, "chest": 37, "dead_tree": 42,
    "door_closed": 49, "arch": 51,
    "flowers_red": 54, "flowers_yellow": 58, "flowers_blue": 61,
}
# Objetos que ganham sombra no chão (elipse escura translúcida sob a base).
SHADOW = {"tree_0", "tree_1", "bush_0", "bush_1", "fountain", "statue",
          "crate", "stump", "chest", "dead_tree"}


# ---------------------------------------------------------------- fontes

def full_tile(sheet: str, side: str) -> Image.Image:
    meta = json.load(open(os.path.join(SRC, f"ts_{sheet}.json"), encoding="utf-8"))
    img = Image.open(os.path.join(SRC, f"ts_{sheet}.png")).convert("RGBA")
    for t in meta["tileset_data"]["tiles"]:
        if set(t["corners"].values()) == {side}:
            b = t["bounding_box"]
            return img.crop((b["x"], b["y"], b["x"] + b["width"], b["y"] + b["height"]))
    raise KeyError(f"{sheet}: sem tile todo-{side}")


def terrain(name: str) -> Image.Image:
    return full_tile(*TERRAINS[name])


def obj(name: str) -> Image.Image:
    return Image.open(os.path.join(SRC, "objects", f"frame_{OBJECTS[name]:02d}.png")).convert("RGBA")


# ---------------------------------------------------------------- cor

def lum(c) -> float:
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def ramp(img: Image.Image) -> list[tuple[int, int, int, int]]:
    """Cores opacas do tile, do mais escuro ao mais claro."""
    cols = {img.getpixel((x, y)) for y in range(img.height) for x in range(img.width)
            if img.getpixel((x, y))[3] == 255}
    return sorted(cols, key=lum)


def pick(rmp, f: float):
    return rmp[min(len(rmp) - 1, max(0, int(f * (len(rmp) - 1))))]


def grade(img: Image.Image, sat: float = 1.0, val: float = 1.0, warm=(0, 0, 0)) -> Image.Image:
    """Ajuste leve de saturação/valor (+ desvio de cor) para casar com o tom
    sombrio dos personagens."""
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            m = lum((r, g, b))
            r, g, b = (m + (c - m) * sat for c in (r, g, b))
            px[x, y] = tuple(max(0, min(255, int(c * val + w))) for c, w in zip((r, g, b), warm)) + (a,)
    return out


def recolor(img: Image.Image, dark, light) -> Image.Image:
    """Remapeia pela luminância para um gradiente dark->light (troca de material)."""
    out = img.copy()
    px = out.load()
    vals = [lum(px[x, y]) for y in range(T) for x in range(T)]
    lo, hi = min(vals), max(vals)
    for y in range(T):
        for x in range(T):
            r, g, b, a = px[x, y]
            f = (lum((r, g, b)) - lo) / max(1.0, hi - lo)
            px[x, y] = tuple(int(d + (l - d) * f) for d, l in zip(dark, light)) + (a,)
    return out


# ---------------------------------------------------------------- detalhes
# Sempre longe da borda (margem M) para não quebrar a emenda entre tiles.

M = 3


def _spot(rng: random.Random, w: int = 1, h: int = 1) -> tuple[int, int]:
    return rng.randint(M, T - M - w), rng.randint(M, T - M - h)


def tufts(img, rng, n):
    r = ramp(img)
    dark, light = pick(r, 0.12), pick(r, 0.92)
    px = img.load()
    for _ in range(n):
        x, y = _spot(rng, 3, 3)
        px[x, y + 2] = dark
        px[x + 2, y + 2] = dark
        px[x + 1, y + 2] = dark
        px[x, y + 1] = light
        px[x + 1, y] = light
        px[x + 2, y + 1] = light
    return img


def pebbles(img, rng, n, light_f=0.95, dark_f=0.05):
    r = ramp(img)
    dark, light, mid = pick(r, dark_f), pick(r, light_f), pick(r, 0.7)
    px = img.load()
    for _ in range(n):
        x, y = _spot(rng, 3, 3)
        px[x, y] = light
        px[x + 1, y] = mid
        px[x, y + 1] = mid
        px[x + 1, y + 1] = dark
        px[x + 2, y + 1] = dark
        px[x, y + 2] = dark
        px[x + 1, y + 2] = dark
    return img


def cracks(img, rng, n, length=(5, 9)):
    r = ramp(img)
    dark = pick(r, 0.0)
    px = img.load()
    for _ in range(n):
        x, y = _spot(rng)
        for _ in range(rng.randint(*length)):
            px[x, y] = dark
            x = max(M, min(T - M - 1, x + rng.choice((-1, 0, 1, 1))))
            y = max(M, min(T - M - 1, y + rng.choice((0, 1, 1))))
    return img


def moss(img, rng, n, colors=((58, 74, 40), (78, 98, 50), (44, 56, 32))):
    px = img.load()
    for _ in range(n):
        cx, cy = _spot(rng, 4, 3)
        for _ in range(rng.randint(5, 9)):
            x = cx + rng.randint(0, 3)
            y = cy + rng.randint(0, 2)
            px[x, y] = rng.choice(colors) + (255,)
    return img


def ripples(img, rng, n):
    r = ramp(img)
    light = pick(r, 1.0)
    mid = pick(r, 0.8)
    px = img.load()
    for _ in range(n):
        x, y = _spot(rng, 6, 1)
        for i in range(rng.randint(3, 6)):
            px[x + i, y] = light if 0 < i < 3 else mid
    return img


def half_scale(img: Image.Image) -> Image.Image:
    """Mesma textura com detalhes na metade do tamanho: 2x2 cópias (o tile
    cheio é periódico, então continua sem emenda) reduzidas para 32 px e
    requantizadas na paleta original (sem cores novas)."""
    big = Image.new("RGBA", (2 * T, 2 * T))
    for y in (0, T):
        for x in (0, T):
            big.paste(img, (x, y))
    small = big.convert("RGB").resize((T, T), Image.LANCZOS)
    pal_cols = [c[:3] for c in ramp(img)][:256]
    pal = Image.new("P", (1, 1))
    flat = [v for c in pal_cols for v in c]
    pal.putpalette(flat + flat[:3] * (256 - len(pal_cols)))
    return small.quantize(palette=pal, dither=Image.Dither.NONE).convert("RGBA")


def paste_center(base: Image.Image, top: Image.Image, dy: int = 0) -> Image.Image:
    out = base.copy()
    out.alpha_composite(top, ((T - top.width) // 2, (T - top.height) // 2 + dy))
    return out


def trim(img: Image.Image) -> Image.Image:
    return img.crop(img.getbbox())


def with_shadow(img: Image.Image) -> Image.Image:
    """Sombra elíptica translúcida sob a base do objeto."""
    box = img.getbbox()
    if not box:
        return img
    x0, y0, x1, y1 = box
    w = max(8, int((x1 - x0) * 0.8))
    cx = (x0 + x1) // 2
    sh = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    d = ImageDraw.Draw(sh)
    d.ellipse((cx - w // 2, y1 - 5, cx + w // 2, min(T - 1, y1 + 1)), fill=(8, 10, 6, 90))
    sh.alpha_composite(img)
    return sh


# ---------------------------------------------------------------- tiles

def skull_wall(base: Image.Image) -> Image.Image:
    """Nicho com caveira, recortado de um tile de transição do tileset da
    cripta (as caveiras só aparecem nas bordas dele) e colado no meio."""
    sheet = Image.open(os.path.join(SRC, "ts_stone_crypt.png")).convert("RGBA")
    skull = sheet.crop((52, 16, 64, 31))
    return paste_center(base, skull)


def build() -> dict[str, Image.Image]:
    rng = random.Random(20261222)
    tiles: dict[str, Image.Image] = {}

    grass = grade(terrain("grass"), sat=0.9, val=1.0)
    tiles["grass_0"] = grass
    tiles["grass_1"] = tufts(grass.copy(), rng, 4)
    tiles["grass_2"] = pebbles(tufts(grass.copy(), rng, 2), rng, 1)
    for color in ("red", "yellow", "blue"):
        fl = grade(obj(f"flowers_{color}"), sat=0.85, val=0.95)
        tiles[f"grass_flowers_{color}"] = paste_center(grass, trim(fl))

    dirt = grade(terrain("dirt"), sat=0.85, val=0.95)
    tiles["dirt_0"] = dirt
    tiles["dirt_1"] = pebbles(cracks(dirt.copy(), rng, 1, (4, 6)), rng, 2)

    paving = half_scale(grade(terrain("paving"), sat=0.75, val=0.78, warm=(6, 3, 0)))
    tiles["paving_0"] = paving
    tiles["paving_1"] = moss(cracks(paving.copy(), rng, 2), rng, 1)
    wood = grade(terrain("wood"), sat=0.9, val=1.0)
    tiles["wood_0"] = wood
    tiles["wood_1"] = cracks(wood.copy(), rng, 2, (3, 5))
    tiles["limestone"] = grade(terrain("limestone"), sat=0.6, val=0.56, warm=(12, 8, 2))
    tiles["shallow_water"] = grade(terrain("shallow"), sat=0.85, val=1.0)
    deep = grade(terrain("deep"), sat=0.9, val=1.0)
    tiles["deep_water"] = deep
    tiles["deep_water_1"] = ripples(deep.copy(), rng, 3)

    town = grade(terrain("town_wall"), sat=0.7, val=1.08)
    tiles["town_wall_0"] = town
    tiles["town_wall_1"] = moss(cracks(town.copy(), rng, 1), rng, 2)
    brick = grade(terrain("brick_gray"), sat=0.6, val=0.72)
    # Casa: o tijolo marrom do PixelLab saiu liso; recolorimos a muralha
    # (tijolos no tamanho certo) para tijolo de barro escuro.
    house = recolor(town, (44, 24, 18), (128, 74, 52))
    tiles["house_wall_0"] = house
    tiles["house_wall_1"] = cracks(house.copy(), rng, 2, (3, 5))
    stone = grade(terrain("stone_wall"), sat=0.8, val=1.1)
    tiles["stone_wall_0"] = stone
    tiles["stone_wall_1"] = moss(stone.copy(), rng, 2)
    tiles["brick_gray_0"] = brick
    tiles["brick_gray_1"] = skull_wall(brick)

    cave_floor = grade(terrain("dirt"), sat=0.55, val=0.7)
    tiles["dungeon_floor_0"] = cave_floor
    tiles["dungeon_floor_1"] = pebbles(cave_floor.copy(), rng, 3)
    crypt_floor = grade(terrain("crypt_floor"), sat=0.6, val=1.3, warm=(10, 8, 4))
    tiles["crypt_floor_0"] = crypt_floor
    tiles["crypt_floor_1"] = cracks(moss(crypt_floor.copy(), rng, 1), rng, 2)
    # Rocha da caverna: o tile gerado é quase preto; clareado para ler a textura.
    cave = grade(terrain("cave_rock"), sat=0.25, val=1.5, warm=(10, 7, 4))
    tiles["dungeon_wall_0"] = cave
    tiles["dungeon_wall_1"] = pebbles(cave.copy(), rng, 3, light_f=0.9)
    crypt = grade(terrain("crypt_wall"), sat=0.85, val=0.9)
    tiles["crypt_wall_0"] = crypt
    # Portas: sobre a muralha (tile opaco — door_open é pintado no chão nos
    # portões da cidade e por cima do piso nas casas).
    tiles["door_closed"] = paste_center(town, grade(obj("door_closed"), sat=0.85))
    tiles["door_open"] = paste_center(town, grade(obj("arch"), sat=0.85))

    for name in ("tree_0", "tree_1", "bush_0", "bush_1", "fountain", "statue",
                 "crate", "stump", "torch", "chest", "dead_tree"):
        img = grade(obj(name), sat=0.9)
        tiles[name] = with_shadow(img) if name in SHADOW else img
    return tiles


# Mesma ordem/coords de TILES em tools/build_town_tiles.gd.
LAYOUT = [
    ["grass_0", "grass_1", "grass_2", "grass_flowers_red", "grass_flowers_yellow",
     "grass_flowers_blue", "dirt_0", "dirt_1"],
    ["paving_0", "paving_1", "wood_0", "wood_1", "limestone", "shallow_water",
     "deep_water", "deep_water_1"],
    ["town_wall_0", "town_wall_1", "house_wall_0", "house_wall_1", "stone_wall_0",
     "stone_wall_1", "brick_gray_0", "brick_gray_1"],
    ["dungeon_floor_0", "dungeon_floor_1", "crypt_floor_0", "crypt_floor_1",
     "dungeon_wall_0", "dungeon_wall_1", "crypt_wall_0", "door_closed"],
    ["tree_0", "tree_1", "bush_0", "bush_1", "fountain", "statue", "crate", "door_open"],
    ["stump", "torch", "chest", "dead_tree"],
]


def main() -> None:
    tiles = build()
    atlas = Image.new("RGBA", (COLS * T, ROWS * T), (0, 0, 0, 0))
    for r, row in enumerate(LAYOUT):
        for c, name in enumerate(row):
            img = tiles[name]
            assert img.size == (T, T), (name, img.size)
            atlas.alpha_composite(img, (c * T, r * T))
    atlas.save(OUT)
    print(f"OK: {OUT} ({sum(len(r) for r in LAYOUT)} tiles)")


if __name__ == "__main__":
    main()
