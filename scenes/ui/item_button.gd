extends Button
class_name ItemButton
## Botão ligado a um item (slot do inventário, "Comprar"/"Vender"/"Pegar").
## Mostra o tooltip rico do item (ItemInfo) e avisa `item_hovered` ao
## receber foco (gamepad/teclado) ou o mouse — os painéis usam isso pra
## atualizar o ItemDetails ao lado.

signal item_hovered(item_id: String)

## Item do botão ("" = sem item: tooltip padrão / nenhum).
var item_id: String = "":
	set(v):
		item_id = v
		# Tooltip só aparece com tooltip_text não vazio; o conteúdo de
		# verdade vem de _make_custom_tooltip.
		tooltip_text = v
## Fração do valor paga pela loja (texto "Venda: N g").
var sell_ratio: float = 0.5

func _init() -> void:
	focus_entered.connect(_emit_hover)
	mouse_entered.connect(_emit_hover)

func _emit_hover() -> void:
	if not item_id.is_empty():
		item_hovered.emit(item_id)

func _make_custom_tooltip(_for_text: String) -> Object:
	if item_id.is_empty():
		return null
	return ItemInfo.tooltip(item_id, sell_ratio)
