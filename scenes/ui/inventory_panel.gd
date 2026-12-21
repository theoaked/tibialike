extends CanvasLayer
## Painel de inventário toggleável com a tecla I. Constrói os 20 slots
## dinamicamente em _ready (não precisa criar 20 nós no .tscn). Click em
## slot chama Inventory.use_item — poções são usadas, equipáveis são
## equipados; items não-usáveis não fazem nada. Gamepad: Back abre com foco
## no primeiro item (d-pad navega, A usa), B fecha.
##
## Acima da grade há a linha de Equipamento (4 botões, 1 por slot — click
## desequipa) e um resumo de ataque/defesa/poder mágico. Também montados
## em código, no _ready.

const SLOT_COLUMNS := 4
const SLOT_MIN_SIZE := Vector2(160, 36)

@onready var grid: GridContainer = $Root/Panel/Margin/VBox/Grid
@onready var gold_label: Label = $Root/Panel/Margin/VBox/GoldLabel

var inventory: Inventory
var equipment: Equipment
# slot do Equipment -> Button
var _equip_buttons: Dictionary = {}
var _equip_stats_label: Label

func _ready() -> void:
	visible = false
	grid.columns = SLOT_COLUMNS
	for i in Inventory.SLOTS_COUNT:
		var btn := Button.new()
		btn.custom_minimum_size = SLOT_MIN_SIZE
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		# Com ícone + nome longo o botão crescia além de SLOT_MIN_SIZE e a
		# grade vazava pra fora do painel (e da tela). Corta com "…"; o nome
		# completo vai no tooltip.
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.pressed.connect(_on_slot_pressed.bind(i))
		grid.add_child(btn)
	_build_equipment_row()
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_node("Inventory"):
		bind(player.get_node("Inventory") as Inventory)
	else:
		push_warning("InventoryPanel: player ou Inventory não encontrado")
	if player and player.has_node("Equipment"):
		bind_equipment(player.get_node("Equipment") as Equipment)

## Cria "Equipamento:" + 4 botões + label de bônus, inseridos logo antes
## da grade do inventário.
func _build_equipment_row() -> void:
	var vbox := grid.get_parent()
	var title := Label.new()
	title.text = "Equipamento (clique para desequipar)"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for slot in Equipment.SLOTS:
		var btn := Button.new()
		btn.custom_minimum_size = SLOT_MIN_SIZE
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.pressed.connect(_on_equip_slot_pressed.bind(slot))
		row.add_child(btn)
		_equip_buttons[slot] = btn
	_equip_stats_label = Label.new()
	_equip_stats_label.modulate = Color(0.8, 0.9, 1.0)
	var inv_title := Label.new()
	inv_title.text = "Mochila (clique para usar/equipar)"
	var idx := grid.get_index()
	vbox.add_child(title)
	vbox.move_child(title, idx)
	vbox.add_child(row)
	vbox.move_child(row, idx + 1)
	vbox.add_child(_equip_stats_label)
	vbox.move_child(_equip_stats_label, idx + 2)
	vbox.add_child(inv_title)
	vbox.move_child(inv_title, idx + 3)

func bind_equipment(eq: Equipment) -> void:
	equipment = eq
	equipment.changed.connect(_refresh_equipment)
	_refresh_equipment()

func _refresh_equipment() -> void:
	if equipment == null:
		return
	for slot in Equipment.SLOTS:
		var btn: Button = _equip_buttons[slot]
		var item_id := equipment.get_item(slot)
		var slot_name: String = Equipment.SLOT_NAMES.get(slot, slot)
		if item_id.is_empty():
			btn.text = "%s: —" % slot_name
			btn.disabled = true
			btn.tooltip_text = ""
		else:
			btn.text = "%s: %s" % [slot_name, ItemDB.get_item(item_id).get("name", item_id)]
			btn.disabled = false
			btn.tooltip_text = _tooltip_for(item_id)
	_equip_stats_label.text = "Ataque %d  ·  Distância %d  ·  Defesa %d  ·  Poder mágico %d" % [
		equipment.get_attack("melee"),
		equipment.get_attack("ranged"),
		equipment.get_defense(),
		equipment.get_magic_power(),
	]

func _on_equip_slot_pressed(slot: String) -> void:
	if equipment:
		equipment.unequip(slot)

## Tooltip = descrição + bônus do equipamento (se equipável).
func _tooltip_for(item_id: String) -> String:
	var item_data := ItemDB.get_item(item_id)
	var text := String(item_data.get("description", ""))
	var summary := ItemDB.equip_summary(item_id)
	if not summary.is_empty():
		text += "\n" + summary
	return text

func bind(inv: Inventory) -> void:
	inventory = inv
	inventory.changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	if inventory == null:
		return
	gold_label.text = "Ouro: %d" % inventory.gold
	for i in Inventory.SLOTS_COUNT:
		var btn: Button = grid.get_child(i)
		var slot: Dictionary = inventory.slots[i]
		if slot.is_empty():
			btn.text = "—"
			btn.disabled = true
			btn.tooltip_text = ""
			btn.icon = null
		else:
			var item_data := ItemDB.get_item(slot["item_id"])
			var display_name: String = item_data.get("name", slot["item_id"])
			btn.text = "%s  x%d" % [display_name, slot["count"]]
			btn.disabled = false
			btn.tooltip_text = "%s\n%s" % [btn.text, _tooltip_for(slot["item_id"])]
			btn.icon = SpriteLookup.for_item(slot["item_id"])

func _on_slot_pressed(index: int) -> void:
	if inventory:
		inventory.use_item(index)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_inventory"):
		visible = not visible
		if visible:
			# Gamepad (Back/Select): foco no primeiro item pra navegar com o
			# d-pad e usar/equipar com A. Pelo teclado não rouba as setas.
			if UIFocus.is_joypad(event):
				UIFocus.focus_first($Root)
		else:
			get_viewport().gui_release_focus()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		visible = false
		get_viewport().gui_release_focus()
		get_viewport().set_input_as_handled()
