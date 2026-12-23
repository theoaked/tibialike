extends Node
## Carrega data/shops.json no boot. Cada loja tem `name`, `sell_price_ratio`
## (fração do `value` do item ao vender, ex: 0.5) e `stock` (array de
## `{item_id, price}`).
##
## v14: lojas só vendem equipamento **comum** (`ItemDB.tier == "common"`);
## consumíveis e materiais não entram nessa regra. O filtro roda na 1ª
## leitura de cada loja, então vale mesmo se o shops.json trouxer itens
## mais raros.

const SHOPS_PATH := "res://data/shops.json"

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
		shop["stock"] = shop.get("stock", []).filter(func(e): return sells(String(e.get("item_id", ""))))
	return _shops[shop_id]

## Equipável só se for comum; o resto (poções, materiais) sempre pode.
static func sells(item_id: String) -> bool:
	if not ItemDB.is_equipable(item_id):
		return true
	return ItemDB.tier(item_id) == "common"

func has_shop(shop_id: String) -> bool:
	return _shops.has(shop_id)
