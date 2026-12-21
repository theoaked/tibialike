"""Ícones das magias de perks da rodada v3 (assets/sprites/spells/<id>.png),
a partir do pack CC0 "Dungeon Crawl Stone Soup Full" — o mesmo zip de
tools/build_assets.py (https://opengameart.org/content/dungeon-crawl-32x32-tiles).

Uso (na raiz do repo):
    pip install pillow
    python tools/build_spell_icons_v3.py "<caminho>/Dungeon Crawl Stone Soup Full"

Determinístico: rodar de novo sobrescreve os PNGs com o mesmo resultado.
Magias de projétil reaproveitam o sprite de FX de outra magia via campo
`fx` do spells.json (ex: triple_shot usa fx/arrow_shot.png), então só os
ícones da barra são gerados aqui.
"""
import colorsys
import os
import sys

from PIL import Image

# spell_id -> (arquivo de origem relativo ao pack, ajuste)
ICONS = {
    "ground_slam": ("gui/spells/earth/shatter_new.png", None),
    "battle_cry": ("gui/spells/enchantment/berserker_rage_new.png", None),
    "iron_skin": ("gui/spells/earth/stoneskin_new.png", ("hue", 210.0, 0.25)),
    "frost_nova": ("gui/spells/ice/ozocubus_refrigeration_new.png", None),
    "meteor": ("gui/spells/fire/fire_storm_new.png", None),
    "arcane_shield": ("gui/spells/ice/condensation_shield_new.png", ("hue", 270.0, 1.0)),
    "triple_shot": ("gui/spells/poison/poison_arrow_new.png", ("hue", 45.0, 0.9)),
    "arrow_rain": ("gui/spells/earth/sandblast_new.png", ("hue", 42.0, 0.8)),
    "blessing": ("gui/spells/summoning/mass_abjuration.png", ("hue", 50.0, 0.9)),
}


def _adjust(img: Image.Image, adj) -> Image.Image:
    """("hue", graus, fator de saturação): recolore os pixels saturados;
    pixels quase cinza (moldura/fundo do ícone) ficam como estão."""
    if adj is None:
        return img
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if adj[0] == "hue" and s > 0.12:
                h, s = adj[1] / 360.0, min(1.0, s * adj[2])
            r2, g2, b2 = colorsys.hsv_to_rgb(h, s, v)
            px[x, y] = (int(r2 * 255), int(g2 * 255), int(b2 * 255), a)
    return img


def main() -> None:
    src_root = sys.argv[1]
    out_dir = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sprites", "spells")
    for spell_id, (rel, adj) in ICONS.items():
        img = Image.open(os.path.join(src_root, rel)).convert("RGBA")
        _adjust(img, adj).save(os.path.join(out_dir, spell_id + ".png"))
        print(spell_id, "<-", rel)


if __name__ == "__main__":
    main()
