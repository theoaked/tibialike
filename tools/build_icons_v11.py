"""Ícones 32x32 das armas novas da v11 (classes de armas).

    python tools/build_icons_v11.py <pasta_dos_candidatos>

Os ícones são arte própria gerada com o PixelLab em 2026-12-23: UM lote de
`create_1_direction_object` (64 candidatos de 32x32, 10 gerações; objeto
`d21bf202-d9a0-4d96-a14c-55f82ee252c8`), com 4 ícones da v5 (iron_sword,
battle_axe, arcane_staff, iron_shield) como referência de estilo e uma
descrição por candidato. Baixe os candidatos como `cNN.png` (NN = índice) na
pasta indicada; este script copia o escolhido de cada item (PICKS) para
assets/sprites/items/<id>.png, zerando alfa parcial (pixel art sem
semitransparência). Requer Pillow.
"""
from __future__ import annotations

import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ICON_DIR = os.path.join(ROOT, "assets", "sprites", "items")

# id do item -> índice do candidato no lote
PICKS = {
	"rusty_dagger": 0, "iron_dagger": 1, "shadow_fang": 2,
	"ashigaru_katana": 28, "moonlit_katana": 52,
	"hunting_spear": 30, "iron_spear": 6, "dragoon_spear": 7,
	"hatchet": 33, "bearded_axe": 8, "runic_axe": 35,
	"apprentice_wand": 36, "ember_wand": 37, "void_wand": 13,
	"knight_longsword": 39,
	"war_maul": 40, "iron_warhammer": 56, "thunder_hammer": 17,
	"tower_shield": 18, "bastion_shield": 19,
	"apprentice_tome": 20, "frost_orb": 21, "ember_stone": 22, "necro_tome": 23, "sun_relic": 49,
}


def main() -> None:
	if len(sys.argv) != 2:
		sys.exit(__doc__)
	src = sys.argv[1]
	for item, idx in PICKS.items():
		im = Image.open(os.path.join(src, "c%02d.png" % idx)).convert("RGBA")
		px = im.load()
		for y in range(im.height):
			for x in range(im.width):
				r, g, b, a = px[x, y]
				px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
		im.save(os.path.join(ICON_DIR, item + ".png"))
		print(item, "<- candidato", idx, im.getbbox())


if __name__ == "__main__":
	main()
