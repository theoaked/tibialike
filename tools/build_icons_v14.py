"""Ícones da v14 (Agente G) — 0 gerações no PixelLab, só composição de
ícones que já existem no projeto (arte própria, ver assets/CREDITS.md).

    python tools/build_icons_v14.py [--preview <pasta>]

  assets/sprites/items/iron_mace.png   Martelo de Ferro (martelo de UMA mão):
      o ícone do iron_warhammer com o cabo encurtado — a parte de cima
      (cabeça + começo do cabo) desce 4 px na diagonal do cabo e cobre o
      trecho do meio; depois o desenho é recentralizado.
  assets/sprites/spells/punch.png      Soco: o punho do ícone da Palma
      Refletora (sem os arcos) mais as linhas de velocidade da Rajada de
      Golpes.

As variações por cor do martelo (grove_mace, bronze_mace...) saem do
tools/build_item_variants.py (base iron_mace). Requer Pillow.
"""
from __future__ import annotations

import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ITEMS = os.path.join(ROOT, "assets", "sprites", "items")
SPELLS = os.path.join(ROOT, "assets", "sprites", "spells")

# Cabo do iron_warhammer: diagonal (1, -1); s = x - y cresce para a cabeça.
SPLIT_S = -8      # pixels com x - y >= SPLIT_S sobem/descem junto com a cabeça
SHORTEN = 4       # px (em x e em y) que a cabeça desce pelo cabo
ARC = (0xff, 0xfa, 0xd2)       # arcos da Palma Refletora (some)
SPEED = (0xfa, 0xff, 0xff)     # linhas de velocidade da Rajada


def _centered(img: Image.Image) -> Image.Image:
	bb = img.getbbox()
	out = Image.new("RGBA", img.size)
	crop = img.crop(bb)
	out.paste(crop, ((img.width - crop.width) // 2, (img.height - crop.height) // 2))
	return out


def mace_icon() -> Image.Image:
	src = Image.open(os.path.join(ITEMS, "iron_warhammer.png")).convert("RGBA")
	low = Image.new("RGBA", src.size)
	high = Image.new("RGBA", src.size)
	for y in range(src.height):
		for x in range(src.width):
			p = src.getpixel((x, y))
			if p[3] == 0:
				continue
			(high if x - y >= SPLIT_S else low).putpixel((x, y), p)
	out = Image.new("RGBA", src.size)
	out.alpha_composite(low)
	moved = Image.new("RGBA", src.size)
	moved.paste(high, (-SHORTEN, SHORTEN))
	out.alpha_composite(moved)
	return _centered(out)


def punch_icon() -> Image.Image:
	palm = Image.open(os.path.join(SPELLS, "monk_counter_palm.png")).convert("RGBA")
	flurry = Image.open(os.path.join(SPELLS, "monk_flurry.png")).convert("RGBA")
	fist = Image.new("RGBA", palm.size)
	for y in range(palm.height):
		for x in range(palm.width):
			p = palm.getpixel((x, y))
			if p[3] and p[:3] != ARC:
				fist.putpixel((x, y), p)
	fist = fist.crop(fist.getbbox())
	lines = Image.new("RGBA", flurry.size)
	for y in range(flurry.height):
		for x in range(flurry.width):
			p = flurry.getpixel((x, y))
			if p[3] and p[:3] == SPEED:
				lines.putpixel((x, y), p)
	lines = lines.crop(lines.getbbox())
	out = Image.new("RGBA", palm.size)
	gap = 2
	w = lines.width + gap + fist.width
	x0 = (out.width - w) // 2
	y0 = (out.height - fist.height) // 2
	out.alpha_composite(fist, (x0 + lines.width + gap, y0))
	# linhas na altura do meio do punho
	out.alpha_composite(lines, (x0, y0 + (fist.height - lines.height) // 2))
	return out


def main() -> None:
	args = sys.argv[1:]
	prev = args[args.index("--preview") + 1] if "--preview" in args else None
	icons = {os.path.join(ITEMS, "iron_mace.png"): mace_icon(),
			 os.path.join(SPELLS, "punch.png"): punch_icon()}
	for path, img in icons.items():
		img.save(path)
		print("ok", os.path.relpath(path, ROOT))
	if prev:
		os.makedirs(prev, exist_ok=True)
		row = Image.new("RGBA", (40 * len(icons), 32), (60, 60, 70, 255))
		for i, img in enumerate(icons.values()):
			row.alpha_composite(img, (i * 40, 0))
		row.resize((row.width * 8, row.height * 8), Image.NEAREST).save(os.path.join(prev, "icons_v14.png"))


if __name__ == "__main__":
	main()
