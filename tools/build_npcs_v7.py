"""NPCs das cidades novas por recolor (rodada v7, parte 5 — Agente C). 0 gerações PixelLab.

    python tools/build_npcs_v7.py                    # todas as variantes
    python tools/build_npcs_v7.py guard_desert ...   # só algumas
    python tools/build_npcs_v7.py --preview=<pasta>  # + prévia ampliada (base × variantes)

Entrada: as sheets base `assets/chars/pl_npc_<base>.png/.json` (arte PixelLab
da v5; este script NUNCA as altera). Saída: `assets/chars/pl_npc_<base>_<bioma>.png`
+ `.json` (mesmo layout de quadros, só a textura muda). Rodar de novo dá o
mesmo resultado. Requer Pillow.

Como recolore (igual ao tools/build_variants_v7.py, em versão simples):
cada pixel opaco é convertido para HSV e testado contra as REGRAS da
variante, em ordem; a primeira que casa (faixa de matiz em graus, faixa de
saturação e de brilho) troca o matiz (`hue`: absoluto, ou `shift`: soma) e
multiplica saturação/brilho (`sat`, `val`). Como o brilho de cada pixel é
mantido (só escalado), o sombreamento e o contorno (quase preto, não casa
com nenhuma regra) ficam iguais em todos os quadros.

Variantes por bioma (planícies / deserto / neve): a Floresta usa as sheets
base. Em data/appearance.json cada NPC novo aponta para a sheet do papel +
bioma do lugar onde mora (ver `npcs` em data/world_layout.json).
"""
from __future__ import annotations

import colorsys
import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHARS = os.path.join(ROOT, "assets", "chars")

# Faixas úteis.
ALL = (0, 360)
WARM = (345, 40)          # vermelhos/marrons/laranjas (dá a volta no 0)
BLUE = (175, 265)
CRIMSON = (300, 20)
YELLOW = (29, 75)  # xale da aldeã (a pele fica abaixo de 29°)
# Pele: laranja claro pouco saturado (não recolorir).
SKIN_SAT = (0.18, 0.62)


def R(hue_rng, sat_rng=(0.12, 1.0), val_rng=(0.12, 1.0), hue=None, shift=0.0, sat=1.0, val=1.0):
    return {"h": hue_rng, "s": sat_rng, "v": val_rng, "hue": hue, "shift": shift, "sat": sat, "val": val}


# variante -> (sheet base, regras)
VARIANTS: dict[str, tuple[str, list]] = {
    # Guarda: tabardo carmim -> azul (planícies), areia (deserto), azul-gelo (neve).
    "guard_plains": ("guard", [R(CRIMSON, hue=215, sat=0.95)]),
    "guard_desert": ("guard", [R(CRIMSON, hue=38, sat=0.9, val=1.25)]),
    "guard_snow": ("guard", [R(CRIMSON, hue=190, sat=0.45, val=1.35)]),
    # Ferreiro: calça azul -> verde-oliva / couro claro / cinza de pelo; deserto escurece a pele.
    "blacksmith_plains": ("blacksmith", [R(BLUE, hue=95, sat=0.8)]),
    "blacksmith_desert": ("blacksmith", [R(BLUE, hue=30, sat=0.7, val=1.15),
                                         R(WARM, sat_rng=SKIN_SAT, val_rng=(0.45, 1.0), shift=-4, val=0.78)]),
    "blacksmith_snow": ("blacksmith", [R(BLUE, hue=205, sat=0.25, val=1.25)]),
    # Mercador (cocheiro/taverneiro/mercador de vilarejo): casaco marrom.
    "merchant_plains": ("merchant", [R(WARM, val_rng=(0.12, 0.45), hue=80, sat=0.85)]),
    "merchant_desert": ("merchant", [R(WARM, val_rng=(0.12, 0.45), hue=345, sat=1.15, val=1.1)]),
    "merchant_snow": ("merchant", [R(WARM, val_rng=(0.12, 0.45), hue=210, sat=0.35, val=1.2)]),
    # Curandeira/alquimista: manto branco ganha um tom.
    "healer_plains": ("healer", [R(ALL, sat_rng=(0.0, 0.2), val_rng=(0.45, 1.0), hue=110, sat=1.8, val=0.93)]),
    "healer_desert": ("healer", [R(ALL, sat_rng=(0.0, 0.2), val_rng=(0.45, 1.0), hue=32, sat=3.5, val=0.97)]),
    "healer_snow": ("healer", [R(ALL, sat_rng=(0.0, 0.2), val_rng=(0.45, 1.0), hue=200, sat=2.0, val=1.0)]),
    # Mago: manto azul -> verde-musgo / carmesim / branco-gelo.
    "mage_trainer_plains": ("mage_trainer", [R(BLUE, hue=140, sat=0.8)]),
    "mage_trainer_desert": ("mage_trainer", [R(BLUE, hue=350, sat=1.0, val=1.05)]),
    "mage_trainer_snow": ("mage_trainer", [R(BLUE, hue=195, sat=0.35, val=1.55)]),
    # Aldeã (moradores, taverneiras, barqueiros): xale amarelo + saia cinza.
    "villager_plains": ("villager", [R(YELLOW, sat_rng=(0.4, 1.0), val_rng=(0.2, 1.0), hue=100, sat=0.9)]),
    "villager_desert": ("villager", [R(YELLOW, sat_rng=(0.4, 1.0), val_rng=(0.2, 1.0), hue=5, sat=1.1),
                                     R(ALL, sat_rng=(0.0, 0.14), val_rng=(0.3, 0.85), hue=35, sat=2.5)]),
    "villager_snow": ("villager", [R(YELLOW, sat_rng=(0.4, 1.0), val_rng=(0.2, 1.0), hue=205, sat=0.8)]),
}


def hue_in(h: float, rng) -> bool:
    lo, hi = rng
    return lo <= h <= hi if lo <= hi else (h >= lo or h <= hi)


def recolor_px(rgba, rules):
    r, g, b, a = rgba
    if a == 0:
        return rgba
    h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
    hd = h * 360.0
    for ru in rules:
        if not hue_in(hd, ru["h"]):
            continue
        if not (ru["s"][0] <= s <= ru["s"][1] and ru["v"][0] <= v <= ru["v"][1]):
            continue
        nh = (ru["hue"] / 360.0) if ru["hue"] is not None else h
        nh = (nh + ru["shift"] / 360.0) % 1.0
        ns = min(1.0, s * ru["sat"])
        nv = min(1.0, v * ru["val"])
        nr, ng, nb = colorsys.hsv_to_rgb(nh, ns, nv)
        return (int(round(nr * 255)), int(round(ng * 255)), int(round(nb * 255)), a)
    return rgba


def build(var: str) -> Image.Image:
    base, rules = VARIANTS[var]
    src = Image.open(os.path.join(CHARS, f"pl_npc_{base}.png")).convert("RGBA")
    cache: dict = {}
    out = Image.new("RGBA", src.size)
    px_in = src.load()
    px_out = out.load()
    for y in range(src.size[1]):
        for x in range(src.size[0]):
            p = px_in[x, y]
            if p not in cache:
                cache[p] = recolor_px(p, rules)
            px_out[x, y] = cache[p]
    out.save(os.path.join(CHARS, f"pl_npc_{var}.png"), optimize=True)
    with open(os.path.join(CHARS, f"pl_npc_{base}.json"), encoding="utf-8") as f:
        meta = json.load(f)
    for layer in meta.get("layers", []):
        layer["texture"] = f"res://assets/chars/pl_npc_{var}.png"
    with open(os.path.join(CHARS, f"pl_npc_{var}.json"), "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(meta, indent="\t", ensure_ascii=False) + "\n")
    return out


def preview(dirpath: str, built: dict) -> None:
    os.makedirs(dirpath, exist_ok=True)
    bases = sorted({b for b, _ in VARIANTS.values()})
    scale = 3
    rows = []
    for base in bases:
        src = Image.open(os.path.join(CHARS, f"pl_npc_{base}.png")).convert("RGBA")
        cols = [src] + [built[v] for v in sorted(built) if VARIANTS[v][0] == base]
        rows.append(cols)
    fw = max(r[0].size[0] // 9 for r in rows)
    fh = max(r[0].size[1] // 4 for r in rows)
    ncol = max(len(r) for r in rows)
    sheet = Image.new("RGBA", (ncol * fw * 2 * scale, len(rows) * fh * scale), (70, 96, 70, 255))
    for ri, cols in enumerate(rows):
        for ci, im in enumerate(cols):
            w = im.size[0] // 9
            h = im.size[1] // 4
            for k, row in enumerate([0, 2]):  # costas e frente
                fr = im.crop((0, row * h, w, row * h + h)).resize((w * scale, h * scale), Image.NEAREST)
                sheet.alpha_composite(fr, ((ci * 2 + k) * fw * scale, ri * fh * scale))
    sheet.save(os.path.join(dirpath, "npcs_v7_preview.png"))


def main(argv: list[str]) -> int:
    prev = None
    names = []
    for a in argv:
        if a.startswith("--preview="):
            prev = a.split("=", 1)[1]
        else:
            names.append(a)
    todo = names or list(VARIANTS)
    built = {}
    for v in todo:
        if v not in VARIANTS:
            print(f"variante desconhecida: {v}")
            return 1
        built[v] = build(v)
        print(f"pl_npc_{v}.png")
    if prev:
        preview(prev, built)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
