"""Gera os sprites de RESERVA de assets/sprites/ a partir do pack CC0
"Dungeon Crawl Stone Soup Full" (https://opengameart.org/content/dungeon-crawl-32x32-tiles):
mobs, player e NPCs estáticos (usados só quando falta sheet PixelLab) e os
projéteis (sprites/fx).

Desde a rodada v6 este script NÃO gera mais:
  - o atlas do mapa assets/tiles/world_tiles.png (agora arte PixelLab,
    montado por tools/build_tiles_v6.py);
  - os ícones de itens e magias (sprites/items, sprites/spells — arte
    PixelLab da rodada v5).
Assim rodá-lo não sobrescreve a arte nova.

Uso (na raiz do repo):
    pip install pillow
    python tools/build_assets.py "<caminho>/Dungeon Crawl Stone Soup Full"

Depois rode o import do Godot (ver assets/CREDITS.md). O script é
determinístico: rodar de novo sobrescreve os PNGs com o mesmo resultado.

Convenção de saída (ver docs/roadmap_v2.md):
    assets/sprites/{mobs,player,npcs,fx}/<id>.png
"""
from __future__ import annotations

import colorsys
import os
import sys

from PIL import Image, ImageFilter

T = 32
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets")
DCSS = ""  # preenchido em main()

# Registro de procedência pra gerar a tabela do CREDITS.md.
PROVENANCE: list[tuple[str, str]] = []


# ---------------------------------------------------------------- helpers

def src(rel: str) -> Image.Image:
    return Image.open(os.path.join(DCSS, rel)).convert("RGBA")


def blank(w: int = T, h: int = T) -> Image.Image:
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def save(img: Image.Image, rel: str, origin: str) -> None:
    path = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    PROVENANCE.append((rel, origin))


def layers(*rels: str) -> Image.Image:
    """Compõe camadas do "paper doll" do DCSS (mesmo frame 32x32)."""
    out = blank()
    for r in rels:
        out.alpha_composite(src(r))
    return out


def hue_shift(img: Image.Image, deg: float, sat: float = 1.0, val: float = 1.0) -> Image.Image:
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            h = (h + deg / 360.0) % 1.0
            s = min(1.0, s * sat)
            v = min(1.0, v * val)
            rr, gg, bb = colorsys.hsv_to_rgb(h, s, v)
            px[x, y] = (int(rr * 255), int(gg * 255), int(bb * 255), a)
    return out


def tint(img: Image.Image, color: tuple[int, int, int], amount: float) -> Image.Image:
    """Mistura a cor dos pixels com `color` (preserva luminância relativa)."""
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255
            tr, tg, tb = (int(c * lum * 1.3) for c in color)
            px[x, y] = (
                min(255, int(r * (1 - amount) + tr * amount)),
                min(255, int(g * (1 - amount) + tg * amount)),
                min(255, int(b * (1 - amount) + tb * amount)),
                a,
            )
    return out


# ---------------------------------------------------------------- mobs

MOBS = {
    "rat": "monster/animals/rat.png",
    "spider": "monster/animals/spider.png",
    "wolf": "monster/animals/wolf.png",
    "skeleton": "monster/undead/skeletons/skeleton_humanoid_small_new.png",
    "troll": "monster/troll.png",
    "bat": "monster/animals/bat.png",
    "goblin": "monster/goblin_new.png",
    "orc": "monster/orc_warrior_new.png",
    "necromancer": "monster/necromancer_new.png",
}


def build_mobs() -> None:
    for mob_id, rel in MOBS.items():
        save(src(rel), f"sprites/mobs/{mob_id}.png", f"DCSS {rel}")
    # Slime: geleia azul do pack recolorida pra verde.
    slime = hue_shift(src("monster/amorphous/azure_jelly_new.png"), -95, 1.0, 0.95)
    save(slime, "sprites/mobs/slime.png", "DCSS monster/amorphous/azure_jelly_new.png (recolor)")
    # Goblin arqueiro: paper doll (pele avermelhada igual ao goblin do pack)
    # com armadura de couro e arco.
    parts = ["player/base/lorc_male_3.png", "player/legs/pants_short_darkbrown.png",
             "player/body/leather_armor.png", "player/head/hood_green.png",
             "player/hand_right/bow.png"]
    save(layers(*parts), "sprites/mobs/goblin_archer.png",
         "DCSS paper doll: " + ", ".join(p.split("player/")[1] for p in parts))


# ---------------------------------------------------------------- player / npcs

DOLLS = {
    # Ordem de camadas segue a paper doll do DCSS: capa, base, botas,
    # pernas, corpo, luvas, cabelo, barba, elmo, mão esquerda, mão direita.
    "player/knight": [
        "player/base/human_male.png", "player/boots/middle_gray.png",
        "player/legs/leg_armor_0.png", "player/body/plate.png",
        "player/gloves/gauntlet_blue.png", "player/head/helm_plume.png",
        "player/hand_left/shield_knight_blue.png", "player/hand_right/long_sword.png",
    ],
    "player/mage": [
        "player/base/human_male.png", "player/boots/short_purple.png",
        "player/body/robe_blue.png", "player/beard/short_white.png",
        "player/head/wizard_blue.png", "player/hand_right/great_staff.png",
    ],
    "player/paladin": [
        "player/cloak/white.png", "player/base/human_male.png",
        "player/boots/middle_brown.png", "player/legs/pants_brown.png",
        "player/body/chainmail.png", "player/hair/short_yellow.png",
        "player/head/iron_1.png", "player/hand_right/bow_2.png",
    ],
    "npcs/merchant": [
        "player/base/human_male.png", "player/boots/short_brown.png",
        "player/legs/pants_brown.png", "player/body/coat_red.png",
        "player/beard/short_black.png", "player/head/turban_brown.png",
    ],
    "npcs/villager": [
        "player/base/human_female.png", "player/boots/short_brown_2.png",
        "player/body/dress_green.png", "player/hair/pigtails_brown.png",
    ],
    "npcs/blacksmith": [
        "player/base/human_male.png", "player/boots/middle_brown_2.png",
        "player/legs/pants_black.png", "player/body/leather_heavy.png",
        "player/hair/short_black.png", "player/beard/long_black.png",
        "player/hand_right/hammer_new.png",
    ],
    "npcs/healer": [
        "player/base/human_female.png", "player/boots/short_brown.png",
        "player/body/robe_white_red.png", "player/hair/fem_red.png",
        "player/head/healer.png",
    ],
    "npcs/guard": [
        "player/base/human_male.png", "player/boots/middle_gray.png",
        "player/legs/metal_gray.png", "player/body/half_plate.png",
        "player/head/iron_2.png", "player/hand_left/shield_round_2.png",
        "player/hand_right/halberd_new.png",
    ],
    "npcs/mage_trainer": [
        "player/cloak/magenta.png", "player/base/human_male.png",
        "player/body/robe_purple.png", "player/beard/long_white.png",
        "player/head/wizard_purple.png", "player/hand_right/quarterstaff.png",
    ],
}


def build_dolls() -> None:
    for key, parts in DOLLS.items():
        img = layers(*parts)
        save(img, f"sprites/{key}.png", "DCSS paper doll: " + ", ".join(p.split("player/")[1] for p in parts))


# ---------------------------------------------------------------- fx (projéteis)

def build_fx() -> None:
    # Todos os projéteis apontam para a DIREITA (+X): o Projectile rotaciona
    # pelo ângulo da direção de voo.
    save(src("effect/magic_bolt_1.png"), "sprites/fx/magic_bolt.png", "DCSS effect/magic_bolt_1.png")
    save(src("effect/arrow_2.png"), "sprites/fx/arrow_shot.png", "DCSS effect/arrow_2.png")
    save(src("effect/magic_bolt_4.png"), "sprites/fx/fire_bolt.png", "DCSS effect/magic_bolt_4.png")
    ice = src("effect/icicle_0.png").rotate(-90)
    save(ice, "sprites/fx/ice_lance.png", "DCSS effect/icicle_0.png (rotacionado)")
    holy = tint(src("effect/arrow_2.png"), (255, 230, 120), 0.8)
    glow = holy.split()[3].filter(ImageFilter.MaxFilter(3)).point(lambda a: 110 if a else 0)
    halo = Image.new("RGBA", (T, T), (255, 240, 150, 0))
    halo.putalpha(glow)
    halo.alpha_composite(holy)
    save(halo, "sprites/fx/holy_arrow.png", "DCSS effect/arrow_2.png (recolor + brilho)")
    save(src("effect/stone_arrow_2.png"), "sprites/fx/enemy_arrow.png", "DCSS effect/stone_arrow_2.png")
    dark = hue_shift(src("effect/magic_bolt_8.png"), 0, 1.0, 1.0)
    dark = tint(dark, (150, 60, 200), 0.6)
    save(dark, "sprites/fx/dark_bolt.png", "DCSS effect/magic_bolt_8.png (recolor)")


def main() -> None:
    global DCSS
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    DCSS = sys.argv[1]
    build_mobs()
    build_dolls()
    build_fx()
    print("Arquivos gerados:")
    for rel, origin in PROVENANCE:
        print(f"  {rel}: {origin}")


if __name__ == "__main__":
    main()
