"""Ícones 32x32 dos 15 itens base dos slots novos da v12.

    python tools/build_icons_v12.py <pasta_dos_candidatos> [--out <pasta>]

Os ícones são arte própria gerada com o PixelLab em 2026-12-23: UM lote de
`create_1_direction_object` (64 candidatos de 32x32, 10 gerações; objeto
`d27ad6ca-ba96-4728-a94a-92c34a1dc292`), com 4 ícones da v5 (leather_armor,
plate_armor, leather_cap, iron_helmet) como referência de estilo e uma
descrição por candidato (4 por item). Baixe os candidatos como `cNN.png`
(NN = índice) na pasta indicada; este script copia o escolhido de cada item
(PICKS) para assets/sprites/items/<id>.png, zerando alfa parcial (pixel art
sem semitransparência). Requer Pillow.
"""
from __future__ import annotations

import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_item_variants import ICON_DIR, opaque_only  # noqa: E402

# id do item -> índice do candidato no lote
PICKS = {
	"cloth_pants": 1, "leather_pants": 4, "plate_greaves": 9,
	"leather_boots": 12, "iron_boots": 18, "swift_boots": 20,
	"leather_gloves": 24, "iron_gauntlets": 28, "silk_gloves": 33,
	"leather_pauldrons": 36, "iron_pauldrons": 42, "arcane_mantle": 47,
	"rope_belt": 48, "leather_belt": 52, "warlord_belt": 56,
}


def main() -> None:
	args = sys.argv[1:]
	out = ICON_DIR
	if "--out" in args:
		i = args.index("--out")
		out = args[i + 1]
		del args[i:i + 2]
	if len(args) != 1:
		sys.exit(__doc__)
	os.makedirs(out, exist_ok=True)
	for item, idx in PICKS.items():
		im = opaque_only(Image.open(os.path.join(args[0], "c%02d.png" % idx)).convert("RGBA"))
		if im.size != (32, 32):
			sys.exit(f"{item}: candidato {idx} não é 32x32 ({im.size})")
		im.save(os.path.join(out, item + ".png"))
		print(item, "<- candidato", idx, im.getbbox())


if __name__ == "__main__":
	main()
