extends Node
## Base do personagem e arquétipos (v9 — personagem sem classe).
##
## `data/classes.json` tem só a base `adventurer`: `stats` (nível 1),
## `stats_per_level`, `melee_damage`, `attack_stamina_cost`, `loadout`,
## `primary_attack`, `known_spells` (magias que todo personagem conhece) e
## `skill_kits` (kit inicial por skill). `data/archetypes.json` tem as 16+
## "classes" informativas: `name`, `description`, `profile` (distribuição
## típica de skills) e `chest_class`.
##
## `get_class_def(id)` continua existindo para quem já usava (SpellCaster,
## PerkSystem, UI): para qualquer arquétipo (ou id vazio/desconhecido de
## save antigo) devolve a base `adventurer` com `name`/`description` do
## arquétipo por cima. Ou seja, o arquétipo NÃO muda stats — é só o nome.
##
## Arquétipo = o de maior similaridade de cosseno entre o vetor de skills do
## player e o `profile` (empate: ordem do arquivo). Ver `closest_archetype`.
##
## Nome do autoload é PlayerClassDB e não ClassDB pra não colidir com o
## singleton nativo do Godot (ClassDB).

const CLASSES_PATH := "res://data/classes.json"
const ARCHETYPES_PATH := "res://data/archetypes.json"
const BASE_ID := "adventurer"
## Arquétipo usado quando não há skills (não deve acontecer em jogo).
const FALLBACK_ARCHETYPE := "warrior"

var _classes: Dictionary = {}
var _archetypes: Dictionary = {}
var _archetype_order: Array[String] = []

func _ready() -> void:
	_classes = _load_json(CLASSES_PATH)
	_archetypes = _load_json(ARCHETYPES_PATH)
	for k in _archetypes.keys():
		if not String(k).begins_with("_"):
			_archetype_order.append(String(k))

func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("PlayerClassDB: não consegui abrir %s" % path)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("PlayerClassDB: %s não é um JSON object válido" % path)
		return {}
	var out: Dictionary = parsed
	return out

# --- Base / compatibilidade ---------------------------------------------------

## Definição da base do personagem (`adventurer`).
func base_def() -> Dictionary:
	return _classes.get(BASE_ID, {})

## Nome `get_class_def` (não `get_class`) porque Object já tem
## `get_class()`. v9: base + nome/descrição do arquétipo `class_id`.
func get_class_def(class_id: String) -> Dictionary:
	var def: Dictionary = base_def().duplicate(true)
	if _archetypes.has(class_id) and not class_id.begins_with("_"):
		var a: Dictionary = _archetypes[class_id]
		def["name"] = a.get("name", class_id)
		def["description"] = a.get("description", "")
		def["profile"] = a.get("profile", {})
	return def

## true para a base e para qualquer arquétipo.
func has_class(class_id: String) -> bool:
	return class_id == BASE_ID or (_archetypes.has(class_id) and not class_id.begins_with("_"))

## Ids dos arquétipos (ordem do arquivo).
func all_ids() -> Array:
	return _archetype_order.duplicate()

## Magias que todo personagem conhece (sem precisar de talento).
func base_known_spells() -> Array[String]:
	var out: Array[String] = []
	for s in base_def().get("known_spells", []):
		out.append(String(s))
	return out

# --- Arquétipos ---------------------------------------------------------------

func archetype_ids() -> Array[String]:
	return _archetype_order.duplicate()

func has_archetype(id: String) -> bool:
	return _archetype_order.has(id)

func get_archetype(id: String) -> Dictionary:
	return _archetypes.get(id, {}) if has_archetype(id) else {}

func archetype_name(id: String) -> String:
	return String(get_archetype(id).get("name", id))

func archetype_description(id: String) -> String:
	return String(get_archetype(id).get("description", ""))

## Perfil do arquétipo completo (todas as skills, 0 nas ausentes).
func archetype_profile(id: String) -> Dictionary:
	var p: Dictionary = get_archetype(id).get("profile", {})
	var out := {}
	for s: String in Stats.SKILL_IDS:
		out[s] = int(p.get(s, 0))
	return out

## Similaridade de cosseno (0..1) entre duas distribuições de skills.
static func cosine(a: Dictionary, b: Dictionary) -> float:
	var dot := 0.0
	var na := 0.0
	var nb := 0.0
	for s: String in Stats.SKILL_IDS:
		var x := float(a.get(s, 0))
		var y := float(b.get(s, 0))
		dot += x * y
		na += x * x
		nb += y * y
	if na <= 0.0 or nb <= 0.0:
		return 0.0
	return dot / (sqrt(na) * sqrt(nb))

## Todos os arquétipos ordenados do mais ao menos parecido:
## [{id, name, score}] (score = cosseno 0..1).
func archetype_ranking(skills: Dictionary) -> Array:
	var out: Array = []
	for id in _archetype_order:
		out.append({"id": id, "name": archetype_name(id), "score": cosine(skills, archetype_profile(id))})
	# sort_custom não é estável: desempata pela ordem do arquivo.
	out.sort_custom(func(x, y):
		if not is_equal_approx(float(x["score"]), float(y["score"])):
			return float(x["score"]) > float(y["score"])
		return _archetype_order.find(x["id"]) < _archetype_order.find(y["id"]))
	return out

## Id do arquétipo mais parecido com a distribuição `skills`.
func closest_archetype(skills: Dictionary) -> String:
	var total := 0
	for s: String in Stats.SKILL_IDS:
		total += int(skills.get(s, 0))
	if total <= 0 or _archetype_order.is_empty():
		return FALLBACK_ARCHETYPE
	return String(archetype_ranking(skills)[0]["id"])

## Classe antiga usada nas recompensas `by_class` dos baús.
func chest_class(archetype_id: String) -> String:
	return String(get_archetype(archetype_id).get("chest_class", archetype_id))

# --- Kit inicial --------------------------------------------------------------

## As 2 skills mais altas (empate: ordem de Stats.SKILL_IDS).
static func top_skills(skills: Dictionary, n: int = 2) -> Array[String]:
	var ids: Array[String] = []
	for s: String in Stats.SKILL_IDS:
		if int(skills.get(s, 0)) > 0:
			ids.append(s)
	ids.sort_custom(func(a, b):
		var va := int(skills.get(a, 0))
		var vb := int(skills.get(b, 0))
		if va != vb:
			return va > vb
		return Stats.SKILL_IDS.find(a) < Stats.SKILL_IDS.find(b))
	return ids.slice(0, n)

## Kit inicial pela distribuição da criação:
## {equipment: {slot: item_id}, items: [{item_id, count}], primary, loadout: [5]}.
## A skill mais alta escolhe arma + ataque padrão + magias (`main`) e as duas
## mais altas somam as peças/itens de `extra` (sem sobrescrever slot ocupado).
## v14 — KIT DO ARQUÉTIPO: se o arquétipo mais parecido (`closest_archetype`)
## tem `kit` em data/archetypes.json ({weapon, primary, spells, equipment}),
## ele substitui o `main` da skill mais alta e as peças de `kit.equipment`
## entram antes das de `extra`. Hoje só o paladino tem (martelo de uma mão +
## escudo + Golpe, em vez do cajado da skill Sagrada); os outros arquétipos
## seguem só o kit da skill. Vale para o preset e para qualquer
## distribuição cujo arquétipo mostrado seja o paladino.
func starting_kit(skills: Dictionary) -> Dictionary:
	var base := base_def()
	var kits: Dictionary = base.get("skill_kits", {})
	var top := top_skills(skills, 2)
	var equipment := {}
	var items: Array = []
	var primary := String(base.get("primary_attack", "melee_strike"))
	var spells: Array[String] = []
	var akit := archetype_kit(skills)
	if not top.is_empty():
		var main: Dictionary = akit if not akit.is_empty() else kits.get(top[0], {}).get("main", {})
		var weapon := String(main.get("weapon", ""))
		if not weapon.is_empty():
			equipment["weapon"] = weapon
		primary = String(main.get("primary", primary))
		for s in main.get("spells", []):
			if not spells.has(String(s)):
				spells.append(String(s))
		var aeq: Dictionary = akit.get("equipment", {})
		for slot in aeq.keys():
			if not String(aeq[slot]).is_empty():
				equipment[slot] = String(aeq[slot])
	for sk in top:
		var extra: Dictionary = kits.get(sk, {}).get("extra", {})
		var eq: Dictionary = extra.get("equipment", {})
		for slot in eq.keys():
			if not equipment.has(slot) and not String(eq[slot]).is_empty():
				equipment[slot] = String(eq[slot])
		for e in extra.get("items", []):
			_add_item(items, String(e.get("item_id", "")), int(e.get("count", 1)))
	for e in base.get("starting_inventory", []):
		_add_item(items, String(e.get("item_id", "")), int(e.get("count", 1)))
	# Barra: magias do kit + as da base (ex.: Cura), sem repetir.
	for s in base.get("loadout", []):
		var id := String(s)
		if not id.is_empty() and not spells.has(id):
			spells.append(id)
	var loadout: Array[String] = []
	for i in 5:
		loadout.append(spells[i] if i < spells.size() else "")
	return {"equipment": equipment, "items": items, "primary": primary, "loadout": loadout}

## v14: `kit` do arquétipo mais parecido com `skills` ({} se não tiver).
func archetype_kit(skills: Dictionary) -> Dictionary:
	var total := 0
	for s: String in Stats.SKILL_IDS:
		total += int(skills.get(s, 0))
	if total <= 0:
		return {}
	return get_archetype(closest_archetype(skills)).get("kit", {})

static func _add_item(items: Array, item_id: String, count: int) -> void:
	if item_id.is_empty() or count <= 0:
		return
	for e in items:
		if String(e["item_id"]) == item_id:
			e["count"] = int(e["count"]) + count
			return
	items.append({"item_id": item_id, "count": count})
