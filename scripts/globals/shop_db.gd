extends Node
## Carrega data/shops.json no boot. Cada loja tem `name`, `sell_price_ratio`
## (fração do `value` do item ao vender, ex: 0.5) e `stock` (array de
## `{item_id, price}`).

const SHOPS_PATH := "res://data/shops.json"

var _shops: Dictionary = {}

func _ready() -> void:
	var f := FileAccess.open(SHOPS_PATH, FileAccess.READ)
	if f == null:
		push_error("ShopDB: não consegui abrir %s" % SHOPS_PATH)
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("ShopDB: %s não é um JSON object válido" % SHOPS_PATH)
		return
	_shops = parsed

func get_shop(shop_id: String) -> Dictionary:
	if not _shops.has(shop_id):
		push_warning("ShopDB: shop_id desconhecido: %s" % shop_id)
		return {}
	return _shops[shop_id]

func has_shop(shop_id: String) -> bool:
	return _shops.has(shop_id)
