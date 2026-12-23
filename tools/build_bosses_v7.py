"""Chefes das dungeons por bioma (rodada v7, parte 4 — Agente D).

    python tools/build_bosses_v7.py                  # todos: sheets + dados
    python tools/build_bosses_v7.py rei_sem_nome     # só alguns
    python tools/build_bosses_v7.py --no-data        # só imagens
    python tools/build_bosses_v7.py --preview=<pasta>  # + prévia base × chefe

Cada chefe é um mob do bioma RECOLORIDO e, se for pequeno, AMPLIADO
(vizinho mais próximo; 32 px -> 48 px), com um contorno colorido de 1 px
em volta da silhueta ("aura" de chefe). 0 gerações PixelLab — exceto o
Wyrm Branco, que tem arte própria gerada (sheet `pl_mob_wyrm_branco`, feita
pelo `tools/build_pixellab.py`; aqui só entram os DADOS dele).

Reprodutível: a sheet base é lida do git em `SRC_REV` (main no início da
parte 4). Saída: `assets/chars/pl_mob_<chefe>.png/.json`. Dados
(`--no-data` desliga): acrescenta/atualiza só as chaves dos chefes em
data/mobs.json e data/appearance.json (mobs.<id>, native), sem reformatar
o resto (mesmas funções do tools/build_variants_v7.py).

Recolor: cada cor (fora do contorno quase preto) vai para HSV; a matiz é
puxada para `hue` (força `hue_mix`), a saturação e o brilho multiplicados
(`sat`, `val`). Cores muito claras (luminância > `glow_from`) viram a cor
`glow` (olhos/brasas). Stats: os do mob base escalados pela fórmula de
level do enemy.gd até o level do chefe × `hp`/`dmg`/`xp` (chefe ~4× a vida
de um mob normal do mesmo level; base elite ~2×).
"""
from __future__ import annotations

import colorsys
import io
import json
import math
import os
import subprocess
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_variants_v7 as bv  # noqa: E402  (fmt_mob, upsert_*, f_level)

ROOT = bv.ROOT
CHARS = bv.CHARS
SRC_REV = "e7d8494"  # main no início da parte 4 da v7

# id: base (sheet), stats_base (mobs.json; padrão = base), level, nome,
# escala, cor (recolor), aura (contorno), boss (fúria/invocação), loot.
BOSSES: dict = {
    "raiz_mae": {
        "base": "blighted_treant", "level": 20, "name": "Raiz-Mãe Apodrecida", "dungeon": "raizes",
        "scale": 1.0, "hue": 285, "hue_mix": 0.55, "sat": 1.1, "val": 0.95, "glow": "#c8ff6a", "glow_from": 0.78,
        "aura": "#9b4dff", "minion": "spider",
        "loot": [("rotten_bark", 4), ("gold_coin", 160), ("crypt_blade", 1, 0.2), ("bone_staff", 1, 0.2),
                 ("bone_bow", 1, 0.2), ("chain_mail", 1, 0.15)],
    },
    "capataz_pedra_negra": {
        "base": "troll", "level": 22, "name": "Capataz Pedra-Negra", "dungeon": "mina",
        "scale": 1.2, "hue": 215, "hue_mix": 0.7, "sat": 0.5, "val": 0.8, "glow": "#ffb030", "glow_from": 0.8,
        "aura": "#ff9a2a", "minion": "goblin",
        "loot": [("troll_hide", 3), ("gold_coin", 200), ("battle_axe", 1, 0.25), ("arcane_staff", 1, 0.2),
                 ("elven_bow", 1, 0.2), ("iron_shield", 1, 0.2)],
    },
    "bispo_ossudo": {
        "base": "necromancer", "level": 33, "name": "Bispo Ossudo de Altarrubra", "dungeon": "catacumbas",
        "scale": 1.0, "hue": 355, "hue_mix": 0.75, "sat": 1.3, "val": 1.0, "glow": "#ffd24a", "glow_from": 0.8,
        "aura": "#ffcc33", "minion": "skeleton", "projectile_color": [0.9, 0.2, 0.15],
        "loot": [("dark_essence", 3), ("bone", 4), ("gold_coin", 320), ("arcane_staff", 1, 0.25),
                 ("plate_armor", 1, 0.2), ("elven_bow", 1, 0.2)],
    },
    "barao_corvo": {
        "base": "bandit", "level": 35, "name": "Barão Corvo, Senhor dos Bandidos", "dungeon": "forte",
        "scale": 1.5, "hue": 350, "hue_mix": 0.45, "sat": 1.15, "val": 0.8, "glow": "#ffe08a", "glow_from": 0.85,
        "aura": "#e0303a", "minion": "bandit",
        "loot": [("stolen_pouch", 4), ("gold_coin", 420), ("plate_armor", 1, 0.25), ("battle_axe", 1, 0.2),
                 ("arcane_staff", 1, 0.2), ("elven_bow", 1, 0.2)],
    },
    "capitao_afogado": {
        "base": "skeleton_warrior", "level": 42, "name": "Capitão Afogado", "dungeon": "farol",
        "scale": 1.0, "hue": 170, "hue_mix": 0.7, "sat": 1.4, "val": 0.9, "glow": "#7affea", "glow_from": 0.82,
        "aura": "#2ad6c6", "minion": "skeleton",
        "loot": [("bone", 5), ("gold_coin", 520), ("obsidian_greatsword", 1, 0.2), ("necro_staff", 1, 0.2),
                 ("hunter_longbow", 1, 0.2)],
    },
    "rei_sem_nome": {
        "base": "mummy", "level": 48, "name": "O Rei Sem Nome", "dungeon": "tumba",
        "scale": 1.5, "hue": 45, "hue_mix": 0.65, "sat": 1.5, "val": 1.05, "glow": "#5af0ff", "glow_from": 0.86,
        "aura": "#ffc233", "minion": "mummy",
        "loot": [("mummy_wrappings", 5), ("gold_coin", 700), ("obsidian_plate", 1, 0.2), ("shadow_robe", 1, 0.2),
                 ("ranger_mail", 1, 0.2)],
    },
    "rainha_escorpia": {
        "base": "giant_scorpion", "level": 52, "name": "Rainha Escorpiã", "dungeon": "ninho",
        "scale": 1.2, "hue": 0, "hue_mix": 0.8, "sat": 2.2, "val": 1.35, "glow": "#ffd060", "glow_from": 0.75,
        "aura": "#ff6a1a", "minion": "sand_spider",
        "loot": [("scorpion_stinger", 5), ("gold_coin", 760), ("obsidian_greatsword", 1, 0.2),
                 ("necro_staff", 1, 0.2), ("hunter_longbow", 1, 0.2)],
    },
    "arquilich_gelido": {
        "base": "frost_wraith", "level": 78, "name": "Arquilich Gélido", "dungeon": "cripta_gelo",
        "scale": 1.5, "hue": 255, "hue_mix": 0.6, "sat": 1.3, "val": 0.85, "glow": "#aaffff", "glow_from": 0.8,
        "aura": "#5ae0ff", "minion": "frost_skeleton",
        "loot": [("frost_essence", 4), ("gold_coin", 1100), ("obsidian_plate", 1, 0.25), ("shadow_robe", 1, 0.25),
                 ("ranger_mail", 1, 0.25), ("necro_staff", 1, 0.2)],
    },
    "wyrm_branco": {
        # Arte própria (PixelLab, 13 gerações): só os dados aqui.
        "base": None, "stats_base": "yeti", "level": 80, "name": "Wyrm Branco", "dungeon": "wyrm",
        "minion": "frost_spider", "body_size": [34, 30], "color": [0.85, 0.92, 1.0, 1.0],
        "loot": [("yeti_fur", 4), ("frost_essence", 2), ("gold_coin", 1200), ("obsidian_greatsword", 1, 0.25),
                 ("necro_staff", 1, 0.25), ("hunter_longbow", 1, 0.25)],
    },
    "coracao_estrela": {
        "base": "magma_golem", "level": 100, "name": "Coração da Estrela Caída", "dungeon": "coracao",
        "scale": 1.0, "hue": 280, "hue_mix": 0.55, "sat": 1.2, "val": 1.1, "glow": "#fff4ff", "glow_from": 0.7,
        "aura": "#ff5af0", "minion": "lava_slime",
        "loot": [("magma_core", 5), ("gold_coin", 2600), ("obsidian_greatsword", 1, 0.35), ("necro_staff", 1, 0.35),
                 ("hunter_longbow", 1, 0.35), ("obsidian_plate", 1, 0.3), ("shadow_robe", 1, 0.3),
                 ("ranger_mail", 1, 0.3)],
    },
    "arauto_cinzas": {
        "base": "void_horror", "level": 100, "name": "Arauto das Cinzas", "dungeon": "abismo",
        "scale": 1.0, "hue": 20, "hue_mix": 0.6, "sat": 0.6, "val": 0.9, "glow": "#ffa02a", "glow_from": 0.65,
        "aura": "#ff7a1a", "minion": "ash_skeleton", "projectile_color": [1.0, 0.5, 0.15],
        "loot": [("void_tendril", 5), ("ash_bone", 3), ("gold_coin", 2400), ("obsidian_greatsword", 1, 0.35),
                 ("necro_staff", 1, 0.35), ("hunter_longbow", 1, 0.35), ("obsidian_plate", 1, 0.3),
                 ("shadow_robe", 1, 0.3), ("ranger_mail", 1, 0.3)],
    },
}

# Multiplicadores sobre o mob base escalado (pelo rank do mob base).
MODS = {"normal": {"hp": 4.0, "dmg": 1.35, "xp": 6.0, "def": 4},
        "elite": {"hp": 2.0, "dmg": 1.2, "xp": 3.0, "def": 3},
        # base que já é chefe (Necromante, Guerreiro Esqueleto): só a escala.
        "boss": {"hp": 1.6, "dmg": 1.1, "xp": 1.6, "def": 2}}


def git_bytes(rel: str) -> bytes:
    return subprocess.run(["git", "show", f"{SRC_REV}:{rel}"], cwd=ROOT, check=True,
                          capture_output=True).stdout


def git_json(rel: str) -> dict:
    return json.loads(git_bytes(rel).decode("utf-8"))


def hexrgb(h: str):
    return bv.hexrgb(h)


def recolor_px(rgb, spec):
    L = bv.luma(rgb)
    if L < 0.09:
        return rgb  # contorno
    if L > spec["glow_from"]:
        g = hexrgb(spec["glow"])
        t = min(1.0, (L - spec["glow_from"]) / max(1e-6, 1.0 - spec["glow_from"]) * 0.7 + 0.3)
        return tuple(int(round(rgb[i] * (1 - t) + g[i] * t)) for i in range(3))
    h, s, v = colorsys.rgb_to_hsv(*(c / 255.0 for c in rgb))
    th = spec["hue"] / 360.0
    d = ((th - h + 0.5) % 1.0) - 0.5
    h = (h + d * spec["hue_mix"]) % 1.0
    s = min(1.0, max(0.0, s * spec["sat"] + 0.08 * spec["hue_mix"]))
    v = min(1.0, max(0.0, v * spec["val"]))
    r, g, b = colorsys.hsv_to_rgb(h, s, v)
    return int(round(r * 255)), int(round(g * 255)), int(round(b * 255))


def recolor(img: Image.Image, spec) -> Image.Image:
    out = img.copy()
    px = out.load()
    memo = {}
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if p[3] == 0:
                continue
            k = p[:3]
            if k not in memo:
                memo[k] = recolor_px(k, spec)
            px[x, y] = (*memo[k], p[3])
    return out


def add_aura(fr: Image.Image, color) -> Image.Image:
    """Contorno de 1 px por fora da silhueta (vizinhança 4), alfa 170."""
    w, h = fr.size
    src = fr.load()
    out = fr.copy()
    px = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 100:
                    px[x, y] = (*color, 170)
                    break
    return out


def build_sheet(bid: str, spec: dict):
    base = spec["base"]
    src = Image.open(io.BytesIO(git_bytes(f"assets/chars/pl_mob_{base}.png"))).convert("RGBA")
    man = git_json(f"assets/chars/pl_mob_{base}.json")
    anims = man["layers"][0]["anims"]
    sc = float(spec["scale"])
    aura = hexrgb(spec["aura"])
    # Layout novo: mesma ordem, quadro fs2 = round(fs * escala).
    new_anims = {}
    y_cursor = 0
    width = 0
    plan = []
    for anim, (x0, y0, fs, cols, rows) in sorted(anims.items(), key=lambda kv: kv[1][1]):
        fs2 = int(round(fs * sc))
        new_anims[anim] = [0, y_cursor, fs2, cols, rows]
        plan.append((anim, x0, y0, fs, cols, rows, fs2, y_cursor))
        y_cursor += fs2 * rows
        width = max(width, fs2 * cols)
    out = Image.new("RGBA", (width, y_cursor), (0, 0, 0, 0))
    rec = recolor(src, spec)
    for anim, x0, y0, fs, cols, rows, fs2, yc in plan:
        for r in range(rows):
            for c in range(cols):
                fr = rec.crop((x0 + c * fs, y0 + r * fs, x0 + (c + 1) * fs, y0 + (r + 1) * fs))
                if fs2 != fs:
                    fr = fr.resize((fs2, fs2), Image.NEAREST)
                fr = add_aura(fr, aura)
                out.paste(fr, (c * fs2, yc + r * fs2))
    m2 = {
        "foot": round(float(man["foot"]) * sc, 1),
        "layers": [{"anims": new_anims, "texture": f"res://assets/chars/pl_mob_{bid}.png", "z": 0}],
        "v7_boss": f"v7 parte 4: chefe por código a partir de pl_mob_{base} (tools/build_bosses_v7.py; "
                   f"escala {sc}, recolor, aura)",
    }
    out.save(os.path.join(CHARS, f"pl_mob_{bid}.png"))
    with open(os.path.join(CHARS, f"pl_mob_{bid}.json"), "w", encoding="utf-8") as fh:
        json.dump(m2, fh, indent="\t", sort_keys=True)
        fh.write("\n")
    return src, man, out, m2


def mob_entry(bid: str, spec: dict, base_mobs: dict) -> dict:
    sb = spec.get("stats_base") or spec["base"]
    b = base_mobs[sb]
    lv = int(spec["level"])
    r = bv.f_level(lv) / bv.f_level(int(b["level"]))
    rank = b.get("rank", "normal")
    m = MODS[rank if rank in MODS else "normal"]
    e: dict = {
        "name": spec["name"],
        "level": lv,
        "rank": "boss",
        "max_hp": bv.nice(b["max_hp"] * r * m["hp"], 10),
        "move_speed": round(float(b["move_speed"]) * 1.05, 1),
        "aggro_range": max(280.0, float(b["aggro_range"])),
        "attack_range": float(b["attack_range"]),
        "attack_damage": int(round(b["attack_damage"] * r * m["dmg"])),
        "attack_cooldown": float(b["attack_cooldown"]),
        "xp_reward": bv.nice(b["xp_reward"] * r * m["xp"], 10),
        "defense": int(round(b.get("defense", 0) * math.sqrt(r))) + m["def"],
    }
    if "ranged" in b:
        rg = dict(b["ranged"])
        if "projectile_color" in spec:
            rg["color"] = spec["projectile_color"]
        e["ranged"] = rg
    e["boss"] = {
        "enrage_below": 0.4, "enrage_speed_mult": 1.25, "enrage_cooldown_mult": 0.65,
        "summon": {"mob_id": spec["minion"], "count": 2, "interval": 14.0, "max_alive": 3, "range": 300.0},
    }
    vis = b.get("visual", {})
    e["visual"] = {"body_color": spec.get("color") or [round(c / 255.0, 2) for c in hexrgb(spec["aura"])] + [1.0],
                   "body_size": spec.get("body_size") or [30, 38]}
    del vis
    loot = []
    for t in spec["loot"]:
        x = {"item_id": t[0], "count": t[1]}
        if len(t) > 2:
            x["chance"] = t[2]
        loot.append(x)
    e["loot"] = loot
    return e


def fmt_boss(bid: str, e: dict) -> str:
    """fmt_mob do build_variants + blocos `ranged`/`boss` em uma linha."""
    simple = {k: v for k, v in e.items() if k not in ("ranged", "boss")}
    txt = bv.fmt_mob(bid, simple)
    extra = ""
    for k in ("ranged", "boss"):
        if k in e:
            extra += f'\t\t"{k}": {json.dumps(e[k], ensure_ascii=False)},\n'
    return txt.replace('\t\t"visual": {', extra + '\t\t"visual": {', 1)


def write_data(ids: list[str]) -> None:
    paths = {k: os.path.join(ROOT, "data", k + ".json") for k in ("mobs", "appearance")}
    texts = {k: open(p, encoding="utf-8").read() for k, p in paths.items()}
    base_mobs = git_json("data/mobs.json")
    items = json.loads(open(os.path.join(ROOT, "data", "items.json"), encoding="utf-8").read())
    items = items.get("items", items)
    for bid in ids:
        spec = BOSSES[bid]
        e = mob_entry(bid, spec, base_mobs)
        for x in e["loot"]:
            assert x["item_id"] in items, f"{bid}: item desconhecido {x['item_id']}"
        assert spec["minion"] in base_mobs, f"{bid}: lacaio desconhecido {spec['minion']}"
        texts["mobs"] = bv.upsert_top(texts["mobs"], bid, fmt_boss(bid, e))
        texts["appearance"] = bv.upsert_appearance(texts["appearance"], bid)
        print(f"  dados {bid}: nv {e['level']} HP {e['max_hp']} dano {e['attack_damage']} XP {e['xp_reward']} "
              f"def {e['defense']} vel {e['move_speed']} lacaio {spec['minion']}")
    for k, p in paths.items():
        json.loads(texts[k])
        with open(p, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(texts[k])


def preview(folder: str, built: dict) -> None:
    os.makedirs(folder, exist_ok=True)
    for bid, (src, man, out, m2) in built.items():
        a1 = man["layers"][0]["anims"]["walk"]
        a2 = m2["layers"][0]["anims"]["walk"]
        f1 = src.crop((0, a1[1] + 2 * a1[2], a1[2], a1[1] + 3 * a1[2]))
        f2 = out.crop((0, a2[1] + 2 * a2[2], a2[2], a2[1] + 3 * a2[2]))
        e1 = src.crop((0, a1[1] + 3 * a1[2], a1[2], a1[1] + 4 * a1[2]))
        e2 = out.crop((0, a2[1] + 3 * a2[2], a2[2], a2[1] + 4 * a2[2]))
        W = a1[2] * 2 + a2[2] * 2 + 12
        H = max(a1[2], a2[2])
        img = Image.new("RGBA", (W, H), (40, 40, 46, 255))
        img.alpha_composite(f1, (0, H - a1[2]))
        img.alpha_composite(e1, (a1[2], H - a1[2]))
        img.alpha_composite(f2, (a1[2] * 2 + 12, H - a2[2]))
        img.alpha_composite(e2, (a1[2] * 2 + 12 + a2[2], H - a2[2]))
        img.resize((W * 4, H * 4), Image.NEAREST).save(os.path.join(folder, f"boss_{bid}.png"))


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
        if i not in BOSSES:
            print(f"chefe desconhecido: {i} (conhecidos: {', '.join(BOSSES)})")
            return 1
    ids = ids or list(BOSSES)
    built = {}
    for bid in ids:
        spec = BOSSES[bid]
        if spec["base"] is None:
            if not os.path.exists(os.path.join(CHARS, f"pl_mob_{bid}.png")):
                print(f"AVISO: {bid} sem sheet própria (rode tools/build_pixellab.py)")
            continue
        built[bid] = build_sheet(bid, spec)
        print(f"{bid} <- {spec['base']} x{spec['scale']}: {built[bid][2].size}")
    if do_data:
        write_data(ids)
    if prev:
        preview(prev, built)
        print("prévias em", prev)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
