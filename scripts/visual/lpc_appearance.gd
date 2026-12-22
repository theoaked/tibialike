extends RefCounted
class_name LpcAppearance
## Dados de aparência LPC (paper doll), com cache estático.
##
##  - `assets/lpc/parts.json`: manifesto gerado por `tools/build_lpc.py`.
##    Cada parte tem 1–2 camadas (frente / atrás do corpo), cada uma com
##    textura, `z` (ordem de desenho do gerador LPC) e onde cada animação
##    está no atlas: `anims[anim] = [x, y, tamanho_quadro, colunas, linhas]`.
##  - `data/appearance.json`: classe / item / npc / mob -> lista de partes.
##
## Nome de parte é resolvido como `<nome>_<body>` e, se não existir,
## `<nome>` (ex: "shirt_blue" + "female" -> "shirt_blue_female"). Parte
## que não existe é ignorada (nunca quebra o jogo).

const PARTS_PATH := "res://assets/lpc/parts.json"
## Spritesheets do PixelLab, no mesmo formato de parte do LPC: um
## `<sheet_id>.json` por sheet (gerados por `tools/build_pixellab.py`),
## somados a `_parts` no carregamento com o nome do arquivo como id.
const SHEETS_DIR := "res://assets/chars"
const APPEARANCE_PATH := "res://data/appearance.json"

static var _parts: Dictionary = {}
static var _app: Dictionary = {}
static var _loaded := false
static var _corpse_cache: Dictionary = {}

static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	_parts = _read_json(PARTS_PATH)
	for f in DirAccess.get_files_at(SHEETS_DIR):
		if f.get_extension() == "json":
			_parts[f.get_basename()] = _read_json(SHEETS_DIR.path_join(f))
	_app = _read_json(APPEARANCE_PATH)

static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

## Entrada de `section` ("classes" | "items" | "npcs" | "mobs") ou {}.
static func entry(section: String, id: String) -> Dictionary:
	_ensure()
	var sec: Dictionary = _app.get(section, {})
	var e: Variant = sec.get(id, {})
	return e if e is Dictionary else {}

## Entrada de mob com fallback por convenção: id exato e depois cada
## pedaço do id separado por "_" (do último pro primeiro) — ex:
## "cave_spider" -> "spider", "skeleton_archer" -> "skeleton". Assim mobs
## novos de dungeon herdam a aparência do "parente" sem editar este JSON.
static func mob_entry(mob_id: String) -> Dictionary:
	for key in candidate_ids(mob_id):
		var e := entry("mobs", key)
		if not e.is_empty():
			return e
	return {}

static func candidate_ids(id: String) -> Array[String]:
	var out: Array[String] = [id]
	var tokens := id.split("_", false)
	if tokens.size() > 1:
		for i in range(tokens.size() - 1, -1, -1):
			if not out.has(tokens[i]):
				out.append(tokens[i])
	return out

## Camadas de item para um corpo (`layers_<body>` tem prioridade).
static func item_layers(item_id: String, body: String) -> Array:
	var e := entry("items", item_id)
	if e.has("layers_" + body):
		return e["layers_" + body]
	return e.get("layers", [])

## Camadas PixelLab de um slot (personagem `native`): o campo `pl` do item
## equipado; slot vazio (ou item sem `pl`) usa `defaults[slot]` da classe.
static func native_slot_layers(item_id: String, slot: String, defaults: Dictionary) -> Array:
	if not item_id.is_empty():
		var pl: Variant = entry("items", item_id).get("pl")
		if pl is Array and not (pl as Array).is_empty():
			return pl
	var d: Variant = defaults.get(slot, [])
	return d if d is Array else []

## Converte nomes de parte em camadas renderizáveis, ordenadas por z.
## Cada item: {"part", "texture", "z", "anims", "foot"} — `foot` = distância
## (px) do centro do quadro até a sola do pé (LPC: 30).
static func resolve(names: Array, body: String) -> Array:
	_ensure()
	var out: Array = []
	var order := 0
	for n in names:
		var name := String(n)
		var part: Dictionary = _parts.get(name + "_" + body, _parts.get(name, {}))
		if part.is_empty():
			continue
		for layer: Dictionary in part.get("layers", []):
			if not ResourceLoader.exists(String(layer.get("texture", ""))):
				continue
			out.append({
				"part": name,
				"texture": String(layer["texture"]),
				"z": int(layer.get("z", 0)),
				"anims": layer.get("anims", {}),
				"foot": float(part.get("foot", 30.0)),
				"order": order,
			})
			order += 1
	out.sort_custom(func(a, b): return a["z"] < b["z"] or (a["z"] == b["z"] and a["order"] < b["order"]))
	return out

static var _top_cache: Dictionary = {}

## Distância (px, escala 1) do centro do quadro até o pixel opaco mais alto
## da animação `anim` da camada (todas as linhas e quadros). As sheets do
## PixelLab têm quadro bem maior que o personagem (ex: lobo 76 px para ~38 px
## de arte), então o topo do quadro não serve como "cabeça". Lê a imagem uma
## vez por textura+animação (cache). 0 se a camada não tiver a animação.
static func content_top(layer: Dictionary, anim: String = "walk") -> float:
	var anims: Dictionary = layer.get("anims", {})
	if not anims.has(anim):
		return 0.0
	var key := "%s#%s" % [layer.get("texture", ""), anim]
	if _top_cache.has(key):
		return _top_cache[key]
	var top := 0.0
	var tex := load(String(layer.get("texture", ""))) as Texture2D
	var img := tex.get_image() if tex else null
	if img != null and img.is_compressed():
		img.decompress()
	if img != null:
		var info: Array = anims[anim]
		var fs := int(info[2])
		var best := fs
		for r in int(info[4]):
			for c in int(info[3]):
				var rect := Rect2i(int(info[0]) + c * fs, int(info[1]) + r * fs, fs, fs)
				if not Rect2i(Vector2i.ZERO, img.get_size()).encloses(rect):
					continue
				var used := img.get_region(rect).get_used_rect()
				if used.size.y > 0:
					best = mini(best, used.position.y)
		if best < fs:
			top = fs / 2.0 - float(best)
	_top_cache[key] = top
	return top

## Textura de cadáver: último quadro da animação "hurt" (personagem caído)
## de todas as camadas, já na escala do mob. Cacheado por mob_id.
static func corpse_texture(mob_id: String) -> Texture2D:
	if _corpse_cache.has(mob_id):
		return _corpse_cache[mob_id]
	var tex: Texture2D = null
	var e := mob_entry(mob_id)
	if not e.is_empty():
		tex = _compose_last_hurt(resolve(e.get("layers", []), String(e.get("body", "male"))), float(e.get("scale", 1.0)))
	_corpse_cache[mob_id] = tex
	return tex

static func _compose_last_hurt(layers: Array, scale: float) -> Texture2D:
	var size := 0
	for l: Dictionary in layers:
		if l["anims"].has("hurt"):
			size = maxi(size, int(l["anims"]["hurt"][2]))
	if size == 0:
		return null
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for l: Dictionary in layers:
		if not l["anims"].has("hurt"):
			continue
		var info: Array = l["anims"]["hurt"]
		var src_tex := load(l["texture"]) as Texture2D
		if src_tex == null:
			continue
		var src := src_tex.get_image()
		if src == null:
			continue
		if src.is_compressed():
			src.decompress()
		src.convert(Image.FORMAT_RGBA8)
		var fs := int(info[2])
		var col := int(info[3]) - 1
		var rect := Rect2i(int(info[0]) + col * fs, int(info[1]), fs, fs)
		var pad := (size - fs) / 2
		img.blend_rect(src, rect, Vector2i(pad, pad))
	if not is_equal_approx(scale, 1.0):
		var s := maxi(1, int(round(size * scale)))
		img.resize(s, s, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)
