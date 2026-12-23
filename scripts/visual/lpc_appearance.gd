extends RefCounted
class_name LpcAppearance
## Dados de aparência dos personagens (paper doll), com cache estático.
## (O nome da classe vem da rodada v3, quando a arte era LPC; o LPC foi
## removido na v5 e hoje só existem as sheets do PixelLab.)
##
##  - `assets/chars/<sheet_id>.json`: manifesto de cada sheet, gerado por
##    `tools/build_pixellab.py`. Cada sheet tem 1 camada com textura, `z`
##    (ordem de desenho) e onde cada animação está no atlas:
##    `anims[anim] = [x, y, tamanho_quadro, colunas, linhas]`, mais `foot`.
##  - `data/appearance.json`: classe / item / npc / mob -> lista de sheets.
##
## Nome de parte é resolvido como `<nome>_<body>` e, se não existir,
## `<nome>`. Parte que não existe é ignorada (nunca quebra o jogo).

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
	_parts = {}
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
## v11 — faca na MÃO OPOSTA (slot `shield` com item de arma, dual wield):
## usa `pl_off` do item no appearance.json ou, sem o campo, a sheet
## `plb_<id>_off` se existir; sem nenhuma das duas, não desenha nada (nunca
## a camada da mão principal, que sairia na mão errada).
static func native_slot_layers(item_id: String, slot: String, defaults: Dictionary) -> Array:
	if slot == "shield" and not item_id.is_empty() and WeaponTypes.can_offhand(item_id):
		var off: Variant = entry("items", item_id).get("pl_off")
		if off is Array and not (off as Array).is_empty():
			return off
		var conv := "plb_%s_off" % item_id
		return [conv] if _parts.has(conv) else []
	if not item_id.is_empty():
		var e := entry("items", item_id)
		var pl: Variant = e.get("pl")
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

# ---------------------------------------------------------------------------
# Criador de personagem (v6): cores de pele/cabelo/roupa por troca de paleta
# ---------------------------------------------------------------------------
# Aparência = {"skin": id, "hair": id, "outfit": id} (ids de
# data/character_options.json). Guardada em GameState.appearance e no save.
# O CharacterVisual aplica `palette_material(part, aparência)` nas camadas
# com regra (plb_base, plb_hair, plb_tunic, plb_pants); itens equipados não
# têm regra, então nunca mudam de cor.

const OPTIONS_PATH := "res://data/character_options.json"
const PALETTE_SHADER_PATH := "res://assets/shaders/palette_swap.gdshader"
## Grupos de opção, na ordem da tela de seleção.
const APPEARANCE_GROUPS := ["skin", "hair", "outfit"]
const MAX_STOPS := 8

static var _options: Dictionary = {}
static var _options_loaded := false
static var _material_cache: Dictionary = {}
static var _palette_shader: Shader

static func _ensure_options() -> void:
	if _options_loaded:
		return
	_options_loaded = true
	_options = _read_json(OPTIONS_PATH)

## Lista de opções de um grupo: [{id, name, swatch, ramps}], na ordem do JSON.
static func appearance_options(group: String) -> Array:
	_ensure_options()
	var v: Variant = _options.get("options", {}).get(group, [])
	return v if v is Array else []

## Aparência padrão (defaults do JSON; se faltar, 1ª opção de cada grupo).
static func default_appearance() -> Dictionary:
	_ensure_options()
	var d: Dictionary = _options.get("defaults", {})
	var out := {}
	for g in APPEARANCE_GROUPS:
		var id := String(d.get(g, ""))
		if appearance_option(g, id).is_empty():
			var opts := appearance_options(g)
			id = String(opts[0].get("id", "")) if not opts.is_empty() else ""
		out[g] = id
	return out

## Completa/corrige uma aparência (save antigo, id removido do JSON, lixo):
## grupo ausente ou id desconhecido vira o padrão. Nunca falha.
static func normalize_appearance(app: Variant) -> Dictionary:
	var out := default_appearance()
	if app is Dictionary:
		for g in APPEARANCE_GROUPS:
			var id := String((app as Dictionary).get(g, ""))
			if not appearance_option(g, id).is_empty():
				out[g] = id
	return out

static func appearance_option(group: String, id: String) -> Dictionary:
	if id.is_empty():
		return {}
	for o: Variant in appearance_options(group):
		if o is Dictionary and String(o.get("id", "")) == id:
			return o
	return {}

## A sheet `part` tem regra de troca de paleta?
static func has_palette_rule(part: String) -> bool:
	_ensure_options()
	return (_options.get("rules", {}) as Dictionary).has(part)

## Rampa de destino (cores) da sheet `part` para a aparência; [] = original.
static func palette_ramp(part: String, app: Dictionary) -> Array:
	for g in APPEARANCE_GROUPS:
		var o := appearance_option(g, String(app.get(g, "")))
		var r: Variant = o.get("ramps", {}).get(part)
		if r is Array and not (r as Array).is_empty():
			return r
	return []

## ShaderMaterial da troca de paleta para a sheet `part`, ou null se a sheet
## não tem regra ou a aparência usa a cor original nela. Cacheado (um
## material compartilhado por sheet+cor).
static func palette_material(part: String, app: Dictionary) -> ShaderMaterial:
	if not has_palette_rule(part):
		return null
	var ramp := palette_ramp(part, app)
	var rule: Dictionary = _options["rules"][part]
	var src: Array = rule.get("src", [])
	if ramp.size() < 2 or ramp.size() != src.size() or src.size() > MAX_STOPS:
		if not ramp.is_empty():
			push_warning("character_options: rampa de %s com %d cores (src tem %d)" % [part, ramp.size(), src.size()])
		return null
	var key := "%s#%s" % [part, ",".join(PackedStringArray(ramp))]
	if _material_cache.has(key):
		return _material_cache[key]
	if _palette_shader == null:
		_palette_shader = load(PALETTE_SHADER_PATH) as Shader
	if _palette_shader == null:
		return null
	var lums := PackedFloat32Array()
	var dst := PackedVector3Array()
	for i in MAX_STOPS:
		var j := mini(i, src.size() - 1)
		lums.append(color_luma(Color(String(src[j]))))
		var c := Color(String(ramp[j]))
		dst.append(Vector3(c.r, c.g, c.b))
	var sat: Array = rule.get("sat", [0.0, 1.0])
	var val: Array = rule.get("val", [0.0, 1.0])
	var m := ShaderMaterial.new()
	m.shader = _palette_shader
	m.set_shader_parameter("hue_center", float(rule.get("hue", 0.0)))
	m.set_shader_parameter("hue_width", float(rule.get("hue_width", 0.5)))
	m.set_shader_parameter("sat_range", Vector2(float(sat[0]), float(sat[1])))
	m.set_shader_parameter("val_range", Vector2(float(val[0]), float(val[1])))
	m.set_shader_parameter("stop_count", src.size())
	m.set_shader_parameter("src_lum", lums)
	m.set_shader_parameter("dst", dst)
	_material_cache[key] = m
	return m

## Luminância usada pelo shader (mesmos pesos).
static func color_luma(c: Color) -> float:
	return c.r * 0.299 + c.g * 0.587 + c.b * 0.114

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
