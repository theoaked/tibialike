extends Button
class_name ItemButton
## Botão ligado a um item (slot do inventário, "Comprar"/"Vender"/"Pegar").
## Mostra o tooltip rico do item (ItemInfo) e avisa `item_hovered` ao
## receber foco (gamepad/teclado) ou o mouse — os painéis usam isso pra
## atualizar o ItemDetails ao lado.
## v7: item lendário = nome laranja e borda laranja brilhante no slot.

signal item_hovered(item_id: String)

## Item do botão ("" = sem item: tooltip padrão / nenhum).
var item_id: String = "":
	set(v):
		item_id = v
		# Tooltip só aparece com tooltip_text não vazio; o conteúdo de
		# verdade vem de _make_custom_tooltip.
		tooltip_text = v
		_apply_rarity()
## Fração do valor paga pela loja (texto "Venda: N g").
var sell_ratio: float = 0.5

func _init() -> void:
	focus_entered.connect(_emit_hover)
	mouse_entered.connect(_emit_hover)

func _emit_hover() -> void:
	if not item_id.is_empty():
		item_hovered.emit(item_id)

const FONT_COLOR_KEYS := ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]

var _legendary: bool = false

func _apply_rarity() -> void:
	var leg := not item_id.is_empty() and ItemDB.is_legendary(item_id)
	if leg == _legendary:
		return
	_legendary = leg
	for k in FONT_COLOR_KEYS:
		if leg:
			add_theme_color_override(k, ItemDB.LEGENDARY_COLOR)
		else:
			remove_theme_color_override(k)
	queue_redraw()

func _draw() -> void:
	if not _legendary:
		return
	var r := Rect2(Vector2.ZERO, size).grow(-1.0)
	var c := ItemDB.LEGENDARY_COLOR
	draw_rect(r.grow(-1.0), Color(c.r, c.g, c.b, 0.35), false, 3.0)
	draw_rect(r, c, false, 1.5)

func _make_custom_tooltip(_for_text: String) -> Object:
	if item_id.is_empty():
		return null
	return ItemInfo.tooltip(item_id, sell_ratio)
