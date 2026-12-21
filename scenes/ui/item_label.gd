extends Label
class_name ItemLabel
## Label de nome de item (linhas da loja/saque) com o tooltip rico do item
## e `item_hovered` no mouse — mesmo comportamento do ItemButton.

signal item_hovered(item_id: String)

var item_id: String = "":
	set(v):
		item_id = v
		tooltip_text = v
var sell_ratio: float = 0.5

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_entered.connect(func():
		if not item_id.is_empty():
			item_hovered.emit(item_id))

func _make_custom_tooltip(_for_text: String) -> Object:
	if item_id.is_empty():
		return null
	return ItemInfo.tooltip(item_id, sell_ratio)
