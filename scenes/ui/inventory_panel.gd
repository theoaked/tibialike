extends CanvasLayer
## Painel de inventário toggleável com a tecla I. Constrói os 20 slots
## dinamicamente em _ready (não precisa criar 20 nós no .tscn). Click em
## slot chama Inventory.use_item — útil para poções; items não-usáveis
## simplesmente não fazem nada.

const SLOT_COLUMNS := 4
const SLOT_MIN_SIZE := Vector2(160, 36)

@onready var grid: GridContainer = $Root/Panel/Margin/VBox/Grid
@onready var gold_label: Label = $Root/Panel/Margin/VBox/GoldLabel

var inventory: Inventory

func _ready() -> void:
	visible = false
	grid.columns = SLOT_COLUMNS
	for i in Inventory.SLOTS_COUNT:
		var btn := Button.new()
		btn.custom_minimum_size = SLOT_MIN_SIZE
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(_on_slot_pressed.bind(i))
		grid.add_child(btn)
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_node("Inventory"):
		bind(player.get_node("Inventory") as Inventory)
	else:
		push_warning("InventoryPanel: player ou Inventory não encontrado")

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
			btn.tooltip_text = item_data.get("description", "")
			btn.icon = SpriteLookup.for_item(slot["item_id"])

func _on_slot_pressed(index: int) -> void:
	if inventory:
		inventory.use_item(index)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_inventory"):
		visible = not visible
		get_viewport().set_input_as_handled()
