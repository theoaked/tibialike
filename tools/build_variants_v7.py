"""Variantes de mobs por bioma (rodada v7, parte 3 — Agente V). 0 gerações PixelLab.

    python tools/build_variants_v7.py                 # todas: sheets + ícones + dados
    python tools/build_variants_v7.py snow_wolf jackal  # só algumas
    python tools/build_variants_v7.py --no-data       # só imagens (não mexe nos .json de dados)
    python tools/build_variants_v7.py --preview=<pasta>  # + prévias ampliadas base × variante

Reprodutível: a entrada é sempre a sheet BASE lida do git
(`git show <SRC_REV>:assets/chars/pl_mob_<base>.png/.json`, já com as
correções da v6) e o ícone base (`assets/sprites/items/<mat>.png`) do mesmo
commit. A saída sobrescreve `assets/chars/pl_mob_<variante>.png/.json` e
`assets/sprites/items/<material>.png`. Rodar de novo dá o mesmo resultado.
Requer Pillow e git.

Como recolore: cada cor única da sheet é classificada por faixas HSV
(matiz, saturação, luminância) em "grupos" (pele, pelagem, osso, armadura…);
a cor do grupo é trocada por uma RAMPA de destino indexada pela luminância
da cor original (interpolação linear entre paradas). Assim o sombreamento
(claro/escuro) e o contorno (cores quase pretas não entram em nenhum grupo)
ficam iguais; só o matiz/tom muda, igual em todos os quadros. Brilho
("emissão") = rampas que sobem para laranja/amarelo/ciano saturados nas
partes escolhidas (brasas nas sombras dos ossos, olhos, asas). Ajustes de
forma: nenhum que mexa na silhueta; o Slime de Gelo fica translúcido
(alfa 205 no miolo, contorno opaco) e os olhos do esqueleto são achados
por vizinhança (pixel preto no terço de cima, cercado de osso).

Dados (`--no-data` desliga): acrescenta/atualiza só as chaves das
variantes em data/mobs.json, data/appearance.json (mobs.<id>, native) e
data/items.json (materiais novos), sem reformatar o resto do arquivo.
Stats: os do mob base escalados pela fórmula de level do enemy.gd até o
`level` da variante (meio da faixa do bioma) × modificadores pequenos.
"""
from __future__ import annotations

import colorsys
import io
import json
import math
import os
import re
import subprocess
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHARS = os.path.join(ROOT, "assets", "chars")
ITEMS_DIR = os.path.join(ROOT, "assets", "sprites", "items")
SRC_REV = "0564d68"  # main no início da parte 3 da v7 (sheets base com as correções da v6)
TRANSPARENT = (0, 0, 0, 0)

# Meio da faixa de level de cada bioma (roadmap_v7, tabela da parte 2).
BIOME_LEVEL = {"forest": 10, "plains": 22, "desert": 37, "snow": 55, "cataclysm": 85}

# ---------------------------------------------------------------------------
# E/S
# ---------------------------------------------------------------------------


def git_bytes(rel: str) -> bytes:
    return subprocess.run(["git", "show", f"{SRC_REV}:{rel}"], cwd=ROOT, check=True,
                          capture_output=True).stdout


def git_json(rel: str) -> dict:
    return json.loads(git_bytes(rel).decode("utf-8"))


def load_sheet(base: str) -> tuple[Image.Image, dict]:
    img = Image.open(io.BytesIO(git_bytes(f"assets/chars/pl_mob_{base}.png"))).convert("RGBA")
    return img, git_json(f"assets/chars/pl_mob_{base}.json")


def load_icon(item_id: str) -> Image.Image:
    return Image.open(io.BytesIO(git_bytes(f"assets/sprites/items/{item_id}.png"))).convert("RGBA")


# ---------------------------------------------------------------------------
# Cor
# ---------------------------------------------------------------------------


def hexrgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def luma(rgb) -> float:
    return (0.299 * rgb[0] + 0.587 * rgb[1] + 0.114 * rgb[2]) / 255.0


def hsl(rgb) -> tuple[float, float, float]:
    """(matiz em graus, saturação HSV, luminância)."""
    h, s, _v = colorsys.rgb_to_hsv(*(c / 255.0 for c in rgb))
    return h * 360.0, s, luma(rgb)


def ramp_at(stops: list, L: float) -> tuple[int, int, int]:
    """stops = [(L_src, '#rrggbb'), ...] crescente; fora das pontas = ponta."""
    pts = [(a, hexrgb(c)) for a, c in stops]
    if L <= pts[0][0]:
        return pts[0][1]
    for (a, ca), (b, cb) in zip(pts, pts[1:]):
        if L <= b:
            t = (L - a) / max(b - a, 1e-6)
            return tuple(int(round(ca[i] + (cb[i] - ca[i]) * t)) for i in range(3))
    return pts[-1][1]


def hue_in(h: float, lo: float, hi: float) -> bool:
    return lo <= h <= hi if lo <= hi else (h >= lo or h <= hi)


class Group:
    """Faixa de cores: hue (graus, pode dar a volta), sat e lum [min, max]."""

    def __init__(self, name, ramp, hue=(0, 360), sat=(0.0, 1.0), lum=(0.06, 1.0), alpha=None):
        self.name, self.ramp, self.hue, self.sat, self.lum, self.alpha = name, ramp, hue, sat, lum, alpha

    def match(self, rgb) -> bool:
        h, s, L = hsl(rgb)
        return (hue_in(h, *self.hue) and self.sat[0] <= s <= self.sat[1]
                and self.lum[0] <= L <= self.lum[1])


def classify(rgb, groups: list[Group]):
    for g in groups:
        if g.match(rgb):
            return g
    return None


def recolor_image(img: Image.Image, groups: list[Group]) -> tuple[Image.Image, dict]:
    """Troca as cores por grupo; devolve a imagem e {grupo: pixels}."""
    out = img.copy()
    px = out.load()
    memo: dict = {}
    count: dict = {}
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if p[3] == 0:
                continue
            key = p[:3]
            if key not in memo:
                g = classify(key, groups)
                memo[key] = (g, ramp_at(g.ramp, luma(key)) if g else None)
            g, new = memo[key]
            if g is not None:
                px[x, y] = (*new, p[3])
                count[g.name] = count.get(g.name, 0) + 1
    return out, count


# ---------------------------------------------------------------------------
# Quadros
# ---------------------------------------------------------------------------


def anims_of(manifest: dict) -> dict:
    return manifest["layers"][0]["anims"]


def frames(manifest: dict):
    """(anim, linha, coluna, caixa) de cada quadro da sheet."""
    for anim, spec in anims_of(manifest).items():
        x, y, fs, cols, rows = spec
        for r in range(rows):
            for c in range(cols):
                yield anim, r, c, (x + c * fs, y + r * fs, x + (c + 1) * fs, y + (r + 1) * fs)


def opaque(px, w, h, x, y) -> bool:
    return 0 <= x < w and 0 <= y < h and px[x, y][3] > 0


def edge_mask(fr: Image.Image) -> set:
    """Pixels opacos com vizinho (4) transparente = contorno da silhueta."""
    w, h = fr.size
    px = fr.load()
    out = set()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if not opaque(px, w, h, x + dx, y + dy):
                    out.add((x, y))
                    break
    return out


def find_eyes(src: Image.Image, manifest: dict, is_bone) -> list[tuple[int, int]]:
    """Olhos do esqueleto: pixel bem escuro no terço de cima da arte do quadro,
    fora do contorno, com >= 3 dos 4 vizinhos de osso e ao menos 1 vizinho
    escuro (as órbitas têm 2+ px) — coordenadas na sheet."""
    out = []
    px_all = src.load()
    for _anim, _r, _c, box in frames(manifest):
        fr = src.crop(box)
        bb = fr.getbbox()
        if bb is None:
            continue
        top_limit = bb[1] + (bb[3] - bb[1]) * 0.30
        w, h = fr.size
        px = fr.load()
        for y in range(bb[1], int(top_limit) + 1):
            for x in range(bb[0], bb[2]):
                p = px[x, y]
                if p[3] == 0 or luma(p[:3]) > 0.06:
                    continue
                nb = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
                if any(not opaque(px, w, h, a, b) for a, b in nb):
                    continue
                bones = sum(1 for a, b in nb if is_bone(px[a, b][:3]))
                darks = sum(1 for a, b in nb if luma(px[a, b][:3]) <= 0.06)
                diag = [(x + 1, y + 1), (x - 1, y - 1), (x + 1, y - 1), (x - 1, y + 1)]
                if any(not opaque(px, w, h, a, b) for a, b in diag):
                    continue
                if bones >= 2 and darks >= 1 and bones + darks == 4:
                    out.append((box[0] + x, box[1] + y))
    _ = px_all
    return out


def translucent_interior(img: Image.Image, manifest: dict, alpha: int) -> Image.Image:
    out = img.copy()
    px = out.load()
    for _anim, _r, _c, box in frames(manifest):
        fr = img.crop(box)
        if fr.getbbox() is None:
            continue
        edges = edge_mask(fr)
        fpx = fr.load()
        for y in range(fr.height):
            for x in range(fr.width):
                p = fpx[x, y]
                if p[3] == 0 or (x, y) in edges or luma(p[:3]) < 0.06:
                    continue
                q = px[box[0] + x, box[1] + y]
                px[box[0] + x, box[1] + y] = (q[0], q[1], q[2], alpha)
    return out


# ---------------------------------------------------------------------------
# Rampas reaproveitadas
# ---------------------------------------------------------------------------

EMBER = [(0.0, "#5a0e02"), (0.25, "#a82a06"), (0.40, "#e8540e"), (0.52, "#ff8a1c"), (0.7, "#ffc04a")]
ICY_EYE = [(0.0, "#6ff6ff"), (1.0, "#d8ffff")]
EMBER_EYE = [(0.0, "#ffb02a"), (1.0, "#ffe07a")]

# Lobo: pelagem = cinzas (s < 0,22) de L 0,08 a 0,75; olhos amarelos; boca vermelha.
WOLF_FUR = dict(hue=(0, 360), sat=(0.0, 0.22), lum=(0.08, 0.75))
WOLF_EYE = dict(hue=(36, 56), sat=(0.45, 1.0), lum=(0.2, 0.9))
WOLF_MOUTH = dict(hue=(340, 12), sat=(0.3, 1.0), lum=(0.15, 0.9))

# Esqueleto: osso marfim h 38–46; trapos arroxeados h 260–330; metal/cinzas.
SKEL_BONE = dict(hue=(36, 48), sat=(0.10, 0.22), lum=(0.40, 1.0))
SKEL_RAGS = dict(hue=(255, 335), sat=(0.15, 0.6), lum=(0.06, 0.4))
SKEL_GRAY = dict(hue=(0, 360), sat=(0.0, 0.12), lum=(0.15, 0.7))


def _is_skel_bone(rgb) -> bool:
    return Group("b", [], **SKEL_BONE).match(rgb)


# ---------------------------------------------------------------------------
# Variantes
# ---------------------------------------------------------------------------
# groups: ordem importa (primeiro que casa). eyes: rampa p/ olhos achados.
# mods: hp/dmg/xp/speed multiplicadores e defense somada. mat: material novo.

VARIANTS: dict[str, dict] = {
    # ---------------- lobos
    "snow_wolf": {
        "base": "wolf", "biome": "snow", "name": "Lobo da Neve",
        "groups": [
            Group("pelo", [(0.08, "#34405a"), (0.14, "#52617e"), (0.19, "#7889a6"), (0.30, "#a9b8cf"),
                           (0.40, "#c8d4e4"), (0.51, "#dfe7f2"), (0.75, "#f7faff")], **WOLF_FUR),
            Group("olho", [(0.2, "#3fb8e0"), (0.7, "#a8f2ff")], **WOLF_EYE),
        ],
        "mods": {"hp": 1.1, "dmg": 0.88}, "color": [0.85, 0.9, 0.96, 1.0],  # QA v7p3: dano -12%
        "mat": {"id": "snow_wolf_pelt", "base": "wolf_pelt", "name": "Pele de Lobo da Neve",
                "description": "Pelagem branca e espessa dos lobos do norte. Os peleiros das cidades geladas pagam caro por ela.",
                "ramp": [(0.06, "#2a3346"), (0.3, "#8a9ab4"), (0.55, "#d6e0ee"), (0.8, "#ffffff")]},
    },
    "jackal": {
        "base": "wolf", "biome": "desert", "name": "Chacal",
        "groups": [
            Group("pelo", [(0.08, "#2e1d10"), (0.14, "#4f3219"), (0.19, "#6f4824"), (0.30, "#9a6a36"),
                           (0.40, "#bd8a4c"), (0.51, "#d4a668"), (0.75, "#efd6a4")], **WOLF_FUR),
        ],
        "mods": {"hp": 0.85, "dmg": 0.9, "speed": 1.12}, "color": [0.75, 0.55, 0.3, 1.0],
        "mat": {"id": "jackal_pelt", "base": "wolf_pelt", "name": "Pele de Chacal",
                "description": "Couro curto cor de areia. Os nômades fazem odres e capuzes com ele.",
                "ramp": [(0.06, "#2e1d10"), (0.3, "#9a6a36"), (0.55, "#d4a668"), (0.8, "#f4e0b4")]},
    },
    "plains_wolf": {
        "base": "wolf", "biome": "plains", "name": "Lobo Pardo",
        "groups": [
            Group("pelo", [(0.08, "#29231d"), (0.14, "#3d342b"), (0.19, "#51463a"), (0.30, "#6f604e"),
                           (0.40, "#8b7a63"), (0.51, "#a6957c"), (0.75, "#cdc1ab")], **WOLF_FUR),
        ],
        "mods": {}, "color": [0.55, 0.48, 0.38, 1.0],
        "mat": {"id": "plains_wolf_pelt", "base": "wolf_pelt", "name": "Pele de Lobo Pardo",
                "description": "Pele parda dos lobos das planícies. Mais macia que a dos lobos da floresta.",
                "ramp": [(0.06, "#29231d"), (0.3, "#6f604e"), (0.55, "#a6957c"), (0.8, "#ddd2bd")]},
    },
    "hellhound": {
        "base": "wolf", "biome": "cataclysm", "name": "Cão Infernal",
        "groups": [
            # sombras mais fundas da pelagem viram brasa; o resto, carvão.
            Group("brasa", [(0.08, "#7a1604"), (0.12, "#c2380a")], hue=(0, 360), sat=(0.0, 0.22), lum=(0.08, 0.12)),
            Group("pelo", [(0.12, "#2a1c1a"), (0.19, "#3a2724"), (0.30, "#4e3430"), (0.40, "#62423a"),
                           (0.51, "#785048"), (0.75, "#9a6e62")], **WOLF_FUR),
            Group("olho", EMBER_EYE, **WOLF_EYE),
            Group("boca", [(0.15, "#c83a08"), (0.5, "#ffb03a")], **WOLF_MOUTH),
        ],
        "mods": {}, "color": [0.3, 0.2, 0.18, 1.0],  # QA v7p3: sem o +15% de dano (passava dos elites)
        "mat": {"id": "hellhound_hide", "base": "wolf_pelt", "name": "Couro Infernal",
                "description": "Couro chamuscado que continua morno muito depois da caçada.",
                "ramp": [(0.06, "#1a1010"), (0.25, "#5a1a08"), (0.45, "#c2440e"), (0.8, "#ffb040")]},
    },
    # ---------------- esqueletos
    "frost_skeleton": {
        "base": "skeleton", "biome": "snow", "name": "Esqueleto Gélido",
        "groups": [
            Group("osso", [(0.40, "#3f5c78"), (0.54, "#7194b2"), (0.68, "#9ec0d8"), (0.80, "#c4e0ee"),
                           (0.93, "#eaf8ff")], **SKEL_BONE),
            Group("trapo", [(0.06, "#0c1426"), (0.17, "#1a2a48"), (0.25, "#2a4068"), (0.4, "#3e5a88")], **SKEL_RAGS),
            Group("metal", [(0.15, "#25303c"), (0.39, "#5a6c80"), (0.7, "#a8bccc")], **SKEL_GRAY),
        ],
        "eyes": ICY_EYE,
        "mods": {"dmg": 1.05}, "color": [0.75, 0.88, 0.95, 1.0],
        "mat": {"id": "frost_bone", "base": "bone", "name": "Osso Gélido",
                "description": "Osso coberto de geada que não derrete. Alquimistas do norte usam em poções de frio.",
                "ramp": [(0.06, "#1a2a40"), (0.4, "#6a90b0"), (0.7, "#bfe0f0"), (0.95, "#f0fbff")]},
    },
    "sand_skeleton": {
        "base": "skeleton", "biome": "desert", "name": "Esqueleto das Areias",
        "groups": [
            Group("osso", [(0.40, "#6a5328"), (0.54, "#9c8048"), (0.68, "#c2a466"), (0.80, "#dcc184"),
                           (0.93, "#f4e2a8")], **SKEL_BONE),
            Group("trapo", [(0.06, "#22160c"), (0.17, "#4a3018"), (0.25, "#6e4a26"), (0.4, "#94683a")], **SKEL_RAGS),
            Group("metal", [(0.15, "#3a2e22"), (0.39, "#6e5a42"), (0.7, "#b09a78")], **SKEL_GRAY),
        ],
        "mods": {}, "color": [0.9, 0.8, 0.55, 1.0],
        "mat": {"id": "sand_bone", "base": "bone", "name": "Osso Ressecado",
                "description": "Osso amarelado e quebradiço, polido pela areia do deserto.",
                "ramp": [(0.06, "#3a2a14"), (0.4, "#9c8048"), (0.7, "#dcc184"), (0.95, "#fff0c0")]},
    },
    "ash_skeleton": {
        "base": "skeleton", "biome": "cataclysm", "name": "Esqueleto de Cinzas",
        "groups": [
            # sombras do osso (fendas entre costelas, juntas) = brasa acesa
            Group("brasa", [(0.40, "#c8400c"), (0.47, "#ff7a1a"), (0.51, "#ffa030")],
                  hue=(36, 48), sat=(0.10, 0.22), lum=(0.40, 0.515)),
            Group("osso", [(0.515, "#4e4644"), (0.60, "#665d59"), (0.70, "#7e7470"), (0.80, "#958a84"),
                           (0.93, "#b0a69e")], **SKEL_BONE),
            Group("trapo", [(0.06, "#140b0a"), (0.17, "#241412"), (0.25, "#36201c"), (0.4, "#4a2a24")], **SKEL_RAGS),
            Group("metal", [(0.15, "#1c1818"), (0.39, "#3a3230"), (0.7, "#6a605c")], **SKEL_GRAY),
        ],
        "eyes": EMBER_EYE,
        "mods": {"dmg": 1.1}, "color": [0.3, 0.27, 0.26, 1.0],
        "mat": {"id": "ash_bone", "base": "bone", "name": "Osso Carbonizado",
                "description": "Osso negro com veios que ainda brilham como brasa. Ferreiros da cratera disputam cada pedaço.",
                "ramp": [(0.06, "#120c0a"), (0.35, "#3a3230"), (0.6, "#c8400c"), (0.95, "#ffc04a")]},
    },
    # ---------------- trolls
    "ice_troll": {
        "base": "troll", "biome": "snow", "name": "Troll do Gelo", "rank": "elite",
        "groups": [
            Group("pele", [(0.19, "#22405e"), (0.30, "#3c6a92"), (0.44, "#6ea2c8"), (0.53, "#9cc8e4")],
                  hue=(55, 85), sat=(0.30, 1.0), lum=(0.15, 0.6)),
            Group("pele_cinza", [(0.18, "#1e2a3a"), (0.24, "#2c3e54"), (0.30, "#3e5672"), (0.38, "#58748f"),
                                 (0.46, "#7690aa")], hue=(60, 230), sat=(0.0, 0.16), lum=(0.18, 0.48)),
            Group("pelo", [(0.48, "#8a9cae"), (0.62, "#b4c6d6"), (0.75, "#d4e2ec"), (0.9, "#f2f8fc")],
                  hue=(36, 62), sat=(0.08, 0.30), lum=(0.48, 0.9)),
            Group("olho", ICY_EYE, hue=(350, 5), sat=(0.9, 1.0), lum=(0.15, 0.4)),
        ],
        "mods": {"hp": 1.1}, "defense": 4, "color": [0.45, 0.65, 0.82, 1.0],
        "mat": {"id": "ice_troll_hide", "base": "troll_hide", "name": "Couro de Troll do Gelo",
                "description": "Couro azulado e duro como gelo velho. Vale uma fortuna nas cidades do norte.",
                "ramp": [(0.06, "#14243a"), (0.3, "#3c6a92"), (0.55, "#8cbcdc"), (0.85, "#e8f6ff")]},
    },
    "ash_troll": {
        "base": "cave_troll", "biome": "cataclysm", "name": "Troll de Cinzas", "rank": "elite",
        "groups": [
            # espinhos amarelados = cristais de lava acesos
            Group("espinho", [(0.24, "#a82a06"), (0.34, "#e8540e"), (0.47, "#ff9a24"), (0.55, "#ffd060")],
                  hue=(55, 90), sat=(0.40, 1.0), lum=(0.15, 0.6)),
            # sombras roxas mais fundas da pele = rachaduras com magma
            Group("racha", [(0.08, "#6a1404"), (0.14, "#d0480c"), (0.16, "#ff7a1a")],
                  hue=(240, 275), sat=(0.33, 0.5), lum=(0.08, 0.16)),
            Group("pele", [(0.17, "#231e1e"), (0.24, "#2e2828"), (0.30, "#3a3434"), (0.44, "#524b4a"),
                           (0.60, "#6e6664"), (0.76, "#8c8480"), (0.90, "#aaa29c")],
                  hue=(160, 275), sat=(0.0, 0.45), lum=(0.16, 0.95)),
        ],
        "mods": {"dmg": 0.95}, "color": [0.33, 0.3, 0.3, 1.0],  # QA v7p3: dano -5%
        "mat": {"id": "ash_troll_hide", "base": "troll_hide", "name": "Couro de Troll de Cinzas",
                "description": "Couro cinzento rachado, com brasas presas nas fendas. Quente ao toque.",
                "ramp": [(0.06, "#1a1414"), (0.3, "#4a4240"), (0.5, "#c2440e"), (0.85, "#ffb040")]},
    },
    # ---------------- aranhas
    "sand_spider": {
        "base": "spider", "biome": "desert", "name": "Aranha das Areias",
        "groups": [
            Group("marca", [(0.3, "#6a3410"), (0.55, "#a85a1c")], hue=(345, 8), sat=(0.45, 1.0), lum=(0.25, 0.6)),
            Group("corpo", [(0.24, "#5a3c1a"), (0.32, "#86602c"), (0.40, "#a87a3c"), (0.51, "#d0a462")],
                  hue=(0, 40), sat=(0.25, 0.6), lum=(0.24, 0.6)),
            Group("pernas", [(0.06, "#22170c"), (0.12, "#3a2814"), (0.20, "#56401f"), (0.30, "#76592e")],
                  hue=(0, 360), sat=(0.0, 0.45), lum=(0.06, 0.36)),
        ],
        "mods": {"speed": 1.05}, "color": [0.7, 0.5, 0.25, 1.0],
        "mat": {"id": "sand_spider_silk", "base": "spider_silk", "name": "Seda das Areias",
                "description": "Fios dourados e ásperos, trançados entre as dunas. Tecelões do deserto compram tudo.",
                "ramp": [(0.06, "#2e1e0c"), (0.4, "#a87a3c"), (0.7, "#e4c486"), (0.95, "#fff4d0")]},
    },
    "frost_spider": {
        "base": "spider", "biome": "snow", "name": "Aranha Gélida",
        "groups": [
            Group("marca", [(0.3, "#2ab8e0"), (0.55, "#9ef4ff")], hue=(345, 8), sat=(0.45, 1.0), lum=(0.25, 0.6)),
            Group("corpo", [(0.24, "#4a6480"), (0.32, "#7290ae"), (0.40, "#98b4cc"), (0.51, "#c4daea")],
                  hue=(0, 40), sat=(0.25, 0.6), lum=(0.24, 0.6)),
            Group("pernas", [(0.06, "#0e1420"), (0.12, "#1a2434"), (0.20, "#2a3a50"), (0.30, "#3e5470")],
                  hue=(0, 360), sat=(0.0, 0.45), lum=(0.06, 0.36)),
        ],
        "mods": {}, "color": [0.6, 0.72, 0.82, 1.0],
        "mat": {"id": "frost_spider_silk", "base": "spider_silk", "name": "Seda Gélida",
                "description": "Teia translúcida que estala de frio. Usada em mantos que nunca encharcam.",
                "ramp": [(0.06, "#14203a"), (0.4, "#7aa8cc"), (0.7, "#c8ecfa"), (0.95, "#ffffff")]},
    },
    # ---------------- morcego
    "ember_bat": {
        "base": "bat", "biome": "cataclysm", "name": "Morcego de Brasa",
        "groups": [
            Group("asa", [(0.14, "#8a1c04"), (0.23, "#c83c0a"), (0.32, "#f05a14"), (0.41, "#ff8a20")],
                  hue=(345, 12), sat=(0.65, 1.0), lum=(0.12, 0.6)),
            Group("corpo", [(0.06, "#120a08"), (0.15, "#26130e"), (0.22, "#3e1a10"), (0.30, "#6a2410"),
                            (0.40, "#a83814")], hue=(0, 360), sat=(0.0, 0.6), lum=(0.06, 0.45)),
        ],
        "mods": {}, "color": [0.45, 0.18, 0.1, 1.0],
        "mat": {"id": "ember_bat_wing", "base": "bat_wing", "name": "Asa de Brasa",
                "description": "Membrana fina que brilha em vermelho por dentro. Ótima para poções de fogo.",
                "ramp": [(0.06, "#2a0c04"), (0.3, "#a82a06"), (0.55, "#ff7a1a"), (0.85, "#ffd060")]},
    },
    # ---------------- slimes
    "lava_slime": {
        "base": "slime", "biome": "cataclysm", "name": "Slime de Lava",
        "groups": [
            Group("gel", [(0.13, "#5a0c02"), (0.18, "#8a1c04"), (0.25, "#b83008"), (0.32, "#dc4a0c"),
                          (0.43, "#f8701a"), (0.58, "#ff9e2a"), (0.70, "#ffc04a"), (0.84, "#ffe486")],
                  hue=(48, 80), sat=(0.25, 1.0), lum=(0.10, 0.9)),
            Group("osso", [(0.18, "#1a0e0a"), (0.42, "#3a2420"), (0.77, "#5a3a30")],
                  hue=(18, 48), sat=(0.15, 0.6), lum=(0.15, 0.8)),
            Group("brilho", [(0.85, "#fff2c0"), (1.0, "#fffbe8")], hue=(0, 360), sat=(0.0, 0.2), lum=(0.85, 1.0)),
        ],
        "mods": {"dmg": 1.2}, "color": [1.0, 0.45, 0.1, 0.95],
        "mat": {"id": "lava_gel", "base": "slime_gel", "name": "Gel de Lava",
                "description": "Gosma incandescente que queima o frasco devagar. Combustível disputado na cratera.",
                "ramp": [(0.06, "#3a0802"), (0.3, "#c2380a"), (0.55, "#ff9a24"), (0.85, "#ffe486")]},
    },
    "ice_slime": {
        "base": "slime", "biome": "snow", "name": "Slime de Gelo",
        "groups": [
            Group("gel", [(0.13, "#0c3046"), (0.18, "#124a66"), (0.25, "#1c6a8a"), (0.32, "#2a8aaa"),
                          (0.43, "#4ab0cc"), (0.58, "#7ad4e8"), (0.70, "#a4e8f4"), (0.84, "#d4f8ff")],
                  hue=(48, 80), sat=(0.25, 1.0), lum=(0.10, 0.9)),
            Group("brilho", [(0.85, "#f0fdff"), (1.0, "#ffffff")], hue=(0, 360), sat=(0.0, 0.2), lum=(0.85, 1.0)),
        ],
        "translucent": 205,
        "mods": {"hp": 1.15}, "color": [0.5, 0.85, 0.95, 0.8],
        "mat": {"id": "ice_gel", "base": "slime_gel", "name": "Gel Congelado",
                "description": "Gosma azulada que nunca derrete por completo. Conserva comida por semanas.",
                "ramp": [(0.06, "#0c2a40"), (0.3, "#2a8aaa"), (0.55, "#7ad4e8"), (0.85, "#f0fdff")]},
    },
    # ---------------- humanoides
    "desert_orc": {
        "base": "orc", "biome": "desert", "name": "Orc do Deserto",
        "groups": [
            Group("pele", [(0.30, "#5a3420"), (0.40, "#7c4a2c"), (0.51, "#9e663c"), (0.63, "#c08a56"),
                           (0.72, "#d8aa74")], hue=(38, 62), sat=(0.22, 0.45), lum=(0.28, 0.8)),
            Group("armadura", [(0.10, "#241a10"), (0.19, "#3e2e1a"), (0.31, "#6a5430"), (0.47, "#967a4a"),
                               (0.65, "#bea06a"), (0.85, "#e2cc98"), (0.98, "#f8eccc")],
                  hue=(195, 245), sat=(0.0, 0.45), lum=(0.08, 1.0)),
            Group("pelo", [(0.29, "#5e4a30"), (0.43, "#8a7048"), (0.61, "#b89a6a")],
                  hue=(30, 50), sat=(0.05, 0.16), lum=(0.25, 0.7)),
        ],
        "mods": {}, "color": [0.7, 0.55, 0.35, 1.0],
        "mat": {"id": "desert_orc_tusk", "base": "orc_tusk", "name": "Presa de Orc do Deserto",
                "description": "Presa amarelada e rachada pelo sol. Os ferreiros do sul usam como cabo de adaga.",
                "ramp": [(0.06, "#2a1c0c"), (0.4, "#a8844c"), (0.7, "#e2c890"), (0.95, "#fff4d8")]},
    },
    "plains_goblin": {
        "base": "goblin", "biome": "plains", "name": "Goblin Pardo",
        "groups": [
            Group("pele", [(0.30, "#4a3e1c"), (0.36, "#5c4c22"), (0.46, "#7a6630"), (0.53, "#8e783c"),
                           (0.59, "#a08a48"), (0.67, "#b49c58"), (0.75, "#c6b06c"), (0.86, "#dcc88c")],
                  hue=(140, 180), sat=(0.08, 0.2), lum=(0.30, 0.9)),
            # roupa cinza-azulada vira couro pardo-esverdeado
            Group("roupa", [(0.08, "#16130c"), (0.17, "#2a2616"), (0.27, "#3e3822"), (0.31, "#4a432a"),
                            (0.40, "#5a5234")], hue=(190, 245), sat=(0.08, 0.3), lum=(0.08, 0.4)),
        ],
        "mods": {}, "color": [0.55, 0.5, 0.3, 1.0],
        "mat": {"id": "plains_goblin_ear", "base": "goblin_ear", "name": "Orelha de Goblin Pardo",
                "description": "Orelha curtida pelo sol das planícies. Os guardas das estradas pagam por ela.",
                "ramp": [(0.06, "#2a2814"), (0.4, "#7e7640"), (0.7, "#bab274"), (0.95, "#f0e8c0")]},
    },
}


# ---------------------------------------------------------------------------
# Construção
# ---------------------------------------------------------------------------


def build_sheet(vid: str, spec: dict) -> tuple[Image.Image, dict, dict]:
    src, manifest = load_sheet(spec["base"])
    out, count = recolor_image(src, spec["groups"])
    if "eyes" in spec:
        eyes = find_eyes(src, manifest, _is_skel_bone)
        px = out.load()
        for x, y in eyes:
            px[x, y] = (*ramp_at(spec["eyes"], 0.0), 255)
        count["olhos"] = len(eyes)
    if "translucent" in spec:
        out = translucent_interior(out, manifest, spec["translucent"])
    man = json.loads(json.dumps(manifest))
    man["layers"][0]["texture"] = f"res://assets/chars/pl_mob_{vid}.png"
    man.pop("v6_fix", None)
    man["v7_variant"] = f"v7: variante por código de pl_mob_{spec['base']} (tools/build_variants_v7.py)"
    out.save(os.path.join(CHARS, f"pl_mob_{vid}.png"))
    with open(os.path.join(CHARS, f"pl_mob_{vid}.json"), "w", encoding="utf-8") as fh:
        json.dump(man, fh, indent="\t", sort_keys=True)
        fh.write("\n")
    return out, man, count


def build_icon(spec: dict) -> None:
    mat = spec["mat"]
    icon = load_icon(mat["base"])
    out = icon.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if p[3] == 0:
                continue
            L = luma(p[:3])
            if L < 0.06:
                continue
            px[x, y] = (*ramp_at(mat["ramp"], L), p[3])
    out.save(os.path.join(ITEMS_DIR, mat["id"] + ".png"))


# ---------------------------------------------------------------------------
# Dados
# ---------------------------------------------------------------------------


def f_level(L: int) -> float:
    return 1 + 0.04 * (L - 1) + 0.002 * (L - 1) ** 2


def nice(v: float, step: int) -> int:
    return max(step, int(round(v / step)) * step)


def mob_entry(vid: str, spec: dict, base_mobs: dict, base_items: dict) -> tuple[dict, dict]:
    b = base_mobs[spec["base"]]
    lv = BIOME_LEVEL[spec["biome"]]
    r = f_level(lv) / f_level(int(b["level"]))
    m = spec.get("mods", {})
    e: dict = {
        "name": spec["name"],
        "level": lv,
        "rank": spec.get("rank", b.get("rank", "normal")),
        "max_hp": int(round(b["max_hp"] * r * m.get("hp", 1.0))),
        "move_speed": round(float(b["move_speed"]) * m.get("speed", 1.0), 1),
        "aggro_range": float(b["aggro_range"]),
        "attack_range": float(b["attack_range"]),
        "attack_damage": int(round(b["attack_damage"] * r * m.get("dmg", 1.0))),
        "attack_cooldown": float(b["attack_cooldown"]),
        "xp_reward": int(round(b["xp_reward"] * r * m.get("xp", m.get("hp", 1.0)))),
    }
    defense = int(round(b.get("defense", 0) * math.sqrt(r))) + int(spec.get("defense", 0))
    if defense > 0:
        e["defense"] = defense
    e["visual"] = {"body_color": spec["color"], "body_size": b["visual"]["body_size"]}
    mat = spec["mat"]
    base_loot = {x["item_id"]: x for x in b["loot"]}
    mat_src = base_loot.get(mat["base"], {"count": 1})
    gold = base_loot.get("gold_coin", {"count": 10})["count"]
    loot = [{"item_id": mat["id"], "count": int(mat_src.get("count", 1))}]
    if "chance" in mat_src:
        loot[0]["chance"] = mat_src["chance"]
    loot.append({"item_id": "gold_coin", "count": int(round(gold * r ** 0.6))})
    e["loot"] = loot
    bi = base_items[mat["base"]]
    item = {
        "name": mat["name"],
        "description": mat["description"],
        "type": bi.get("type", "misc"),
        "value": nice(bi["value"] * r ** 0.7, 5),
        "stack": True,
    }
    return e, item


def _fmt_val(v) -> str:
    return json.dumps(v, ensure_ascii=False)


def fmt_mob(vid: str, e: dict) -> str:
    lines = [f'\t"{vid}": {{']
    keys = [k for k in e if k not in ("visual", "loot")]
    for k in keys:
        lines.append(f'\t\t"{k}": {_fmt_val(e[k])},')
    vis = e["visual"]
    lines.append('\t\t"visual": {')
    lines.append(f'\t\t\t"body_color": {_fmt_val(vis["body_color"]).replace(",", ", ").replace(",  ", ", ")},')
    lines.append(f'\t\t\t"body_size": {_fmt_val(vis["body_size"]).replace(",", ", ").replace(",  ", ", ")}')
    lines.append("\t\t},")
    lines.append('\t\t"loot": [')
    lo = []
    for x in e["loot"]:
        inner = ", ".join(f'"{k}": {_fmt_val(v)}' for k, v in x.items())
        lo.append(f"\t\t\t{{ {inner} }}")
    lines.append(",\n".join(lo))
    lines.append("\t\t]")
    lines.append("\t}")
    return "\n".join(lines)


def fmt_item(iid: str, it: dict) -> str:
    lines = [f'\t"{iid}": {{']
    ks = list(it)
    for i, k in enumerate(ks):
        lines.append(f'\t\t"{k}": {_fmt_val(it[k])}' + ("," if i < len(ks) - 1 else ""))
    lines.append("\t}")
    return "\n".join(lines)


def upsert_top(text: str, key: str, block: str) -> str:
    """Troca o bloco `\\t"key": {...\\n\\t}` ou acrescenta antes do `}` final."""
    m = re.search(r'\n\t"' + re.escape(key) + r'": \{', text)
    if m:
        end = text.index("\n\t}", m.start()) + len("\n\t}")
        return text[:m.start() + 1] + block + text[end:]
    stripped = text.rstrip()
    assert stripped.endswith("}")
    body = stripped[:-1].rstrip()
    return body + ",\n" + block + "\n}\n"


def upsert_appearance(text: str, vid: str) -> str:
    line = f'\t\t"{vid}": {{"native": true, "layers": ["pl_mob_{vid}"]}}'
    m = re.search(r'\n\t\t"' + re.escape(vid) + r'": \{[^\n]*\}', text)
    if m:
        trail = "," if text[m.end():m.end() + 1] == "," else ""
        return text[:m.start() + 1] + line + trail + text[m.end() + len(trail):]
    start = text.index('"mobs": {')
    close = text.index("\n\t}", start)
    before = text[:close].rstrip()
    return before + ",\n" + line + text[close:]


def write_data(ids: list[str]) -> None:
    paths = {k: os.path.join(ROOT, "data", k + ".json") for k in ("mobs", "items", "appearance")}
    texts = {k: open(p, encoding="utf-8").read() for k, p in paths.items()}
    base_mobs = git_json("data/mobs.json")
    base_items = git_json("data/items.json")
    for vid in ids:
        spec = VARIANTS[vid]
        e, item = mob_entry(vid, spec, base_mobs, base_items)
        texts["mobs"] = upsert_top(texts["mobs"], vid, fmt_mob(vid, e))
        texts["items"] = upsert_top(texts["items"], spec["mat"]["id"], fmt_item(spec["mat"]["id"], item))
        texts["appearance"] = upsert_appearance(texts["appearance"], vid)
        print(f"  dados {vid}: nv {e['level']} {e['rank']} HP {e['max_hp']} dano {e['attack_damage']} "
              f"XP {e['xp_reward']} def {e.get('defense', 0)} vel {e['move_speed']} | "
              f"{spec['mat']['id']} ${item['value']} + {e['loot'][1]['count']} ouro")
    for k, p in paths.items():
        json.loads(texts[k])  # valida
        with open(p, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(texts[k])


# ---------------------------------------------------------------------------
# Prévia
# ---------------------------------------------------------------------------


def _strip(img: Image.Image, manifest: dict) -> Image.Image:
    """walk sul (3), walk leste (3), ataque leste (4), último da morte."""
    a = anims_of(manifest)
    fs = a["walk"][2]
    cells = []
    for anim, row, cols in (("walk", 2, (0, 2, 5)), ("walk", 3, (0, 2, 5)), ("slash", 3, (1, 3, 5, 7)),
                            ("hurt", 0, (7,))):
        x, y = a[anim][0], a[anim][1]
        for c in cols:
            cells.append(img.crop((x + c * fs, y + row * fs, x + (c + 1) * fs, y + (row + 1) * fs)))
    out = Image.new("RGBA", (fs * len(cells), fs), TRANSPARENT)
    for i, c in enumerate(cells):
        out.paste(c, (i * fs, 0))
    return out


def preview(folder: str, built: dict) -> None:
    os.makedirs(folder, exist_ok=True)
    bgs = {"forest": (58, 84, 52), "plains": (96, 120, 64), "desert": (190, 160, 110),
           "snow": (200, 212, 224), "cataclysm": (58, 44, 44)}
    rows = []
    for vid, (img, man) in built.items():
        spec = VARIANTS[vid]
        base_img, base_man = load_sheet(spec["base"])
        a, b = _strip(base_img, base_man), _strip(img, man)
        bg = bgs[spec["biome"]]
        pane = Image.new("RGBA", (a.width, a.height * 2), (*bg, 255))
        pane.alpha_composite(a, (0, 0))
        pane.alpha_composite(b, (0, a.height))
        z = 4
        pane = pane.resize((pane.width * z, pane.height * z), Image.NEAREST)
        icon_b = load_icon(spec["mat"]["base"])
        icon_v = Image.open(os.path.join(ITEMS_DIR, spec["mat"]["id"] + ".png")).convert("RGBA")
        ic = Image.new("RGBA", (32, 64), (*bg, 255))
        ic.alpha_composite(icon_b, (0, 0))
        ic.alpha_composite(icon_v, (0, 32))
        ic = ic.resize((32 * 3, 64 * 3), Image.NEAREST)
        full = Image.new("RGBA", (pane.width + ic.width + 8, max(pane.height, ic.height)), (*bg, 255))
        full.alpha_composite(pane, (0, 0))
        full.alpha_composite(ic, (pane.width + 8, 0))
        full.save(os.path.join(folder, f"preview_{vid}.png"))
        rows.append(full.resize((full.width // 2, full.height // 2), Image.NEAREST))
    if rows:
        W = max(r.width for r in rows)
        H = sum(r.height for r in rows)
        sheet = Image.new("RGBA", (W, H), (30, 30, 30, 255))
        y = 0
        for r in rows:
            sheet.alpha_composite(r, (0, y))
            y += r.height
        sheet.save(os.path.join(folder, "preview_all.png"))


# ---------------------------------------------------------------------------


def main(argv: list[str]) -> int:
    do_data = "--no-data" not in argv
    prev = None
    ids = []
    for a in argv:
        if a.startswith("--preview="):
            prev = a.split("=", 1)[1]
        elif not a.startswith("--"):
            ids.append(a)
    for i in ids:
        if i not in VARIANTS:
            print(f"variante desconhecida: {i} (conhecidas: {', '.join(VARIANTS)})")
            return 1
    ids = ids or list(VARIANTS)
    built = {}
    for vid in ids:
        spec = VARIANTS[vid]
        img, man, count = build_sheet(vid, spec)
        build_icon(spec)
        built[vid] = (img, man)
        desc = ", ".join(f"{k} {v}" for k, v in sorted(count.items()))
        print(f"{vid} <- {spec['base']} ({spec['biome']}): {img.size[0]}x{img.size[1]} — {desc}")
    if do_data:
        write_data(ids)
    if prev:
        preview(prev, built)
        print("prévias em", prev)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
