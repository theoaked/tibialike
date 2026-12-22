"""Monta a spritesheet de um personagem gerado no PixelLab (pixellab.ai).

Lê o ZIP de download do personagem (ou a pasta já extraída) e gera:

  assets/chars/<sheet_id>.png    atlas com todas as animações
  assets/chars/sheets.json       manifesto (uma entrada por sheet_id)

O manifesto usa o MESMO formato de parte do LPC (`assets/lpc/parts.json`),
então o `CharacterVisual` anima igual: `anims[anim] = [x, y, quadro,
colunas, linhas]`, linhas na ordem cima, esquerda, baixo, direita. A entrada
também guarda `foot` (px do centro do quadro até a sola do pé).

Animações (nome no PixelLab -> nome no jogo):
  walk  -> walk       coluna 0 = rotação parada, colunas 1.. = passos
  slash -> slash      golpe corpo a corpo
  cast  -> spellcast  conjuração
  death -> hurt       morte (o LPC chama a morte de "hurt"); pode ter só
                      a direção sul (vira 1 linha, usada em todas as direções)
Direção oeste que faltar é o espelho da leste (a rotação oeste é sempre
o espelho da leste, para casar com as animações espelhadas). Animação com quadro de
referência (keep_first_frame do PixelLab) perde o quadro 0, que é a pose
parada.

Uso:
  python tools/build_pixellab.py <zip_ou_pasta> <sheet_id>
  ex: python tools/build_pixellab.py knight.zip pl_knight

O ZIP vem de https://api.pixellab.ai/mcp/characters/<id>/download (ou do
site, "Download"). Requer Pillow. Depois, no data/appearance.json:
  "knight": {"native": true, "layers": ["pl_knight"]}
"""
from __future__ import annotations

import json
import os
import sys
import tempfile
import zipfile

from PIL import Image, ImageOps

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "chars")
MANIFEST = os.path.join(OUT_DIR, "sheets.json")

ROWS = ["north", "west", "south", "east"]  # ordem LPC: cima, esquerda, baixo, direita
ANIMS = {"walk": "walk", "slash": "slash", "cast": "spellcast", "death": "hurt"}
# Animações que começam com o quadro de referência (pose parada).
DROP_FIRST = {"slash", "spellcast", "hurt"}


def find_state_dir(base: str) -> str:
    """Pasta que contém rotations/ (o ZIP tem <estado>/rotations/...)."""
    for dirpath, dirnames, _ in os.walk(base):
        if "rotations" in dirnames:
            return dirpath
    sys.exit(f"rotations/ não encontrado em {base}")


def load_frames(folder: str) -> list[Image.Image]:
    names = sorted(n for n in os.listdir(folder) if n.endswith(".png"))
    return [Image.open(os.path.join(folder, n)).convert("RGBA") for n in names]


def pad(img: Image.Image, size: int) -> Image.Image:
    out = Image.new("RGBA", (size, size))
    out.alpha_composite(img, ((size - img.width) // 2, (size - img.height) // 2))
    return out


def main() -> None:
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    src, sheet_id = sys.argv[1], sys.argv[2]
    tmp = None
    if src.lower().endswith(".zip"):
        tmp = tempfile.TemporaryDirectory()
        with zipfile.ZipFile(src) as z:
            z.extractall(tmp.name)
        src = tmp.name
    state = find_state_dir(src)

    rotations = {d: Image.open(os.path.join(state, "rotations", d + ".png")).convert("RGBA") for d in ROWS
                 if os.path.exists(os.path.join(state, "rotations", d + ".png"))}
    # Oeste = espelho do leste (as animações de oeste também são espelhadas,
    # então a pose parada precisa casar com elas — senão a espada troca de mão).
    if "east" in rotations:
        rotations["west"] = ImageOps.mirror(rotations["east"])

    # anims[nome_jogo][direção] = lista de quadros
    anims: dict[str, dict[str, list[Image.Image]]] = {}
    anim_root = os.path.join(state, "animations")
    for pl_name in sorted(os.listdir(anim_root)) if os.path.isdir(anim_root) else []:
        game = ANIMS.get(pl_name)
        if game is None:
            print(f"  (ignorada: animação '{pl_name}' — nomes aceitos: {', '.join(ANIMS)})")
            continue
        dirs = {}
        for d in os.listdir(os.path.join(anim_root, pl_name)):
            dirs[d] = load_frames(os.path.join(anim_root, pl_name, d))
            if game in DROP_FIRST and len(dirs[d]) > 1:
                dirs[d] = dirs[d][1:]
        if "west" not in dirs and "east" in dirs:
            dirs["west"] = [ImageOps.mirror(f) for f in dirs["east"]]
        anims[game] = dirs

    fs = max([im.width for im in rotations.values()] +
             [f.width for dirs in anims.values() for fr in dirs.values() for f in fr])

    # walk: coluna 0 = rotação parada (mesmo sem animação de andar).
    walk = anims.setdefault("walk", {})
    for d in ROWS:
        if d in rotations:
            walk[d] = [rotations[d]] + walk.get(d, [])

    layout = {}
    blocks = []
    y = 0
    width = 0
    for game in ["walk", "slash", "spellcast", "hurt"]:
        dirs = anims.get(game)
        if not dirs:
            continue
        rows = ROWS if all(d in dirs for d in ROWS) else [next(d for d in ["south"] + ROWS if d in dirs)]
        cols = max(len(dirs[d]) for d in rows)
        layout[game] = [0, y, fs, cols, len(rows)]
        blocks.append((y, rows, dirs))
        y += fs * len(rows)
        width = max(width, cols * fs)

    sheet = Image.new("RGBA", (width, y))
    for by, rows, dirs in blocks:
        for r, d in enumerate(rows):
            for c, f in enumerate(dirs[d]):
                sheet.alpha_composite(pad(f, fs), (c * fs, by + r * fs))

    # Pé = última linha opaca da rotação sul, relativa ao centro do quadro.
    south = pad(rotations.get("south", next(iter(rotations.values()))), fs)
    bottom = south.getbbox()[3]
    foot = bottom - fs / 2

    os.makedirs(OUT_DIR, exist_ok=True)
    png = os.path.join(OUT_DIR, sheet_id + ".png")
    sheet.save(png)
    manifest = {}
    if os.path.exists(MANIFEST):
        with open(MANIFEST, encoding="utf-8") as fh:
            manifest = json.load(fh)
    manifest[sheet_id] = {
        "foot": foot,
        "layers": [{"texture": f"res://assets/chars/{sheet_id}.png", "z": 0, "anims": layout}],
    }
    with open(MANIFEST, "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, indent="\t", sort_keys=True)
        fh.write("\n")
    print(f"{png}: {sheet.size[0]}x{sheet.size[1]}, quadro {fs}px, pé {foot}")
    for game, info in layout.items():
        print(f"  {game}: {info[3]} quadros x {info[4]} direções")
    if tmp:
        tmp.cleanup()


if __name__ == "__main__":
    main()
