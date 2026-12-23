extends SceneTree
## Checagem headless da arte das armas novas (v11, Agente A):
##  - ícone 32x32 de cada um dos 25 itens novos (assets/sprites/items/<id>.png);
##  - entrada `pl` no data/appearance.json e sheet do paper doll com o mesmo
##    layout de animações do corpo base (`plb_base`) e camada de trás (z < 0);
##  - facas: `pl_off` (mão esquerda) e `LpcAppearance.native_slot_layers` usa
##    a camada da mão oposta no slot `shield` e a normal no slot `weapon`;
##  - itens antigos continuam sem `pl_off` (escudo na mão oposta = `pl`).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_weapons_art_v11.gd -- --save-path=<tmp>/
##
## Não toca em save nenhum (só lê dados e texturas). Sai com 1 se algo falhar.

const IDS := ["rusty_dagger", "iron_dagger", "shadow_fang", "ashigaru_katana", "moonlit_katana",
	"hunting_spear", "iron_spear", "dragoon_spear", "hatchet", "bearded_axe", "runic_axe",
	"apprentice_wand", "ember_wand", "void_wand", "knight_longsword", "war_maul", "iron_warhammer",
	"thunder_hammer", "tower_shield", "bastion_shield", "apprentice_tome", "frost_orb", "ember_stone",
	"necro_tome", "sun_relic"]
const DAGGERS := ["rusty_dagger", "iron_dagger", "shadow_fang"]

var _fails: Array[String] = []
var _oks := 0

func _initialize() -> void:
	# Adiado: os autoloads (ItemDB, usado por WeaponTypes) entram na árvore
	# depois do _initialize.
	_run.call_deferred()

func _run() -> void:
	var LA: Script = load("res://scripts/visual/lpc_appearance.gd")
	var base := _sheet("plb_base")
	var base_anims: Dictionary = base.get("layers", [{}])[0].get("anims", {})
	_check(not base_anims.is_empty(), "plb_base sem animações")
	for id: String in IDS:
		var icon := "res://assets/sprites/items/%s.png" % id
		_check(ResourceLoader.exists(icon), "%s: ícone faltando" % id)
		if ResourceLoader.exists(icon):
			var tex: Texture2D = load(icon)
			_check(tex.get_width() == 32 and tex.get_height() == 32, "%s: ícone não é 32x32" % id)
		var e: Dictionary = LA.entry("items", id)
		var pl: Array = e.get("pl", [])
		_check(pl == ["plb_" + id], "%s: pl = %s" % [id, pl])
		_check_layer(id, "plb_" + id, base_anims)
		if id in DAGGERS:
			var off: Array = e.get("pl_off", [])
			_check(off == ["plb_%s_off" % id], "%s: pl_off = %s" % [id, off])
			_check_layer(id, "plb_%s_off" % id, base_anims)
			_check(LA.native_slot_layers(id, "shield", {}) == off, "%s: mão oposta não usa pl_off" % id)
			_check(LA.native_slot_layers(id, "weapon", {}) == pl, "%s: mão principal não usa pl" % id)
		else:
			_check(not e.has("pl_off"), "%s: pl_off inesperado" % id)
			_check(LA.native_slot_layers(id, "shield", {}) == pl, "%s: slot shield não usa pl" % id)
	_check(LA.native_slot_layers("iron_shield", "shield", {}) == ["plb_iron_shield"], "escudo antigo mudou")
	_check(LA.native_slot_layers("", "shield", {"shield": ["x"]}) == ["x"], "slot vazio sem default")
	print("check_weapons_art_v11: %d ok, %d falhas" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _sheet(id: String) -> Dictionary:
	var path := "res://assets/chars/%s.json" % id
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}

func _check_layer(id: String, sheet_id: String, base_anims: Dictionary) -> void:
	var m := _sheet(sheet_id)
	var layers: Array = m.get("layers", [])
	_check(layers.size() == 2, "%s: %s deveria ter frente + trás" % [id, sheet_id])
	if layers.size() != 2:
		return
	_check(int(layers[0]["z"]) > 0 and int(layers[1]["z"]) < 0, "%s: z das camadas" % sheet_id)
	for l: Dictionary in layers:
		_check(ResourceLoader.exists(String(l["texture"])), "%s: textura %s" % [sheet_id, l["texture"]])
		_check(l["anims"] == base_anims, "%s: layout diferente do plb_base" % sheet_id)

func _check(cond: bool, msg: String) -> void:
	if cond:
		_oks += 1
	else:
		_fails.append(msg)
		printerr("FALHOU: ", msg)
