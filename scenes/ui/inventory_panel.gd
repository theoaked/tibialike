extends CanvasLayer
## Painel de inventário (I / Back do gamepad). Constrói os 20 slots
## dinamicamente em _ready (não precisa criar 20 nós no .tscn). Click em
## slot chama Inventory.use_item — poções são usadas, equipáveis são
## equipados; items não-usáveis não fazem nada. Gamepad: d-pad navega, A
## usa/equipa, B fecha.
##
## Aberto, PAUSA o jogo (UIPause, igual loja/diálogo); não abre por cima de
## outro modal (level-up, loja, saque...).
##
## Acima da grade há a linha de Equipamento (4 botões, 1 por slot — click
## desequipa) e um resumo de ataque/defesa/poder mágico. À direita, o
## painel de detalhes (ItemDetails) mostra o item em foco/hover com a
## comparação com o equipado.

const SLOT_COLUMNS := 3
const SLOT_MIN_SIZE := Vector2(236, 40)
const EQUIP_MIN_SIZE := Vector2(175, 40)

@onready var grid: GridContainer = $Root/Panel/Margin/Body/VBox/Grid
@onready var gold_label: Label = $Root/Panel/Margin/Body/VBox/GoldLabel
@onready var _body: HBoxContainer = $Root/Panel/Margin/Body

var inventory: Inventory
var equipment: Equipment
# slot do Equipment -> Button
var _equip_buttons: Dictionary = {}
var _equip_stats_label: Label
var details: ItemDetails

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	grid.columns = SLOT_COLUMNS
	for i in Inventory.SLOTS_COUNT:
		var btn := _make_slot_button()
		btn.pressed.connect(_on_slot_pressed.bind(i))
		grid.add_child(btn)
	_build_equipment_row()
	details = ItemDetails.new()
	details.set_hint("Passe o mouse ou navegue até um item para ver os detalhes e comparar com o que está equipado.")
	_body.add_child(details)
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_node("Inventory"):
		bind(player.get_node("Inventory") as Inventory)
	else:
		push_warning("InventoryPanel: player ou Inventory não encontrado")
	if player and player.has_node("Equipment"):
		bind_equipment(player.get_node("Equipment") as Equipment)

## Botão de item: ícone + nome cortado com "…" (o nome completo e os
## detalhes ficam no tooltip rico e no painel ao lado).
func _make_slot_button() -> ItemButton:
	var btn := ItemButton.new()
	btn.theme_type_variation = &"SlotButton"
	btn.custom_minimum_size = SLOT_MIN_SIZE
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.item_hovered.connect(_on_item_hovered)
	return btn

## Cria "Equipamento" + 4 botões + label de bônus, inseridos logo antes
## da grade do inventário.
func _build_equipment_row() -> void:
	var vbox := grid.get_parent()
	var title := Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = "Equipamento (clique para desequipar)"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for slot in Equipment.SLOTS:
		var btn := _make_slot_button()
		btn.custom_minimum_size = EQUIP_MIN_SIZE
		btn.pressed.connect(_on_equip_slot_pressed.bind(slot))
		row.add_child(btn)
		_equip_buttons[slot] = btn
	_equip_stats_label = Label.new()
	_equip_stats_label.theme_type_variation = &"MutedLabel"
	var inv_title := Label.new()
	inv_title.theme_type_variation = &"HeaderLabel"
	inv_title.text = "Mochila (clique para usar/equipar)"
	var idx := grid.get_index()
	for c: Control in [title, row, _equip_stats_label, inv_title]:
		vbox.add_child(c)
		vbox.move_child(c, idx)
		idx += 1

func bind_equipment(eq: Equipment) -> void:
	equipment = eq
	equipment.changed.connect(_refresh_equipment)
	_refresh_equipment()

func _refresh_equipment() -> void:
	if equipment == null:
		return
	for slot in Equipment.SLOTS:
		var btn: ItemButton = _equip_buttons[slot]
		var item_id := equipment.get_item(slot)
		var slot_name: String = Equipment.SLOT_NAMES.get(slot, slot)
		btn.item_id = item_id
		if item_id.is_empty():
			btn.text = "%s: —" % slot_name
			btn.disabled = true
			btn.icon = null
		else:
			btn.text = "%s" % ItemDB.get_item(item_id).get("name", item_id)
			btn.disabled = false
			btn.icon = SpriteLookup.for_item(item_id)
	_equip_stats_label.text = "Ataque %d  ·  Distância %d  ·  Defesa %d  ·  Poder mágico %d" % [
		equipment.get_attack("melee"),
		equipment.get_attack("ranged"),
		equipment.get_defense(),
		equipment.get_magic_power(),
	]
	_sync_details()

func _on_equip_slot_pressed(slot: String) -> void:
	if equipment:
		equipment.unequip(slot)

func bind(inv: Inventory) -> void:
	inventory = inv
	inventory.changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	if inventory == null:
		return
	gold_label.text = "Ouro: %d" % inventory.gold
	for i in Inventory.SLOTS_COUNT:
		var btn: ItemButton = grid.get_child(i)
		var slot: Dictionary = inventory.slots[i]
		if slot.is_empty():
			btn.text = "—"
			btn.disabled = true
			btn.item_id = ""
			btn.icon = null
		else:
			var item_id := String(slot["item_id"])
			var display_name: String = ItemDB.get_item(item_id).get("name", item_id)
			var count := int(slot["count"])
			btn.text = "%s  x%d" % [display_name, count] if count > 1 else display_name
			btn.disabled = false
			btn.item_id = item_id
			btn.icon = SpriteLookup.for_item(item_id)
	_sync_details()

## Os botões são fixos (não são recriados), então o foco nunca some; mas o
## item embaixo dele pode mudar (poção acabou, equipou e veio outro item):
## o painel de detalhes segue o botão focado.
func _sync_details() -> void:
	if details == null or not visible:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is ItemButton and $Root.is_ancestor_of(focused):
		details.show_item((focused as ItemButton).item_id)
	else:
		details.refresh()

func _on_item_hovered(item_id: String) -> void:
	details.show_item(item_id)

func _on_slot_pressed(index: int) -> void:
	if inventory:
		inventory.use_item(index)

func is_open() -> bool:
	return visible

func open() -> void:
	if visible or UIPause.is_blocked(self):
		return
	visible = true
	UIPause.acquire(self)
	details.clear()
	# Foco no 1º item da mochila (senão no equipamento; mochila e
	# equipamento vazios: 1º slot mesmo desabilitado, pra o d-pad navegar).
	var target := UIFocus.find_first(grid)
	if target == null:
		target = UIFocus.find_first($Root)
	if target == null:
		target = grid.get_child(0) as Control
	UIFocus.grab_deferred(target)

func close() -> void:
	if not visible:
		return
	visible = false
	get_viewport().gui_release_focus()
	UIPause.release(self)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_inventory"):
		if visible:
			close()
			get_viewport().set_input_as_handled()
		elif not UIPause.is_blocked(self):
			open()
			get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
