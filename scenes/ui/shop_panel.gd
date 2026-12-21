extends CanvasLayer
## Painel de loja. Escuta `EventBus.shop_requested(shop_id)`. Lista o stock
## com botão "Comprar"; lista o inventário do player com botão "Vender" pelo
## `value` * `sell_price_ratio`. Pausa o jogo igual ao DialoguePanel.
## Navegável por foco (gamepad: d-pad + A); o foco é mantido na mesma
## posição quando as listas são reconstruídas após comprar/vender.

@onready var shop_name_label: Label = $Root/Margin/VBox/Header/ShopName
@onready var gold_label: Label = $Root/Margin/VBox/Header/Gold
@onready var buy_list: VBoxContainer = $Root/Margin/VBox/Cols/BuyCol/Scroll/BuyList
@onready var sell_list: VBoxContainer = $Root/Margin/VBox/Cols/SellCol/Scroll/SellList
@onready var close_button: Button = $Root/Margin/VBox/CloseRow/Close

var _shop_data: Dictionary = {}
var _player_inventory: Inventory = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	EventBus.shop_requested.connect(_on_shop_requested)
	close_button.pressed.connect(_close)

func _on_shop_requested(shop_id: String) -> void:
	_shop_data = ShopDB.get_shop(shop_id)
	if _shop_data.is_empty():
		return
	_player_inventory = _find_player_inventory()
	if _player_inventory == null:
		push_error("ShopPanel: player.Inventory não encontrado")
		return
	if not _player_inventory.changed.is_connected(_refresh):
		_player_inventory.changed.connect(_refresh)
	shop_name_label.text = _shop_data.get("name", "Loja")
	get_tree().paused = true
	show()
	_refresh()
	UIFocus.focus_first($Root)

func _find_player_inventory() -> Inventory:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return null
	return player.get_node_or_null("Inventory") as Inventory

func _refresh() -> void:
	var keep_focus := UIFocus.focused_index($Root)
	gold_label.text = "Ouro: %d" % _player_inventory.gold
	_rebuild_buy_list()
	_rebuild_sell_list()
	if keep_focus >= 0:
		UIFocus.focus_index($Root, keep_focus)

func _rebuild_buy_list() -> void:
	for child in buy_list.get_children():
		buy_list.remove_child(child)
		child.queue_free()
	for entry in _shop_data.get("stock", []):
		var item_id := String(entry["item_id"])
		var price := int(entry["price"])
		var item := ItemDB.get_item(item_id)
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = "%s — %d g" % [item.get("name", item_id), price]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		var summary := ItemDB.equip_summary(item_id)
		label.tooltip_text = String(item.get("description", ""))
		if not summary.is_empty():
			label.tooltip_text += "\n" + summary
		# Equipável que a classe atual não usa: ainda dá pra comprar (pode
		# revender), mas avisa em cinza.
		if ItemDB.is_equipable(item_id) and not ItemDB.class_can_equip(item_id, GameState.player_class):
			label.text += "  (outra classe)"
			label.modulate = Color(0.6, 0.6, 0.6)
		_add_item_icon(row, item_id)
		var btn := Button.new()
		btn.text = "Comprar"
		btn.disabled = _player_inventory.gold < price
		if btn.disabled:
			btn.tooltip_text = "Faltam %d g" % (price - _player_inventory.gold)
		btn.pressed.connect(_on_buy_pressed.bind(item_id, price))
		row.add_child(label)
		row.add_child(btn)
		buy_list.add_child(row)

func _rebuild_sell_list() -> void:
	for child in sell_list.get_children():
		sell_list.remove_child(child)
		child.queue_free()
	var ratio := float(_shop_data.get("sell_price_ratio", 0.5))
	# Agrega inventário por item_id pra mostrar 1 linha por tipo.
	var totals: Dictionary = {}
	for slot: Dictionary in _player_inventory.slots:
		if slot.has("item_id"):
			var id: String = slot["item_id"]
			totals[id] = int(totals.get(id, 0)) + int(slot["count"])
	for item_id in totals.keys():
		var item := ItemDB.get_item(item_id)
		# Ouro e itens de quest não são vendáveis.
		if item.get("type") == "currency" or item.get("type") == "quest":
			continue
		var unit_price: int = maxi(1, int(round(float(item.get("value", 1)) * ratio)))
		var count: int = totals[item_id]
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = "%s x%d — %d g/un" % [item.get("name", item_id), count, unit_price]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_add_item_icon(row, item_id)
		var btn := Button.new()
		btn.text = "Vender 1"
		btn.pressed.connect(_on_sell_pressed.bind(item_id, unit_price))
		row.add_child(label)
		row.add_child(btn)
		sell_list.add_child(row)

## Ícone do item (assets/sprites/items/<id>.png) no início da linha. Sem
## ícone, não adiciona nada — a linha fica só com o texto.
func _add_item_icon(row: HBoxContainer, item_id: String) -> void:
	var tex := SpriteLookup.for_item(item_id)
	if tex == null:
		return
	var icon := TextureRect.new()
	icon.texture = tex
	icon.custom_minimum_size = Vector2(32, 32)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	row.move_child(icon, 0)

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
	if not _player_inventory.remove_item(item_id, 1):
		return
	_player_inventory.add_item("gold_coin", unit_price)

func _close() -> void:
	if _player_inventory and _player_inventory.changed.is_connected(_refresh):
		_player_inventory.changed.disconnect(_refresh)
	_player_inventory = null
	_shop_data = {}
	hide()
	get_viewport().gui_release_focus()
	get_tree().paused = false
	EventBus.shop_closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	# `interact` só fecha pelo teclado (E): no gamepad ele é o botão A, que
	# confirma o botão focado.
	if event.is_action_pressed("ui_cancel") or (event.is_action_pressed("interact") and not UIFocus.is_joypad(event)):
		_close()
		get_viewport().set_input_as_handled()
