extends SceneTree
## Checagem headless da arte dos slots novos da v12 (Agente V):
##  - ícone 32x32 de cada um dos 15 itens base (assets/sprites/items/<id>.png);
##  - entrada `pl` == ["plb_<id>"] no data/appearance.json e
##    `LpcAppearance.native_slot_layers` devolve essa camada no slot do item;
##  - sheet `plb_<id>` com 1 camada, o mesmo layout de animações e o mesmo
##    tamanho de textura do corpo base (`plb_base`), e pixels visíveis;
##  - z na faixa documentada em tools/build_slots_v12.py: calças 10, botas 11,
##    cinto 15, ombreiras 16, luvas 17 (todas entre a armadura 12 / cabelo 13 /
##    elmo 14 e a arma da frente 40, exceto calças/botas, sob a armadura);
##  - as classes têm `slot_defaults` legs/boots = roupa inicial.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_v12_art.gd -- --save-path=<tmp>/
##
## Não toca em save nenhum (só lê dados e texturas). Sai com 1 se algo falhar.

const ITEMS := {
	"cloth_pants": "legs", "leather_pants": "legs", "plate_greaves": "legs",
	"leather_boots": "boots", "iron_boots": "boots", "swift_boots": "boots",
	"leather_gloves": "gloves", "iron_gauntlets": "gloves", "silk_gloves": "gloves",
	"leather_pauldrons": "shoulders", "iron_pauldrons": "shoulders", "arcane_mantle": "shoulders",
	"rope_belt": "belt", "leather_belt": "belt", "warlord_belt": "belt",
}
const Z := {"legs": 10, "boots": 11, "belt": 15, "shoulders": 16, "gloves": 17}
const Z_MIN := 10
const Z_MAX := 17
const Z_ARMOR := 12
const Z_WEAPON := 40

var _fails: Array[String] = []
var _oks := 0

func _initialize() -> void:
	# Adiado: os autoloads (ItemDB, usado por WeaponTypes) entram na árvore
	# depois do _initialize.
	_run.call_deferred()

func _run() -> void:
	var LA: Script = load("res://scripts/visual/lpc_appearance.gd")
	var base := _sheet("plb_base")
	var base_layer: Dictionary = base.get("layers", [{}])[0]
	var base_anims: Dictionary = base_layer.get("anims", {})
	_check(not base_anims.is_empty(), "plb_base sem animações")
	var base_tex: Texture2D = load(String(base_layer.get("texture", "")))
	for id: String in ITEMS:
		var slot: String = ITEMS[id]
		var icon := "res://assets/sprites/items/%s.png" % id
		_check(ResourceLoader.exists(icon), "%s: ícone faltando" % id)
		if ResourceLoader.exists(icon):
			var tex: Texture2D = load(icon)
			_check(tex.get_width() == 32 and tex.get_height() == 32, "%s: ícone não é 32x32" % id)
		var e: Dictionary = LA.entry("items", id)
		var pl: Array = e.get("pl", [])
		_check(pl == ["plb_" + id], "%s: pl = %s" % [id, pl])
		_check(not e.has("pl_off"), "%s: pl_off inesperado" % id)
		_check(LA.native_slot_layers(id, slot, {}) == pl, "%s: native_slot_layers(%s) não usa pl" % [id, slot])
		var m := _sheet("plb_" + id)
		var layers: Array = m.get("layers", [])
		_check(layers.size() == 1, "%s: plb_%s deveria ter 1 camada" % [id, id])
		if layers.size() != 1:
			continue
		var l: Dictionary = layers[0]
		var z := int(l.get("z", -999))
		_check(z == int(Z[slot]), "%s: z %d (esperado %d para %s)" % [id, z, Z[slot], slot])
		_check(z >= Z_MIN and z <= Z_MAX and z < Z_WEAPON, "%s: z %d fora da faixa %d..%d" % [id, z, Z_MIN, Z_MAX])
		if slot in ["legs", "boots"]:
			_check(z < Z_ARMOR, "%s: calça/bota deveria ficar sob a armadura" % id)
		else:
			_check(z > Z_ARMOR, "%s: deveria ficar sobre a armadura" % id)
		_check(l.get("anims", {}) == base_anims, "%s: layout diferente do plb_base" % id)
		_check(is_equal_approx(float(m.get("foot", 0.0)), float(base.get("foot", -1.0))), "%s: pé diferente do plb_base" % id)
		var tp := String(l.get("texture", ""))
		_check(ResourceLoader.exists(tp), "%s: textura %s" % [id, tp])
		if ResourceLoader.exists(tp) and base_tex != null:
			var t: Texture2D = load(tp)
			_check(t.get_size() == base_tex.get_size(), "%s: textura %s != plb_base %s" % [id, t.get_size(), base_tex.get_size()])
			var img := t.get_image()
			_check(img != null and img.get_used_rect().size != Vector2i.ZERO, "%s: sheet vazia" % id)
	# botas sobre calças; cinto < ombreiras < luvas
	_check(int(Z["boots"]) > int(Z["legs"]), "botas deveriam ficar sobre as calças")
	_check(int(Z["belt"]) < int(Z["shoulders"]) and int(Z["shoulders"]) < int(Z["gloves"]), "ordem cinto/ombreiras/luvas")
	for cls in ["knight", "paladin", "mage"]:
		var c: Dictionary = LA.entry("classes", cls)
		var sd: Dictionary = c.get("slot_defaults", {})
		_check(sd.get("legs", []) == ["plb_pants"], "%s: slot_defaults.legs" % cls)
		_check(sd.get("boots", []) == ["plb_boots"], "%s: slot_defaults.boots" % cls)
		_check(LA.native_slot_layers("", "legs", sd) == ["plb_pants"], "%s: legs vazio sem a calça inicial" % cls)
	print("check_v12_art: %d ok, %d falhas" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _sheet(id: String) -> Dictionary:
	var path := "res://assets/chars/%s.json" % id
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}

func _check(cond: bool, msg: String) -> void:
	if cond:
		_oks += 1
	else:
		_fails.append(msg)
		printerr("FALHOU: ", msg)
