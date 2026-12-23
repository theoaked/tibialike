extends CanvasLayer
## Painel de loja. Escuta `EventBus.shop_requested(shop_id)`. Lista o stock
## com botão "Comprar"; lista o inventário do player com botão "Vender" pelo
## `value` * `sell_price_ratio`. Pausa o jogo (UIPause) igual ao diálogo.
##
## Linhas: ícone | nome (cortado com "…") + preço embaixo | botão. Só há
## scroll vertical; à direita, o painel de detalhes (ItemDetails) mostra o
## item em foco/hover com a comparação com o equipado.
##
## Gamepad: d-pad navega, A compra/vende 1, B fecha. Comprar/vender
## reconstrói as listas; a reconstrução é ADIADA e agrupada (vender = tirar
## o item + somar o ouro = 2 sinais `changed`) e o foco volta pro mesmo item
## (ou pro vizinho, se ele acabou) — ver UIFocus.remember/restore.
##
## v7 parte 5: vender um item LENDÁRIO pede confirmação (caixa "Vender X
## por N de ouro?" com Vender / Cancelar, criada em código por cima do
## painel). Esc / B cancelam só a confirmação. Testes: `pending_legendary()`,
## `confirm_legendary_sale(true|false)`.

const ICON_SIZE := Vector2(32, 32)

@onready var shop_name_label: Label = $Root/Margin/VBox/Header/ShopName
@onready var gold_label: Label = $Root/Margin/VBox/Header/Gold
@onready var buy_list: VBoxContainer = $Root/Margin/VBox/Cols/BuyCol/Frame/Scroll/BuyList
@onready var sell_list: VBoxContainer = $Root/Margin/VBox/Cols/SellCol/Frame/Scroll/SellList
@onready var close_button: Button = $Root/Margin/VBox/CloseRow/Close
@onready var _cols: HBoxContainer = $Root/Margin/VBox/Cols

var _shop_data: Dictionary = {}
var _player_inventory: Inventory = null
var _refresh_queued := false
var details: ItemDetails
## Confirmação de venda de lendário (overlay criado em _build_confirm).
var _confirm: Control
var _confirm_label: Label
var _confirm_yes: Button
var _confirm_no: Button
var _pending_item := ""
var _pending_price := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	EventBus.shop_requested.connect(_on_shop_requested)
	close_button.pressed.connect(_close)
	buy_list.set_meta("focus_list", true)
	sell_list.set_meta("focus_list", true)
	details = ItemDetails.new()
	details.set_hint("Navegue pelos itens para ver detalhes, preço de venda e a comparação com o que você tem equipado.")
	_cols.add_child(details)
	_build_confirm()

func _on_shop_requested(shop_id: String) -> void:
	_shop_data = ShopDB.get_shop(shop_id)
	if _shop_data.is_empty():
		return
	_player_inventory = _find_player_inventory()
	if _player_inventory == null:
		push_error("ShopPanel: player.Inventory não encontrado")
		return
	if not _player_inventory.changed.is_connected(_queue_refresh):
		_player_inventory.changed.connect(_queue_refresh)
	shop_name_label.text = _shop_data.get("name", "Loja")
	show()
	UIPause.acquire(self)
	_refresh()
	details.clear()
	UIFocus.focus_first($Root)

func _find_player_inventory() -> Inventory:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return null
	return player.get_node_or_null("Inventory") as Inventory

func _sell_ratio() -> float:
	return float(_shop_data.get("sell_price_ratio", 0.5))

## Inventário mudou: reconstrói uma vez só, no fim do frame.
func _queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	_deferred_refresh.call_deferred()

func _deferred_refresh() -> void:
	_refresh_queued = false
	if visible and _player_inventory != null:
		_refresh()

func _refresh() -> void:
	var memo := UIFocus.remember($Root)
	gold_label.text = "Ouro: %d" % _player_inventory.gold
	_rebuild_buy_list()
	_rebuild_sell_list()
	UIFocus.restore($Root, memo)
	details.refresh()

func _clear(list: Container) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()

func _rebuild_buy_list() -> void:
	_clear(buy_list)
	for entry in _shop_data.get("stock", []):
		var item_id := String(entry["item_id"])
		var price := int(entry["price"])
		var sub := "%d g" % price
		var sub_color := ""
		# Equipável que a classe atual não usa: ainda dá pra comprar (pode
		# revender), mas avisa em vermelho.
		if ItemDB.is_equipable(item_id) and not ItemDB.class_can_equip(item_id, GameState.player_class):
			sub += "  ·  outra classe"
			sub_color = ItemDB.COLOR_BAD
		var btn := _make_button("Comprar", item_id)
		btn.disabled = _player_inventory.gold < price
		if btn.disabled:
			sub += "  ·  faltam %d g" % (price - _player_inventory.gold)
			sub_color = ItemDB.COLOR_BAD
		UIFocus.set_key(btn, "buy:" + item_id)
		btn.pressed.connect(_on_buy_pressed.bind(item_id, price))
		buy_list.add_child(_make_row(item_id, String(ItemDB.get_item(item_id).get("name", item_id)), sub, sub_color, btn))

func _rebuild_sell_list() -> void:
	_clear(sell_list)
	var ratio := _sell_ratio()
	# Agrega inventário por item_id pra mostrar 1 linha por tipo.
	var totals: Dictionary = {}
	for slot: Dictionary in _player_inventory.slots:
		if slot.has("item_id"):
			var id: String = slot["item_id"]
			totals[id] = int(totals.get(id, 0)) + int(slot["count"])
	for item_id: String in totals.keys():
		var item := ItemDB.get_item(item_id)
		# Ouro e itens de quest não são vendáveis.
		if item.get("type") == "currency" or item.get("type") == "quest":
			continue
		var unit_price: int = ItemDB.sell_price(item_id, ratio)
		var count: int = totals[item_id]
		var btn := _make_button("Vender 1", item_id)
		UIFocus.set_key(btn, "sell:" + item_id)
		btn.pressed.connect(_on_sell_pressed.bind(item_id, unit_price))
		var name_text := "%s  x%d" % [item.get("name", item_id), count] if count > 1 else String(item.get("name", item_id))
		sell_list.add_child(_make_row(item_id, name_text, "%d g cada" % unit_price, "", btn))
	if sell_list.get_child_count() == 0:
		var empty := Label.new()
		empty.theme_type_variation = &"MutedLabel"
		empty.text = "Nada para vender."
		sell_list.add_child(empty)

func _make_button(text: String, item_id: String) -> ItemButton:
	var btn := ItemButton.new()
	btn.text = text
	btn.item_id = item_id
	btn.sell_ratio = _sell_ratio()
	btn.custom_minimum_size = Vector2(96, 0)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.item_hovered.connect(_on_item_hovered)
	return btn

## Linha: [ícone] [nome / preço] [botão]. O ícone é sempre o 1º filho (as
## suítes de teste conferem isso).
func _make_row(item_id: String, title: String, sub: String, sub_color: String, btn: Button) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var icon := TextureRect.new()
	icon.texture = SpriteLookup.for_item(item_id)
	icon.custom_minimum_size = ICON_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	var name_l := ItemLabel.new()
	name_l.item_id = item_id
	name_l.sell_ratio = _sell_ratio()
	name_l.text = title
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.add_theme_color_override("font_color", Color(ItemDB.tier_color(item_id)))
	name_l.item_hovered.connect(_on_item_hovered)
	texts.add_child(name_l)
	var sub_l := Label.new()
	sub_l.theme_type_variation = &"MutedLabel"
	sub_l.text = sub
	sub_l.clip_text = true
	sub_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not sub_color.is_empty():
		sub_l.add_theme_color_override("font_color", Color(sub_color))
	texts.add_child(sub_l)
	row.add_child(texts)
	row.add_child(btn)
	return row

func _on_item_hovered(item_id: String) -> void:
	details.show_item(item_id, _sell_ratio())

func _on_buy_pressed(item_id: String, price: int) -> void:
	if not _player_inventory.spend_gold(price):
		return
	var leftover := _player_inventory.add_item(item_id, 1)
	if leftover > 0:
		# Inventário cheio — devolve o ouro.
		_player_inventory.add_item("gold_coin", price)
		push_warning("Inventário cheio: compra cancelada.")
		EventBus.toast_requested.emit("Inventário cheio — compra cancelada.")

func _on_sell_pressed(item_id: String, unit_price: int) -> void:
	if ItemDB.is_legendary(item_id):
		_ask_legendary(item_id, unit_price)
		return
	_sell(item_id, unit_price)

func _sell(item_id: String, unit_price: int) -> void:
	if _player_inventory == null or not _player_inventory.remove_item(item_id, 1):
		return
	_player_inventory.add_item("gold_coin", unit_price)

# --- confirmação de venda de lendário -----------------------------------------

func _build_confirm() -> void:
	_confirm = Control.new()
	_confirm.name = "LegendaryConfirm"
	_confirm.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm.hide()
	add_child(_confirm)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.add_child(center)
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(440, 0)
	center.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	box.add_child(v)
	var title := Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = "Vender item lendário?"
	v.add_child(title)
	_confirm_label = Label.new()
	_confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_confirm_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_confirm_no = Button.new()
	_confirm_no.text = "Cancelar"
	_confirm_no.pressed.connect(confirm_legendary_sale.bind(false))
	row.add_child(_confirm_no)
	_confirm_yes = Button.new()
	_confirm_yes.text = "Vender"
	_confirm_yes.pressed.connect(confirm_legendary_sale.bind(true))
	row.add_child(_confirm_yes)

func _ask_legendary(item_id: String, unit_price: int) -> void:
	_pending_item = item_id
	_pending_price = unit_price
	var item_name := String(ItemDB.get_item(item_id).get("name", item_id))
	_confirm_label.text = "%s é único: depois de vendido, não volta a cair neste jogo.\nVender por %d de ouro?" % [item_name, unit_price]
	_confirm.show()
	_confirm_no.grab_focus()  # padrão seguro: Cancelar

## Item lendário esperando confirmação ("" = nenhum).
func pending_legendary() -> String:
	return _pending_item if _confirm and _confirm.visible else ""

## Responde a confirmação: true vende, false cancela.
func confirm_legendary_sale(yes: bool) -> void:
	var item_id := _pending_item
	var price := _pending_price
	_pending_item = ""
	_pending_price = 0
	if _confirm:
		_confirm.hide()
	if yes and not item_id.is_empty():
		_sell(item_id, price)
	if visible:
		UIFocus.focus_first($Root)

func _close() -> void:
	if _player_inventory and _player_inventory.changed.is_connected(_queue_refresh):
		_player_inventory.changed.disconnect(_queue_refresh)
	_player_inventory = null
	_shop_data = {}
	_pending_item = ""
	if _confirm:
		_confirm.hide()
	hide()
	get_viewport().gui_release_focus()
	UIPause.release(self)
	EventBus.shop_closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _confirm and _confirm.visible:
		if event.is_action_pressed("ui_cancel"):
			confirm_legendary_sale(false)
			get_viewport().set_input_as_handled()
		return
	# `interact` só fecha pelo teclado (E): no gamepad ele é o botão A, que
	# confirma o botão focado.
	if event.is_action_pressed("ui_cancel") or (event.is_action_pressed("interact") and not UIFocus.is_joypad(event)):
		_close()
		get_viewport().set_input_as_handled()
