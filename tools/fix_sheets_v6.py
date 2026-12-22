"""Correções da rodada v6 nas sheets PixelLab de mobs (sem gerar nada no PixelLab).

    python tools/fix_sheets_v6.py              # aplica todas
    python tools/fix_sheets_v6.py wolf bat     # só algumas (ids sem o prefixo pl_mob_)
    python tools/fix_sheets_v6.py hair         # cabelo do player (plb_hair)

Reprodutível: a entrada é sempre a sheet ORIGINAL da v5, lida do git
(`git show <SRC_REV>:assets/chars/pl_mob_<id>.png` e o `.json`), e a saída
sobrescreve `assets/chars/pl_mob_<id>.png/.json` (ícones: `assets/sprites/`). Rodar de novo dá o mesmo
resultado (não acumula). Requer Pillow e git.

Correções:
  wolf              M1  redução offline para o porte ~40 px (quadro 76 -> 60):
                        média por área (box) + alfa binário + cores de volta
                        para a paleta original + contorno escuro refeito;
                        `foot` recalculado.
  skeleton          M2  ossos sem tom avermelhado: tons vermelho/laranja
                        viram osso (marfim acinzentado), mesma luminosidade.
  skeleton_warrior  M3  capa menos saturada (só vermelhos) e walk sul menos
                        duro: pés alternam erguendo 1-2 px e o tronco balança
                        1 px de lado.
  spider            M4  ataque mais visível: o corpo recua e dá um bote
                        (até 4 px) esticando ~12% na direção do golpe,
                        sem sair do quadro.
  bat               M4  perfil legível: a pose parada leste/oeste usa o quadro
                        de asas abertas, quadros de asa "de lado" (finos e
                        altos) são alargados 1,4x e todo quadro de perfil
                        ganha contorno lateral mais grosso.

  hair              QA  cabelo do player (assets/chars/plb_hair): apaga os
                        pixels quase brancos (#eefafb) soltos abaixo da
                        cabeça (sobra do recorte do PixelLab, 1-2 px por
                        quadro). Não mexe nas faixas de cor do cabelo
                        (data/character_options.json). Se o
                        `build_pixellab.py --outfit` remontar o plb_hair,
                        rode `fix_sheets_v6.py hair` de novo.

  icons             M6  ícones de arco (items/*_bow, hunter_longbow) com o
                        corpo 1 px mais grosso; Escudo Arcano (spells/
                        arcane_shield) redesenhado como redoma arcana.

Ordem das linhas na sheet (formato herdado do LPC): cima, esquerda, baixo,
direita. `anims[anim] = [x, y, quadro, colunas, linhas]`.
"""
from __future__ import annotations

import colorsys
import io
import json
import os
import subprocess
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHARS = os.path.join(ROOT, "assets", "chars")
SRC_REV = "3c14878"  # main no início da v6: sheets originais da v5
ROWS = ["north", "west", "south", "east"]
DIR_VEC = {"north": (0, -1), "west": (-1, 0), "south": (0, 1), "east": (1, 0)}
TRANSPARENT = (0, 0, 0, 0)


# ---------------------------------------------------------------------------
# E/S
# ---------------------------------------------------------------------------

def git_bytes(rel: str) -> bytes:
    return subprocess.run(["git", "show", f"{SRC_REV}:{rel}"], cwd=ROOT, check=True,
                          capture_output=True).stdout


def load(sheet_id: str) -> tuple[Image.Image, dict]:
    img = Image.open(io.BytesIO(git_bytes(f"assets/chars/{sheet_id}.png"))).convert("RGBA")
    manifest = json.loads(git_bytes(f"assets/chars/{sheet_id}.json").decode("utf-8"))
    return img, manifest


def save(sheet_id: str, img: Image.Image, manifest: dict, note: str) -> None:
    manifest["v6_fix"] = note
    img.save(os.path.join(CHARS, sheet_id + ".png"))
    with open(os.path.join(CHARS, sheet_id + ".json"), "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, indent="\t", sort_keys=True)
        fh.write("\n")
    anims = manifest["layers"][0]["anims"]
    desc = ", ".join(f"{k} {v[3]}x{v[4]}" for k, v in sorted(anims.items()))
    print(f"{sheet_id}: {img.size[0]}x{img.size[1]}, quadro {anims['walk'][2]}px, "
          f"pé {manifest['foot']} — {desc} — {note}")


def anims_of(manifest: dict) -> dict:
    return manifest["layers"][0]["anims"]


def frame_box(spec: list, row: int, col: int) -> tuple[int, int, int, int]:
    x, y, fs = spec[0], spec[1], spec[2]
    return (x + col * fs, y + row * fs, x + (col + 1) * fs, y + (row + 1) * fs)


def row_names(spec: list) -> list[str]:
    return ROWS if spec[4] == 4 else ["south"]


def map_frames(img: Image.Image, manifest: dict, fn, anims: list[str] | None = None) -> Image.Image:
    """fn(frame, anim, dir, col) -> frame novo (mesmo tamanho)."""
    out = img.copy()
    for anim, spec in anims_of(manifest).items():
        if anims is not None and anim not in anims:
            continue
        for r, d in enumerate(row_names(spec)):
            for c in range(spec[3]):
                box = frame_box(spec, r, c)
                fr = img.crop(box)
                if fr.getbbox() is None:
                    continue
                new = fn(fr, anim, d, c)
                out.paste(TRANSPARENT, box)
                out.paste(new, box[:2])
    return out


def foot_from(img: Image.Image, manifest: dict) -> float:
    """Igual ao build_pixellab.foot_of: sola da rotação sul (walk col 0)."""
    spec = anims_of(manifest)["walk"]
    r = row_names(spec).index("south")
    fr = img.crop(frame_box(spec, r, 0))
    return float(fr.getbbox()[3] - spec[2] / 2)


# ---------------------------------------------------------------------------
# Utilidades de pixel
# ---------------------------------------------------------------------------

def palette_of(img: Image.Image) -> list[tuple[int, int, int]]:
    cols = img.getcolors(1 << 24) or []
    return [c[:3] for _, c in cols if c[3] >= 128]


def nearest(pal: list, rgb: tuple, cache: dict) -> tuple:
    hit = cache.get(rgb)
    if hit is None:
        r, g, b = rgb
        hit = min(pal, key=lambda p: 2 * (p[0] - r) ** 2 + 4 * (p[1] - g) ** 2 + 3 * (p[2] - b) ** 2)
        cache[rgb] = hit
    return hit


def edge_color(img: Image.Image) -> tuple:
    """Cor de contorno mais comum (pixel opaco vizinho de transparente)."""
    w, h = img.size
    px = img.load()
    count: dict = {}
    for y in range(h):
        for x in range(w):
            p = px[x, y]
            if p[3] < 128:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if not (0 <= nx < w and 0 <= ny < h) or px[nx, ny][3] < 128:
                    count[p[:3]] = count.get(p[:3], 0) + 1
                    break
    return max(count, key=count.get)


def recolor(img: Image.Image, fn) -> Image.Image:
    """fn((r,g,b)) -> (r,g,b) ou None (mantém). Aplicado por cor única."""
    out = img.copy()
    px = out.load()
    memo: dict = {}
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if p[3] == 0:
                continue
            key = p[:3]
            if key not in memo:
                memo[key] = fn(key)
            new = memo[key]
            if new is not None:
                px[x, y] = (*new, p[3])
    return out


def hsv(rgb):
    return colorsys.rgb_to_hsv(*(v / 255.0 for v in rgb))


def from_hsv(h, s, v):
    return tuple(int(round(c * 255)) for c in colorsys.hsv_to_rgb(h % 1.0, max(0, min(1, s)), max(0, min(1, v))))


def hue_in(h: float, lo_deg: float, hi_deg: float) -> bool:
    d = h * 360.0
    return lo_deg <= d <= hi_deg if lo_deg <= hi_deg else (d >= lo_deg or d <= hi_deg)


def shifted(fr: Image.Image, dx: int, dy: int) -> Image.Image:
    out = Image.new("RGBA", fr.size)
    out.paste(fr, (dx, dy), fr)
    return out


# ---------------------------------------------------------------------------
# M1 — lobo: redução offline
# ---------------------------------------------------------------------------

def downscale_frame(fr: Image.Image, size: int, pal: list, outline: tuple, cache: dict) -> Image.Image:
    """Média por área do RGB pré-multiplicado + alfa binário (cobertura >= 40%),
    cor devolvida à paleta original e contorno de 1 px refeito."""
    r, g, b, a = fr.split()
    prem = Image.merge("RGB", [Image.composite(ch, Image.new("L", fr.size, 0), a) for ch in (r, g, b)])
    # composite só zera o RGB dos pixels transparentes (alfa já é 0/255 nas sheets)
    small_rgb = prem.resize((size, size), Image.BOX)
    small_a = a.resize((size, size), Image.BOX)
    out = Image.new("RGBA", (size, size))
    po, pr, pa = out.load(), small_rgb.load(), small_a.load()
    for y in range(size):
        for x in range(size):
            al = pa[x, y]
            if al < 102:
                continue
            c = tuple(min(255, int(v * 255 / al)) for v in pr[x, y])
            po[x, y] = (*nearest(pal, c, cache), 255)
    # contorno: pixel opaco na borda da silhueta volta a ser a cor de contorno
    edge = []
    for y in range(size):
        for x in range(size):
            if po[x, y][3] == 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if not (0 <= nx < size and 0 <= ny < size) or po[nx, ny][3] == 0:
                    edge.append((x, y))
                    break
    lum = lambda c: 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]
    for x, y in edge:
        if lum(po[x, y]) > lum(outline):
            po[x, y] = (*outline, 255)
    # pixels soltos (sem vizinho opaco) somem
    for y in range(size):
        for x in range(size):
            if po[x, y][3] and not any(
                    0 <= x + dx < size and 0 <= y + dy < size and po[x + dx, y + dy][3]
                    for dx in (-1, 0, 1) for dy in (-1, 0, 1) if dx or dy):
                po[x, y] = TRANSPARENT
    return out


def fix_wolf() -> None:
    sid = "pl_mob_wolf"
    img, man = load(sid)
    anims = anims_of(man)
    fs = anims["walk"][2]
    new_fs = 60  # 76 -> 60: arte de ~51 px de comprimento vira ~40
    pal = palette_of(img)
    outline = edge_color(img)
    cache: dict = {}
    width = max(spec[3] for spec in anims.values()) * new_fs
    y = 0
    new_anims = {}
    order = sorted(anims, key=lambda k: anims[k][1])
    height = sum(new_fs * anims[k][4] for k in order)
    out = Image.new("RGBA", (width, height))
    for anim in order:
        spec = anims[anim]
        for r in range(spec[4]):
            for c in range(spec[3]):
                fr = img.crop(frame_box(spec, r, c))
                if fr.getbbox() is None:
                    continue
                out.paste(downscale_frame(fr, new_fs, pal, outline, cache), (c * new_fs, y + r * new_fs))
        new_anims[anim] = [0, y, new_fs, spec[3], spec[4]]
        y += new_fs * spec[4]
    man["layers"][0]["anims"] = new_anims
    man["foot"] = foot_from(out, man)
    save(sid, out, man, f"v6: reduzido offline {fs}->{new_fs} px (porte ~40 px)")


# ---------------------------------------------------------------------------
# M2 — esqueleto: osso em vez de avermelhado
# ---------------------------------------------------------------------------

def fix_skeleton() -> None:
    sid = "pl_mob_skeleton"
    img, man = load(sid)

    def bone(rgb):
        h, s, v = hsv(rgb)
        if s < 0.12 or not hue_in(h, 330, 50):
            return None
        # osso: marfim acinzentado (matiz ~42°, pouca saturação); escuros
        # (juntas/sombras) ficam cinza-acastanhados frios.
        ns = 0.10 + 0.08 * min(1.0, v) if v > 0.45 else 0.08
        nh = 42 / 360 if v > 0.45 else 30 / 360
        return from_hsv(nh, ns, v * (1.0 if v > 0.45 else 0.92))

    save(sid, recolor(img, bone), man, "v6: ossos sem tom avermelhado (paleta osso/cinza)")


# ---------------------------------------------------------------------------
# M3 — chefe esqueleto: capa menos saturada + walk sul
# ---------------------------------------------------------------------------

BOB_SWAY = [0, 1, 1, 0, 0, -1, -1, 0]     # tronco: deslocamento lateral por passo
LIFT_L = [1, 2, 1, 0, 0, 0, 0, 0]          # pé esquerdo (na tela) erguido
LIFT_R = [0, 0, 0, 0, 1, 2, 1, 0]          # pé direito


def step_frame(fr: Image.Image, step: int) -> Image.Image:
    """Quadro do walk sul com passo: pernas (faixa de baixo) erguem
    alternadas e o tronco balança 1 px de lado."""
    l, t, r, b = fr.getbbox()
    hip = b - 10
    cx = (l + r) // 2
    w, h = fr.size
    legs_l = fr.crop((0, hip, cx, h))
    legs_r = fr.crop((cx, hip, w, h))
    upper = fr.crop((0, 0, w, hip))
    out = Image.new("RGBA", fr.size)
    out.alpha_composite(legs_l, (0, hip - LIFT_L[step]))
    out.alpha_composite(legs_r, (cx, hip - LIFT_R[step]))
    sway = BOB_SWAY[step]
    # costura no quadril: repete a última linha do tronco 1 px abaixo
    out.alpha_composite(upper.crop((0, hip - 1, w, hip)), (sway, hip))
    out.alpha_composite(upper, (sway, 0))
    return out


def fix_skeleton_warrior() -> None:
    sid = "pl_mob_skeleton_warrior"
    img, man = load(sid)

    def cape(rgb):
        h, s, v = hsv(rgb)
        if s < 0.35 or not hue_in(h, 345, 14):
            return None
        return from_hsv(h - 6 / 360, s * 0.62, v * 0.82)  # vinho escuro, menos gritante

    img = recolor(img, cape)

    def walk_south(fr, anim, d, c):
        if anim != "walk" or d != "south" or c == 0:
            return fr
        return step_frame(fr, (c - 1) % 8)

    img = map_frames(img, man, walk_south, ["walk"])
    save(sid, img, man, "v6: capa dessaturada; walk sul com passo e balanço")


# ---------------------------------------------------------------------------
# M4 — aranha: bote no ataque
# ---------------------------------------------------------------------------

LUNGE = [0, -1, -2, -2, 2, 4, 3, 1]                 # px na direção do golpe
STRETCH = [1.0, 1.0, 0.95, 0.92, 1.08, 1.12, 1.06, 1.0]  # escala no eixo do golpe


def _lunge(fr: Image.Image, d: str, k: float, off: int) -> Image.Image:
    vx, vy = DIR_VEC[d]
    w, h = fr.size
    if abs(k - 1.0) > 1e-3:
        # estica a partir da traseira (lado oposto ao golpe): a frente avança
        l, t, r, b = fr.getbbox()
        fr2 = Image.new("RGBA", (w, h))
        if vx:
            big = fr.resize((max(1, round(w * k)), h), Image.NEAREST)
            anchor = l if vx > 0 else r
            fr2.paste(big, (anchor - round(anchor * k), 0), big)
        else:
            big = fr.resize((w, max(1, round(h * k))), Image.NEAREST)
            anchor = t if vy > 0 else b
            fr2.paste(big, (0, anchor - round(anchor * k)), big)
        fr = fr2
    return shifted(fr, vx * off, vy * off)


def _inside(fr: Image.Image) -> bool:
    l, t, r, b = fr.getbbox()
    return l > 0 and t > 0 and r < fr.width and b < fr.height


def lunge_frame(fr: Image.Image, d: str, c: int) -> Image.Image:
    """Bote: desloca e estica o quadro na direção do golpe. Se a arte sair do
    quadro (seria cortada), reduz o bote até caber."""
    k = STRETCH[c] if c < len(STRETCH) else 1.0
    off = LUNGE[c] if c < len(LUNGE) else 0
    if not _inside(fr):
        return fr
    for t in (1.0, 0.75, 0.5, 0.25):
        out = _lunge(fr, d, 1.0 + (k - 1.0) * t, round(off * t))
        if _inside(out):
            return out
    return fr


def fix_spider() -> None:
    sid = "pl_mob_spider"
    img, man = load(sid)
    img = map_frames(img, man, lambda fr, a, d, c: lunge_frame(fr, d, c), ["slash"])
    save(sid, img, man, "v6: bote no ataque (recuo + avanço esticado)")


# ---------------------------------------------------------------------------
# M4 — morcego: perfil legível
# ---------------------------------------------------------------------------

THIN = 0.75  # largura < 0.75 x altura = asa "de lado" (silhueta fina e alta)


def thicken(fr: Image.Image, outline: tuple) -> Image.Image:
    """Alarga 1,4x na horizontal (em torno do centro da arte) e engrossa o
    contorno: a silhueta fina vira uma asa em ângulo."""
    l, t, r, b = fr.getbbox()
    art = fr.crop((l, t, r, b))
    nw = round(art.width * 1.4)
    art = art.resize((nw, art.height), Image.NEAREST)
    out = Image.new("RGBA", fr.size)
    cx = (l + r) // 2
    out.alpha_composite(art, (max(0, cx - nw // 2), t))
    return outline_dilate(out, outline)


def outline_dilate(fr: Image.Image, outline: tuple) -> Image.Image:
    out = fr.copy()
    src = fr.load()
    po = out.load()
    w, h = fr.size
    for y in range(h):
        for x in range(w):
            if src[x, y][3]:
                continue
            if any(0 <= x + dx < w and src[x + dx, y][3] for dx in (-1, 1)):
                po[x, y] = (*outline, 255)
    return out


def fix_bat() -> None:
    sid = "pl_mob_bat"
    img, man = load(sid)
    outline = edge_color(img)
    walk = anims_of(man)["walk"]
    # a pose parada de perfil (col 0) era a asa recolhida, de lado: usa o
    # quadro de asas abertas (col 3) do próprio walk.
    for d in ("west", "east"):
        r = ROWS.index(d)
        src = img.crop(frame_box(walk, r, 3))
        box = frame_box(walk, r, 0)
        img.paste(TRANSPARENT, box)
        img.paste(src, box[:2])

    def side(fr, anim, d, c):
        if d not in ("west", "east"):
            return fr
        l, t, r, b = fr.getbbox()
        if r - l < THIN * (b - t):
            return thicken(fr, outline)
        return outline_dilate(fr, outline)

    img = map_frames(img, man, side, ["walk", "slash"])
    save(sid, img, man, "v6: perfil com asas abertas na pose parada e silhueta mais grossa")


# ---------------------------------------------------------------------------
# M6 — ícones: arcos mais grossos e Escudo Arcano próprio
# ---------------------------------------------------------------------------

BOWS = ["short_bow", "elven_bow", "bone_bow", "hunter_longbow"]
# buraco no braço de cima do arco élfico (ponta solta no original)
BOW_PATCH = {"elven_bow": [((26, y), (150, 136, 115, 255)) for y in (5, 6, 7)]
             + [((27, y), (19, 14, 24, 255)) for y in (5, 6, 7)]}


def load_icon(rel: str) -> Image.Image:
    return Image.open(io.BytesIO(git_bytes(f"assets/sprites/{rel}.png"))).convert("RGBA")


def save_icon(rel: str, img: Image.Image) -> None:
    img.save(os.path.join(ROOT, "assets", "sprites", rel + ".png"))
    print(f"assets/sprites/{rel}.png")


def _components(mask: set) -> list[set]:
    """Componentes 4-conexos de um conjunto de (x, y)."""
    seen, out = set(), []
    for p in mask:
        if p in seen:
            continue
        comp, stack = set(), [p]
        seen.add(p)
        while stack:
            x, y = stack.pop()
            comp.add((x, y))
            for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if q in mask and q not in seen:
                    seen.add(q)
                    stack.append(q)
        out.append(comp)
    return out


def fatten_bow(img: Image.Image) -> Image.Image:
    """Engrossa o corpo do arco 1 px na direção da corda (baixo/direita: nos
    ícones o arco curva para cima/esquerda). A corda (pixels soltos, só
    vizinhos na diagonal) fica como está, por cima."""
    w, h = img.size
    px = img.load()
    opaque = {(x, y) for y in range(h) for x in range(w) if px[x, y][3] >= 128}
    string = set().union(*[c for c in _components(opaque) if len(c) <= 2])
    limb = opaque - string
    outline = edge_color(img)

    def is_dark(c):
        return sum((a - b) ** 2 for a, b in zip(c, outline)) < 900 or max(c) < 30

    fat = set(limb)
    for x, y in limb:
        for q in ((x + 1, y), (x, y + 1), (x + 1, y + 1)):
            if 0 <= q[0] < w and 0 <= q[1] < h:
                fat.add(q)
    out = Image.new("RGBA", img.size)
    po = out.load()
    for x, y in fat:
        border = any(q not in fat for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
        if border:
            po[x, y] = (*outline, 255)
            continue
        # cor de dentro: a do próprio pixel, ou a do vizinho de cima/esquerda
        # (de onde o corpo foi "empurrado"), sempre uma cor clara do arco
        for q in ((x, y), (x - 1, y), (x, y - 1), (x - 1, y - 1), (x + 1, y), (x, y + 1)):
            if q in limb and not is_dark(px[q][:3]):
                po[x, y] = px[q]
                break
        else:
            po[x, y] = px[x, y] if (x, y) in limb else (*outline, 255)
    for x, y in string:
        if (x, y) not in fat:
            po[x, y] = px[x, y]
    return out


def arcane_shield_icon() -> Image.Image:
    """Escudo Arcano (magia): redoma/selo circular violeta com runa ciano
    brilhando e faíscas — forma e cor diferentes do Escudo de Ferro (item)."""
    img = Image.new("RGBA", (32, 32))
    px = img.load()
    cx = cy = 15.5
    for y in range(32):
        for x in range(32):
            dx, dy = x - cx, y - cy
            d = (dx * dx + dy * dy) ** 0.5
            if d > 13.6:
                continue
            upper_left = dx + dy < -4
            if d > 12.6:
                c = (34, 10, 52)
            elif d > 11.6:
                c = (226, 200, 255) if upper_left else (172, 118, 240)
            elif d > 10.6:
                c = (118, 64, 190)
            else:
                t = (y - 5) / 21.0
                c = tuple(int(a + (b - a) * t) for a, b in zip((86, 46, 146), (44, 20, 86)))
            px[x, y] = (*c, 255)
    cyan, white, mid = (110, 214, 255, 255), (236, 252, 255, 255), (70, 150, 230, 255)
    # anel interno da runa
    for y in range(32):
        for x in range(32):
            d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
            if 6.1 < d <= 7.0:
                px[x, y] = mid
    # raios em cruz (rosa-dos-ventos) e diagonais
    for k in range(1, 10):
        for x, y in ((15, 15 - k), (16, 16 + k), (15 - k, 16), (16 + k, 15)):
            if ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5 <= 10.2:
                px[x, y] = cyan if k < 7 else mid
    for k in range(1, 6):
        for x, y in ((15 - k, 15 - k), (16 + k, 15 - k), (15 - k, 16 + k), (16 + k, 16 + k)):
            px[x, y] = mid
    for x in range(14, 18):
        for y in range(14, 18):
            px[x, y] = white if (x in (15, 16) or y in (15, 16)) else cyan
    # faíscas fora da redoma
    for sx, sy in ((3, 4), (28, 3), (2, 27), (28, 28)):
        for x, y in ((sx, sy - 1), (sx, sy + 1), (sx - 1, sy), (sx + 1, sy)):
            px[x, y] = cyan
        px[sx, sy] = white
    return img


def fix_icons() -> None:
    for b in BOWS:
        img = load_icon(f"items/{b}")
        for xy, c in BOW_PATCH.get(b, []):
            img.putpixel(xy, c)
        save_icon(f"items/{b}", fatten_bow(img))
    save_icon("spells/arcane_shield", arcane_shield_icon())


# ---------------------------------------------------------------------------
# QA — cabelo do player sem pixels brancos soltos
# ---------------------------------------------------------------------------

def fix_hair() -> None:
    sid = "plb_hair"
    img, man = load(sid)
    out = img.copy()
    px = out.load()
    n = 0
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if not p[3]:
                continue
            _, s, v = hsv(p[:3])
            if v > 0.85 and s < 0.15:  # quase branco: cabelo não tem branco
                px[x, y] = TRANSPARENT
                n += 1
    save(sid, out, man, f"v6 QA: {n} pixels quase brancos soltos removidos")


FIXES = {
    "wolf": fix_wolf,
    "skeleton": fix_skeleton,
    "skeleton_warrior": fix_skeleton_warrior,
    "spider": fix_spider,
    "bat": fix_bat,
    "icons": fix_icons,
    "hair": fix_hair,
}


def main() -> None:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    names = sys.argv[1:] or list(FIXES)
    for n in names:
        if n not in FIXES:
            sys.exit(f"id desconhecido: {n} (aceitos: {', '.join(FIXES)})")
        FIXES[n]()


if __name__ == "__main__":
    main()
