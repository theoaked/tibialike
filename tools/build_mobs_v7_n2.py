"""Rodada v7, parte 3 (agente N2): ícones dos materiais novos e retoques nas
sheets dos 6 mobs de deserto/neve/cataclismo. Custo: 0 gerações.

  python tools/build_mobs_v7_n2.py icons   # 6 ícones em assets/sprites/items/
  python tools/build_mobs_v7_n2.py fix     # retoques nas sheets pl_mob_* (depois do build_pixellab)
  python tools/build_mobs_v7_n2.py         # os dois

Ícones: mapa de gradiente (luminância -> rampa de cores) sobre um ícone
existente, lido do git (`SRC_REV`) para rodar de novo dar o mesmo PNG.
Retoques (`FRAME_MAPS`, `drop_specks`, espectro translúcido): valem sobre a
sheet recém-montada; o manifesto ganha "v7_n2_fix" e uma sheet já retocada é
pulada. Ordem para refazer um mob:
  python tools/build_pixellab.py <zip_ou_pasta> pl_mob_<id>
  python tools/build_mobs_v7_n2.py fix
O golem de magma usa o `walk` sul do grupo v3 e o leste/norte do grupo
pixminimax `walkpm` (o v3 saiu alaranjado de lado): antes do build, mova
`animations/walkpm/<dir>` para `animations/walk/<dir>` na pasta do ZIP.
IDs no PixelLab em `PIXELLAB_IDS` (ZIP: https://api.pixellab.ai/mcp/characters/<id>/download).
Requer Pillow e git.
"""
from __future__ import annotations

import io
import json
import os
import subprocess
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_REV = "0564d68"  # ícones originais (v5) — base deste script

PIXELLAB_IDS = {
    "mummy": "023843ff-7205-4d54-a8cb-499fd4ab4605",           # v3 32 px
    "giant_scorpion": "87255dae-850a-4f01-b06c-9c47ae9099ba",  # Pro Flash custom 48 (arte ~40)
    "yeti": "4230de11-efe4-476d-83bd-aed75d9c9198",            # v3 48 px
    "frost_wraith": "f855799e-b02e-468f-ba6d-c380e64e6c76",    # v3 32 px
    "magma_golem": "ee929c82-73a4-4d6a-9340-bccef506e042",     # v3 48 px
    "void_horror": "bb032c11-da85-4452-a239-03796076217c",     # Pro Flash custom 48
}

# material novo -> (ícone de base, rampa escuro -> claro)
ICONS = {
    # rolo de couro -> rolo de bandagens de linho encardido
    "mummy_wrappings": ("troll_hide", ["#1a120b", "#4a3a24", "#8a7450", "#bfa97a", "#e2d4a8"]),
    # presa -> ferrão de quitina escura com ponta âmbar
    "scorpion_stinger": ("orc_tusk", ["#0a0806", "#1e1610", "#3a2a1c", "#6a4a26", "#c98f3a"]),
    # pele de lobo -> pelo branco-azulado de yeti
    "yeti_fur": ("wolf_pelt", ["#141a26", "#4b5a70", "#93a8bd", "#d3e2ec", "#f6fbff"]),
    # essência sombria -> essência gélida (ciano)
    "frost_essence": ("dark_essence", ["#04101e", "#123c66", "#2f86b8", "#7fd6f0", "#e8fbff"]),
    # gosma -> pedra de basalto com brilho de lava
    "magma_core": ("slime_gel", ["#120a08", "#3a1d14", "#9a2a0a", "#f06a10", "#ffd36a"]),
    # cauda -> tentáculo arroxeado
    "void_tendril": ("rat_tail", ["#0c0612", "#2c1238", "#5a2370", "#9450b8", "#d8a8f0"]),
}


def git_png(path: str) -> Image.Image:
    data = subprocess.run(["git", "show", f"{SRC_REV}:{path}"], cwd=ROOT, check=True,
                          capture_output=True).stdout
    return Image.open(io.BytesIO(data)).convert("RGBA")


def hex_rgb(h: str) -> tuple[int, int, int]:
    return int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16)


def lum(r: int, g: int, b: int) -> float:
    return 0.299 * r + 0.587 * g + 0.114 * b


def gradient_map(img: Image.Image, ramp: list[str]) -> Image.Image:
    cols = [hex_rgb(h) for h in ramp]
    px = img.load()
    # normaliza a luminância pelos pixels opacos (o ícone usa a rampa inteira)
    lums = [lum(*px[x, y][:3]) for x in range(img.width) for y in range(img.height) if px[x, y][3] > 0]
    lo, hi = min(lums), max(lums)
    out = img.copy()
    po = out.load()
    for x in range(img.width):
        for y in range(img.height):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            t = (lum(r, g, b) - lo) / max(1.0, hi - lo)
            t = min(1.0, max(0.0, t)) * (len(cols) - 1)
            i = min(int(t), len(cols) - 2)
            f = t - i
            c = tuple(round(cols[i][k] + (cols[i + 1][k] - cols[i][k]) * f) for k in range(3))
            po[x, y] = c + (a,)
    return out


def build_icons() -> None:
    for item_id, (base, ramp) in ICONS.items():
        img = gradient_map(git_png(f"assets/sprites/items/{base}.png"), ramp)
        if item_id == "void_tendril":  # 3 olhinhos violeta ao longo do tentáculo
            px = img.load()
            inner = [(x, y) for y in range(1, img.height - 1) for x in range(1, img.width - 1)
                     if all(px[x + dx, y + dy][3] > 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
            for k in (0.2, 0.5, 0.8):
                x, y = inner[int(len(inner) * k)]
                px[x, y] = (246, 150, 255, 255)
        out = os.path.join(ROOT, "assets", "sprites", "items", item_id + ".png")
        img.save(out)
        print(f"ícone {item_id} <- {base}")


# ---- retoques das sheets ----------------------------------------------------

def sheet(mob: str) -> tuple[str, Image.Image, dict]:
    base = os.path.join(ROOT, "assets", "chars", f"pl_mob_{mob}")
    with open(base + ".json", encoding="utf-8") as fh:
        man = json.load(fh)
    return base + ".png", Image.open(base + ".png").convert("RGBA"), man


ROW = {"north": 0, "west": 1, "south": 2, "east": 3}  # ordem das linhas na sheet

# Quadros remapeados: (anim, direção) -> índice de origem de cada quadro.
# "east" vale também para "west" (o oeste é o espelho do leste). A magia do
# PixelLab às vezes sai cortada na borda do quadro ou vai na direção errada;
# em vez de gerar de novo, os quadros ruins viram cópias de quadros bons.
# Idempotente só sobre a sheet recém-montada pelo build_pixellab.py (rode o
# build antes do `fix`), por isso cada mob guarda "v7_n2_fix" no manifesto e
# não é remapeado duas vezes.
FRAME_MAPS = {
    "frost_wraith": {
        ("spellcast", "south"): [0, 1, 2, 3, 3, 2, 1, 7],   # clarão no chão cortado
        ("spellcast", "east"): [0, 1, 2, 3, 4, 5, 5, 7],    # orbe cortado na borda
        ("hurt", "south"): [0, 1, 2, 3, 3, 3, 3, 3],         # cadáver = monte de geada
    },
    "void_horror": {
        ("spellcast", "north"): [1, 2, 3, 3, 3, 2, 1, 7],   # raio ia para baixo; mancha
        ("spellcast", "south"): [0, 1, 2, 3, 4, 4, 7, 7],   # orbe cortado na borda
        ("spellcast", "east"): [0, 1, 2, 3, 4, 5, 7, 7],    # raio cortado na borda
    },
    "giant_scorpion": {},
    "mummy": {},
    "yeti": {},
    "magma_golem": {},
}


def frame_box(man: dict, anim: str, d: str, c: int) -> tuple[int, int, int, int] | None:
    a = man["layers"][0]["anims"].get(anim)
    if a is None:
        return None
    x0, y0, fs, cols, rows = a
    r = ROW[d] if rows == 4 else 0
    return x0 + c * fs, y0 + r * fs, x0 + (c + 1) * fs, y0 + (r + 1) * fs


def remap(img: Image.Image, man: dict, maps: dict) -> None:
    for (anim, d), src in maps.items():
        dirs = [d, "west"] if d == "east" else [d]
        for dd in dirs:
            boxes = [frame_box(man, anim, dd, c) for c in range(len(src))]
            if any(b is None for b in boxes):
                continue
            orig = [img.crop(b) for b in boxes]
            for c, s in enumerate(src):
                img.paste(orig[s], boxes[c][:2])


def drop_specks(img: Image.Image, man: dict, anim: str, max_px: int = 12) -> None:
    """Apaga manchinhas soltas (componentes de até `max_px` pixels separados
    do corpo) nos quadros de `anim` — restos de efeito no canto do quadro."""
    a = man["layers"][0]["anims"].get(anim)
    if a is None:
        return
    x0, y0, fs, cols, rows = a
    px = img.load()
    for r in range(rows):
        for c in range(cols):
            bx, by = x0 + c * fs, y0 + r * fs
            seen = set()
            comps = []
            for y in range(by, by + fs):
                for x in range(bx, bx + fs):
                    if (x, y) in seen or px[x, y][3] == 0:
                        continue
                    stack, comp = [(x, y)], []
                    seen.add((x, y))
                    while stack:
                        cx, cy = stack.pop()
                        comp.append((cx, cy))
                        for dx in (-1, 0, 1):
                            for dy in (-1, 0, 1):
                                nx, ny = cx + dx, cy + dy
                                if bx <= nx < bx + fs and by <= ny < by + fs and (nx, ny) not in seen \
                                        and px[nx, ny][3] > 0:
                                    seen.add((nx, ny))
                                    stack.append((nx, ny))
                    comps.append(comp)
            if len(comps) < 2:
                continue
            big = max(len(k) for k in comps)
            for k in comps:
                if len(k) <= max_px and len(k) < big:
                    for x, y in k:
                        px[x, y] = (0, 0, 0, 0)


def fix_frames(mob: str) -> None:
    p, img, man = sheet(mob)
    if man.get("v7_n2_fix"):
        print(f"pl_mob_{mob}: já retocada (rode o build_pixellab.py antes para refazer)")
        return
    remap(img, man, FRAME_MAPS[mob])
    drop_specks(img, man, "slash", 12)
    drop_specks(img, man, "spellcast", 30)  # rastro de raio cortado na borda
    note = "v7 N2: quadros remapeados %s; manchas soltas removidas" % (
        ", ".join(f"{a}/{d}" for a, d in FRAME_MAPS[mob]) or "nenhum")
    if mob == "frost_wraith":
        translucent(img)
        note += "; translúcido (alfa 205)"
    img.save(p)
    man["v7_n2_fix"] = note
    with open(p[:-4] + ".json", "w", encoding="utf-8") as fh:
        json.dump(man, fh, indent="\t", sort_keys=True)
        fh.write("\n")
    print(f"pl_mob_{mob}: {note}")


def translucent(img: Image.Image) -> None:
    """Espectro translúcido: alfa fixo no corpo; olhos e o núcleo da magia
    (ciano/branco bem claros) continuam opacos."""
    px = img.load()
    for x in range(img.width):
        for y in range(img.height):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            bright = (r > 200 and g > 230 and b > 230) or (g > 200 and b > 240 and r < 80)
            px[x, y] = (r, g, b, 255 if bright else 205)


def main() -> None:
    args = sys.argv[1:] or ["icons", "fix"]
    if "icons" in args:
        build_icons()
    if "fix" in args:
        for mob in FRAME_MAPS:
            fix_frames(mob)


if __name__ == "__main__":
    main()
