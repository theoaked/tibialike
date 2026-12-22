"""Arte dos itens lendários (v7) por código — 0 gerações no PixelLab.

    python tools/build_legendaries.py            # ícones + camadas do paper doll
    python tools/build_legendaries.py --preview <pasta>   # + prévias ampliadas

Para cada lendário de `data/items.json` (`"rarity": "legendary"`) lê a
entrada de LEGENDARIES abaixo (item base + rampa de cores) e escreve:

  assets/sprites/items/<id>.png
      ícone 32x32: o ícone do item base com mapa de gradiente (luminância ->
      rampa do elemento), contorno de brilho laranja (marca de lendário) e
      faíscas nos cantos.
  assets/chars/plb_<id>.png (+ _back.png) e plb_<id>.json
      camada do paper doll. Armas/escudos: a sheet pronta da base
      (`plb_<base>`) com troca EXATA de paleta (paleta do lendário em
      `pixellab_held.LEGENDARY_HELD`: mesma arte, cores novas — o mesmo
      resultado que o `build_pixellab.py --outfit` daria). Armaduras/elmos:
      a sheet da base com mapa de gradiente por luminância (`ramp`).

Depois: `data/appearance.json` -> `"<id>": {"pl": ["plb_<id>"]}` e rodar o
Godot com `--import` para gerar os .import. Rodar de novo dá o mesmo
resultado (lê só as sheets/ícones das bases, que não mudam). Requer Pillow.
"""
from __future__ import annotations

import json
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pixellab_held  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ITEMS = os.path.join(ROOT, "data", "items.json")
ICON_DIR = os.path.join(ROOT, "assets", "sprites", "items")
CHARS = os.path.join(ROOT, "assets", "chars")

GLOW = (255, 140, 26)        # laranja lendário (ItemDB.LEGENDARY_COLOR)
SPARK = (255, 236, 170)

# id -> base (ícone e camada), rampa do ícone (escuro -> claro), e para
# armaduras/elmos a rampa da camada vestida (`ramp`) e `keep_dark` (cores
# abaixo dessa luminância ficam: contorno/sombra).
LEGENDARIES: dict[str, dict] = {
	"legend_thornfang": {"base": "iron_sword", "icon": ["#10240a", "#2f6b1a", "#5fae30", "#a8e868", "#eaffd0"]},
	"legend_elderwood_bow": {"base": "elven_bow", "icon": ["#1a2a0e", "#4a5e22", "#6fa83a", "#b0e870", "#eaffd0"]},
	"legend_druid_crown": {"base": "wizard_hat", "icon": ["#12260c", "#2c5a1a", "#4f8e2a", "#8cc850", "#e0f8b0"],
		"ramp": ["#14280c", "#24481a", "#3a6e26", "#5a9636", "#86c050", "#b8e07a"]},
	"legend_stormcaller": {"base": "arcane_staff", "icon": ["#141a40", "#2a3590", "#5a72ff", "#b4c2ff", "#ffffff"]},
	"legend_dawn_aegis": {"base": "iron_shield", "icon": ["#3a2a08", "#8a6410", "#d8a830", "#fff0a0", "#ffffff"]},
	"legend_windrunner_mail": {"base": "ranger_mail", "icon": ["#142236", "#2e5a80", "#5a9ac8", "#a8dcf4", "#f4fcff"],
		"ramp": ["#101c2c", "#1e3650", "#2e5a80", "#4a86b0", "#7ab8dc", "#c0e8f8"]},
	"legend_sunscorch": {"base": "crypt_blade", "icon": ["#3a0e04", "#a8340c", "#f07a1a", "#ffc050", "#fff4c8"]},
	"legend_dune_viper_bow": {"base": "hunter_longbow", "icon": ["#142608", "#3d6a1c", "#7ab83a", "#c8f070", "#f4ffd0"]},
	"legend_sandking_robe": {"base": "shadow_robe", "icon": ["#2a0808", "#7a1410", "#c0301c", "#e8a030", "#fff0a0"],
		"ramp": ["#200606", "#4a0e0c", "#7a1a12", "#a8301a", "#d87a28", "#f8c860"]},
	"legend_frostbite": {"base": "battle_axe", "icon": ["#0e2236", "#1f4f7a", "#5aa8e0", "#c8f0ff", "#ffffff"]},
	"legend_glacial_heart": {"base": "necro_staff", "icon": ["#0e2236", "#2a6aa0", "#7fd0ff", "#d8f6ff", "#ffffff"]},
	"legend_winter_warden": {"base": "iron_helmet", "icon": ["#141e2c", "#3a5272", "#7a9cc0", "#c8e4f8", "#ffffff"],
		"ramp": ["#121a26", "#24344a", "#3a5272", "#5c7ea4", "#90b8dc", "#d4ecfc"]},
	"legend_starfall": {"base": "obsidian_greatsword", "icon": ["#1e0604", "#6a1a08", "#e05a14", "#ffa030", "#fff4c0"]},
	"legend_void_eye": {"base": "bone_staff", "icon": ["#12081e", "#3a1f5c", "#7a4ab8", "#c890ff", "#f4e0ff"]},
	"legend_crater_heart": {"base": "obsidian_plate", "icon": ["#140404", "#3a0c06", "#8a240a", "#e86414", "#ffc860"],
		"ramp": ["#0c0404", "#240a06", "#3e1008", "#6a1c0a", "#b0400e", "#f08a20"]},
}


def _hex(c: str) -> tuple[int, int, int]:
	c = c.lstrip("#")
	return int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16)


def _lum(c) -> float:
	return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def _ramp_at(ramp: list[tuple[int, int, int]], t: float) -> tuple[int, int, int]:
	"""Cor contínua na rampa (t em 0..1)."""
	t = min(1.0, max(0.0, t))
	x = t * (len(ramp) - 1)
	i = min(len(ramp) - 2, int(x))
	f = x - i
	a, b = ramp[i], ramp[i + 1]
	return tuple(int(round(a[k] + (b[k] - a[k]) * f)) for k in range(3))


def gradient_map(img: Image.Image, ramp_hex: list[str], keep_dark: float = 0.0, steps: int = 0) -> Image.Image:
	"""Mapa de gradiente: luminância normalizada (min..max da imagem) -> rampa.
	`keep_dark`: pixels com luminância abaixo ficam (contorno). `steps` > 0
	quantiza em N tons (pixel art sem degradê)."""
	ramp = [_hex(c) for c in ramp_hex]
	px = img.load()
	w, h = img.size
	lums = [_lum(px[x, y]) for y in range(h) for x in range(w) if px[x, y][3] and _lum(px[x, y]) >= keep_dark]
	if not lums:
		return img.copy()
	lo, hi = min(lums), max(lums)
	out = img.copy()
	dst = out.load()
	cache: dict = {}
	for y in range(h):
		for x in range(w):
			p = px[x, y]
			if not p[3]:
				continue
			l = _lum(p)
			if l < keep_dark:
				continue
			key = p[:3]
			if key not in cache:
				t = (l - lo) / (hi - lo) if hi > lo else 1.0
				if steps > 0:
					t = round(t * (steps - 1)) / (steps - 1)
				cache[key] = _ramp_at(ramp, t)
			dst[x, y] = cache[key] + (p[3],)
	return out


def build_icon(lid: str, spec: dict) -> Image.Image:
	base = Image.open(os.path.join(ICON_DIR, spec["base"] + ".png")).convert("RGBA")
	img = gradient_map(base, spec["icon"], keep_dark=28.0)
	w, h = img.size
	src = img.load()
	out = img.copy()
	dst = out.load()
	# Brilho laranja: anel de 1 px (forte) + 2º anel (fraco) em volta do item.
	opaque = {(x, y) for y in range(h) for x in range(w) if src[x, y][3] > 40}
	ring1 = set()
	for (x, y) in opaque:
		for dx in (-1, 0, 1):
			for dy in (-1, 0, 1):
				n = (x + dx, y + dy)
				if 0 <= n[0] < w and 0 <= n[1] < h and n not in opaque:
					ring1.add(n)
	ring2 = set()
	for (x, y) in ring1:
		for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
			n = (x + dx, y + dy)
			if 0 <= n[0] < w and 0 <= n[1] < h and n not in opaque and n not in ring1:
				ring2.add(n)
	for p in ring1:
		dst[p] = GLOW + (170,)
	for p in ring2:
		dst[p] = GLOW + (60,)
	# Faíscas (cruz de 5 px) nos cantos livres: no máximo 2.
	placed = 0
	for cx, cy in ((4, 4), (27, 4), (27, 27), (4, 27)):
		if placed >= 2:
			break
		cross = [(cx, cy), (cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)]
		if any(c in opaque for c in cross):
			continue
		for i, c in enumerate(cross):
			dst[c] = SPARK + (255 if i == 0 else 170,)
		placed += 1
	return out


def _write_manifest(base_id: str, new_id: str) -> None:
	with open(os.path.join(CHARS, base_id + ".json"), encoding="utf-8") as fh:
		man = json.load(fh)
	for layer in man["layers"]:
		layer["texture"] = layer["texture"].replace("/" + base_id, "/" + new_id)
	with open(os.path.join(CHARS, new_id + ".json"), "w", encoding="utf-8", newline="\n") as fh:
		json.dump(man, fh, indent="\t", ensure_ascii=False)
		fh.write("\n")


def build_held_layer(lid: str) -> None:
	"""Arma/escudo: troca exata de paleta na sheet pronta da base."""
	ld = pixellab_held.LEGENDARY_HELD[lid]
	base = ld["base"]
	base_pal = pixellab_held.WEAPONS[base]["pal"]
	new_pal = pixellab_held.WEAPONS[lid]["pal"]
	remap: dict = {}
	for ch, col in base_pal.items():
		src = _hex(col)
		dst = _hex(new_pal[ch])
		if src in remap and remap[src] != dst:
			raise SystemExit(f"{lid}: cor {col} da base vira duas cores ({ch})")
		remap[src] = dst
	base_id = "plb_" + base
	new_id = "plb_" + lid
	for suffix in ("", "_back"):
		path = os.path.join(CHARS, base_id + suffix + ".png")
		if not os.path.exists(path):
			continue
		img = Image.open(path).convert("RGBA")
		px = img.load()
		for y in range(img.height):
			for x in range(img.width):
				p = px[x, y]
				if p[3] and p[:3] in remap:
					px[x, y] = remap[p[:3]] + (p[3],)
		img.save(os.path.join(CHARS, new_id + suffix + ".png"))
	_write_manifest(base_id, new_id)


def build_worn_layer(lid: str, spec: dict) -> None:
	"""Armadura/elmo: mapa de gradiente na sheet da base (por quadro não —
	a sheet inteira de uma vez, mesma luminância -> mesma cor em todo quadro)."""
	base_id = "plb_" + spec["base"]
	new_id = "plb_" + lid
	img = Image.open(os.path.join(CHARS, base_id + ".png")).convert("RGBA")
	out = gradient_map(img, spec["ramp"], keep_dark=float(spec.get("keep_dark", 14.0)), steps=len(spec["ramp"]) + 2)
	out.save(os.path.join(CHARS, new_id + ".png"))
	_write_manifest(base_id, new_id)


def preview(folder: str, ids: list[str]) -> None:
	"""Prévias ampliadas (nearest): ícones lado a lado com a base e um quadro
	parado (sul/leste) de cada camada lendária sobre o corpo base."""
	os.makedirs(folder, exist_ok=True)
	z = 6
	sheet = Image.new("RGBA", (len(ids) * 34 * z // 2 + 8, 2 * 34 * z // 2 + 8), (60, 52, 44, 255))
	for i, lid in enumerate(ids):
		base = Image.open(os.path.join(ICON_DIR, LEGENDARIES[lid]["base"] + ".png")).convert("RGBA")
		new = Image.open(os.path.join(ICON_DIR, lid + ".png")).convert("RGBA")
		s = 34 * z // 2
		sheet.alpha_composite(base.resize((32 * z // 2, 32 * z // 2), Image.NEAREST), (4 + i * s, 4))
		sheet.alpha_composite(new.resize((32 * z // 2, 32 * z // 2), Image.NEAREST), (4 + i * s, 4 + s))
	sheet.save(os.path.join(folder, "legendary_icons.png"))
	body = Image.open(os.path.join(CHARS, "plb_base.png")).convert("RGBA")
	extras = {"plb_pants": None, "plb_boots": None, "plb_hair": None, "plb_tunic": None}
	for k in extras:
		p = os.path.join(CHARS, k + ".png")
		extras[k] = Image.open(p).convert("RGBA") if os.path.exists(p) else None
	fs = 64
	# walk: linha 2 = sul, linha 3 = leste; coluna 0 = parado (ver build_pixellab)
	cells = [(0, 2), (0, 3), (0, 0)]
	tile = Image.new("RGBA", (len(ids) * len(cells) * fs, fs * 2), (60, 52, 44, 255))
	for i, lid in enumerate(ids):
		for j, (col, row) in enumerate(cells):
			box = (col * fs, row * fs, col * fs + fs, row * fs + fs)
			frame = Image.new("RGBA", (fs, fs))
			back = os.path.join(CHARS, "plb_" + lid + "_back.png")
			if os.path.exists(back):
				frame.alpha_composite(Image.open(back).convert("RGBA").crop(box))
			frame.alpha_composite(body.crop(box))
			for k in ("plb_pants", "plb_boots"):
				if extras[k] is not None:
					frame.alpha_composite(extras[k].crop(box))
			slot = json.load(open(ITEMS, encoding="utf-8"))[lid]["equip"]["slot"]
			if slot != "armor" and extras["plb_tunic"] is not None:
				frame.alpha_composite(extras["plb_tunic"].crop(box))
			if slot != "helmet" and extras["plb_hair"] is not None:
				frame.alpha_composite(extras["plb_hair"].crop(box))
			frame.alpha_composite(Image.open(os.path.join(CHARS, "plb_" + lid + ".png")).convert("RGBA").crop(box))
			x = (i * len(cells) + j) * fs
			tile.alpha_composite(frame, (x, 0))
		# linha de baixo: a base equivalente, para comparar
		base = LEGENDARIES[lid]["base"]
		for j, (col, row) in enumerate(cells):
			box = (col * fs, row * fs, col * fs + fs, row * fs + fs)
			frame = Image.new("RGBA", (fs, fs))
			back = os.path.join(CHARS, "plb_" + base + "_back.png")
			if os.path.exists(back):
				frame.alpha_composite(Image.open(back).convert("RGBA").crop(box))
			frame.alpha_composite(body.crop(box))
			frame.alpha_composite(Image.open(os.path.join(CHARS, "plb_" + base + ".png")).convert("RGBA").crop(box))
			tile.alpha_composite(frame, ((i * len(cells) + j) * fs, fs))
	tile = tile.resize((tile.width * 4, tile.height * 4), Image.NEAREST)
	# 3 lendários por imagem (legível)
	n = 3 * len(cells) * fs * 4
	for k in range(0, tile.width, n):
		tile.crop((k, 0, min(tile.width, k + n), tile.height)).save(os.path.join(folder, f"legendary_paperdoll_{k // n + 1}.png"))


def main() -> None:
	with open(ITEMS, encoding="utf-8") as fh:
		items = json.load(fh)
	ids = [i for i, d in items.items() if d.get("rarity") == "legendary"]
	missing = [i for i in ids if i not in LEGENDARIES]
	if missing:
		raise SystemExit(f"lendários sem entrada em LEGENDARIES: {missing}")
	for lid in ids:
		spec = LEGENDARIES[lid]
		build_icon(lid, spec).save(os.path.join(ICON_DIR, lid + ".png"))
		if lid in pixellab_held.LEGENDARY_HELD:
			build_held_layer(lid)
		else:
			build_worn_layer(lid, spec)
		print("ok:", lid)
	if len(sys.argv) >= 3 and sys.argv[1] == "--preview":
		preview(sys.argv[2], ids)
		print("prévias em", sys.argv[2])


if __name__ == "__main__":
	main()
