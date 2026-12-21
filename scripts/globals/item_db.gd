extends Node
## Carrega data/items.json no boot. Use `ItemDB.get_item("gold_coin")`
## para acessar a definição. Adicionar/editar items: mexa no JSON, sem
## tocar em código.

const ITEMS_PATH := "res://data/items.json"

var _items: Dictionary = {}

func _ready() -> void:
	var f := FileAccess.open(ITEMS_PATH, FileAccess.READ)
	if f == null:
		push_error("ItemDB: não consegui abrir %s" % ITEMS_PATH)
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("ItemDB: %s não é um JSON object válido" % ITEMS_PATH)
		return
	_items = parsed

func get_item(item_id: String) -> Dictionary:
	if not _items.has(item_id):
		push_warning("ItemDB: item_id desconhecido: %s" % item_id)
		return {}
	return _items[item_id]

func has_item(item_id: String) -> bool:
	return _items.has(item_id)

func all_ids() -> Array:
	return _items.keys()

## Bloco `equip` do item (`{slot, attack?, defense?, magic_power?,
## ranged?, classes?}`) ou {} se o item não é equipável.
func get_equip(item_id: String) -> Dictionary:
	if not _items.has(item_id):
		return {}
	return _items[item_id].get("equip", {})

func is_equipable(item_id: String) -> bool:
	return not get_equip(item_id).is_empty()

## Classe pode usar o item? Sem `classes` (ou lista vazia) = qualquer classe.
func class_can_equip(item_id: String, class_id: String) -> bool:
	var classes: Array = get_equip(item_id).get("classes", [])
	return classes.is_empty() or classes.has(class_id)

## Resumo legível dos bônus de um equipável, ex: "Ataque 7 · Defesa 2".
## Usado em tooltips do inventário e na loja. Vazio se não for equipável.
func equip_summary(item_id: String) -> String:
	var eq := get_equip(item_id)
	if eq.is_empty():
		return ""
	var parts: Array[String] = []
	if int(eq.get("attack", 0)) != 0:
		parts.append("Ataque %d%s" % [int(eq["attack"]), " (distância)" if eq.get("ranged", false) else ""])
	if int(eq.get("defense", 0)) != 0:
		parts.append("Defesa %d" % int(eq["defense"]))
	if int(eq.get("magic_power", 0)) != 0:
		parts.append("Poder mágico %d" % int(eq["magic_power"]))
	var classes: Array = eq.get("classes", [])
	if not classes.is_empty():
		var names: Array[String] = []
		for c in classes:
			names.append(String(PlayerClassDB.get_class_def(String(c)).get("name", c)))
		parts.append("Classes: " + ", ".join(names))
	return " · ".join(parts)
