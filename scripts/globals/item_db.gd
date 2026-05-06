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
