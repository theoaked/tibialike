"""Ícones dos equipáveis novos da rodada v3 (dungeons), a partir dos tiles
CC0 do Dungeon Crawl Stone Soup no repositório https://github.com/crawl/tiles
(pasta releases/Nov-2015 — o layout é diferente do zip usado por
build_assets.py, por isso este script separado).

Uso: python tools/build_item_icons_v3.py "<clone de crawl/tiles>/releases/Nov-2015"
Requer Pillow. Sobrescreve assets/sprites/items/<id>.png (determinístico).
"""
import colorsys
import os
import sys

from PIL import Image

# item_id -> (arquivo de origem, ajuste)
ICONS = {
    "crypt_blade": ("item/weapon/falchion2.png", None),
    "obsidian_greatsword": ("item/weapon/greatsword3.png", None),
    "bone_staff": ("item/weapon/staff_mummy.png", ("bone",)),
    "necro_staff": ("item/weapon/artefact/spwpn_staff_of_dispater.png", ("hue", 280.0, 0.7)),
    "bone_bow": ("item/weapon/ranged/shortbow3.png", ("bone",)),
    "hunter_longbow": ("item/weapon/ranged/longbow3.png", None),
    "obsidian_plate": ("item/armour/shadow_dragon_scale_mail.png", None),
    "shadow_robe": ("item/armour/robe_art2.png", ("dark",)),
    "ranger_mail": ("item/armour/scale_mail2.png", ("hue", 95.0, 0.4)),
}


def _adjust(img: Image.Image, adj) -> Image.Image:
    if adj is None:
        return img
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if adj[0] == "bone":  # marfim: quase sem saturação, puxado pro amarelo
                h, s, v = 0.11, s * 0.25, min(1.0, v * 1.05 + 0.05)
            elif adj[0] == "hue":
                h, s = (adj[1] / 360.0), s * adj[2]
            elif adj[0] == "dark":
                v = v * 0.7
            r2, g2, b2 = colorsys.hsv_to_rgb(h, s, v)
            px[x, y] = (int(r2 * 255), int(g2 * 255), int(b2 * 255), a)
    return img


def main() -> None:
    src_root = sys.argv[1]
    out_dir = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sprites", "items")
    for item_id, (rel, adj) in ICONS.items():
        img = Image.open(os.path.join(src_root, rel)).convert("RGBA")
        _adjust(img, adj).save(os.path.join(out_dir, item_id + ".png"))
        print(item_id, "<-", rel)


if __name__ == "__main__":
    main()
