"""Gerador de variações de item por cor (v12) — 0 gerações no PixelLab.

Faz um item novo a partir de um item que já existe, só trocando as cores:

  assets/sprites/items/<novo_id>.png          ícone 32x32 (do ícone da base)
  assets/chars/plb_<novo_id>.png (+ _back,     camada(s) do paper doll (das
       _off, _off_back) e plb_<novo_id>.json   sheets plb_<base>*, se existirem)

e imprime a entrada do data/appearance.json (com --appearance, grava).

USO
    python tools/build_item_variants.py                   # todas as entradas de tools/item_variants.json
    python tools/build_item_variants.py ids...            # só essas entradas
    python tools/build_item_variants.py --appearance      # + grava "pl"/"pl_off" no data/appearance.json
    python tools/build_item_variants.py --examples --out <pasta>
        # os exemplos de EXAMPLES (abaixo) numa pasta de teste, fora do projeto
    python tools/build_item_variants.py --spec <arquivo.json> --out <pasta>
        # outro arquivo de especificação / outra pasta de saída
    python tools/build_item_variants.py ... --preview <pasta>
        # contato ampliado: ícone base x novo + boneco parado (sul/leste/norte)

Depois de gerar no projeto: rodar o Godot com `--import` (2x) para os .import.
Os ids NOVOS precisam existir no data/items.json (isso é da fase 2 / regras);
este script só faz a arte e a entrada do appearance.json.

ESPECIFICAÇÃO (tools/item_variants.json; chave = id novo; "_doc" é ignorada)

    "deer_leather_boots": {"base": "leather_boots",
                           "ramp": ["#2a1a10", "#4a3020", "#6e4c30", "#94704a", "#c0a070"]}

  base        id do item existente (ícone assets/sprites/items/<base>.png e,
              se houver, as sheets assets/chars/plb_<base>*.png)
  ramp        rampa escuro -> claro (hex). Mapa de gradiente por luminância:
              a luminância de cada cor (normalizada no min..max da imagem)
              vira a cor da rampa na mesma posição. Vale para ícone e camada,
              a menos que `icon_ramp` / `layer_ramp` digam outra coisa.
  gray_ramp   (opcional) rampa só para os pixels quase cinza (saturação <
              `gray_sat`, padrão 0.18): metal (fivela, rebite, lâmina) fica
              com outra cor que o couro/tecido. Sem ela, o cinza vai para a
              `ramp` também.
  keep_dark   (opcional, padrão 24) luminância abaixo da qual a cor fica
              como está (contorno escuro e sombra mais funda).
  steps       (opcional) quantiza a rampa em N tons (pixel art sem degradê).
              Padrão: nº de cores da rampa + 2.
  palette     (opcional) troca EXATA de cores na camada, {"#de": "#para"} —
              para armas/escudos desenhados à mão (`pixellab_held.WEAPONS`),
              que têm poucas cores. Também aceita a letra da paleta da arma
              base no lugar do hex de origem: {"B": "#5a9ac8"} troca a cor
              `pal["B"]` da arma base. Cores fora do mapa ficam iguais.
              Com `palette` a camada NÃO passa pelo mapa de gradiente.
  icon_pixellab (opcional, v12) candidato cNN do lote PixelLab: o ícone NÃO é
              gerado aqui (vem de tools/build_items_v12.py --cands); só a camada.
  icon_ramp / icon_gray_ramp / layer_ramp / layer_gray_ramp
              (opcionais) rampas diferentes para ícone e camada.

EXEMPLOS (funcionando; `--examples --out <pasta>` gera os três):
  - "deer_leather_boots": Botas de Couro de Cervo — camada e ícone das
    leather_boots (v12) com rampa de couro claro de cervo.
  - "glacial_greaves": Grevas Glaciais — plate_greaves com rampa azul gelo
    e o metal (cinza) num azul mais claro.
  - "obsidian_dagger": Adaga de Obsidiana — iron_dagger (arma desenhada,
    tem `_off` para o dual wield): troca exata de paleta na camada pelas
    letras da paleta da adaga (`pixellab_held.V11_HELD`) e rampa no ícone.

Requer Pillow.
"""
from __future__ import annotations

import colorsys
import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOLS = os.path.dirname(os.path.abspath(__file__))
ICON_DIR = os.path.join(ROOT, "assets", "sprites", "items")
CHARS = os.path.join(ROOT, "assets", "chars")
APPEARANCE = os.path.join(ROOT, "data", "appearance.json")
SPEC = os.path.join(TOOLS, "item_variants.json")
SUFFIXES = ("", "_back", "_off", "_off_back")

EXAMPLES: dict[str, dict] = {
	"deer_leather_boots": {"base": "leather_boots",
		"ramp": ["#2a1a10", "#4a3020", "#6e4c30", "#94704a", "#c0a070", "#e0c898"]},
	"glacial_greaves": {"base": "plate_greaves",
		"ramp": ["#14243a", "#24405e", "#3a6688", "#5c92b4", "#94c4e0", "#d8f0ff"],
		"gray_ramp": ["#1c3048", "#3a6082", "#6aa0c8", "#a8d8f4", "#f0fcff"]},
	"obsidian_dagger": {"base": "iron_dagger",
		"palette": {"w": "#c8b8f0", "a": "#8a7ab0", "d": "#4a3e60", "p": "#4a3e60", "b": "#2a2238", "k": "#1a1424"},
		"icon_ramp": ["#0c0814", "#221a30", "#3e3054", "#6a5a8a", "#b0a0d8"]},
}


# ---------------------------------------------------------------------------
# Cores
# ---------------------------------------------------------------------------

def hex_rgb(c: str) -> tuple[int, int, int]:
	c = c.lstrip("#")
	return int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16)


def lum(c) -> float:
	return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def sat(c) -> float:
	return colorsys.rgb_to_hsv(c[0] / 255.0, c[1] / 255.0, c[2] / 255.0)[1]


def ramp_at(ramp: list[tuple[int, int, int]], t: float) -> tuple[int, int, int]:
	t = min(1.0, max(0.0, t))
	x = t * (len(ramp) - 1)
	i = min(len(ramp) - 2, int(x))
	f = x - i
	a, b = ramp[i], ramp[i + 1]
	return tuple(int(round(a[k] + (b[k] - a[k]) * f)) for k in range(3))


def gradient_map(img: Image.Image, ramp_hex: list[str], keep_dark: float = 24.0, steps: int = 0,
				 gray_ramp_hex: list[str] | None = None, gray_sat: float = 0.18,
				 mask: Image.Image | None = None) -> Image.Image:
	"""Mapa de gradiente por luminância (normalizada no min..max da imagem,
	separado para cinza e colorido quando há `gray_ramp_hex`). Cor com
	luminância < keep_dark fica (contorno). `steps` > 0 quantiza em N tons.
	`mask` (modo "L" ou "1", mesmo tamanho): só pixels com máscara > 0 mudam."""
	ramp = [hex_rgb(c) for c in ramp_hex]
	gramp = [hex_rgb(c) for c in gray_ramp_hex] if gray_ramp_hex else None
	steps = steps or len(ramp) + 2
	px = img.load()
	mk = mask.load() if mask is not None else None
	w, h = img.size
	colors: set = set()
	for y in range(h):
		for x in range(w):
			p = px[x, y]
			if p[3] and (mk is None or mk[x, y]):
				colors.add(p[:3])

	def is_gray(c) -> bool:
		return gramp is not None and sat(c) < gray_sat

	def bounds(sel):
		ls = [lum(c) for c in colors if lum(c) >= keep_dark and sel(c)]
		return (min(ls), max(ls)) if ls else (0.0, 1.0)

	b_col = bounds(lambda c: not is_gray(c))
	b_gray = bounds(is_gray)
	cache: dict = {}
	for c in colors:
		l = lum(c)
		if l < keep_dark:
			continue
		g = is_gray(c)
		lo, hi = b_gray if g else b_col
		t = (l - lo) / (hi - lo) if hi > lo else 1.0
		if steps > 1:
			t = round(t * (steps - 1)) / (steps - 1)
		cache[c] = ramp_at(gramp if g else ramp, t)
	out = img.copy()
	dst = out.load()
	for y in range(h):
		for x in range(w):
			p = px[x, y]
			if p[3] and p[:3] in cache and (mk is None or mk[x, y]):
				dst[x, y] = cache[p[:3]] + (p[3],)
	return out


def palette_swap(img: Image.Image, remap: dict) -> Image.Image:
	out = img.copy()
	px = out.load()
	for y in range(out.height):
		for x in range(out.width):
			p = px[x, y]
			if p[3] and p[:3] in remap:
				px[x, y] = remap[p[:3]] + (p[3],)
	return out


def resolve_palette(base: str, palette: dict) -> dict:
	"""{"#de"|letra: "#para"} -> {(r,g,b): (r,g,b)}. Letra = cor da paleta da
	arma base em pixellab_held.WEAPONS."""
	held_pal = {}
	if any(not k.startswith("#") for k in palette):
		sys.path.insert(0, TOOLS)
		import pixellab_held  # noqa: E402
		if base not in pixellab_held.WEAPONS:
			raise SystemExit(f"{base}: paleta por letra só vale para armas/escudos de pixellab_held.WEAPONS")
		held_pal = pixellab_held.WEAPONS[base]["pal"]
	out = {}
	for k, v in palette.items():
		src = k if k.startswith("#") else held_pal.get(k)
		if src is None:
			raise SystemExit(f"{base}: letra '{k}' não existe na paleta da arma ({sorted(held_pal)})")
		out[hex_rgb(src)] = hex_rgb(v)
	return out


def opaque_only(img: Image.Image) -> Image.Image:
	"""Zera alfa parcial (pixel art sem semitransparência)."""
	out = img.copy()
	px = out.load()
	for y in range(out.height):
		for x in range(out.width):
			r, g, b, a = px[x, y]
			px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
	return out


# ---------------------------------------------------------------------------
# Ícone, camadas, manifesto
# ---------------------------------------------------------------------------

def recolor(img: Image.Image, spec: dict, kind: str) -> Image.Image:
	"""kind = "icon" ou "layer"."""
	ramp = spec.get(f"{kind}_ramp", spec.get("ramp"))
	gray = spec.get(f"{kind}_gray_ramp", spec.get("gray_ramp"))
	if not ramp:
		return img.copy()
	return gradient_map(img, ramp, keep_dark=float(spec.get("keep_dark", 24.0)), steps=int(spec.get("steps", 0)),
						gray_ramp_hex=gray, gray_sat=float(spec.get("gray_sat", 0.18)))


def build_icon(new_id: str, spec: dict, icon_dir: str) -> str:
	base = spec["base"]
	src = os.path.join(ICON_DIR, base + ".png")
	if not os.path.exists(src):
		raise SystemExit(f"{new_id}: ícone da base não existe ({src})")
	img = Image.open(src).convert("RGBA")
	if not spec.get("icon_ramp") and not spec.get("ramp") and spec.get("palette"):
		img = palette_swap(img, resolve_palette(base, spec["palette"]))
	else:
		img = recolor(img, spec, "icon")
	out = os.path.join(icon_dir, new_id + ".png")
	opaque_only(img).save(out)
	return out


def write_manifest(base_sheet: str, new_sheet: str, chars_dir: str) -> dict:
	with open(os.path.join(CHARS, base_sheet + ".json"), encoding="utf-8") as fh:
		man = json.load(fh)
	for layer in man["layers"]:
		layer["texture"] = layer["texture"].replace("/" + base_sheet + ".png", "/" + new_sheet + ".png") \
			.replace("/" + base_sheet + "_back.png", "/" + new_sheet + "_back.png")
	with open(os.path.join(chars_dir, new_sheet + ".json"), "w", encoding="utf-8", newline="\n") as fh:
		json.dump(man, fh, indent="\t", sort_keys=True)
		fh.write("\n")
	return man


def build_layers(new_id: str, spec: dict, chars_dir: str) -> dict:
	"""Grava plb_<novo>{,_back,_off,_off_back}.png + manifestos. Devolve a
	entrada do appearance.json ({} se a base não tem camada)."""
	base = spec["base"]
	remap = resolve_palette(base, spec["palette"]) if spec.get("palette") else None
	entry: dict = {}
	for main in ("", "_off"):
		base_sheet = f"plb_{base}{main}"
		if not os.path.exists(os.path.join(CHARS, base_sheet + ".json")):
			continue
		new_sheet = f"plb_{new_id}{main}"
		for back in ("", "_back"):
			src = os.path.join(CHARS, base_sheet + back + ".png")
			if not os.path.exists(src):
				continue
			img = Image.open(src).convert("RGBA")
			img = palette_swap(img, remap) if remap is not None else recolor(img, spec, "layer")
			img.save(os.path.join(chars_dir, new_sheet + back + ".png"))
		write_manifest(base_sheet, new_sheet, chars_dir)
		entry["pl" if not main else "pl_off"] = [new_sheet]
	return entry


def build_variant(new_id: str, spec: dict, icon_dir: str = ICON_DIR, chars_dir: str = CHARS) -> dict:
	if "base" not in spec:
		raise SystemExit(f"{new_id}: falta 'base'")
	if not (spec.get("ramp") or spec.get("palette") or spec.get("icon_ramp") or spec.get("layer_ramp")):
		raise SystemExit(f"{new_id}: falta 'ramp' ou 'palette'")
	os.makedirs(icon_dir, exist_ok=True)
	os.makedirs(chars_dir, exist_ok=True)
	# v12 (I): ícone de forma nova vindo do PixelLab (tools/build_items_v12.py
	# --cands): só a camada é recolorida aqui.
	if not spec.get("icon_pixellab"):
		build_icon(new_id, spec, icon_dir)
	return build_layers(new_id, spec, chars_dir)


def save_appearance(entries: dict[str, dict]) -> None:
	"""Insere/atualiza as entradas em data/appearance.json. O arquivo é
	formatado à mão (uma linha por item, tab, CRLF): a edição é por linha
	dentro do bloco "items" — entrada existente é trocada no lugar, nova vai
	no fim do bloco. Confere no fim que o JSON continua válido."""
	with open(APPEARANCE, encoding="utf-8", newline="") as fh:
		text = fh.read()
	nl = "\r\n" if "\r\n" in text else "\n"
	lines = text.split(nl)
	start = next(i for i, l in enumerate(lines) if l.startswith('\t"items": {'))
	end = next(i for i in range(start + 1, len(lines)) if lines[i].startswith("\t}"))
	for k, v in entries.items():
		if not v:
			continue
		line = f'\t\t"{k}": {json.dumps(v, ensure_ascii=False)}'
		idx = next((i for i in range(start + 1, end) if lines[i].startswith(f'\t\t"{k}":')), None)
		if idx is not None:
			lines[idx] = line + ("," if lines[idx].rstrip().endswith(",") else "")
		else:
			if end - 1 > start and not lines[end - 1].rstrip().endswith(","):
				lines[end - 1] = lines[end - 1].rstrip() + ","
			lines.insert(end, line)
			end += 1
	text = nl.join(lines)
	json.loads(text)  # continua válido
	with open(APPEARANCE, "w", encoding="utf-8", newline="") as fh:
		fh.write(text)


# ---------------------------------------------------------------------------
# Prévia
# ---------------------------------------------------------------------------

BODY = ["plb_base", "plb_pants", "plb_boots", "plb_tunic", "plb_hair"]


def _sheet_layers(sheet_id: str, chars_dir: str) -> list:
	for d in (chars_dir, CHARS):
		p = os.path.join(d, sheet_id + ".json")
		if os.path.exists(p):
			man = json.load(open(p, encoding="utf-8"))
			out = []
			for l in man["layers"]:
				name = os.path.basename(l["texture"])
				tp = os.path.join(d, name) if os.path.exists(os.path.join(d, name)) else os.path.join(CHARS, name)
				out.append((l["z"], Image.open(tp).convert("RGBA"), l["anims"]))
			return out
	return []


def compose(sheets: list[str], anim: str, row: int, col: int, chars_dir: str = CHARS,
			bg=(96, 110, 90, 255)) -> Image.Image:
	"""Um quadro do boneco com as sheets dadas (ordem por z, depois pela lista)."""
	layers = []
	for i, s in enumerate(sheets):
		for z, img, anims in _sheet_layers(s, chars_dir):
			layers.append((z, i, img, anims))
	layers.sort(key=lambda t: (t[0], t[1]))
	cell = Image.new("RGBA", (64, 64), bg)
	for _, _, img, anims in layers:
		if anim not in anims:
			continue
		x, y, fs, cols, rows = anims[anim]
		r = min(row, rows - 1)
		c = min(col, cols - 1)
		cell.alpha_composite(img.crop((x + c * fs, y + r * fs, x + (c + 1) * fs, y + (r + 1) * fs)))
	return cell


def preview(ids: list[str], specs: dict, out_dir: str, icon_dir: str, chars_dir: str) -> str:
	os.makedirs(out_dir, exist_ok=True)
	S = 4
	poses = [("walk", 2, 0), ("walk", 3, 0), ("walk", 0, 0), ("slash", 3, 3)]
	w = (2 * 32 + len(poses) * 64 + 16) * S
	img = Image.new("RGBA", (w, len(ids) * 66 * S), (40, 40, 48, 255))
	for i, nid in enumerate(ids):
		y = i * 66 * S
		base = specs[nid]["base"]
		for j, (d, name) in enumerate(((ICON_DIR, base), (icon_dir, nid))):
			ic = Image.open(os.path.join(d, name + ".png")).convert("RGBA").resize((32 * S, 32 * S), Image.NEAREST)
			img.alpha_composite(ic, (j * 32 * S, y + 16 * S))
		sheets = list(BODY)
		app = build_entry_names(nid, chars_dir)
		sheets += app
		for k, (a, r, c) in enumerate(poses):
			cell = compose(sheets, a, r, c, chars_dir).resize((64 * S, 64 * S), Image.NEAREST)
			img.alpha_composite(cell, ((64 + 16 + k * 64) * S, y))
	path = os.path.join(out_dir, "variants_preview.png")
	img.save(path)
	return path


def build_entry_names(nid: str, chars_dir: str) -> list[str]:
	out = []
	for s in (f"plb_{nid}", f"plb_{nid}_off"):
		if os.path.exists(os.path.join(chars_dir, s + ".json")):
			out.append(s)
	return out


# ---------------------------------------------------------------------------

def main() -> None:
	args = sys.argv[1:]

	def opt(name):
		if name in args:
			i = args.index(name)
			v = args[i + 1]
			del args[i:i + 2]
			return v
		return None

	out = opt("--out")
	spec_path = opt("--spec") or SPEC
	prev = opt("--preview")
	examples = "--examples" in args
	write_app = "--appearance" in args
	args = [a for a in args if a not in ("--examples", "--appearance")]
	if examples:
		specs = dict(EXAMPLES)
		if not out:
			sys.exit("--examples precisa de --out <pasta> (os exemplos não são itens do jogo)")
	else:
		with open(spec_path, encoding="utf-8") as fh:
			specs = {k: v for k, v in json.load(fh).items() if not k.startswith("_")}
	ids = args or list(specs)
	unknown = [i for i in ids if i not in specs]
	if unknown:
		sys.exit(f"sem especificação: {unknown}")
	icon_dir = out or ICON_DIR
	chars_dir = out or CHARS
	entries = {}
	for nid in ids:
		entries[nid] = build_variant(nid, specs[nid], icon_dir, chars_dir)
		print(f'"{nid}": {json.dumps(entries[nid], ensure_ascii=False)},' if entries[nid] else f"{nid}: só ícone (base sem camada)")
	if write_app:
		if out:
			sys.exit("--appearance só grava no projeto (sem --out)")
		save_appearance(entries)
		print("data/appearance.json atualizado")
	if prev:
		print("prévia:", preview(ids, specs, prev, icon_dir, chars_dir))


if __name__ == "__main__":
	main()
