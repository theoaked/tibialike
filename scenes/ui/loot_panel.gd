extends CanvasLayer
## Painel de saque de corpos. Escuta `EventBus.loot_requested(corpse)`.
## Lista os itens do corpo (ícone, nome, quantidade) com "Pegar" por item,
## "Pegar tudo" e "Fechar". Ouro vai direto pra carteira; o que não couber
## na mochila fica no corpo (toast avisa). Pausa o jogo (UIPause).
##
## À direita, o painel de detalhes (ItemDetails) mostra o item em
## foco/hover com a comparação com o equipado.
##
## Navegável por foco (d-pad/analógico + A); B/Esc/E fecham. Depois de
## pegar um item a lista é reconstruída e o foco vai pro vizinho.

const ROW_ICON_SIZE := Vector2(32, 32)

@onready var title_label: Label = $Root/Margin/VBox/Title
@onready var list: VBoxContainer = $Root/Margin/VBox/Body/Frame/Scroll/List
@onready var take_all_button: Button = $Root/Margin/VBox/Buttons/TakeAll
@onready var close_button: Button = $Root/Margin/VBox/Buttons/Close
@onready var _body: HBoxContainer = $Root/Margin/VBox/Body

var _corpse: Corpse = null
var _rebuild_queued := false
var details: ItemDetails

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	list.set_meta("focus_list", true)
	details = ItemDetails.new()
	details.custom_minimum_size = Vector2(340, 0)
	details.set_hint("Navegue pelos itens para ver os detalhes.")
	_body.add_child(details)
	EventBus.loot_requested.connect(open)
	take_all_button.pressed.connect(_on_take_all)
	close_button.pressed.connect(close)

func is_open() -> bool:
	return visible

func open(corpse: Node) -> void:
	if not (corpse is Corpse) or not is_instance_valid(corpse):
		return
	if UIPause.is_blocked(self) and not visible:
		# Outro painel modal aberto (diálogo, loja...) — ignora.
		return
	_corpse = corpse as Corpse
	if not _corpse.changed.is_connected(_queue_rebuild):
		_corpse.changed.connect(_queue_rebuild)
	if not _corpse.tree_exiting.is_connected(close):
		_corpse.tree_exiting.connect(close)
	title_label.text = "Corpo de %s" % _corpse.get_mob_name()
	show()
	UIPause.acquire(self)
	_rebuild()
	details.clear()
	UIFocus.focus_first($Root)

func close() -> void:
	if not visible:
		return
	if is_instance_valid(_corpse):
		if _corpse.changed.is_connected(_queue_rebuild):
			_corpse.changed.disconnect(_queue_rebuild)
		if _corpse.tree_exiting.is_connected(close):
			_corpse.tree_exiting.disconnect(close)
	_corpse = null
	hide()
	get_viewport().gui_release_focus()
	UIPause.release(self)
	EventBus.loot_closed.emit()

func _player_inventory() -> Inventory:
	var player := get_tree().get_first_node_in_group("player")
	return player.get_node_or_null("Inventory") as Inventory if player else null

## Corpo mudou: reconstrói uma vez só, no fim do frame (vários `changed`
## seguidos destruiriam o botão que ia receber o foco de volta).
func _queue_rebuild() -> void:
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_deferred_rebuild.call_deferred()

func _deferred_rebuild() -> void:
	_rebuild_queued = false
	if visible:
		_rebuild()

func _rebuild() -> void:
	var memo := UIFocus.remember($Root)
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	if not is_instance_valid(_corpse):
		return
	if _corpse.loot.is_empty():
		var empty := Label.new()
		empty.text = "(vazio)"
		empty.theme_type_variation = &"MutedLabel"
		list.add_child(empty)
	for i in _corpse.loot.size():
		list.add_child(_build_row(i, _corpse.loot[i]))
	take_all_button.disabled = _corpse.loot.is_empty()
	UIFocus.restore($Root, memo)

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
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.texture = SpriteLookup.for_item(item_id)
	row.add_child(icon)
	var label := ItemLabel.new()
	label.item_id = item_id
	label.text = "%s  x%d" % [item.get("name", item_id), count] if count > 1 else String(item.get("name", item_id))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_color_override("font_color", Color(ItemDB.tier_color(item_id)))
	label.item_hovered.connect(details.show_item)
	row.add_child(label)
	var btn := ItemButton.new()
	btn.text = "Pegar"
	btn.item_id = item_id
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.item_hovered.connect(details.show_item)
	# Chave por posição + item: pegar um item remove a linha e o foco cai
	# no vizinho (mesma posição da lista).
	UIFocus.set_key(btn, "take:%d:%s:%d" % [index, item_id, count])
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
