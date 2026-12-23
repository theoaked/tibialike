extends RefCounted
class_name WeaponTypes
## v11 — tipos de arma e de mão oposta (data/weapon_types.json). Tudo
## estático, com o JSON lido uma vez (cache). Usado pelo Equipment (regras
## de mão, peso, focos), pelo player (recarga, alcance, crítico, atordoar)
## e pelo ItemDB (tooltip).
##
## Tipo de um item: `equip.weapon_type` no items.json; sem o campo, deduz
## (arco = `ranged`, cajado = poder mágico > ataque, outra arma = espada,
## mão oposta = escudo) — itens de mods/saves antigos continuam valendo.
##
## Dano por golpe (ver `hit_mult`): (golpe base + attack) × cooldown /
## reference_cooldown × dps_mult. Como a recarga é o próprio cooldown, o
## dano por segundo fica ≈ (golpe base + attack) / reference_cooldown ×
## dps_mult: o `attack` do item é a "força" comparável entre tipos, e a arma
## lenta dá golpes maiores.

const PATH := "res://data/weapon_types.json"
## Recarga do golpe sem arma (= player.attack_cooldown).
const DEFAULT_COOLDOWN := 0.6

static var _data: Dictionary = {}
static var _loaded := false

## Bloco `equip` do item. Pega o autoload ItemDB pela árvore (não pelo
## identificador): checagens `--script` compilam esta classe antes dos
## autoloads existirem como globais.
static func _equip(item_id: String) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var db: Node = tree.root.get_node_or_null("ItemDB") if tree else null
	return db.get_equip(item_id) if db and not item_id.is_empty() else {}

static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("WeaponTypes: %s não é um JSON object válido" % PATH)
		return
	_data = parsed

## Ids de todos os tipos (ordem do arquivo).
static func all_ids() -> Array[String]:
	_ensure()
	var out: Array[String] = []
	for k in _data.get("types", {}).keys():
		out.append(String(k))
	return out

static func has_type(type_id: String) -> bool:
	_ensure()
	return _data.get("types", {}).has(type_id)

## Definição do tipo ({} se não existir).
static func get_type(type_id: String) -> Dictionary:
	_ensure()
	return _data.get("types", {}).get(type_id, {})

## Recarga de referência (golpe sem arma; o dano por golpe escala por ela).
static func reference_cooldown() -> float:
	_ensure()
	return float(_data.get("reference_cooldown", DEFAULT_COOLDOWN))

## Multiplicador da recarga com faca nas duas mãos.
static func dual_wield_mult() -> float:
	_ensure()
	return float(_data.get("dual_wield_cooldown_mult", 0.8))

## Tipo do item ("" se não for equipável).
static func of_item(item_id: String) -> String:
	if item_id.is_empty():
		return ""
	var eq := _equip(item_id)
	if eq.is_empty():
		return ""
	var explicit := String(eq.get("weapon_type", ""))
	if not explicit.is_empty() and has_type(explicit):
		return explicit
	match String(eq.get("slot", "")):
		"weapon":
			if bool(eq.get("ranged", false)):
				return "bow"
			if int(eq.get("magic_power", 0)) > int(eq.get("attack", 0)):
				return "staff"
			return "sword"
		"shield":
			return "shield"
	return ""

## Nome legível do tipo do item ("" se não tiver tipo).
static func type_name(item_id: String) -> String:
	return String(get_type(of_item(item_id)).get("name", ""))

## Mãos da arma (2 = duas mãos; 1 = uma; 0 = não é arma de mão principal).
static func hands(item_id: String) -> int:
	var t := get_type(of_item(item_id))
	if String(t.get("slot", "")) != "weapon":
		return 0
	return int(t.get("hands", 1))

static func is_two_handed(item_id: String) -> bool:
	return hands(item_id) >= 2

## Arma de mão principal que também vai na mão oposta (faca).
static func can_offhand(item_id: String) -> bool:
	return bool(get_type(of_item(item_id)).get("offhand", false))

## Item que ocupa a mão oposta (escudo, escudo pesado, foco ou faca).
static func fits_offhand(item_id: String) -> bool:
	var eq := _equip(item_id)
	return String(eq.get("slot", "")) == "shield" or can_offhand(item_id)

## Golpeia corpo a corpo com o item? (arco não: o golpe vira soco.)
static func is_melee(item_id: String) -> bool:
	var t := get_type(of_item(item_id))
	return String(t.get("slot", "")) == "weapon" and bool(t.get("melee", true))

## Recarga base do golpe com a arma (sem dual wield / escudo pesado).
static func cooldown(item_id: String) -> float:
	if item_id.is_empty() or not is_melee(item_id):
		return reference_cooldown()
	return float(get_type(of_item(item_id)).get("cooldown", reference_cooldown()))

## Fator do dano POR GOLPE (antes da skill): cooldown / referência × dps_mult.
## 1.0 sem arma ou com arco.
static func hit_mult(item_id: String) -> float:
	if item_id.is_empty() or not is_melee(item_id):
		return 1.0
	var t := get_type(of_item(item_id))
	return cooldown(item_id) / reference_cooldown() * float(t.get("dps_mult", 1.0))

## Modificadores do Stats do item enquanto equipado: os `mods` do tipo
## (peso, bloqueio) + `move_speed_pct` do próprio item, se tiver.
static func item_mods(item_id: String) -> Dictionary:
	var out := {}
	var t := get_type(of_item(item_id))
	var m: Dictionary = t.get("mods", {})
	for k in m:
		out[k] = float(out.get(k, 0.0)) + float(m[k])
	var eq := _equip(item_id)
	if eq.has("move_speed_pct"):
		out["move_speed_pct"] = float(out.get("move_speed_pct", 0.0)) + float(eq["move_speed_pct"])
	return out

## Magias que o item dá enquanto equipado (`equip.grants_spells`, focos).
static func granted_spells(item_id: String) -> Array[String]:
	var out: Array[String] = []
	for s in _equip(item_id).get("grants_spells", []):
		out.append(String(s))
	return out
