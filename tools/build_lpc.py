"""Monta as camadas LPC (paper doll) usadas pelo CharacterVisual.

Lê o repositório do "Universal LPC Spritesheet Character Generator"
(https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator)
e gera, para cada PARTE listada em PARTS abaixo:

  assets/lpc/parts/<part_id>.png      camada da frente (zPos >= 10)
  assets/lpc/parts/<part_id>_bg.png   camada de trás do corpo (zPos < 10), se houver
  assets/lpc/parts.json               manifesto (z, onde está cada animação no atlas)
  assets/lpc/CREDITS_LPC.md           créditos por arquivo (copiados das sheet_definitions)

Cada atlas empilha as animações (walk, slash, thrust, spellcast, shoot,
hurt) uma embaixo da outra. Cada animação tem 4 linhas (cima, esquerda,
baixo, direita) — exceto hurt (1 linha) — e quadros quadrados de 64 px
(ou 128/192 px nas animações "oversize" de arma; o personagem fica
centralizado no quadro, então basta desenhar o Sprite2D centralizado).

Recolor: o gerador recolore por paleta em runtime. Aqui fazemos o mesmo
offline: troca cor-a-cor da paleta base do material (body=light,
cloth=white, hair=orange, metal=steel) pela paleta alvo.

Uso:
  python tools/build_lpc.py <pasta_do_gerador> --plan   # lista arquivos necessários
  python tools/build_lpc.py <pasta_do_gerador>          # gera assets/lpc/**

O --plan lê `git ls-tree` do clone (dá pra usar clone esparso/sem blobs e
baixar só o que for listado). Requer Pillow.
"""
from __future__ import annotations

import json
import os
import subprocess
import sys

ANIMS = ["walk", "slash", "thrust", "spellcast", "shoot", "hurt"]
# Animações customizadas do gerador -> (animação base, tamanho do quadro).
CUSTOM = {
    "slash_oversize": ("slash", 192),
    "slash_reverse_oversize": ("slash", 192),
    "slash_128": ("slash", 128),
    "thrust_oversize": ("thrust", 192),
    "walk_128": ("walk", 128),
}
BG_Z = 10  # zPos < 10 = atrás do corpo

# Material -> (arquivo de paleta, chave base)
PALETTES = {
    "body": ("body/body_ulpc.json", "light"),
    "cloth": ("cloth/cloth_ulpc.json", "white"),
    "hair": ("hair/hair_ulpc.json", "orange"),
    "metal": ("metal/metal_ulpc.json", "steel"),
}

# ---------------------------------------------------------------------------
# Partes. Cada uma: def (sheet_definition), bodies (tipos de corpo a gerar;
# o id final vira <id>_<body> quando há mais de um), variant (nome do
# arquivo da variante, opcional), recolor [(material, de, para)].
# `from` sobrescreve a cor base de um material (ex: cabeças de orc já vêm
# verdes: ("body", "green", "dark_green")).
# ---------------------------------------------------------------------------
HUMAN = ["male", "female"]
# Paleta custom (6 tons, do escuro pro claro) para o metal de obsidiana.
OBSIDIAN = ["#08070c", "#141221", "#231d36", "#352a4e", "#4f4470", "#7a6fa3"]
PARTS: dict[str, dict] = {
    # Corpos
    "body_human": {"def": "body/body.json", "bodies": ["male", "female", "muscular"]},
    "body_green": {"def": "body/body.json", "bodies": ["male", "teen"],
                   "recolor": [("body", "light", "green")]},
    "body_troll": {"def": "body/body.json", "bodies": ["muscular"],
                   "recolor": [("body", "light", "dark_green")]},
    "body_pale": {"def": "body/body.json", "bodies": ["male"],
                  "recolor": [("body", "light", "zombie")]},
    "body_skeleton": {"def": "body/special/body_skeleton.json", "bodies": ["male"]},
    "body_zombie": {"def": "body/special/body_zombie.json", "bodies": ["male"], "variant": "zombie"},
    # Cabeças
    "head_male": {"def": "head/heads/human/heads_human_male.json", "bodies": ["male"]},
    "head_female": {"def": "head/heads/human/heads_human_female.json", "bodies": ["female"]},
    "head_elderly": {"def": "head/heads/human/heads_human_male_elderly.json", "bodies": ["male"]},
    "head_pale": {"def": "head/heads/human/heads_human_male_gaunt.json", "bodies": ["male"],
                  "recolor": [("body", "light", "zombie")]},
    "head_orc": {"def": "head/heads/fantasy/heads_orc_male.json", "bodies": ["male"]},
    "head_goblin": {"def": "head/heads/fantasy/heads_goblin.json", "bodies": ["teen"]},
    "head_troll": {"def": "head/heads/fantasy/heads_troll.json", "bodies": ["muscular"],
                   "recolor": [("body", "green", "dark_green")]},
    "head_skeleton": {"def": "head/heads/undead/heads_skeleton.json", "bodies": ["male"]},
    "head_zombie": {"def": "head/heads/undead/heads_zombie.json", "bodies": ["male"]},
    # Cabelo / barba
    "hair_plain_brown": {"def": "hair/short/hair_plain.json", "bodies": ["male"],
                         "recolor": [("hair", "orange", "chestnut")]},
    "hair_plain_blonde": {"def": "hair/short/hair_plain.json", "bodies": ["male"],
                          "recolor": [("hair", "orange", "blonde")]},
    "hair_buzzcut_black": {"def": "hair/bald/hair_buzzcut.json", "bodies": ["male"],
                           "recolor": [("hair", "orange", "black")]},
    "hair_long_red": {"def": "hair/long/hair_long.json", "bodies": ["female"],
                      "recolor": [("hair", "orange", "redhead")]},
    "hair_long_blonde": {"def": "hair/long/hair_long.json", "bodies": ["female"],
                         "recolor": [("hair", "orange", "blonde")]},
    "hair_long_brown": {"def": "hair/long/hair_long.json", "bodies": ["female"],
                        "recolor": [("hair", "orange", "dark_brown")]},
    "hair_long_white": {"def": "hair/long/hair_long.json", "bodies": ["male"],
                        "recolor": [("hair", "orange", "white")]},
    "beard_black": {"def": "hair/beards/beards_beard.json", "bodies": ["male"],
                    "recolor": [("hair", "orange", "black")]},
    "beard_white": {"def": "hair/beards/beards_beard.json", "bodies": ["male"],
                    "recolor": [("hair", "orange", "white")]},
    # Roupas base
    "shirt_white": {"def": "torso/shirts/longsleeve/torso_clothes_longsleeve.json", "bodies": HUMAN + ["teen"]},
    "shirt_blue": {"def": "torso/shirts/longsleeve/torso_clothes_longsleeve.json", "bodies": HUMAN,
                   "recolor": [("cloth", "white", "blue")]},
    "shirt_navy": {"def": "torso/shirts/longsleeve/torso_clothes_longsleeve.json", "bodies": HUMAN,
                   "recolor": [("cloth", "white", "navy")]},
    "shirt_purple": {"def": "torso/shirts/longsleeve/torso_clothes_longsleeve.json", "bodies": HUMAN,
                     "recolor": [("cloth", "white", "purple")]},
    "shirt_black": {"def": "torso/shirts/longsleeve/torso_clothes_longsleeve.json", "bodies": HUMAN,
                    "recolor": [("cloth", "white", "black")]},
    "shirt_brown": {"def": "torso/shirts/longsleeve/torso_clothes_longsleeve.json", "bodies": ["teen", "male"],
                    "recolor": [("cloth", "white", "brown")]},
    "pants_brown": {"def": "legs/pants/legs_pants.json", "bodies": HUMAN + ["teen", "muscular"],
                    "recolor": [("cloth", "white", "brown")]},
    "pants_black": {"def": "legs/pants/legs_pants.json", "bodies": HUMAN,
                    "recolor": [("cloth", "white", "charcoal")]},
    "pants_gray": {"def": "legs/pants/legs_pants.json", "bodies": HUMAN,
                   "recolor": [("cloth", "white", "slate")]},
    "pants_tan": {"def": "legs/pants/legs_pants.json", "bodies": HUMAN,
                  "recolor": [("cloth", "white", "tan")]},
    "shoes_brown": {"def": "feet/shoes/feet_shoes_basic.json", "bodies": HUMAN + ["teen"],
                    "recolor": [("cloth", "white", "brown")]},
    "boots_brown": {"def": "feet/boots/feet_boots_basic.json", "bodies": HUMAN,
                    "recolor": [("cloth", "white", "walnut")]},
    "boots_black": {"def": "feet/boots/feet_boots_basic.json", "bodies": HUMAN,
                    "recolor": [("cloth", "white", "black")]},
    "blouse_green": {"def": "torso/shirts/torso_clothes_blouse.json", "bodies": ["female"], "variant": "forest"},
    "vest_brown": {"def": "torso/vest/torso_clothes_vest.json", "bodies": ["male"], "variant": "brown"},
    "apron_leather": {"def": "torso/aprons/torso_aprons_apron.json", "bodies": ["male"], "variant": "leather"},
    "robe_white": {"def": "torso/shirts/torso_clothes_robe.json", "bodies": ["female"], "variant": "white"},
    "robe_purple": {"def": "torso/shirts/torso_clothes_robe.json", "bodies": ["female"], "variant": "purple"},
    "tabard_red": {"def": "torso/jacket/torso_jacket_tabard.json", "bodies": ["male"], "variant": "maroon"},
    "hood_black": {"def": "headwear/coverings/hoods/hat_hood_cloth.json", "bodies": ["male"],
                   "recolor": [("cloth", "white", "black")]},
    # Equipamento (itens de data/items.json)
    "armor_leather": {"def": "torso/armour/torso_armour_leather.json", "bodies": HUMAN},
    "armor_chain": {"def": "torso/torso_chainmail.json", "bodies": HUMAN},
    "armor_plate": {"def": "torso/armour/torso_armour_plate.json", "bodies": HUMAN},
    "legs_plate": {"def": "legs/legs_armour.json", "bodies": HUMAN},
    "hat_leather_cap": {"def": "headwear/hats/caps/hat_cap_leather.json", "bodies": HUMAN, "variant": "leather"},
    "helmet_nasal": {"def": "headwear/helmets/helmets/hat_helmet_nasal.json", "bodies": HUMAN},
    "helmet_barbuta": {"def": "headwear/helmets/helmets/hat_helmet_barbuta.json", "bodies": ["male"],
                       "recolor": [("metal", "steel", "iron")]},
    "hat_wizard": {"def": "headwear/hats/magic/hat_magic_wizard.json", "bodies": HUMAN, "variant": "purple"},
    "sword_rusty": {"def": "weapons/sword/weapon_sword_arming.json", "bodies": ["male"], "variant": "iron"},
    "sword_iron": {"def": "weapons/sword/weapon_sword_arming.json", "bodies": ["male"], "variant": "steel"},
    "axe_war": {"def": "weapons/blunt/weapon_blunt_waraxe.json", "bodies": ["male"], "variant": "waraxe"},
    "club": {"def": "weapons/blunt/weapon_blunt_club.json", "bodies": ["male"], "variant": "club"},
    "dagger": {"def": "weapons/sword/weapon_sword_dagger.json", "bodies": ["male"], "variant": "dagger"},
    "staff_oak": {"def": "weapons/magic/weapon_magic_simple.json", "bodies": ["male"], "variant": "simple"},
    "staff_arcane": {"def": "weapons/magic/weapon_magic_gnarled.json", "bodies": ["male"], "variant": "gnarled"},
    "bow_short": {"def": "weapons/ranged/bow/weapon_ranged_bow_normal.json", "bodies": ["male"]},
    "bow_elven": {"def": "weapons/ranged/bow/weapon_ranged_bow_recurve.json", "bodies": ["male"], "variant": "recurve"},
    "shield_wood": {"def": "weapons/shields/heater/shield_heater_wood.json", "bodies": ["male"]},
    # Equipamento v3 (dungeons)
    "sword_crypt": {"def": "weapons/sword/weapon_sword_arming.json", "bodies": ["male"], "variant": "silver"},
    "sword_great": {"def": "weapons/sword/weapon_sword_longsword.json", "bodies": ["male"], "variant": "longsword",
                    "recolor": [("metal", "steel", OBSIDIAN)]},
    "staff_bone": {"def": "weapons/magic/weapon_magic_gnarled.json", "bodies": ["male"], "variant": "ceramic"},
    "staff_necro": {"def": "weapons/magic/weapon_magic_gnarled.json", "bodies": ["male"], "variant": "dark"},
    "bow_bone": {"def": "weapons/ranged/bow/weapon_ranged_bow_normal.json", "bodies": ["male"], "variant": "ceramic"},
    "bow_long": {"def": "weapons/ranged/bow/weapon_ranged_bow_great.json", "bodies": ["male"], "variant": "great"},
    "armor_obsidian": {"def": "torso/armour/torso_armour_plate.json", "bodies": HUMAN,
                       "recolor": [("metal", "steel", OBSIDIAN)]},
    "legs_obsidian": {"def": "legs/legs_armour.json", "bodies": HUMAN,
                      "recolor": [("metal", "steel", OBSIDIAN)]},
    "robe_black": {"def": "torso/shirts/torso_clothes_robe.json", "bodies": ["female"], "variant": "black"},
    "tabard_green": {"def": "torso/jacket/torso_jacket_tabard.json", "bodies": HUMAN, "variant": "forest"},
    "body_cave_troll": {"def": "body/body.json", "bodies": ["muscular"],
                        "recolor": [("body", "light", "blue")]},
    "head_cave_troll": {"def": "head/heads/fantasy/heads_troll.json", "bodies": ["muscular"],
                        "recolor": [("body", "green", "blue")]},
    "shield_iron": {"def": "weapons/shields/shield_kite.json", "bodies": HUMAN, "variant": "kite_gray"},
}


def _git_tree(gen: str) -> set[str]:
    out = subprocess.run(["git", "-C", gen, "ls-tree", "-r", "--name-only", "HEAD"],
                         capture_output=True, text=True, encoding="utf-8", check=True).stdout
    return set(out.splitlines())


def _sub_layers(defn: dict, body: str):
    """[(zPos, custom_animation|None, path)] das camadas da definição."""
    out = []
    i = 1
    while f"layer_{i}" in defn:
        layer = defn[f"layer_{i}"]
        path = layer.get(body)
        if path:
            if not path.endswith("/"):
                path += "/"
            out.append((int(layer.get("zPos", 0)), layer.get("custom_animation"), path))
        i += 1
    return out


def _resolve(path: str, anim: str | None, variant: str | None, exists) -> str | None:
    """Arquivo da (sub)camada para uma animação. Ordem como no gerador:
    <path><anim>/<variant>.png, <path><anim>.png; para custom:
    <path><variant>.png, <path sem barra>.png."""
    cands = []
    if anim is None:  # custom_animation
        if variant:
            cands.append(f"{path}{variant}.png")
        cands.append(path.rstrip("/") + ".png")
    else:
        if variant:
            cands.append(f"{path}{anim}/{variant}.png")
        cands.append(f"{path}{anim}.png")
    for c in cands:
        if exists("spritesheets/" + c):
            return c
    return None


def plan_part(gen_defs: str, spec: dict, body: str, exists):
    """{bucket: {anim: [(zPos, fs, file)]}} + definição."""
    with open(os.path.join(gen_defs, spec["def"]), encoding="utf-8") as f:
        defn = json.load(f)
    variant = spec.get("variant")
    buckets: dict[str, dict[str, list]] = {"fg": {}, "bg": {}}
    for z, custom, path in _sub_layers(defn, body):
        bucket = "bg" if z < BG_Z else "fg"
        if custom:
            if custom not in CUSTOM:
                continue
            anim, fs = CUSTOM[custom]
            f = _resolve(path, None, variant, exists)
            if f:
                buckets[bucket].setdefault(anim, []).append((z, fs, f, True))
        else:
            for anim in ANIMS:
                f = _resolve(path, anim, variant, exists)
                if f:
                    buckets[bucket].setdefault(anim, []).append((z, 64, f, False))
    # Se há versão custom (oversize) de uma animação, ela substitui a normal
    # da mesma camada (o gerador faz igual).
    for b in buckets.values():
        for anim, lst in list(b.items()):
            if any(c for *_, c in lst):
                b[anim] = [e for e in lst if e[3]] or lst
    return buckets, defn


def _palette(gen: str, material: str, key: str) -> list[tuple]:
    fname, _ = PALETTES[material]
    with open(os.path.join(gen, "palette_definitions", fname), encoding="utf-8") as f:
        pal = json.load(f)
    return _hex(pal[key])


def _hex(colors: list[str]) -> list[tuple]:
    return [tuple(int(h.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)) for h in colors]


def _recolor(img, gen: str, recolors):
    if not recolors:
        return img
    mapping = {}
    for material, src, dst in recolors:
        dst_pal = _hex(dst) if isinstance(dst, list) else _palette(gen, material, dst)
        for a, b in zip(_palette(gen, material, src), dst_pal):
            mapping[a] = b
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a and (r, g, b) in mapping:
                nr, ng, nb = mapping[(r, g, b)]
                px[x, y] = (nr, ng, nb, a)
    return img


def _compose_anim(gen: str, entries, recolors):
    """Combina as subcamadas de uma animação num único sheet (maior quadro
    vence; menores são centralizados). Retorna (img, fs, cols, rows)."""
    from PIL import Image
    fs = max(e[1] for e in entries)
    sheets = []
    cols = rows = 0
    for z, efs, f, _ in sorted(entries, key=lambda e: e[0]):
        im = Image.open(os.path.join(gen, "spritesheets", f)).convert("RGBA")
        c, r = im.width // efs, im.height // efs
        cols, rows = max(cols, c), max(rows, r)
        sheets.append((im, efs, c, r))
    out = Image.new("RGBA", (cols * fs, rows * fs))
    for im, efs, c, r in sheets:
        pad = (fs - efs) // 2
        for row in range(r):
            for col in range(c):
                fr = im.crop((col * efs, row * efs, (col + 1) * efs, (row + 1) * efs))
                out.alpha_composite(fr, (col * fs + pad, row * fs + pad))
    return _recolor(out, gen, recolors), fs, cols, rows


def build(gen: str, root: str) -> None:
    from PIL import Image
    defs_dir = os.path.join(gen, "sheet_definitions")
    exists = lambda p: os.path.isfile(os.path.join(gen, p))
    out_dir = os.path.join(root, "assets", "lpc", "parts")
    os.makedirs(out_dir, exist_ok=True)
    for old in os.listdir(out_dir):  # recria do zero (partes removidas somem)
        if old.endswith(".png"):
            os.remove(os.path.join(out_dir, old))
    manifest: dict[str, dict] = {}
    credits: dict[str, dict] = {}
    for pid, spec in PARTS.items():
        bodies = spec["bodies"]
        for body in bodies:
            name = pid if len(bodies) == 1 else f"{pid}_{body}"
            buckets, defn = plan_part(defs_dir, spec, body, exists)
            entry = {"layers": []}
            for bucket in ("bg", "fg"):
                anims = buckets[bucket]
                if not anims:
                    continue
                blocks = []
                zs = []
                for anim in ANIMS:
                    if anim not in anims:
                        continue
                    img, fs, cols, rows = _compose_anim(gen, anims[anim], spec.get("recolor"))
                    blocks.append((anim, img, fs, cols, rows))
                    zs += [e[0] for e in anims[anim]]
                    for e in anims[anim]:
                        _add_credit(credits, defn, e[2], name)
                width = max(b[1].width for b in blocks)
                height = sum(b[1].height for b in blocks)
                atlas = Image.new("RGBA", (width, height))
                y = 0
                info = {}
                for anim, img, fs, cols, rows in blocks:
                    atlas.alpha_composite(img, (0, y))
                    info[anim] = [0, y, fs, cols, rows]
                    y += img.height
                fname = name + ("_bg" if bucket == "bg" else "") + ".png"
                atlas.save(os.path.join(out_dir, fname), optimize=True)
                entry["layers"].append({
                    "texture": "res://assets/lpc/parts/" + fname,
                    "z": max(zs) if bucket == "fg" else min(zs),
                    "anims": info,
                })
            if not entry["layers"]:
                print(f"AVISO: parte {name} sem nenhum arquivo", file=sys.stderr)
                continue
            manifest[name] = entry
            print(f"{name}: {[list(l['anims']) for l in entry['layers']]}")
    with open(os.path.join(root, "assets", "lpc", "parts.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(manifest, f, indent=1, sort_keys=True)
        f.write("\n")
    _write_credits(credits, os.path.join(root, "assets", "lpc", "CREDITS_LPC.md"))


ALLOWED = ("CC0", "CC-BY 3.0", "CC-BY 4.0", "CC-BY-SA 3.0", "CC-BY-SA 4.0", "GPL 2.0", "GPL 3.0", "OGA-BY 3.0", "OGA-BY 4.0")


def _add_credit(credits: dict, defn: dict, file: str, part: str) -> None:
    best = None
    for c in defn.get("credits", []):
        cf = c.get("file", "")
        if file.startswith(cf) and (best is None or len(cf) > len(best["file"])):
            best = c
    if best is None:
        raise SystemExit(f"Sem crédito para {file} — não use esta camada.")
    lic = best.get("licenses", [])
    if any("NC" in l or "ND" in l for l in lic) or not any(l in ALLOWED for l in lic):
        raise SystemExit(f"Licença não aprovada em {file}: {lic}")
    key = best["file"]
    entry = credits.setdefault(key, {"credit": best, "parts": set()})
    entry["parts"].add(part)


def _write_credits(credits: dict, path: str) -> None:
    lines = [
        "# Créditos LPC (gerado por tools/build_lpc.py — não editar à mão)",
        "",
        "Camadas do Universal LPC Spritesheet Character Generator",
        "(https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator).",
        "Cada linha: arquivo de origem (em `spritesheets/`), autores, licenças",
        "(qualquer uma delas pode ser escolhida) e links. Recolor e montagem em",
        "atlas feitos por este projeto; as camadas derivadas seguem as mesmas licenças.",
        "",
        "| Origem | Usado em | Autores | Licenças | URLs |",
        "|---|---|---|---|---|",
    ]
    for key in sorted(credits):
        c = credits[key]["credit"]
        parts = ", ".join(sorted(credits[key]["parts"]))
        lines.append("| `{}` | {} | {} | {} | {} |".format(
            key, parts, ", ".join(c.get("authors", [])), ", ".join(c.get("licenses", [])),
            " ".join(c.get("urls", []))))
    lines.append("")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))


def plan(gen: str) -> None:
    tree = _git_tree(gen)
    defs_dir = os.path.join(gen, "sheet_definitions")
    need = set()
    for pid, spec in PARTS.items():
        for body in spec["bodies"]:
            buckets, _ = plan_part(defs_dir, spec, body, lambda p: p in tree)
            n = 0
            for b in buckets.values():
                for lst in b.values():
                    for e in lst:
                        need.add("spritesheets/" + e[2])
                        n += 1
            if n == 0:
                print(f"AVISO: {pid}/{body} sem arquivos", file=sys.stderr)
    for p in sorted(need):
        print(p)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    gen_dir = sys.argv[1]
    if "--plan" in sys.argv:
        plan(gen_dir)
    else:
        build(gen_dir, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
