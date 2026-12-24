extends Node
## Carrega data/shops.json no boot. Cada loja tem `name`, `sell_price_ratio`
## (fração do `value` do item ao vender, ex: 0.5) e `stock` (array de
## `{item_id, price}`).
##
## Bastião vende equipamento comum. As demais lojas podem oferecer
## equipamento incomum e raro do próprio estoque.

const SHOPS_PATH := "res://data/shops.json"
const STARTING_SHOPS := ["general_store", "blacksmith_shop", "healer_shop", "mage_shop"]

var _shops: Dictionary = {}
var _filtered: Dictionary = {}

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
	if not _filtered.has(shop_id):
		_filtered[shop_id] = true
		var shop: Dictionary = _shops[shop_id]
		shop["stock"] = shop.get("stock", []).filter(func(e): return sells(String(e.get("item_id", "")), shop_id))
	return _shops[shop_id]

static func sells(item_id: String, shop_id := "") -> bool:
	if not ItemDB.is_equipable(item_id):
		return true
	var tier := ItemDB.tier(item_id)
	if shop_id.is_empty() or shop_id in STARTING_SHOPS:
		return tier == "common"
	return tier in ["common", "uncommon", "rare"]

func has_shop(shop_id: String) -> bool:
	return _shops.has(shop_id)
