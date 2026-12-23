"""Camadas de mão das armas novas da v11 (classes de armas) — 0 gerações.

    python tools/build_weapons_v11.py <pasta_ou_zip_do_outfit> [ids...]
    python tools/build_weapons_v11.py <outfit> --out <pasta>        # testar fora do projeto
    python tools/build_weapons_v11.py <outfit> --preview <pasta>    # + prévias ampliadas

Faz o mesmo que o `build_pixellab.py --outfit` faria para estes itens, mas
SÓ para eles: copia o outfit para uma pasta temporária (o original não
muda), desenha as armas de `pixellab_held.V11_HELD` na mão do corpo base
(`pixellab_held.add_held_items(..., only=...)`) e grava apenas as sheets
`assets/chars/plb_<id>.png` (+ `_back.png`) e `plb_<id>.json` dos itens
pedidos. As sheets antigas (corpo, roupas, armas da v5-v7) não são
reescritas. Mesmo tamanho de quadro, pé e correção de pé do corpo base, então
as camadas encaixam nas sheets existentes (confira com um id antigo:
`--out <pasta> iron_sword` deve dar o mesmo PNG que está no projeto).

Facas: além de `plb_<id>` (mão direita), grava `plb_<id>_off` — a mesma faca
na mão ESQUERDA, para o dual wield (`"pl_off"` no data/appearance.json).

Sem ids: todos os itens de `pixellab_held.V11_HELD`. Depois rodar o Godot
com `--import` para gerar os .import. Requer Pillow.
"""
from __future__ import annotations

import json
import os
import shutil
import sys
import tempfile

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_pixellab as bp  # noqa: E402
import pixellab_held as ph  # noqa: E402

PREFIX = "plb"


def build(src: str, ids: list[str], out_dir: str | None = None) -> list[str]:
	folder, ztmp = bp.unpack(src)
	tmp = tempfile.TemporaryDirectory()
	work = os.path.join(tmp.name, "outfit")
	shutil.copytree(folder, work)
	with open(os.path.join(work, "outfit.json"), encoding="utf-8") as fh:
		meta = json.load(fh)
	worn = list(meta.get("items", []))
	ph.add_held_items(work, meta, only=ids)
	held = [it for it in meta["items"] if it not in worn]
	base = bp.read_layer(os.path.join(work, "bare"))
	# tamanho do quadro: o mesmo do build completo (corpo + itens vestidos + armas)
	layers = [base] + [bp.read_layer(os.path.join(work, it["folder"])) for it in meta["items"]]
	fs = bp.frame_size(layers)
	foot = bp.foot_of(base[0], fs)
	shifts = bp.foot_shifts(base[0], base[1])
	if out_dir:
		bp.OUT_DIR = out_dir
	manifest: dict = {}
	written = []
	for it in held:
		rot, anims = bp.read_layer(os.path.join(work, it["folder"]))
		sheet_id = f"{PREFIX}_{bp.slug(it['name'])}"
		bp.write_sheet(sheet_id, rot, anims, fs, it.get("z", ph.FRONT_Z), foot, manifest, shifts)
		brot, banims = bp.read_layer(os.path.join(work, it["back_folder"]))
		bp.write_sheet(sheet_id + "_back", brot, banims, fs, it.get("back_z", ph.BACK_Z), foot, manifest,
					   shifts, layer_of=sheet_id)
		written.append(sheet_id)
	bp.save_manifest(manifest)
	tmp.cleanup()
	if ztmp:
		ztmp.cleanup()
	return written


def preview(sheet_ids: list[str], out: str, chars_dir: str) -> None:
	"""Boneco (plb_base + calça + botas + túnica + cabelo) com cada arma:
	quadro parado sul/leste/norte + 2 quadros do golpe leste e sul, ampliado 4x."""
	os.makedirs(out, exist_ok=True)

	def _find(name):
		p = os.path.join(chars_dir, name)
		return p if os.path.exists(p) else os.path.join(bp.ROOT, "assets", "chars", name)

	def sheet(sid):
		with open(_find(sid + ".json"), encoding="utf-8") as fh:
			return json.load(fh)

	def frame(sid, anim, row, col):
		m = sheet(sid)
		frames = []
		for layer in m["layers"]:
			x, y, fs, cols, rows = layer["anims"][anim]
			tex = Image.open(_find(os.path.basename(layer["texture"]))).convert("RGBA")
			r = min(row, rows - 1)
			frames.append((layer["z"], tex.crop((x + col * fs, y + r * fs, x + (col + 1) * fs, y + (r + 1) * fs))))
		return frames

	body = ["plb_base", "plb_pants", "plb_boots", "plb_tunic", "plb_hair"]
	# linhas: 0 norte, 1 oeste, 2 sul, 3 leste
	poses = [("walk", 2, 0), ("walk", 3, 0), ("walk", 0, 0), ("slash", 3, 2), ("slash", 3, 4),
			 ("slash", 2, 3), ("spellcast", 2, 3), ("walk", 1, 0)]
	S = 4
	for sid in sheet_ids:
		extra = [sid]
		if sid.endswith("_off"):
			extra = [sid[:-4], sid]  # dual wield: faca nas duas mãos
		cells = []
		for anim, row, col in poses:
			layers = []
			for i, part in enumerate(body + extra):
				for z, im in frame(part, anim, row, col):
					layers.append((z, i, im))
			layers.sort(key=lambda t: (t[0], t[1]))
			c = Image.new("RGBA", layers[0][2].size, (96, 110, 90, 255))
			for _, _, im in layers:
				c.alpha_composite(im)
			cells.append(c.resize((c.width * S, c.height * S), Image.NEAREST))
		w = sum(c.width for c in cells)
		img = Image.new("RGBA", (w, cells[0].height), (0, 0, 0, 255))
		x = 0
		for c in cells:
			img.paste(c, (x, 0))
			x += c.width
		img.save(os.path.join(out, sid + ".png"))


def main() -> None:
	args = sys.argv[1:]
	if not args:
		sys.exit(__doc__)
	src = args.pop(0)
	out_dir = prev = None
	if "--out" in args:
		i = args.index("--out")
		out_dir = args[i + 1]
		del args[i:i + 2]
	if "--preview" in args:
		i = args.index("--preview")
		prev = args[i + 1]
		del args[i:i + 2]
	ids = args or list(ph.V11_HELD)
	written = build(src, ids, out_dir)
	if prev:
		preview(written, prev, out_dir or bp.OUT_DIR)


if __name__ == "__main__":
	main()
