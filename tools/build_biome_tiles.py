"""Monta `assets/tiles/biome_tiles.png` (atlas 8x9 de tiles 32x32, source id 1
do TileSet) a partir da arte PixelLab guardada em `assets/tiles/src_biomes/`
(rodada v7, parte 2 — tiles dos biomas do overworld).

Uso (na raiz do repo):
    pip install pillow
    python tools/build_biome_tiles.py
    godot --headless --path . --import

Determinístico (semente fixa) e offline: as fontes já estão no repositório.
O layout (nome -> [coluna, linha, colisão]) vem de
`assets/tiles/biome_tiles.json` (contrato fixo da v7); este script só lê o
JSON e confere que todo nome dele foi produzido.

Fontes em `assets/tiles/src_biomes/` (geradas com PixelLab na conta do dono
do projeto, 2026-12-22) — mesmo método de `tools/build_tiles_v6.py`:

- `ts_<nome>.png` + `ts_<nome>.json`: tilesets Wang `create_topdown_tileset`
  modo standard, 32 px, sem transição (1 geração cada). Só usamos os tiles
  "cheios" (os 4 cantos do mesmo terreno), que repetem sem emenda. O
  PixelLab às vezes troca lower/upper: TERRAINS diz qual lado usar
  (conferido a olho).
- `objects/a_NN.png`: 64 candidatos 32x32 de UMA chamada
  `create_1_direction_object` (vista top-down, 10 gerações), objeto
  `ecdae9e0-a892-41b5-b7d8-84897f0c3ec2`. OBJECTS diz qual candidato vira
  qual tile.

Variações `_1`/`_2`, crista de duna, flores, neve, trilha na neve, piso de
obsidiana e cercas são feitas aqui por código. Detalhes vão sempre no MEIO
do tile (margem M), sem tocar nas bordas, para tudo continuar emendando.
"""
from __future__ import annotations

import json
import os
import random

from PIL import Image, ImageDraw

T = 32
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "tiles", "src_biomes")
LAYOUT_JSON = os.path.join(ROOT, "assets", "tiles", "biome_tiles.json")
OUT = os.path.join(ROOT, "assets", "tiles", "biome_tiles.png")

# terreno -> (tileset, lado), conferido a olho (ver nota sobre troca acima).
TERRAINS = {
    "plains_grass": ("dirt_meadow", "upper"),
    "road_dirt": ("dirt_meadow", "lower"),
    "sea_deep": ("sea", "lower"),
    "sea_shallow": ("sea", "upper"),
    "beach_sand": ("beach_dock", "lower"),
    "dock_wood": ("beach_dock", "upper"),
    "desert_sand": ("desert_cracked", "lower"),
    "cracked_earth": ("desert_cracked", "upper"),
    "oasis_water": ("oasis_sandstone", "lower"),
    "sandstone_floor": ("oasis_sandstone", "upper"),
    # Pedido: lower = arenito, upper = adobe. Veio trocado.
    "adobe_wall": ("sandstone_adobe", "lower"),
    "sandstone_wall": ("sandstone_adobe", "upper"),
    # Neve lisa demais: a textura da neve vem do gelo (recolorida).
    "ice": ("snow_ice", "upper"),
    "frozen_water": ("frozen_snowpath", "lower"),
    "snow_stone_wall": ("snowstone_timber", "lower"),
    "timber_wall": ("snowstone_timber", "upper"),
    "ruin_wall": ("ruin_mountain", "lower"),
    "mountain_wall": ("ruin_mountain", "upper"),
    "scorched_earth": ("scorched_ash", "lower"),
    "ash": ("scorched_ash", "upper"),
    "obsidian_wall": ("obsidian", "upper"),
    "lava": ("lava_basalt", "lower"),
    "basalt": ("lava_basalt", "upper"),
    "forest_floor": ("forest_cobble", "lower"),
    # Pedido: lower = ardósia, upper = barro. Veio trocado.
    "roof_clay": ("roofs", "lower"),
    "roof_slate": ("roofs", "upper"),
}

# tile -> índice do candidato em src_biomes/objects/a_NN.png
OBJECTS = {
    "desert_rock": 0, "cactus_0": 3, "cactus_1": 6, "palm_tree": 7,
    "desert_skull": 10, "snow_rock": 13, "ice_crystal": 16,
    "pine_snow_0": 19, "pine_snow_1": 22, "crystal_glow": 24,
    "meteor_rock": 26, "tall_tree_0": 29, "tall_tree_1": 31,
    "tribal_tent": 36, "tribal_totem": 37, "campfire": 41, "well": 44,
    "market_stall": 46, "signpost": 50, "barrel": 53,
}
# Brilho próprio (não escurecer tanto): fogo, cristais, lava das pedras.
GLOW = {"crystal_glow", "meteor_rock", "campfire", "ice_crystal"}
NO_SHADOW = {"desert_skull"}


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
    return Image.open(os.path.join(SRC, "objects", f"a_{OBJECTS[name]:02d}.png")).convert("RGBA")


# ---------------------------------------------------------------- cor

def lum(c) -> float:
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def ramp(img: Image.Image) -> list:
    cols = {img.getpixel((x, y)) for y in range(img.height) for x in range(img.width)
            if img.getpixel((x, y))[3] == 255}
    return sorted(cols, key=lum)


def pick(rmp, f: float):
    return rmp[min(len(rmp) - 1, max(0, int(f * (len(rmp) - 1))))]


def grade(img: Image.Image, sat: float = 1.0, val: float = 1.0, warm=(0, 0, 0)) -> Image.Image:
    """Ajuste de saturação/valor (+ desvio de cor) para o tom sombrio."""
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


def recolor(img: Image.Image, dark, light, gamma: float = 1.0) -> Image.Image:
    """Remapeia pela luminância para um gradiente dark->light (troca de material)."""
    out = img.copy()
    px = out.load()
    vals = [lum(px[x, y]) for y in range(T) for x in range(T)]
    lo, hi = min(vals), max(vals)
    for y in range(T):
        for x in range(T):
            r, g, b, a = px[x, y]
            f = ((lum((r, g, b)) - lo) / max(1.0, hi - lo)) ** gamma
            px[x, y] = tuple(int(d + (l - d) * f) for d, l in zip(dark, light)) + (a,)
    return out


def posterize(img: Image.Image, levels: int) -> Image.Image:
    """Reduz a textura recolorida a poucos tons (visual de pixel art)."""
    out = img.copy()
    q = out.convert("RGB").quantize(colors=levels, method=Image.Quantize.MEDIANCUT,
                                    dither=Image.Dither.NONE).convert("RGBA")
    return q


# ---------------------------------------------------------------- detalhes
# Sempre longe da borda (margem M) para não quebrar a emenda entre tiles.

M = 3


def _spot(rng: random.Random, w: int = 1, h: int = 1) -> tuple[int, int]:
    return rng.randint(M, T - M - w), rng.randint(M, T - M - h)


def tufts(img, rng, n):
    r = ramp(img)
    dark, light = pick(r, 0.1), pick(r, 0.95)
    px = img.load()
    for _ in range(n):
        x, y = _spot(rng, 3, 3)
        for dx in range(3):
            px[x + dx, y + 2] = dark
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


def cracks(img, rng, n, length=(5, 9), color=None):
    dark = color or pick(ramp(img), 0.0)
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
            px[cx + rng.randint(0, 3), cy + rng.randint(0, 2)] = rng.choice(colors) + (255,)
    return img


def speckle(img, rng, n, colors):
    px = img.load()
    for _ in range(n):
        x, y = _spot(rng)
        px[x, y] = rng.choice(colors) + (255,)
    return img


def ripples(img, rng, n, light=None, mid=None):
    r = ramp(img)
    light = light or pick(r, 1.0)
    mid = mid or pick(r, 0.8)
    px = img.load()
    for _ in range(n):
        x, y = _spot(rng, 6, 1)
        for i in range(rng.randint(3, 6)):
            px[x + i, y] = light if 0 < i < 3 else mid
    return img


def flowers(img, rng, n):
    """Florzinhas silvestres (miolo amarelo, pétalas claras/vermelhas)."""
    px = img.load()
    petals = [(214, 206, 170), (176, 70, 62), (196, 168, 84), (150, 130, 176)]
    stem = pick(ramp(img), 0.1)
    for _ in range(n):
        x, y = _spot(rng, 3, 4)
        p = rng.choice(petals) + (255,)
        px[x + 1, y + 3] = stem
        px[x + 1, y] = p
        px[x, y + 1] = p
        px[x + 2, y + 1] = p
        px[x + 1, y + 2] = p
        px[x + 1, y + 1] = (232, 200, 90, 255)
    return img


def dune(img: Image.Image) -> Image.Image:
    """Crista de duna: encosta iluminada acima de uma crista curva clara e
    sombra embaixo, tudo dentro da margem (some suavemente nas pontas)."""
    out = img.copy()
    src = img.load()
    px = out.load()
    light = pick(ramp(img), 1.0)

    def shade(x, y, k):
        r, g, b, a = src[x, y]
        px[x, y] = tuple(max(0, min(255, int(c * k))) for c in (r, g, b)) + (a,)

    for x in range(M, T - M):
        u = (x - 15.5) / 12.5                      # -1..1
        fade = max(0.0, 1.0 - u * u)               # 0 nas pontas
        y0 = 18 - int(8 * fade)                    # crista em arco
        h = max(1, int(6 * fade))
        for dy in range(1, h + 1):                 # encosta clara
            if y0 - dy >= M:
                shade(x, y0 - dy, 1.0 + 0.12 * fade)
        if fade > 0.15:
            px[x, y0] = light
        for dy in range(1, h + 2):                 # sombra
            if y0 + dy < T - M:
                shade(x, y0 + dy, 1.0 - 0.32 * fade * (1 - dy / (h + 3)))
    return out


def half_scale(img: Image.Image) -> Image.Image:
    """Textura com detalhes na metade do tamanho (2x2 cópias reduzidas e
    requantizadas na paleta original). O tile cheio é periódico: sem emenda."""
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


def snow_caps(img: Image.Image, rng) -> Image.Image:
    """Neve acumulada no topo dos blocos: pixels claros onde a luminância
    sobe bruscamente de cima para baixo (borda superior de cada pedra)."""
    out = img.copy()
    src = img.load()
    px = out.load()
    for y in range(1, T):
        for x in range(T):
            if lum(src[x, y]) - lum(src[x, y - 1]) > 28 and rng.random() < 0.85:
                px[x, y] = (226, 232, 240, 255)
                if y + 1 < T and rng.random() < 0.5:
                    px[x, y + 1] = (196, 204, 216, 255)
    return out


def trim(img: Image.Image) -> Image.Image:
    return img.crop(img.getbbox())


def with_shadow(img: Image.Image) -> Image.Image:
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


# ---------------------------------------------------------------- cercas
# Cercas por código: trilhos que vão de borda a borda (emendam lado a lado).
WOOD = [(40, 26, 18), (74, 50, 32), (104, 72, 46), (128, 94, 62)]


def fence_h() -> Image.Image:
    img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)
    # sombra no chão
    d.rectangle((0, 25, T - 1, 26), fill=(8, 10, 6, 80))
    for ry in (13, 19):  # dois trilhos
        for x in range(T):
            px[x, ry] = WOOD[3] + (255,)
            px[x, ry + 1] = WOOD[2] + (255,)
            px[x, ry + 2] = WOOD[0] + (255,)
    for cx in (6, 22):  # postes
        d.rectangle((cx, 9, cx + 3, 25), fill=WOOD[1] + (255,))
        d.line((cx, 9, cx, 25), fill=WOOD[2] + (255,))
        d.line((cx + 3, 9, cx + 3, 25), fill=WOOD[0] + (255,))
        d.line((cx, 9, cx + 3, 9), fill=WOOD[3] + (255,))
        d.line((cx, 25, cx + 3, 25), fill=WOOD[0] + (255,))
    return img


def fence_v() -> Image.Image:
    img = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)
    d.rectangle((19, 0, 20, T - 1), fill=(8, 10, 6, 70))
    for x0 in (13, 16):  # dois trilhos vistos de cima
        for y in range(T):
            px[x0, y] = WOOD[3] + (255,)
            px[x0 + 1, y] = WOOD[2] + (255,)
    for y in range(T):
        px[18, y] = WOOD[0] + (255,)
    for cy in (4, 20):  # postes (topo do poste, quadrado)
        d.rectangle((12, cy, 19, cy + 6), fill=WOOD[1] + (255,))
        d.line((12, cy, 19, cy), fill=WOOD[3] + (255,))
        d.line((12, cy, 12, cy + 6), fill=WOOD[2] + (255,))
        d.line((19, cy, 19, cy + 6), fill=WOOD[0] + (255,))
        d.line((12, cy + 6, 19, cy + 6), fill=WOOD[0] + (255,))
        d.rectangle((20, cy + 2, 21, cy + 7), fill=(8, 10, 6, 80))
    return img


# ---------------------------------------------------------------- tiles

def build() -> dict[str, Image.Image]:
    rng = random.Random(20261222)
    t: dict[str, Image.Image] = {}

    # Planícies / estradas
    grass = grade(terrain("plains_grass"), sat=0.72, val=0.82, warm=(-2, 0, -2))
    t["plains_grass_0"] = grass
    t["plains_grass_1"] = tufts(grass.copy(), rng, 4)
    t["plains_grass_2"] = pebbles(tufts(grass.copy(), rng, 2), rng, 1)
    t["plains_flowers"] = flowers(grass.copy(), rng, 6)
    # Calçamento: os tilesets de "cobblestone" saíram em fileiras de tijolo
    # (pareciam muro). Usamos as pedras arredondadas do muro em ruínas,
    # recoloridas para cinza com juntas escuras e reduzidas à metade.
    cob = half_scale(posterize(recolor(terrain("ruin_wall"), (34, 32, 30), (150, 144, 136),
                                       gamma=0.8), 7))
    t["road_cobble_0"] = cob
    t["road_cobble_1"] = moss(cracks(cob.copy(), rng, 2), rng, 1)
    dirt = grade(terrain("road_dirt"), sat=0.8, val=0.92)
    t["road_dirt_0"] = dirt
    t["road_dirt_1"] = pebbles(dirt.copy(), rng, 3)

    # Costa
    beach = grade(terrain("beach_sand"), sat=0.75, val=0.82, warm=(0, -2, -6))
    t["sand_0"] = beach
    t["sand_1"] = pebbles(beach.copy(), rng, 2)
    wet = grade(terrain("beach_sand"), sat=0.85, val=0.7, warm=(-4, -4, -6))
    t["beach_sand"] = speckle(wet, rng, 6, [(206, 196, 180), (150, 140, 128)])
    t["sea_shallow"] = grade(terrain("sea_shallow"), sat=0.62, val=0.78)
    deep = grade(terrain("sea_deep"), sat=0.85, val=0.92)
    t["sea_deep_0"] = deep
    t["sea_deep_1"] = ripples(deep.copy(), rng, 3)
    dock = grade(terrain("dock_wood"), sat=0.85, val=1.05, warm=(4, 2, 0))
    t["dock_wood_0"] = dock
    t["dock_wood_1"] = cracks(dock.copy(), rng, 2, (3, 5))

    # Deserto
    sand = grade(terrain("desert_sand"), sat=0.62, val=0.8, warm=(0, -2, -4))
    t["desert_sand_0"] = sand
    t["desert_sand_1"] = pebbles(sand.copy(), rng, 2)
    t["desert_sand_2"] = ripples(sand.copy(), rng, 3)
    t["dune_ridge"] = dune(sand)
    t["cracked_earth"] = grade(terrain("cracked_earth"), sat=0.7, val=0.85)
    t["oasis_water"] = ripples(grade(terrain("oasis_water"), sat=0.5, val=0.62, warm=(-4, 0, 4)), rng, 2)
    t["sandstone_floor"] = grade(terrain("sandstone_floor"), sat=0.6, val=0.86)
    # Parede bem mais escura e quente que o piso de arenito (leitura de bloqueio).
    sst = grade(terrain("sandstone_wall"), sat=0.75, val=0.6, warm=(4, 0, -4))
    t["sandstone_wall_0"] = sst
    t["sandstone_wall_1"] = cracks(sst.copy(), rng, 2, (4, 7))
    ado = grade(terrain("adobe_wall"), sat=0.6, val=0.78)
    t["adobe_wall_0"] = ado
    t["adobe_wall_1"] = cracks(ado.copy(), rng, 2, (4, 7))

    # Neve: textura do gelo recolorida para neve acinzentada (não estoura).
    snow = posterize(recolor(terrain("ice"), (150, 160, 178), (226, 230, 238), gamma=0.8), 6)
    t["snow_0"] = snow
    t["snow_1"] = speckle(snow.copy(), rng, 8, [(244, 246, 250), (170, 180, 198)])
    t["snow_2"] = pebbles(snow.copy(), rng, 2, light_f=1.0, dark_f=0.0)
    t["ice_0"] = grade(terrain("ice"), sat=0.65, val=0.85)
    t["frozen_water"] = cracks(grade(terrain("frozen_water"), sat=0.7, val=0.85), rng, 2, (6, 10),
                               color=(150, 180, 206, 255))
    # Trilha na neve: textura de cinza recolorida para lama de neve pisada.
    t["snow_path"] = posterize(recolor(terrain("ash"), (92, 88, 86), (166, 164, 166)), 6)
    stw = snow_caps(grade(terrain("snow_stone_wall"), sat=0.6, val=0.85, warm=(0, 2, 8)), rng)
    t["snow_stone_wall_0"] = stw
    t["snow_stone_wall_1"] = cracks(stw.copy(), rng, 1, (4, 6))
    tim = grade(terrain("timber_wall"), sat=0.9, val=1.05, warm=(6, 2, 0))
    t["timber_wall_0"] = tim
    t["timber_wall_1"] = cracks(tim.copy(), rng, 2, (3, 5))
    ruin = grade(terrain("ruin_wall"), sat=0.65, val=0.8)
    t["ruin_wall_0"] = ruin
    t["ruin_wall_1"] = moss(cracks(ruin.copy(), rng, 2), rng, 1)
    t["mountain_wall"] = grade(terrain("mountain_wall"), sat=0.8, val=0.85, warm=(2, 1, 0))

    # Cataclismo
    sc = grade(terrain("scorched_earth"), sat=0.9, val=1.15)
    t["scorched_earth_0"] = sc
    t["scorched_earth_1"] = cracks(sc.copy(), rng, 2, (4, 7))
    # Cinza clara e quente, para não confundir com a rocha da montanha.
    t["ash_0"] = grade(terrain("ash"), sat=0.55, val=1.0, warm=(8, 4, 0))
    # Piso de obsidiana: o tile gerado saiu liso; usamos o basalto recolorido
    # para negro-arroxeado com reflexos.
    obs = posterize(recolor(terrain("basalt"), (14, 10, 22), (78, 58, 96), gamma=0.9), 6)
    t["obsidian_0"] = speckle(obs, rng, 5, [(150, 120, 180)])
    t["obsidian_wall"] = grade(terrain("obsidian_wall"), sat=1.0, val=1.25)
    t["lava"] = grade(terrain("lava"), sat=0.85, val=0.92)

    # Floresta
    ff = grade(terrain("forest_floor"), sat=0.8, val=0.85)
    t["forest_floor_0"] = ff
    t["forest_floor_1"] = moss(ff.copy(), rng, 2)

    # Cidade
    t["fence_h"] = fence_h()
    t["fence_v"] = fence_v()
    t["house_roof_0"] = grade(terrain("roof_clay"), sat=0.7, val=0.8)
    t["house_roof_1"] = grade(terrain("roof_slate"), sat=0.8, val=0.95)

    for name in OBJECTS:
        img = obj(name)
        img = grade(img, sat=0.92, val=0.98) if name in GLOW else grade(img, sat=0.82, val=0.9)
        t[name] = img if name in NO_SHADOW else with_shadow(img)
    return t


def main() -> None:
    layout = json.load(open(LAYOUT_JSON, encoding="utf-8"))
    assert layout["tile_size"] == T
    cols, rows = layout["columns"], layout["rows"]
    tiles = build()
    missing = set(layout["tiles"]) - set(tiles)
    extra = set(tiles) - set(layout["tiles"])
    assert not missing, f"faltam tiles: {sorted(missing)}"
    assert not extra, f"tiles fora do layout: {sorted(extra)}"
    atlas = Image.new("RGBA", (cols * T, rows * T), (0, 0, 0, 0))
    for name, (c, r, _col) in layout["tiles"].items():
        img = tiles[name]
        assert img.size == (T, T), (name, img.size)
        atlas.alpha_composite(img, (c * T, r * T))
    atlas.save(OUT)
    print(f"OK: {OUT} ({len(layout['tiles'])} tiles)")


if __name__ == "__main__":
    main()
