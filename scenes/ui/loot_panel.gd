extends CanvasLayer
## Painel de saque de corpos. Escuta `EventBus.loot_requested(corpse)`.
## Lista os itens do corpo (ícone, nome, quantidade) com "Pegar" por item,
## "Pegar tudo" e "Fechar". Ouro vai direto pra carteira; o que não couber
## na mochila fica no corpo (toast avisa). Pausa o jogo enquanto aberto.
##
## Navegável por foco (d-pad/analógico + A); B/Esc/E fecham.

const ROW_ICON_SIZE := Vector2(32, 32)

@onready var title_label: Label = $Root/Margin/VBox/Title
@onready var list: VBoxContainer = $Root/Margin/VBox/Scroll/List
@onready var take_all_button: Button = $Root/Margin/VBox/Buttons/TakeAll
@onready var close_button: Button = $Root/Margin/VBox/Buttons/Close

var _corpse: Corpse = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	($Root as PanelContainer).add_theme_stylebox_override("panel", UIFocus.panel_style())
	EventBus.loot_requested.connect(open)
	take_all_button.pressed.connect(_on_take_all)
	close_button.pressed.connect(close)

func is_open() -> bool:
	return visible

func open(corpse: Node) -> void:
	if not (corpse is Corpse) or not is_instance_valid(corpse):
		return
	if get_tree().paused and not visible:
		# Outro painel modal aberto (diálogo, loja...) — ignora.
		return
	_corpse = corpse as Corpse
	if not _corpse.changed.is_connected(_rebuild):
		_corpse.changed.connect(_rebuild)
	if not _corpse.tree_exiting.is_connected(close):
		_corpse.tree_exiting.connect(close)
	title_label.text = "Corpo de %s" % _corpse.get_mob_name()
	get_tree().paused = true
	show()
	_rebuild()
	UIFocus.focus_first($Root)

func close() -> void:
	if not visible:
		return
	if is_instance_valid(_corpse):
		if _corpse.changed.is_connected(_rebuild):
			_corpse.changed.disconnect(_rebuild)
		if _corpse.tree_exiting.is_connected(close):
			_corpse.tree_exiting.disconnect(close)
	_corpse = null
	hide()
	get_viewport().gui_release_focus()
	get_tree().paused = false
	EventBus.loot_closed.emit()

func _player_inventory() -> Inventory:
	var player := get_tree().get_first_node_in_group("player")
	return player.get_node_or_null("Inventory") as Inventory if player else null

func _rebuild() -> void:
	var keep_focus := UIFocus.focused_index($Root)
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	if not is_instance_valid(_corpse):
		return
	if _corpse.loot.is_empty():
		var empty := Label.new()
		empty.text = "(vazio)"
		empty.modulate = Color(0.7, 0.7, 0.7)
		list.add_child(empty)
	for i in _corpse.loot.size():
		list.add_child(_build_row(i, _corpse.loot[i]))
	take_all_button.disabled = _corpse.loot.is_empty()
	if keep_focus >= 0:
		UIFocus.focus_index($Root, keep_focus)

func _build_row(index: int, entry: Dictionary) -> Control:
	var item_id := String(entry.get("item_id", ""))
	var count := int(entry.get("count", 1))
	var item := ItemDB.get_item(item_id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var icon := TextureRect.new()
	icon.custom_minimum_size = ROW_ICON_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = SpriteLookup.for_item(item_id)
	row.add_child(icon)
	var label := Label.new()
	label.text = "%s  x%d" % [item.get("name", item_id), count] if count > 1 else String(item.get("name", item_id))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.tooltip_text = String(item.get("description", ""))
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	if item.get("type") == "currency":
		label.modulate = Color(1.0, 0.9, 0.4)
	elif item.get("type") == "quest":
		label.modulate = Color(0.75, 0.9, 1.0)
	row.add_child(label)
	var btn := Button.new()
	btn.text = "Pegar"
	btn.pressed.connect(_on_take.bind(index))
	row.add_child(btn)
	return row

func _on_take(index: int) -> void:
	if not is_instance_valid(_corpse):
		return
	var inv := _player_inventory()
	var entry_count := int(_corpse.loot[index].get("count", 1)) if index < _corpse.loot.size() else 0
	var picked := _corpse.take(index, inv)
	if picked < entry_count:
		EventBus.toast_requested.emit("Mochila cheia.")

func _on_take_all() -> void:
	if not is_instance_valid(_corpse):
		return
	if _corpse.take_all(_player_inventory()):
		close()
	else:
		EventBus.toast_requested.emit("Mochila cheia — o resto ficou no corpo.")

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or (event.is_action_pressed("interact") and not UIFocus.is_joypad(event)):
		close()
		get_viewport().set_input_as_handled()
