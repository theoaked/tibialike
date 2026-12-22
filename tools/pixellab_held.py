"""Armas e escudos do paper doll PixelLab (itens "de mão").

O PixelLab só faz item de mão com `take_apart` de um personagem já desenhado
segurando a arma (≈ 10 gerações do estado + 26 do take_apart, antes de vestir
as animações) — caro demais para 15 armas/escudos. Então as armas são pixel
art desenhada aqui, em grade, e posta na mão do corpo base quadro a quadro:

  - `tools/pixellab_hands.json`: ombro, cotovelo e pulso de cada braço em
    cada quadro (px do quadro), medidos com `estimate_skeleton` do PixelLab
    nos quadros do corpo nu. Chave `<animação>/<direção>/<quadro>`
    (`rot/<direção>/0` = rotação parada). Quadro sem medida usa a rotação
    deslocada pelo bbox do corpo (walk sul/norte: braço quase parado).
  - A arma é desenhada "apontando para cima", com o ponto da empunhadura
    (`G`). Em cada quadro ela é girada para uma de 8 direções (o antebraço no
    golpe; fixa no andar/parado) e colada com a empunhadura na mão.
  - Cada arma vira DUAS camadas: frente (sul/leste) e atrás do corpo (norte;
    e leste para a mão esquerda, que fica do lado de lá). O build_pixellab
    junta as duas no mesmo manifesto (z alto e z negativo).

Chamado pelo `build_pixellab.py --outfit` (escreve os itens na pasta do
outfit, no mesmo formato do ZIP do PixelLab, antes de montar as sheets).
"""
from __future__ import annotations

import json
import math
import os
import re

from PIL import Image

HANDS_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "pixellab_hands.json")
DIRS = ["south", "east", "north"]
OUTLINE = "#1d1a22"

# 8 direções (tela, y para baixo), em graus a partir de "cima", sentido horário.
UP, UP_RIGHT, RIGHT, DOWN_RIGHT, DOWN = 0, 45, 90, 135, 180

# ---------------------------------------------------------------------------
# Arte. Grade "apontando para cima"; "." = vazio; "G" = empunhadura (pixel
# onde fica a mão; desenhado com a cor de "G" da paleta).
# kind: sword | axe | staff | bow | shield
# ---------------------------------------------------------------------------

WEAPONS: dict[str, dict] = {
	"rusty_sword": {
		"kind": "sword",
		"pal": {"o": OUTLINE, "a": "#a08a74", "b": "#6b5243", "c": "#8a4a2a", "d": "#5a4636", "G": "#3b2a20", "e": "#3b2a20", "p": "#6a5a4a"},
		"art": [
			"..o..",
			".oao.",
			".oab.",
			".ocb.",
			".oab.",
			".oac.",
			".oab.",
			".ocb.",
			".oab.",
			"odddo",
			"..G..",
			"..e..",
			"..p..",
		],
	},
	"iron_sword": {
		"kind": "sword",
		"pal": {"o": OUTLINE, "a": "#c3c7cc", "b": "#747b86", "d": "#4f545c", "G": "#4a3426", "e": "#4a3426", "p": "#6b7078"},
		"art": [
			"..o..",
			".oao.",
			".oab.",
			".oab.",
			".oab.",
			".oab.",
			".oab.",
			".oab.",
			".oab.",
			".oab.",
			".oab.",
			"odddo",
			"..G..",
			"..e..",
			".opo.",
		],
	},
	"crypt_blade": {
		"kind": "sword",
		"pal": {"o": OUTLINE, "a": "#aebba6", "b": "#435049", "g": "#7fe0a0", "d": "#d4ccb2", "G": "#2a2230", "e": "#2a2230", "p": "#d4ccb2", "k": "#3a3440"},
		"art": [
			"..o..",
			".oao.",
			".oab.",
			".ogb.",
			".oab.",
			".oab.",
			".ogb.",
			".oab.",
			".oab.",
			".ogb.",
			".oab.",
			".oab.",
			"odkdo",
			".dGd.",
			"..e..",
			".opo.",
		],
	},
	"obsidian_greatsword": {
		"kind": "sword",
		"pal": {"o": OUTLINE, "a": "#5e5670", "b": "#2a2633", "c": "#131017", "g": "#9a6ad0", "d": "#3a3440", "G": "#2b1f1a", "e": "#2b1f1a", "p": "#5e5670"},
		"art": [
			"...o...",
			"..oao..",
			"..oabc.",
			"..oabc.",
			"..ogbc.",
			"..oabc.",
			"..oabc.",
			"..oabc.",
			"..oagc.",
			"..oabc.",
			"..oabc.",
			"..oabc.",
			"..ogbc.",
			"..oabc.",
			"..oabc.",
			"..oabc.",
			"odddddo",
			"...G...",
			"...e...",
			"...e...",
			"..opo..",
		],
	},
	"battle_axe": {
		"kind": "axe",
		"pal": {"o": OUTLINE, "h": "#5a4030", "a": "#b9bec4", "b": "#6e747c", "c": "#8e949c", "G": "#3a2a20", "e": "#3a2a20"},
		"art": [
			"..o.....",
			".oho....",
			".ohooo..",
			".ohcaao.",
			".ohcaabo",
			".ohcaabo",
			".ohcaao.",
			".ohooo..",
			".oho....",
			".oho....",
			".oho....",
			".oho....",
			".oho....",
			".oGo....",
			".oeo....",
			"..o.....",
		],
	},
	"oak_staff": {
		"kind": "staff",
		"pal": {"o": OUTLINE, "h": "#6e5038", "k": "#4a3424", "l": "#8a6a4a", "G": "#3a2a20"},
		"art": [
			".oo..",
			"ollo.",
			"ohko.",
			".oho.",
			".oho.",
			".oko.",
			".oho.",
			".oho.",
			".oho.",
			".oho.",
			".oko.",
			".oho.",
			".oho.",
			".oho.",
			".oho.",
			".oGo.",
			".oGo.",
			".oho.",
			".oho.",
			".oho.",
			".oko.",
			".oho.",
			".oho.",
			".oho.",
			"..o..",
		],
	},
	"arcane_staff": {
		"kind": "staff",
		"pal": {"o": OUTLINE, "h": "#3c2c40", "k": "#5a4a64", "c": "#4fb8f0", "C": "#d0f4ff", "b": "#2a5fa0", "s": "#9aa0a8", "G": "#2a2030"},
		"art": [
			"..o..",
			".oCo.",
			"ocCbo",
			"ocCbo",
			"sobos",
			".sks.",
			".oho.",
			".oho.",
			".oko.",
			".oho.",
			".oho.",
			".oho.",
			".oko.",
			".oho.",
			".oho.",
			".oho.",
			".oGo.",
			".oGo.",
			".oho.",
			".oho.",
			".oko.",
			".oho.",
			".oho.",
			".oho.",
			".oso.",
			"..o..",
		],
	},
	"bone_staff": {
		"kind": "staff",
		"pal": {"o": OUTLINE, "a": "#d6cdb0", "b": "#9c927a", "x": "#2a2026", "G": "#4a3426"},
		"art": [
			".ooo.",
			"oaaao",
			"axaxa",
			"oaaao",
			".oao.",
			".oao.",
			".obo.",
			".oao.",
			".oao.",
			".obo.",
			".oao.",
			".oao.",
			".obo.",
			".oao.",
			".oao.",
			".oGo.",
			".oGo.",
			".oao.",
			".obo.",
			".oao.",
			".oao.",
			".obo.",
			".oao.",
			"..o..",
		],
	},
	"necro_staff": {
		"kind": "staff",
		"pal": {"o": OUTLINE, "h": "#2a1e2e", "k": "#46344c", "m": "#3fc060", "n": "#b8ffc0", "G": "#1e1620"},
		"art": [
			"o...o",
			"ko.ok",
			".kok.",
			"ommno",
			"omnmo",
			".omo.",
			"okhko",
			".oho.",
			".oho.",
			".oko.",
			".oho.",
			".oho.",
			".oho.",
			".oko.",
			".oho.",
			".oho.",
			".oGo.",
			".oGo.",
			".oho.",
			".oko.",
			".oho.",
			".oho.",
			".oho.",
			".oko.",
			"..o..",
		],
	},
	# Arcos: vista de lado (leste), corda à esquerda, empunhadura no meio.
	"short_bow": {
		"kind": "bow",
		"pal": {"o": OUTLINE, "w": "#6b4a30", "s": "#b8b0a0", "G": "#3a2a1c"},
		"art": [
			"so....",
			"s.ow..",
			"s..ow.",
			"s..ow.",
			"s...ow",
			"s...ow",
			"s...ow",
			"s...Gw",
			"s...ow",
			"s...ow",
			"s..ow.",
			"s..ow.",
			"s.ow..",
			"so....",
		],
	},
	"elven_bow": {
		"kind": "bow",
		"pal": {"o": OUTLINE, "w": "#c8b890", "v": "#8fb0a0", "s": "#d8d8d0", "G": "#4a6a58"},
		"art": [
			"..ow..",
			"so....",
			"s.ow..",
			"s..ow.",
			"s..ov.",
			"s...ow",
			"s...ow",
			"s...ov",
			"s...Gw",
			"s...ov",
			"s...ow",
			"s...ow",
			"s..ov.",
			"s..ow.",
			"s.ow..",
			"so....",
			"..ow..",
		],
	},
	"bone_bow": {
		"kind": "bow",
		"pal": {"o": OUTLINE, "w": "#d8cfb4", "b": "#9c927a", "x": "#3a2a2a", "s": "#a89c88", "G": "#3a2a2a"},
		"art": [
			"so.o..",
			"s.ow..",
			"s..ow.",
			"s..oxo",
			"s...ow",
			"s...ob",
			"s...ow",
			"s...Gx",
			"s...ow",
			"s...ob",
			"s...ow",
			"s..oxo",
			"s..ow.",
			"s.ow..",
			"so.o..",
		],
	},
	"hunter_longbow": {
		"kind": "bow",
		"pal": {"o": OUTLINE, "w": "#4e3726", "l": "#6e5038", "s": "#b0a890", "G": "#2a1e16"},
		"art": [
			"so.....",
			"s.ow...",
			"s.ow...",
			"s..ow..",
			"s..ol..",
			"s...ow.",
			"s...ow.",
			"s...ol.",
			"s....ow",
			"s....Gw",
			"s....Gw",
			"s....ow",
			"s...ol.",
			"s...ow.",
			"s...ow.",
			"s..ol..",
			"s..ow..",
			"s.ow...",
			"s.ow...",
			"so.....",
		],
	},
	# Escudos: "art" = frente (vista sul); "back" = verso (norte); "side" = perfil (leste).
	"wooden_shield": {
		"kind": "shield",
		"pal": {"o": OUTLINE, "r": "#55585e", "w": "#7a5a3c", "v": "#5e442c", "b": "#8a8e94", "G": "#7a5a3c",
				"y": "#4a3424", "z": "#3a2a1c", "t": "#2a1e16"},
		"art": [
			"..ooooo..",
			".orrrrro.",
			"orwvwvwro",
			"orwvwvwro",
			"orwvGvwro",
			"orwvwvwro",
			"orwvwvwro",
			".orwvwro.",
			"..orrro..",
			"...ooo...",
		],
		"back": [
			"..ooooo..",
			".orrrrro.",
			"orzyzyzro",
			"orzyzyzro",
			"orttGttro",
			"orzyzyzro",
			"orzyzyzro",
			".orzyzro.",
			"..orrro..",
			"...ooo...",
		],
		"side": [
			".o.",
			"orw",
			"orw",
			"orw",
			"orG",
			"orw",
			"orw",
			"orw",
			"or.",
			".o.",
		],
	},
	"iron_shield": {
		"kind": "shield",
		"pal": {"o": OUTLINE, "a": "#9aa0a8", "b": "#646a72", "c": "#6a2a2a", "G": "#6a2a2a",
				"y": "#4a4e54", "z": "#3a3e44", "t": "#3a2a1c"},
		"art": [
			"ooooooooo",
			"oaaacbbbo",
			"oaaacbbbo",
			"oaaacbbbo",
			"occcGccco",
			"oaaacbbbo",
			".oaacbbo.",
			".oaacbbo.",
			"..oacbo..",
			"...oco...",
			"....o....",
		],
		"back": [
			"ooooooooo",
			"ozzzyzzzo",
			"ozzzyzzzo",
			"ottttttto",
			"ozzzGzzzo",
			"ottttttto",
			".ozzyzzo.",
			".ozzyzzo.",
			"..ozyzo..",
			"...oyo...",
			"....o....",
		],
		"side": [
			"oo.",
			"oab",
			"oab",
			"oab",
			"oaG",
			"oab",
			"oab",
			"oab",
			".ob",
			".ob",
			"..o",
		],
	},
}

# Mão e orientação por tipo. idle = ângulo fixo (andar/parado) por direção;
# follow = animações em que a arma segue o antebraço.
KINDS = {
	"sword": {"hand": "r", "idle": {"south": DOWN, "east": DOWN_RIGHT, "north": DOWN}, "follow": {"slash", "cast", "death"}},
	"axe": {"hand": "r", "idle": {"south": UP, "east": UP_RIGHT, "north": UP}, "follow": {"slash", "death"}},
	"staff": {"hand": "r", "idle": {"south": UP, "east": UP, "north": UP}, "follow": {"slash", "death"}},
	"bow": {"hand": "l", "idle": {"south": UP, "east": UP, "north": UP}, "follow": set()},
	"shield": {"hand": "l", "idle": {"south": UP, "east": UP, "north": UP}, "follow": set()},
}
# Camada de trás do corpo, por mão: direita só no norte; esquerda no norte e no
# leste (do lado de lá do corpo).
BACK_DIRS = {"r": {"north"}, "l": {"north", "east"}}
DEATH_DROP_FRAME = 3   # a partir deste quadro da morte a arma fica deitada
SHIELD_SIDE_DX = 3     # px para a frente do escudo na vista de lado
FRONT_Z = 40
BACK_Z = -1


def _hex(c: str) -> tuple[int, int, int, int]:
	c = c.lstrip("#")
	return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), 255)


def grid_image(rows: list[str], pal: dict[str, str]) -> tuple[Image.Image, tuple[int, int]]:
	"""Grade -> imagem RGBA + ponto da empunhadura (centro dos pixels G)."""
	w = max(len(r) for r in rows)
	img = Image.new("RGBA", (w, len(rows)))
	gs = []
	for y, row in enumerate(rows):
		for x, ch in enumerate(row):
			if ch == ".":
				continue
			if ch == "G":
				gs.append((x, y))
			img.putpixel((x, y), _hex(pal[ch]))
	if not gs:
		gs = [(w // 2, len(rows) // 2)]
	gx = round(sum(p[0] for p in gs) / len(gs))
	gy = round(sum(p[1] for p in gs) / len(gs))
	return img, (gx, gy)


def rotate(img: Image.Image, grip: tuple[int, int], angle: int) -> tuple[Image.Image, tuple[int, int]]:
	"""Gira em torno da empunhadura (múltiplos de 45°, sentido horário).
	90/180/270 são exatos; 45° usa amostragem 4x4 com voto da cor."""
	angle %= 360
	if angle == 0:
		return img, grip
	w, h = img.size
	r = int(math.ceil(math.hypot(w, h))) + 2
	size = 2 * r + 1
	out = Image.new("RGBA", (size, size))
	a = math.radians(angle)
	ca, sa = math.cos(a), math.sin(a)
	src = img.load()
	exact = angle % 90 == 0
	samples = [(0.5, 0.5)] if exact else [((i + 0.5) / 4, (j + 0.5) / 4) for i in range(4) for j in range(4)]
	gx, gy = grip
	for oy in range(size):
		for ox in range(size):
			votes: dict = {}
			for sx, sy in samples:
				dx = ox + sx - (r + 0.5)
				dy = oy + sy - (r + 0.5)
				# inversa da rotação horária (tela: y para baixo)
				ux = dx * ca + dy * sa
				uy = -dx * sa + dy * ca
				px = int(math.floor(gx + 0.5 + ux))
				py = int(math.floor(gy + 0.5 + uy))
				c = src[px, py] if 0 <= px < w and 0 <= py < h else (0, 0, 0, 0)
				votes[c] = votes.get(c, 0) + 1
			best = max(votes.items(), key=lambda kv: kv[1])[0]
			if not exact and best[3] == 0:
				# vazio venceu: mantém traço fino se ao menos 6/16 amostras forem cor
				solid = [(n, c) for c, n in votes.items() if c[3] > 0]
				if solid and sum(n for n, _ in solid) >= 6:
					best = max(solid)[1]
			if best[3]:
				out.putpixel((ox, oy), best)
	return out, (r, r)


def _view_art(wdef: dict, view: str) -> list[str]:
	if wdef["kind"] == "shield":
		return wdef["art"] if view == "south" else wdef["back"] if view == "north" else wdef["side"]
	if wdef["kind"] == "bow" and view == "north":
		# de costas a mão esquerda fica à esquerda da tela: arco espelhado.
		return [row[::-1] for row in wdef["art"]]
	return wdef["art"]


class Hands:
	def __init__(self, path: str = HANDS_PATH):
		with open(path, encoding="utf-8") as fh:
			self.data = json.load(fh)

	def get(self, anim: str, d: str, i: int, frame: Image.Image, rot: Image.Image) -> dict | None:
		key = f"{anim}/{d}/{i}"
		if key in self.data:
			return self.data[key]
		# Sem medida: interpola entre os quadros medidos mais próximos.
		prev = next((self.data[f"{anim}/{d}/{j}"] for j in range(i - 1, -1, -1) if f"{anim}/{d}/{j}" in self.data), None)
		nxt = next((self.data[f"{anim}/{d}/{j}"] for j in range(i + 1, i + 4) if f"{anim}/{d}/{j}" in self.data), None)
		if prev and nxt:
			return {"size": prev["size"], "r": [(a + b) / 2 for a, b in zip(prev["r"], nxt["r"])],
					"l": [(a + b) / 2 for a, b in zip(prev["l"], nxt["l"])]}
		base = self.data.get(f"rot/{d}/0")
		if base is None or frame.getbbox() is None or rot.getbbox() is None:
			return None
		# Sem medida: a rotação deslocada pelo bbox do corpo (centro x, topo).
		fb, rb = frame.getbbox(), rot.getbbox()
		fx = (fb[0] + fb[2]) / 2 - frame.width / 2
		rx = (rb[0] + rb[2]) / 2 - rot.width / 2
		dx = fx - rx
		dy = (fb[1] - frame.height / 2) - (rb[1] - rot.height / 2)
		off_x = frame.width / 2 - base["size"] / 2 + dx
		off_y = frame.height / 2 - base["size"] / 2 + dy
		shift = lambda pts: [pts[k] + (off_x if k % 2 == 0 else off_y) for k in range(6)]
		return {"size": frame.width, "r": shift(base["r"]), "l": shift(base["l"])}


def _snap(vx: float, vy: float) -> int:
	ang = math.degrees(math.atan2(vx, -vy)) % 360  # 0 = cima, horário
	return int(round(ang / 45.0)) % 8 * 45


def place(frame_size: tuple[int, int], wimg: Image.Image, grip: tuple[int, int], hand: list[float],
		  angle: int | None, kind: str, shield_dx: int = 0) -> Image.Image:
	"""Camada do tamanho do quadro com a arma na mão."""
	sx, sy, ex, ey, wx, wy = hand
	fx, fy = wx - ex, wy - ey
	n = math.hypot(fx, fy) or 1.0
	if angle is None:
		angle = _snap(fx, fy) if n >= 1.5 else 180
	hx, hy = wx + fx / n * 1.0, wy + fy / n * 1.0  # punho = um pouco além do pulso
	if kind == "shield":
		hx, hy = wx + shield_dx, wy
	rimg, (rgx, rgy) = rotate(wimg, grip, angle)
	out = Image.new("RGBA", frame_size)
	out.paste(rimg, (int(math.floor(hx)) - rgx, int(math.floor(hy)) - rgy), rimg)  # recorta na borda
	return out


def _anim_key(folder_name: str) -> tuple[str, str]:
	"""'slash2-00381b23' -> ('slash2', 'slash')."""
	name = re.sub(r"-[0-9a-f]{8}$", "", folder_name)
	return name, re.sub(r"(_skel)?\d*$", "", name.lower())


def _save(img: Image.Image, path: str) -> None:
	os.makedirs(os.path.dirname(path), exist_ok=True)
	img.save(path)


def add_held_items(folder: str, meta: dict, only: list[str] | None = None) -> None:
	"""Escreve cada arma/escudo como item (frente + atrás) na pasta do outfit e
	acrescenta as entradas em meta["items"]."""
	hands = Hands()
	bare = os.path.join(folder, "bare")
	rots = {d: Image.open(os.path.join(bare, "rotations", d + ".png")).convert("RGBA") for d in DIRS}
	anim_root = os.path.join(bare, "animations")
	anims = sorted(os.listdir(anim_root)) if os.path.isdir(anim_root) else []
	for name, wdef in WEAPONS.items():
		if only and name not in only:
			continue
		kind = KINDS[wdef["kind"]]
		hand_key = kind["hand"]
		views = {}
		for d in DIRS:
			img, grip = grid_image(_view_art(wdef, d), wdef["pal"])
			views[d] = (img, grip)
		layers = {"front": os.path.join(folder, "items", f"held-{name}"),
				  "back": os.path.join(folder, "items", f"held-{name}-back")}

		def emit(rel: str, d: str, frame: Image.Image, h: dict | None, game: str, frame_i: int = 0) -> None:
			side = "back" if d in BACK_DIRS[hand_key] else "front"
			empty = Image.new("RGBA", frame.size)
			if h is None:
				layer = empty
			else:
				img, grip = views[d]
				angle = None if game in kind["follow"] else kind["idle"][d]
				if wdef["kind"] in ("bow", "shield"):
					angle = UP
				if game == "death" and frame_i >= DEATH_DROP_FRAME and wdef["kind"] != "shield":
					angle = RIGHT  # caído: a arma fica deitada no chão
				# escudo de lado: protegendo a frente do corpo
				dx = SHIELD_SIDE_DX if (wdef["kind"] == "shield" and d == "east") else 0
				layer = place(frame.size, img, grip, h[hand_key], angle, wdef["kind"], dx)
			_save(layer if side == "front" else empty, os.path.join(layers["front"], rel))
			_save(layer if side == "back" else empty, os.path.join(layers["back"], rel))

		for d in DIRS:
			emit(os.path.join("rotations", d + ".png"), d, rots[d], hands.get("rot", d, 0, rots[d], rots[d]), "walk")
		for an in anims:
			pl_name, game = _anim_key(an)
			for d in os.listdir(os.path.join(anim_root, an)):
				if d not in DIRS:
					continue
				files = sorted(f for f in os.listdir(os.path.join(anim_root, an, d)) if f.endswith(".png"))
				for i, f in enumerate(files):
					frame = Image.open(os.path.join(anim_root, an, d, f)).convert("RGBA")
					h = hands.get(pl_name, d, i, frame, rots[d])
					emit(os.path.join("animations", an, d, f), d, frame, h, game, i)
		meta.setdefault("items", []).append({
			"item_id": f"held-{name}", "slot": "held", "name": name, "worn": True,
			"folder": f"items/held-{name}", "back_folder": f"items/held-{name}-back",
			"z": FRONT_Z, "back_z": BACK_Z, "drawn": True,
		})
