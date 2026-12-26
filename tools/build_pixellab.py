"""Monta spritesheets de personagens gerados no PixelLab (pixellab.ai).

Dois modos:

  python tools/build_pixellab.py <zip_ou_pasta> <sheet_id>
      Personagem inteiro numa sheet só (NPC, mob, chefe). Lê o ZIP de
      download (https://api.pixellab.ai/mcp/characters/<id>/download).

  python tools/build_pixellab.py --outfit <zip_ou_pasta> <prefixo>
      Paper doll: lê o ZIP de equipamento
      (https://api.pixellab.ai/mcp/characters/<id>/outfit) e gera uma sheet
      para o corpo nu (`<prefixo>_base`) e uma para cada item
      (`<prefixo>_<nome_do_item>`), todas com o MESMO tamanho de quadro e o
      mesmo número de quadros por animação, para empilhar como camadas.

Saída (um par de arquivos por sheet, para agentes/pessoas diferentes não
editarem o mesmo manifesto):
  assets/chars/<sheet_id>.png    atlas com todas as animações
  assets/chars/<sheet_id>.json   manifesto da sheet

O manifesto usa o formato de parte herdado do antigo LPC (removido na v5),
então o `CharacterVisual` anima igual: `anims[anim] = [x, y, quadro,
colunas, linhas]`, linhas na ordem cima, esquerda, baixo, direita. A entrada
também guarda `foot` (px do centro do quadro até a sola do pé).

Animações (nome no PixelLab -> nome no jogo; dígitos e "_skel" no fim do
nome são ignorados, então "slash2" também vale):
  walk  -> walk       coluna 0 = rotação parada, colunas 1.. = passos
  slash -> slash      golpe corpo a corpo
  cast  -> spellcast  conjuração
  death -> hurt       morte (o LPC chama a morte de "hurt"); pode ter só
                      a direção sul (vira 1 linha, usada em todas as direções)
O oeste é sempre o espelho do leste (rotação e animações), para a pose
parada casar com as animações. Animação com número ímpar de quadros (o
PixelLab guarda o quadro de referência como quadro 0) perde o primeiro.

Depois, no data/appearance.json (ver docs/adding_content.md):
  "goblin": {"native": true, "layers": ["pl_mob_goblin"]}          (sheet inteira)
  "iron_helmet": {"pl": ["plb_iron_helmet"]}                       (item do paper doll)
Requer Pillow.
"""
from __future__ import annotations

import json
import os
import re
import sys
import tempfile
import zipfile

from PIL import Image, ImageOps

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
try:
    import pixellab_held  # armas/escudos desenhados (camadas de mão)
except ImportError:
    pixellab_held = None

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "chars")

ROWS = ["north", "west", "south", "east"]  # ordem LPC: cima, esquerda, baixo, direita
ANIMS = {"walk": "walk", "slash": "slash", "cast": "spellcast", "shoot": "shoot", "death": "hurt"}
ORDER = ["walk", "slash", "spellcast", "shoot", "hurt"]

Frames = dict[str, dict[str, list[Image.Image]]]  # anim_jogo -> direção -> quadros


def game_anim(pl_name: str) -> str | None:
    base = re.sub(r"-[0-9a-f]{8}$", "", pl_name.lower())  # pasta do outfit: <nome>-<id>
    base = re.sub(r"(_skel)?\d*$", "", base)
    return ANIMS.get(base)


def load_frames(folder: str) -> list[Image.Image]:
    names = sorted(n for n in os.listdir(folder) if n.endswith(".png"))
    return [Image.open(os.path.join(folder, n)).convert("RGBA") for n in names]


def pad(img: Image.Image, size: int, dy: int = 0) -> Image.Image:
    out = Image.new("RGBA", (size, size))
    out.alpha_composite(img, ((size - img.width) // 2, (size - img.height) // 2 + dy))
    return out


def foot_shifts(rotations: dict[str, Image.Image], anims: Frames) -> dict[tuple[str, str], int]:
    """Correção vertical por (animação, direção): o PixelLab às vezes gera a
    animação 1-3 px acima/abaixo da pose parada (ex: o walk). Alinha o pé do
    1º quadro com o da rotação. Calculada no corpo e aplicada igual em todas
    as camadas (itens), para continuarem encaixadas."""
    out = {}
    for game, dirs in anims.items():
        for d, frames in dirs.items():
            if d not in rotations or not frames or frames[0].getbbox() is None:
                continue
            rot = rotations[d]
            rot_bottom = rot.getbbox()[3] + (frames[0].height - rot.height) // 2
            shift = rot_bottom - frames[0].getbbox()[3]
            if game != "hurt" and abs(shift) <= 3:
                out[(game, d)] = shift
    return out


def read_layer(folder: str) -> tuple[dict[str, Image.Image], Frames]:
    """Rotações + animações de uma pasta com rotations/ (e animations/)."""
    rot_dir = os.path.join(folder, "rotations")
    rotations = {d: Image.open(os.path.join(rot_dir, d + ".png")).convert("RGBA") for d in ROWS
                 if os.path.exists(os.path.join(rot_dir, d + ".png"))}
    if "east" in rotations and "west" not in rotations:
        rotations["west"] = ImageOps.mirror(rotations["east"])
    anims: Frames = {}
    anim_root = os.path.join(folder, "animations")
    for pl_name in sorted(os.listdir(anim_root)) if os.path.isdir(anim_root) else []:
        game = game_anim(pl_name)
        if game is None:
            print(f"  (ignorada: animação '{pl_name}' — nomes aceitos: {', '.join(ANIMS)})")
            continue
        dirs = {}
        for d in os.listdir(os.path.join(anim_root, pl_name)):
            if d not in ROWS:
                continue
            frames = load_frames(os.path.join(anim_root, pl_name, d))
            if len(frames) > 1 and len(frames) % 2 == 1:
                frames = frames[1:]  # quadro de referência (pose parada)
            dirs[d] = frames
        if "east" in dirs and "west" not in dirs:
            dirs["west"] = [ImageOps.mirror(f) for f in dirs["east"]]
        if dirs:
            anims[game] = dirs
    return rotations, anims


def frame_size(layers: list[tuple[dict, Frames]]) -> int:
    sizes = [im.width for rot, _ in layers for im in rot.values()]
    sizes += [f.width for _, anims in layers for dirs in anims.values() for fr in dirs.values() for f in fr]
    return max(sizes)


def write_sheet(sheet_id: str, rotations: dict[str, Image.Image], anims: Frames, fs: int,
                z: int, foot: float, manifest: dict, shifts: dict | None = None,
                layer_of: str | None = None) -> None:
    """Grava assets/chars/<sheet_id>.png. Com `layer_of`, a sheet vira mais
    uma camada (outro z) da entrada `layer_of` do manifesto — ex.: a parte da
    arma que fica atrás do corpo."""
    shifts = shifts or {}
    anims = {k: dict(v) for k, v in anims.items()}
    walk = anims.setdefault("walk", {})
    for d in ROWS:
        if d in rotations:
            walk[d] = [rotations[d]] + walk.get(d, [])
    layout = {}
    blocks = []
    y = 0
    width = fs
    for game in ORDER:
        dirs = anims.get(game)
        if not dirs:
            continue
        rows = ROWS if all(d in dirs for d in ROWS) else [next(d for d in ["south"] + ROWS if d in dirs)]
        cols = max(len(dirs[d]) for d in rows)
        layout[game] = [0, y, fs, cols, len(rows)]
        blocks.append((game, y, rows, dirs))
        y += fs * len(rows)
        width = max(width, cols * fs)
    sheet = Image.new("RGBA", (width, max(y, fs)))
    for game, by, rows, dirs in blocks:
        for r, d in enumerate(rows):
            for c, f in enumerate(dirs[d]):
                dy = 0 if (game == "walk" and c == 0) else shifts.get((game, d), 0)
                sheet.alpha_composite(pad(f, fs, dy), (c * fs, by + r * fs))
    os.makedirs(OUT_DIR, exist_ok=True)
    png = os.path.join(OUT_DIR, sheet_id + ".png")
    sheet.save(png)
    layer = {"texture": f"res://assets/chars/{sheet_id}.png", "z": z, "anims": layout}
    if layer_of:
        manifest[layer_of]["layers"].append(layer)
    else:
        manifest[sheet_id] = {"foot": foot, "layers": [layer]}
    desc = ", ".join(f"{g} {i[3]}x{i[4]}" for g, i in layout.items())
    print(f"{sheet_id}: {sheet.size[0]}x{sheet.size[1]}, quadro {fs}px, pé {foot}, z {z} — {desc}")


def foot_of(rotations: dict[str, Image.Image], fs: int) -> float:
    """Pé = última linha opaca da rotação sul, relativa ao centro do quadro."""
    south = pad(rotations.get("south", next(iter(rotations.values()))), fs)
    return south.getbbox()[3] - fs / 2


def slug(name: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_")


def load_manifest() -> dict:
    return {}


def save_manifest(manifest: dict) -> None:
    """Grava assets/chars/<sheet_id>.json para cada sheet gerada."""
    for sheet_id, entry in manifest.items():
        with open(os.path.join(OUT_DIR, sheet_id + ".json"), "w", encoding="utf-8") as fh:
            json.dump(entry, fh, indent="\t", sort_keys=True)
            fh.write("\n")


def unpack(src: str) -> tuple[str, tempfile.TemporaryDirectory | None]:
    if not src.lower().endswith(".zip"):
        return src, None
    tmp = tempfile.TemporaryDirectory()
    with zipfile.ZipFile(src) as z:
        z.extractall(tmp.name)
    return tmp.name, tmp


def build_single(src: str, sheet_id: str) -> None:
    folder, tmp = unpack(src)
    state = next((p for p, dirs, _ in os.walk(folder) if "rotations" in dirs), None)
    if state is None:
        sys.exit(f"rotations/ não encontrado em {src}")
    rotations, anims = read_layer(state)
    fs = frame_size([(rotations, anims)])
    manifest = load_manifest()
    write_sheet(sheet_id, rotations, anims, fs, 0, foot_of(rotations, fs), manifest,
                foot_shifts(rotations, anims))
    save_manifest(manifest)
    if tmp:
        tmp.cleanup()


def build_outfit(src: str, prefix: str) -> None:
    folder, tmp = unpack(src)
    with open(os.path.join(folder, "outfit.json"), encoding="utf-8") as fh:
        meta = json.load(fh)
    if pixellab_held is not None:
        pixellab_held.add_held_items(folder, meta)
    base = read_layer(os.path.join(folder, "bare"))
    items = [(it, read_layer(os.path.join(folder, it["folder"]))) for it in meta.get("items", [])]
    fs = frame_size([base] + [layer for _, layer in items])
    foot = foot_of(base[0], fs)
    order = meta.get("draw_order", [])
    manifest = load_manifest()
    shifts = foot_shifts(base[0], base[1])
    if shifts:
        print(f"  correção de pé (px): { {f'{g}/{d}': v for (g, d), v in shifts.items() if v} }")
    write_sheet(f"{prefix}_base", base[0], base[1], fs, 0, foot, manifest, shifts)
    for it, (rot, anims) in items:
        z = it.get("z", 10 + (order.index(it["slot"]) if it["slot"] in order else len(order)))
        missing = [g for g in base[1] if g not in anims]
        if missing:
            print(f"  aviso: item '{it['name']}' sem as animações {missing} (rode dress_animation)")
        sheet_id = f"{prefix}_{slug(it['name'])}"
        write_sheet(sheet_id, rot, anims, fs, z, foot, manifest, shifts)
        if it.get("back_folder"):  # parte atrás do corpo (arma de mão)
            brot, banims = read_layer(os.path.join(folder, it["back_folder"]))
            write_sheet(sheet_id + "_back", brot, banims, fs, it.get("back_z", -1), foot, manifest,
                        shifts, layer_of=sheet_id)
    save_manifest(manifest)
    if tmp:
        tmp.cleanup()


def main() -> None:
    args = sys.argv[1:]
    if len(args) == 3 and args[0] == "--outfit":
        build_outfit(args[1], args[2])
    elif len(args) == 2:
        build_single(args[0], args[1])
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
