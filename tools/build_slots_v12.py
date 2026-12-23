"""Camadas do paper doll dos 5 slots novos da v12 (calças, botas, luvas,
ombreiras, cinto) — 15 itens base.

    python tools/build_slots_v12.py <pasta_ou_zip_do_outfit> [ids...]
    python tools/build_slots_v12.py <outfit> --out <pasta>        # testar fora do projeto

<outfit> = ZIP/pasta de equipamento do personagem base PixelLab
`5c623572-6924-4f41-8df4-4c3e10168332`
(https://api.pixellab.ai/mcp/characters/<id>/outfit) — o mesmo do
`build_pixellab.py --outfit`; só os quadros do corpo nu (`bare/`) e da
túnica são lidos, para medir e recortar.

Grava `assets/chars/plb_<id>.png` + `plb_<id>.json` (mesmo quadro, pé,
correção de pé e layout de animações do `plb_base`). Nenhuma sheet existente
é reescrita. Ícones: `tools/build_icons_v12.py`. appearance.json: `--appearance`
grava `"<id>": {"pl": ["plb_<id>"]}` dos 15.

De onde vem cada peça (2026-12-23):
  - Calças (`cloth_pants`, `leather_pants`, `plate_greaves`) e botas
    (`leather_boots`, `iron_boots`, `swift_boots`): 0 gerações. A sheet
    `plb_pants` / `plb_boots` (roupa inicial, PixelLab v5) com mapa de
    gradiente (rampa por tier) e retoques por código: placas e brilho nas
    grevas, borda de cano clara / escura / dourada nas botas.
  - Ombreiras (`leather_pauldrons`, `iron_pauldrons`, `arcane_mantle`) e
    cintos (`rope_belt`, `leather_belt`, `warlord_belt`): UMA peça base de
    cada no PixelLab (`character_equipment` make_item, slots shoulders e
    waist, 6 gerações cada), só nas rotações (sul/leste/norte, em
    `tools/src_v12/`). Vestir as 5 animações no PixelLab custaria 46
    gerações por peça, então aqui a peça é posta em cada quadro por código:
    casamento de modelo (template matching) do corpo nu da rotação em volta
    da peça com o corpo nu do quadro (cada ombreira separada no sul/norte),
    contorno de 1 px fora do corpo. Corpo deitado (morte, altura < 75% da
    rotação): sem a peça. Tiers por cor (mapa de gradiente + retoques).
  - Luvas (`leather_gloves`, `iron_gauntlets`, `silk_gloves`): 0 gerações,
    desenhadas por código: os pixels da mão do corpo nu (perto do pulso
    medido em `tools/pixellab_hands.json`, fora da túnica, componente
    conexa) recoloridos; manopla = mão + punho mais comprido com faixa.

Ordem (z) das camadas novas (corpo 0, calça inicial 10, botas iniciais 11,
armadura/túnica 12, cabelo 13, elmo 14, arma da frente 40, de trás -1):
  legs 10  (calças: mesmo z da calça inicial, sob botas e armadura)
  boots 11 (botas: sobre as calças, sob a armadura)
  belt 15  (cinto: sobre a armadura)
  shoulders 16 (ombreiras: sobre a armadura e o cinto)
  gloves 17 (luvas: sobre as mangas e as ombreiras)
Tudo abaixo da arma da frente (40). Faixa das camadas novas: 10..17.
Requer Pillow.
"""
from __future__ import annotations

import json
import math
import os
import shutil
import sys
import tempfile

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_pixellab as bp  # noqa: E402
import build_item_variants as biv  # noqa: E402
import pixellab_held as ph  # noqa: E402

TOOLS = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(TOOLS, "src_v12")
DIRS = ["south", "east", "north"]
OUTLINE = (5, 5, 16)

Z = {"legs": 10, "boots": 11, "belt": 15, "shoulders": 16, "gloves": 17}

STEEL = ["#2c3038", "#4a505a", "#6b727e", "#8f97a3", "#b9c1cc", "#e4e9ef"]

# id -> slot, base (sheet intermediária), rampa(s), retoque
ITEMS: dict[str, dict] = {
	"cloth_pants": {"slot": "legs", "base": "pants",
		"ramp": ["#4e4030", "#6b5a40", "#857052", "#9c8763", "#b39e78"]},
	"leather_pants": {"slot": "legs", "base": "pants",
		"ramp": ["#2a160c", "#3e2214", "#58321c", "#744628", "#925e38"], "fx": "seam"},
	"plate_greaves": {"slot": "legs", "base": "pants", "ramp": STEEL[:5], "fx": "plates"},
	"leather_boots": {"slot": "boots", "base": "boots",
		"ramp": ["#3a2212", "#55341c", "#734a2a", "#90603a", "#ab7a4c", "#c8985e"], "fx": "cuff_light"},
	"iron_boots": {"slot": "boots", "base": "boots", "ramp": STEEL, "fx": "cuff_iron"},
	"swift_boots": {"slot": "boots", "base": "boots",
		"ramp": ["#0c2e30", "#124a4c", "#1a6866", "#24877e", "#3aa898", "#78d0bc"], "fx": "cuff_gold"},
	"leather_gloves": {"slot": "gloves", "base": "gloves", "zones": (1, 2),
		"ramp": ["#3a2416", "#52341f", "#6e482c", "#8c5e3a", "#a8784c"]},
	"iron_gauntlets": {"slot": "gloves", "base": "gloves", "zones": (1, 2, 3),
		"ramp": ["#3c414c", "#5a616c", "#7c8490", "#a2aab4", "#d0d6de"], "fx": "gauntlet"},
	"silk_gloves": {"slot": "gloves", "base": "gloves", "zones": (1, 2),
		"ramp": ["#2a1240", "#43206a", "#5e3090", "#7c44b4", "#a066d8"], "fx": "silk_cuff"},
	"leather_pauldrons": {"slot": "shoulders", "base": "pauldrons"},
	"iron_pauldrons": {"slot": "shoulders", "base": "pauldrons", "ramp": STEEL[1:], "fx": "shine"},
	"arcane_mantle": {"slot": "shoulders", "base": "pauldrons",
		"ramp": ["#1e0c34", "#341656", "#4c2278", "#66309a", "#8a4cc0"], "fx": "gold_hem"},
	"rope_belt": {"slot": "belt", "base": "belt",
		"ramp": ["#5a4426", "#7a5e36", "#9a7c4a", "#b89a62", "#d2b880"],
		"gray_ramp": ["#5a4426", "#7a5e36", "#9a7c4a", "#b89a62"], "fx": "rope"},
	"leather_belt": {"slot": "belt", "base": "belt"},
	"warlord_belt": {"slot": "belt", "base": "belt",
		"ramp": ["#1a0c08", "#2c140c", "#401e12", "#56291a", "#6e3622"],
		"gray_ramp": ["#5a3e08", "#8a6410", "#c0901e", "#e8c040", "#fff0a0"], "fx": "warlord"},
}

GOLD = ["#6a4a0a", "#a8781a", "#d8a830", "#f4d470"]


# ---------------------------------------------------------------------------
# Quadros do corpo (outfit)
# ---------------------------------------------------------------------------

def _rgba(path: str) -> Image.Image:
	return Image.open(path).convert("RGBA")


def _item_folder(work: str, meta: dict, name: str) -> str | None:
	for it in meta.get("items", []):
		if it.get("name") == name:
			return os.path.join(work, it["folder"])
	return None


def body_frames(work: str, meta: dict) -> list[dict]:
	"""Um registro por quadro: rotação (walk col 0) e quadros das animações,
	só sul/leste/norte (o oeste é espelho, feito pelo build_pixellab). Junto,
	os quadros da túnica (recorte das luvas/cinto), do cabelo (âncora das
	ombreiras = a cabeça) e da calça (âncora do cinto = o quadril)."""
	bare = os.path.join(work, "bare")
	extra = {k: _item_folder(work, meta, k) for k in ("tunic", "hair", "pants")}

	def extras(rel: str, rec: dict) -> dict:
		for k, folder in extra.items():
			p = os.path.join(folder, rel) if folder else ""
			rec[k] = _rgba(p) if p and os.path.exists(p) else None
		return rec

	out = []
	rots = {d: _rgba(os.path.join(bare, "rotations", d + ".png")) for d in DIRS}
	rot_recs = {}
	for d in DIRS:
		rel = os.path.join("rotations", d + ".png")
		rot_recs[d] = extras(rel, {"rel": rel, "d": d, "hkey": ("rot", 0), "bare": rots[d], "rot": rots[d]})
		out.append(rot_recs[d])
	anim_root = os.path.join(bare, "animations")
	for an in sorted(os.listdir(anim_root)):
		pl_name, _ = ph._anim_key(an)
		for d in DIRS:
			fd = os.path.join(anim_root, an, d)
			if not os.path.isdir(fd):
				continue
			files = sorted(f for f in os.listdir(fd) if f.endswith(".png"))
			for i, f in enumerate(files):
				rel = os.path.join("animations", an, d, f)
				out.append(extras(rel, {"rel": rel, "d": d, "hkey": (pl_name, i), "bare": _rgba(os.path.join(fd, f)),
										"rot": rots[d]}))
	for rec in out:
		rec["rotrec"] = rot_recs[rec["d"]]
	return out


def _off(img: Image.Image) -> int:
	return (64 - img.width) // 2


def _alpha(img: Image.Image | None, x: int, y: int) -> int:
	if img is None or not (0 <= x < img.width and 0 <= y < img.height):
		return 0
	return img.getpixel((x, y))[3]


def lying(fr: dict) -> bool:
	fb, rb = fr["bare"].getbbox(), fr["rot"].getbbox()
	if fb is None or rb is None:
		return True
	return (fb[3] - fb[1]) < 0.75 * (rb[3] - rb[1])


# ---------------------------------------------------------------------------
# Peça rígida (ombreira, cinto): casamento de modelo
# ---------------------------------------------------------------------------

def _anchor(img: Image.Image | None, fallback: Image.Image) -> tuple[float, float]:
	"""(centro x, topo) da camada âncora (cabelo/calça; sem ela, o corpo),
	em coordenadas do quadro de 64."""
	if img is None or img.getbbox() is None:
		img = fallback
	bb = img.getbbox()
	px = img.load()
	xs = [x for y in range(bb[1], min(bb[3], bb[1] + 4)) for x in range(img.width) if px[x, y][3]]
	o = _off(img)
	return (min(xs) + max(xs)) / 2 + o, bb[1] + o


def match(fr: dict, anchor: str, box: tuple[int, int, int, int],
		  rx: int = 2, ry: int = 2) -> tuple[int, int, float]:
	"""Deslocamento (dx, dy) — em coordenadas do quadro de 64 — que melhor leva
	o corpo nu da rotação, dentro de `box`, ao corpo nu do quadro. Procura
	perto do deslocamento da cabeça/tronco (topo e centro da parte de cima
	do corpo), para não pular para outro lugar parecido."""
	rot, frame = fr["rot"], fr["bare"]
	rp, fp = rot.load(), frame.load()
	orr, of = _off(rot), _off(frame)
	(rcx, rty) = _anchor(fr["rotrec"][anchor], rot)
	(fcx, fty) = _anchor(fr[anchor], frame)
	ex, ey = int(round(fcx - rcx)), int(round(fty - rty))
	pts = []
	for y in range(max(0, box[1]), min(rot.height, box[3])):
		for x in range(max(0, box[0]), min(rot.width, box[2])):
			p = rp[x, y]
			pts.append((x + orr - of, y + orr - of, p if p[3] else None))
	best = (0, 0, 1e9)
	W, H = frame.width, frame.height
	for dy in range(ey - ry, ey + ry + 1):
		for dx in range(ex - rx, ex + rx + 1):
			cost = 0
			for x, y, p in pts:
				X, Y = x + dx, y + dy
				q = fp[X, Y] if 0 <= X < W and 0 <= Y < H else (0, 0, 0, 0)
				if p is None:
					cost += 120 if q[3] else 0
				elif not q[3]:
					cost += 120
				else:
					cost += (abs(p[0] - q[0]) + abs(p[1] - q[1]) + abs(p[2] - q[2])) / 3
			cost = cost / max(1, len(pts)) + 1.5 * (abs(dx - ex) + abs(dy - ey))  # perto da âncora
			if cost < best[2]:
				best = (dx, dy, cost)
	return best


def groups_of(layer: Image.Image, rot: Image.Image, d: str) -> list[list[tuple[int, int]]]:
	"""Pixels da peça; no sul/norte, separados em esquerda/direita do corpo."""
	px = layer.load()
	pts = [(x, y) for y in range(layer.height) for x in range(layer.width) if px[x, y][3]]
	if d == "east" or not pts:
		return [pts] if pts else []
	rb = rot.getbbox()
	cx = (rb[0] + rb[2]) / 2
	left = [p for p in pts if p[0] < cx]
	right = [p for p in pts if p[0] >= cx]
	return [g for g in (left, right) if g]


def place_rigid(name: str, frames: list[dict], pad: tuple[int, int, int, int], clip: bool,
				outline: bool, anchor: str) -> dict[str, Image.Image]:
	layers = {d: _rgba(os.path.join(SRC, f"{name}_{d}.png")) for d in DIRS}
	# limpa pixels soltos cinza-esverdeados (resto do recorte do PixelLab)
	for d, im in layers.items():
		px = im.load()
		for y in range(im.height):
			for x in range(im.width):
				p = px[x, y]
				if p[3] and abs(p[0] - p[1]) < 8 and p[2] < p[1] - 10 and name == "pauldrons":
					px[x, y] = (0, 0, 0, 0)
	out = {}
	for fr in frames:
		d, frame, rot = fr["d"], fr["bare"], fr["rot"]
		res = Image.new("RGBA", frame.size)
		if not lying(fr):
			src = layers[d]
			sp = src.load()
			dp = res.load()
			for g in groups_of(src, rot, d):
				xs = [p[0] for p in g]
				ys = [p[1] for p in g]
				box = (min(xs) - pad[0], min(ys) - pad[1], max(xs) + 1 + pad[2], max(ys) + 1 + pad[3])
				if fr["hkey"][0] == "rot":
					dx = dy = 0
				else:
					dx, dy, _ = match(fr, anchor, box)
				sh = _off(rot) - _off(frame)
				for x, y in g:
					X, Y = x + sh + dx, y + sh + dy
					if not (0 <= X < frame.width and 0 <= Y < frame.height):
						continue
					if clip and not (_alpha(frame, X, Y) or _alpha(fr["tunic"], X, Y)):
						continue
					dp[X, Y] = sp[x, y]
			if outline:
				add_outline(res, frame)
		out[fr["rel"]] = res
	return out


def add_outline(layer: Image.Image, body: Image.Image) -> None:
	px = layer.load()
	bp_ = body.load()
	w, h = layer.size
	add = []
	for y in range(h):
		for x in range(w):
			if px[x, y][3] or bp_[x, y][3]:
				continue
			if any(0 <= x + a < w and 0 <= y + b < h and px[x + a, y + b][3] and px[x + a, y + b][:3] != OUTLINE
				   for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
				add.append((x, y))
	for p in add:
		px[p] = OUTLINE + (255,)


# ---------------------------------------------------------------------------
# Luvas: pixels da mão
# ---------------------------------------------------------------------------

def gloves(frames: list[dict]) -> dict[str, Image.Image]:
	"""Camada de 'zonas' (cor = original do corpo; alfa codifica a zona):
	alfa 255 = mão, 254 = punho, 253 = antebraço (só a manopla usa)."""
	hands = ph.Hands()
	out = {}
	for fr in frames:
		frame, rot = fr["bare"], fr["rot"]
		key, i = fr["hkey"]
		h = hands.get(key, fr["d"], i, frame, rot)
		res = Image.new("RGBA", frame.size)
		out[fr["rel"]] = res
		if h is None:
			continue
		fp, dp = frame.load(), res.load()
		tun = fr["tunic"]
		# cabeça (caixa do cabelo, descendo até o queixo): nunca vira luva —
		# mão na frente do rosto fica com a cor da pele, melhor que rosto de luva
		head = None
		hb = fr["hair"].getbbox() if fr.get("hair") is not None else None
		rhb = fr["rotrec"]["hair"].getbbox() if fr["rotrec"].get("hair") is not None else None
		if hb and rhb and not lying(fr):
			hh = max(rhb[3] - rhb[1], 9) + 1
			head = (hb[0], hb[1], hb[2], hb[1] + hh)
		for arm in ("r", "l"):
			sx, sy, ex, ey, wx, wy = h[arm]
			ux, uy = wx - ex, wy - ey
			n = math.hypot(ux, uy)
			ux, uy = (ux / n, uy / n) if n >= 1.0 else (0.0, 1.0)
			cx, cy = wx + 1.2 * ux, wy + 1.2 * uy
			cand = {}
			for y in range(int(cy) - 5, int(cy) + 6):
				for x in range(int(cx) - 5, int(cx) + 6):
					if not (0 <= x < frame.width and 0 <= y < frame.height):
						continue
					p = fp[x, y]
					if not p[3] or _alpha(tun, x, y):
						continue
					if head and head[0] <= x < head[2] and head[1] <= y < head[3]:
						continue
					if biv.lum(p) > 170 and biv.sat(p) < 0.25:  # roupa de baixo branca
						continue
					px_, py_ = x + 0.5, y + 0.5
					t = (px_ - wx) * ux + (py_ - wy) * uy
					dist = math.hypot(px_ - cx, py_ - cy)
					if t < -2.2 or dist > 3.3 + max(0.0, -t) * 0.2:
						continue
					cand[(x, y)] = 255 if t >= 0.6 else (254 if t >= -0.6 else 253)
			if not cand:
				continue
			# componente conexa que contém o pixel mais perto do centro da mão
			start = min(cand, key=lambda p: math.hypot(p[0] + 0.5 - cx, p[1] + 0.5 - cy))
			seen, stack = {start}, [start]
			while stack:
				x, y = stack.pop()
				for a in (-1, 0, 1):
					for b in (-1, 0, 1):
						q = (x + a, y + b)
						if q in cand and q not in seen:
							seen.add(q)
							stack.append(q)
			for (x, y) in seen:
				p = fp[x, y]
				dp[x, y] = p[:3] + (cand[(x, y)],)
	return out


# ---------------------------------------------------------------------------
# Sheets
# ---------------------------------------------------------------------------

def write_frames(work: str, name: str, layer_frames: dict[str, Image.Image]) -> str:
	folder = os.path.join(work, "items", "v12-" + name)
	for rel, img in layer_frames.items():
		p = os.path.join(folder, rel)
		os.makedirs(os.path.dirname(p), exist_ok=True)
		img.save(p)
	return folder


def base_sheets(src: str, tmp_out: str, need: set[str]) -> None:
	"""Sheets intermediárias (gloves / pauldrons / belt) em `tmp_out`."""
	folder, ztmp = bp.unpack(src)
	tmp = tempfile.TemporaryDirectory()
	work = os.path.join(tmp.name, "outfit")
	shutil.copytree(folder, work)
	with open(os.path.join(work, "outfit.json"), encoding="utf-8") as fh:
		meta = json.load(fh)
	frames = body_frames(work, meta)
	base = bp.read_layer(os.path.join(work, "bare"))
	fs = bp.frame_size([base])
	foot = bp.foot_of(base[0], fs)
	shifts = bp.foot_shifts(base[0], base[1])
	old_out = bp.OUT_DIR
	bp.OUT_DIR = tmp_out
	manifest: dict = {}
	built = {}
	if "gloves" in need:
		built["gloves"] = gloves(frames)
	if "pauldrons" in need:
		built["pauldrons"] = place_rigid("pauldrons", frames, (3, 3, 3, 3), clip=False, outline=True, anchor="hair")
	if "belt" in need:
		built["belt"] = place_rigid("belt", frames, (2, 3, 2, 3), clip=True, outline=False, anchor="pants")
	for name, lf in built.items():
		rot, anims = bp.read_layer(write_frames(work, name, lf))
		bp.write_sheet("base_" + name, rot, anims, fs, 0, foot, manifest, shifts)
	bp.save_manifest(manifest)
	bp.OUT_DIR = old_out
	tmp.cleanup()
	if ztmp:
		ztmp.cleanup()


# ---------------------------------------------------------------------------
# Retoques por tier (na sheet pronta, quadro a quadro)
# ---------------------------------------------------------------------------

def _hex(c: str) -> tuple[int, int, int]:
	return biv.hex_rgb(c)


def _shade(c: tuple, k: float) -> tuple[int, int, int]:
	return tuple(max(0, min(255, int(round(v * k)))) for v in c[:3])


def column_runs(img: Image.Image, keep_dark: float = 24.0):
	"""Para cada coluna de cada quadro 64x64: corridas verticais de pixels
	opacos não-contorno -> (x, [y...]) em coordenadas da sheet."""
	px = img.load()
	for cy in range(0, img.height, 64):
		for cx in range(0, img.width, 64):
			for x in range(cx, cx + 64):
				run = []
				for y in range(cy, cy + 64):
					p = px[x, y]
					if p[3] and biv.lum(p) >= keep_dark:
						run.append(y)
					elif run:
						yield x, run
						run = []
				if run:
					yield x, run


def fx_apply(img: Image.Image, fx: str, base_img: Image.Image) -> Image.Image:
	px = img.load()
	if fx == "plates":
		for x, run in column_runs(img):
			for k, y in enumerate(run):
				if k % 4 == 3:
					px[x, y] = _shade(px[x, y], 0.72) + (255,)
				elif k % 4 == 0 and k > 0:
					px[x, y] = _shade(px[x, y], 1.22) + (255,)
		# brilho: 1º pixel não-contorno de cada linha (lado esquerdo da perna)
		_row_edge(img, lambda c: _shade(c, 1.25))
	elif fx == "seam":
		for x, run in column_runs(img):
			if len(run) >= 6:
				for k, y in enumerate(run):
					if k == 0:
						px[x, y] = _shade(px[x, y], 0.78) + (255,)  # cós
	elif fx in ("cuff_light", "cuff_iron", "cuff_gold"):
		gold = [_hex(c) for c in GOLD]
		for x, run in column_runs(img):
			y0 = run[0]
			if fx == "cuff_light":
				px[x, y0] = _shade(px[x, y0], 1.25) + (255,)
			elif fx == "cuff_iron":
				px[x, y0] = _shade(px[x, y0], 0.7) + (255,)
				if len(run) > 3:
					px[x, run[1]] = _shade(px[x, run[1]], 1.25) + (255,)
			else:
				px[x, y0] = gold[2] + (255,)
				if len(run) > 4:
					px[x, run[-1]] = gold[1] + (255,)  # biqueira
	elif fx == "shine":
		for x, run in column_runs(img):
			px[x, run[0]] = _shade(px[x, run[0]], 1.3) + (255,)
	elif fx == "gold_hem":
		gold = [_hex(c) for c in GOLD]
		for x, run in column_runs(img):
			if len(run) >= 2:
				px[x, run[-1]] = gold[2] + (255,)  # barra dourada
			px[x, run[0]] = _shade(px[x, run[0]], 1.25) + (255,)
	elif fx == "rope":
		for x, run in column_runs(img):
			for y in run:
				if (x + y) % 2 == 0:
					px[x, y] = _shade(px[x, y], 1.18) + (255,)
				else:
					px[x, y] = _shade(px[x, y], 0.86) + (255,)
	elif fx == "warlord":
		steel = _hex("#d8dde4")
		for x, run in column_runs(img):
			if len(run) >= 2 and x % 3 == 0:
				y = run[len(run) // 2]
				if biv.sat(px[x, y]) > 0.3 and px[x, y][0] < 120:  # couro, não a fivela dourada
					px[x, y] = steel + (255,)
	elif fx == "silk_cuff":
		gold = [_hex(c) for c in GOLD]
		bpx = base_img.load()
		for y in range(img.height):
			for x in range(img.width):
				if px[x, y][3] and bpx[x, y][3] == 254 and biv.lum(px[x, y]) >= 24:
					px[x, y] = gold[2 if (x + y) % 2 else 3] + (255,)
	elif fx == "gauntlet":
		bpx = base_img.load()
		for y in range(img.height):
			for x in range(img.width):
				a = bpx[x, y][3]
				if px[x, y][3] and a == 254 and biv.lum(px[x, y]) >= 24:
					px[x, y] = _shade(px[x, y], 0.7) + (255,)  # faixa do punho
	return img


def _row_edge(img: Image.Image, fn) -> None:
	px = img.load()
	for cy in range(0, img.height, 64):
		for cx in range(0, img.width, 64):
			for y in range(cy, cy + 64):
				prev_t = True
				for x in range(cx, cx + 64):
					p = px[x, y]
					solid = p[3] and biv.lum(p) >= 24
					if solid and prev_t:
						px[x, y] = fn(p) + (255,)
					prev_t = not p[3] or biv.lum(p) < 24
					if not p[3]:
						prev_t = True


def build_item(iid: str, spec: dict, base_dir: str, out_dir: str) -> str:
	slot = spec["slot"]
	if spec["base"] in ("pants", "boots"):
		src = os.path.join(bp.ROOT, "assets", "chars", "plb_" + spec["base"] + ".png")
		with open(os.path.join(bp.ROOT, "assets", "chars", "plb_" + spec["base"] + ".json"), encoding="utf-8") as fh:
			anims = json.load(fh)["layers"][0]["anims"]
		foot = 15.0
	else:
		src = os.path.join(base_dir, "base_" + spec["base"] + ".png")
		with open(os.path.join(base_dir, "base_" + spec["base"] + ".json"), encoding="utf-8") as fh:
			m = json.load(fh)
		anims, foot = m["layers"][0]["anims"], m["foot"]
	base_img = _rgba(src)
	img = base_img.copy()
	if spec["base"] == "gloves":
		zones = {255, 254, 253} & {256 - z for z in spec.get("zones", (1, 2))}
		px = img.load()
		for y in range(img.height):
			for x in range(img.width):
				a = px[x, y][3]
				if a and a not in zones:
					px[x, y] = (0, 0, 0, 0)
	if spec.get("ramp"):
		img = biv.gradient_map(img, spec["ramp"], keep_dark=24.0, gray_ramp_hex=spec.get("gray_ramp"),
							   gray_sat=0.18)
	if spec.get("fx"):
		img = fx_apply(img, spec["fx"], base_img)
	if spec["base"] == "gloves":  # zonas guardadas no alfa -> alfa cheio
		px = img.load()
		for y in range(img.height):
			for x in range(img.width):
				p = px[x, y]
				if p[3]:
					px[x, y] = p[:3] + (255,)
	sheet_id = "plb_" + iid
	img.save(os.path.join(out_dir, sheet_id + ".png"))
	man = {"foot": foot, "layers": [{"anims": anims, "texture": f"res://assets/chars/{sheet_id}.png", "z": Z[slot]}]}
	with open(os.path.join(out_dir, sheet_id + ".json"), "w", encoding="utf-8", newline="\n") as fh:
		json.dump(man, fh, indent="\t", sort_keys=True)
		fh.write("\n")
	return sheet_id


def main() -> None:
	args = sys.argv[1:]
	if not args:
		sys.exit(__doc__)
	src = args.pop(0)
	out = None
	if "--out" in args:
		i = args.index("--out")
		out = args[i + 1]
		del args[i:i + 2]
	write_app = "--appearance" in args
	args = [a for a in args if a != "--appearance"]
	ids = args or list(ITEMS)
	out_dir = out or os.path.join(bp.ROOT, "assets", "chars")
	os.makedirs(out_dir, exist_ok=True)
	need = {ITEMS[i]["base"] for i in ids} - {"pants", "boots"}
	with tempfile.TemporaryDirectory() as tmp_out:
		if need:
			base_sheets(src, tmp_out, need)
		for iid in ids:
			print("ok:", build_item(iid, ITEMS[iid], tmp_out, out_dir), "z", Z[ITEMS[iid]["slot"]])
	if write_app:
		biv.save_appearance({i: {"pl": ["plb_" + i]} for i in ids})
		print("data/appearance.json atualizado")


if __name__ == "__main__":
	main()
