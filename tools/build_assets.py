"""Gera os PNGs de assets/ a partir do pack CC0 "Dungeon Crawl Stone Soup Full"
(https://opengameart.org/content/dungeon-crawl-32x32-tiles) + desenho
procedural para o que o pack não tem.

Uso (na raiz do repo):
    pip install pillow
    python tools/build_assets.py "<caminho>/Dungeon Crawl Stone Soup Full"

Depois rode o import do Godot e o tools/build_town_tiles.gd (ver
assets/CREDITS.md). O script é determinístico (seed fixa): rodar de novo
sobrescreve os PNGs com o mesmo resultado.

Convenção de saída (ver docs/roadmap_v2.md):
    assets/sprites/{mobs,items,player,npcs,fx,spells}/<id>.png
    assets/tiles/world_tiles.png  (atlas 32x32, layout em TILE_LAYOUT)
"""
from __future__ import annotations

import colorsys
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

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


def outline(img: Image.Image, color=(20, 14, 10, 255)) -> Image.Image:
    """Contorno de 1px em volta dos pixels opacos (estilo pixel art)."""
    alpha = img.split()[3].point(lambda a: 255 if a > 0 else 0)
    grown = alpha.filter(ImageFilter.MaxFilter(3))
    ring = Image.new("RGBA", img.size, color)
    out = blank(*img.size)
    out.paste(ring, (0, 0), grown)
    out.alpha_composite(img)
    return out


def shade_noise(img: Image.Image, rng: random.Random, amount: int = 10) -> Image.Image:
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            d = rng.randint(-amount, amount)
            px[x, y] = (max(0, min(255, r + d)), max(0, min(255, g + d)), max(0, min(255, b + d)), a)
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


# ---------------------------------------------------------------- items

ITEMS = {
    "gold_coin": "item/gold/gold_pile_3.png",
    "bone": "item/food/bone.png",
    "wolf_pelt": "item/armor/torso/animal_skin_1_new.png",
    "small_health_potion": "item/potion/pink.png",
    "health_potion": "item/potion/ruby_new.png",
    "small_mana_potion": "item/potion/sky_blue.png",
    "mana_potion": "item/potion/brilliant_blue_new.png",
    "stamina_potion": "item/potion/emerald.png",
    "iron_sword": "item/weapon/long_sword_1_new.png",
    "battle_axe": "item/weapon/battle_axe_1.png",
    "oak_staff": "item/weapon/quarterstaff_new.png",
    "arcane_staff": "item/staff/staff_5.png",
    "short_bow": "item/weapon/ranged/bow_1.png",
    "elven_bow": "item/weapon/ranged/longbow.png",
    "leather_armor": "item/armor/torso/leather_armor_1.png",
    "chain_mail": "item/armor/torso/chain_mail_1.png",
    "plate_armor": "item/armor/torso/plate_mail_1.png",
    "mage_robe": "item/armor/torso/robe_2_new.png",
    "leather_cap": "item/armor/headgear/cap_1.png",
    "iron_helmet": "item/armor/headgear/helmet_1.png",
    "wizard_hat": "item/armor/headgear/wizard_hat_1.png",
    "wooden_shield": "item/armor/shields/buckler_1_new.png",
    "iron_shield": "item/armor/shields/shield_1.png",
    "lost_amulet": "item/amulet/face_1_gold.png",
    "scroll_fire_bolt": "item/scroll/scroll-red.png",
    "scroll_ice_lance": "item/scroll/scroll-blue.png",
    "scroll_whirlwind": "item/scroll/scroll-grey.png",
    "scroll_holy_arrow": "item/scroll/scroll-yellow.png",
    "scroll_great_heal": "item/scroll/scroll-green.png",
}


def build_items() -> None:
    for item_id, rel in ITEMS.items():
        save(src(rel), f"sprites/items/{item_id}.png", f"DCSS {rel}")
    rusty = tint(src("item/weapon/long_sword_1_new.png"), (170, 90, 40), 0.55)
    save(rusty, "sprites/items/rusty_sword.png", "DCSS item/weapon/long_sword_1_new.png (recolor ferrugem)")
    hide = hue_shift(src("item/armor/torso/animal_skin_2_new.png"), 70, 0.8, 0.9)
    save(hide, "sprites/items/troll_hide.png", "DCSS item/armor/torso/animal_skin_2_new.png (recolor)")
    essence = tint(src("item/misc/misc_orb.png"), (120, 40, 190), 0.85)
    save(essence, "sprites/items/dark_essence.png", "DCSS item/misc/misc_orb.png (recolor)")
    rng = random.Random(1234)
    for item_id, fn in PROC_ITEMS.items():
        save(fn(rng), f"sprites/items/{item_id}.png", "procedural (tools/build_assets.py)")


def _rat_tail(rng):
    img = blank()
    d = ImageDraw.Draw(img)
    pts = [(6, 24), (9, 22), (12, 21), (15, 21), (18, 19), (20, 16), (22, 12), (25, 9), (27, 8)]
    d.line(pts, fill=(214, 150, 150, 255), width=3)
    d.line(pts[4:], fill=(196, 128, 130, 255), width=2)
    d.ellipse((3, 21, 9, 27), fill=(120, 96, 90, 255))  # base peluda
    return outline(shade_noise(img, rng, 6))


def _spider_silk(rng):
    img = blank()
    d = ImageDraw.Draw(img)
    d.ellipse((7, 9, 25, 25), fill=(226, 226, 234, 255))
    for i in range(6):
        y = 11 + i * 2.4
        d.arc((7, int(y) - 6, 25, int(y) + 6), 200, 340, fill=(176, 176, 192, 255))
    d.line([(24, 13), (28, 7), (29, 4)], fill=(240, 240, 248, 255), width=1)
    return outline(img, (60, 60, 72, 255))


def _bat_wing(rng):
    img = blank()
    d = ImageDraw.Draw(img)
    d.polygon([(4, 10), (16, 6), (28, 10), (26, 16), (22, 14), (19, 20), (16, 16), (13, 22), (10, 16), (6, 18)],
              fill=(92, 64, 70, 255))
    d.line([(4, 10), (16, 6), (28, 10)], fill=(140, 104, 104, 255), width=2)
    for x in (10, 16, 22):
        d.line([(16, 7), (x, 18)], fill=(64, 42, 48, 255))
    return outline(shade_noise(img, rng, 5))


def _slime_gel(rng):
    img = blank()
    d = ImageDraw.Draw(img)
    d.ellipse((6, 12, 26, 27), fill=(76, 184, 72, 230))
    d.ellipse((10, 8, 22, 20), fill=(96, 206, 88, 235))
    d.ellipse((12, 11, 16, 15), fill=(214, 255, 200, 255))
    d.point((19, 20), fill=(214, 255, 200, 255))
    return outline(img, (24, 70, 26, 255))


def _goblin_ear(rng):
    img = blank()
    d = ImageDraw.Draw(img)
    d.polygon([(6, 22), (10, 14), (18, 8), (28, 4), (22, 14), (16, 22), (10, 25)], fill=(120, 150, 70, 255))
    d.polygon([(10, 21), (13, 15), (19, 11), (23, 9), (19, 15), (14, 21)], fill=(170, 110, 100, 255))
    return outline(shade_noise(img, rng, 6))


def _orc_tusk(rng):
    img = blank()
    d = ImageDraw.Draw(img)
    pts = [(8, 26), (10, 20), (13, 14), (17, 9), (22, 6), (26, 5), (23, 9), (19, 14), (16, 20), (14, 27)]
    d.polygon(pts, fill=(232, 222, 190, 255))
    d.line([(10, 24), (14, 16), (19, 10), (24, 6)], fill=(250, 246, 226, 255))
    d.rectangle((7, 25, 15, 28), fill=(130, 96, 70, 255))
    return outline(img, (60, 50, 36, 255))


def _healing_herb(rng):
    img = blank()
    d = ImageDraw.Draw(img)
    d.line([(16, 28), (16, 10)], fill=(70, 120, 40, 255), width=2)
    for (x0, y0, x1, y1) in ((6, 12, 16, 18), (16, 8, 26, 14), (7, 20, 16, 25), (16, 17, 25, 22)):
        d.ellipse((x0, y0, x1, y1), fill=(84, 170, 70, 255))
    d.ellipse((13, 4, 19, 10), fill=(240, 240, 255, 255))
    d.point((16, 7), fill=(250, 210, 60, 255))
    return outline(shade_noise(img, rng, 8), (22, 50, 20, 255))


def _sealed_letter(rng):
    img = blank()
    d = ImageDraw.Draw(img)
    d.rectangle((4, 9, 28, 25), fill=(232, 216, 176, 255))
    d.line([(4, 9), (16, 18), (28, 9)], fill=(176, 156, 116, 255), width=1)
    d.ellipse((13, 15, 19, 21), fill=(176, 30, 36, 255))
    d.point((15, 17), fill=(230, 90, 90, 255))
    return outline(img, (70, 56, 36, 255))


PROC_ITEMS = {
    "rat_tail": _rat_tail,
    "spider_silk": _spider_silk,
    "bat_wing": _bat_wing,
    "slime_gel": _slime_gel,
    "goblin_ear": _goblin_ear,
    "orc_tusk": _orc_tusk,
    "healing_herb": _healing_herb,
    "sealed_letter": _sealed_letter,
}


# ---------------------------------------------------------------- fx / spells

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

    spells = {
        "magic_bolt": "gui/spells/conjuration/magic_dart.png",
        "arrow_shot": "gui/spells/earth/stone_arrow_new.png",
        "heal_self": "gui/spells/poison/cure_poison_new.png",
        "fire_bolt": "gui/spells/fire/bolt_of_fire_new.png",
        "ice_lance": "gui/spells/ice/throw_icicle_new.png",
        "whirlwind": "gui/spells/air/tornado.png",
        "great_heal": "gui/spells/necromancy/regeneration_new.png",
    }
    for spell_id, rel in spells.items():
        save(src(rel), f"sprites/spells/{spell_id}.png", f"DCSS {rel}")
    holy_icon = tint(src("gui/spells/earth/stone_arrow_new.png"), (255, 225, 110), 0.6)
    save(holy_icon, "sprites/spells/holy_arrow.png", "DCSS gui/spells/earth/stone_arrow_new.png (recolor)")


# ---------------------------------------------------------------- tiles

def _wood_floor(rng: random.Random, dark: bool) -> Image.Image:
    base = (122, 84, 50) if not dark else (100, 68, 40)
    img = Image.new("RGBA", (T, T), base + (255,))
    d = ImageDraw.Draw(img)
    for row in range(4):
        y0 = row * 8
        d.line([(0, y0), (T - 1, y0)], fill=(70, 46, 26, 255))
        off = rng.randint(4, 26)
        d.line([(off, y0), (off, y0 + 7)], fill=(70, 46, 26, 255))
        for _ in range(3):
            x = rng.randint(0, T - 6)
            d.line([(x, y0 + rng.randint(2, 6)), (x + rng.randint(3, 6), y0 + rng.randint(2, 6))],
                   fill=(140, 98, 60, 255))
    return shade_noise(img, rng, 6)


def _lighten(img: Image.Image) -> Image.Image:
    """Clareia linearmente (mantém o contraste das juntas) e esquenta um pouco."""
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            px[x, y] = (min(255, 92 + int(r * 1.7)), min(255, 88 + int(g * 1.7)), min(255, 80 + int(b * 1.7)), a)
    return out


def _on(base: Image.Image, top: Image.Image) -> Image.Image:
    out = base.copy()
    out.alpha_composite(top)
    return out


def _green_tree(rel: str) -> Image.Image:
    tree = src(rel)
    # Copa amarela -> verde. Tronco (marrom/escuro, saturação/valor baixos)
    # fica quase igual porque o hue shift mexe pouco em tons escuros.
    out = tree.copy()
    px = out.load()
    for y in range(T):
        for x in range(T):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if 0.09 < h < 0.2 and s > 0.35 and v > 0.3:  # folhagem amarela
                h = 0.29 + (h - 0.13) * 0.5
                s = min(1.0, s * 0.85)
                v = v * 0.78
            r2, g2, b2 = colorsys.hsv_to_rgb(h, s, v)
            px[x, y] = (int(r2 * 255), int(g2 * 255), int(b2 * 255), a)
    return out


# Layout do atlas world_tiles.png: (col, row) -> (nome, colisão?)
# O tools/build_town_tiles.gd usa os MESMOS nomes/coords — mantenha em sincronia.
TILE_COLS = 8


def build_tiles() -> list[tuple[int, int, str, bool]]:
    rng = random.Random(42)
    grass = [src(f"dungeon/floor/grass/grass_{i}_new.png") for i in range(3)]
    tiles: list[tuple[str, Image.Image, bool]] = [
        # Linha 0 — chão externo
        ("grass_0", grass[0], False),
        ("grass_1", grass[1], False),
        ("grass_2", grass[2], False),
        ("grass_flowers_red", src("dungeon/floor/grass/grass_flowers_red_1_new.png"), False),
        ("grass_flowers_yellow", src("dungeon/floor/grass/grass_flowers_yellow_2_new.png"), False),
        ("grass_flowers_blue", src("dungeon/floor/grass/grass_flowers_blue_1_new.png"), False),
        ("dirt_0", src("dungeon/floor/grass/grass_full_new.png"), False),
        ("dirt_1", src("dungeon/floor/grass/grass_full_old.png"), False),
        # Linha 1 — pisos de cidade / água
        # Piso da praça: o rect_gray do pack é escuro demais pra cidade de
        # dia — clareado.
        ("paving_0", _lighten(src("dungeon/floor/rect_gray_0_new.png")), False),
        ("paving_1", _lighten(src("dungeon/floor/rect_gray_1_new.png")), False),
        ("wood_0", _wood_floor(rng, False), False),
        ("wood_1", _wood_floor(rng, True), False),
        ("limestone", src("dungeon/floor/limestone_0.png"), False),
        ("shallow_water", src("dungeon/water/shallow_water.png"), False),
        ("deep_water", src("dungeon/water/deep_water.png"), True),
        ("deep_water_1", src("dungeon/water/deep_water_2.png"), True),
        # Linha 2 — paredes (todas com colisão)
        ("town_wall_0", src("dungeon/wall/stone_brick_1.png"), True),
        ("town_wall_1", src("dungeon/wall/stone_brick_2.png"), True),
        ("house_wall_0", src("dungeon/wall/brick_brown_0.png"), True),
        ("house_wall_1", src("dungeon/wall/brick_brown_1.png"), True),
        ("stone_wall_0", src("dungeon/wall/stone_gray_0.png"), True),
        ("stone_wall_1", src("dungeon/wall/stone_gray_1.png"), True),
        ("brick_gray_0", src("dungeon/wall/brick_gray_0.png"), True),
        ("brick_gray_1", src("dungeon/wall/brick_gray_1.png"), True),
        # Linha 3 — dungeon (próxima rodada)
        ("dungeon_floor_0", src("dungeon/floor/grey_dirt_0_new.png"), False),
        ("dungeon_floor_1", src("dungeon/floor/grey_dirt_1_new.png"), False),
        ("crypt_floor_0", src("dungeon/floor/tomb_0_new.png"), False),
        ("crypt_floor_1", src("dungeon/floor/tomb_1_new.png"), False),
        ("dungeon_wall_0", src("dungeon/wall/stone_dark_0.png"), True),
        ("dungeon_wall_1", src("dungeon/wall/stone_dark_1.png"), True),
        ("crypt_wall_0", src("dungeon/wall/catacombs_0.png"), True),
        ("door_closed", src("dungeon/doors/closed_door.png"), True),
        # Linha 4 — objetos (fundo transparente; camada Objects)
        ("tree_0", _green_tree("dungeon/trees/tree_1_yellow.png"), True),
        ("tree_1", _green_tree("dungeon/trees/tree_2_yellow.png"), True),
        ("bush_0", src("monster/fungi_plants/bush_2.png"), False),
        ("bush_1", src("monster/fungi_plants/bush_3.png"), False),
        ("fountain", src("dungeon/sparkling_fountain.png"), True),
        ("statue", src("dungeon/statues/statue_ancient_hero.png"), True),
        ("crate", src("dungeon/large_box.png"), True),
        ("door_open", src("dungeon/doors/open_door.png"), False),
        # Linha 5 — mais objetos
        ("stump", src("dungeon/statues/granite_stump_new.png"), True),
        ("torch", src("dungeon/wall/torches/torch_0.png"), False),
        ("chest", src("dungeon/chest.png"), True),
        ("dead_tree", src("dungeon/trees/mangrove_1.png"), True),
    ]
    rows = (len(tiles) + TILE_COLS - 1) // TILE_COLS
    atlas = blank(TILE_COLS * T, rows * T)
    layout = []
    for i, (name, img, solid) in enumerate(tiles):
        c, r = i % TILE_COLS, i // TILE_COLS
        atlas.alpha_composite(img, (c * T, r * T))
        layout.append((c, r, name, solid))
    path = os.path.join(OUT, "tiles", "world_tiles.png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    atlas.save(path)
    PROVENANCE.append(("tiles/world_tiles.png",
                       "DCSS dungeon/* + monster/fungi_plants/bush_* (árvores recoloridas) + wood_0/wood_1 procedurais"))
    return layout


def main() -> None:
    global DCSS
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    DCSS = sys.argv[1]
    build_mobs()
    build_dolls()
    build_items()
    build_fx()
    layout = build_tiles()
    print("Atlas world_tiles.png:")
    for c, r, name, solid in layout:
        print(f"  ({c},{r}) {name}{' [colisão]' if solid else ''}")
    print("\nArquivos gerados:")
    for rel, origin in PROVENANCE:
        print(f"  {rel}: {origin}")


if __name__ == "__main__":
    main()
