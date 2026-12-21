extends Area2D
## Item dropado no chão. Quando o player encosta, é adicionado ao Inventory
## dele e o pickup se remove. Se o inventário estiver cheio, o pickup
## permanece no chão (player precisa usar/dropar algo pra liberar slot).

@export var item_id: String = "gold_coin"
@export var count: int = 1

@onready var sprite: Sprite2D = $Sprite2D
@onready var label: Label = $Label

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	var item_data := ItemDB.get_item(item_id)
	var category: String = item_data.get("type", "misc")
	var color := Color.WHITE
	match category:
		"currency":
			color = Color(1.0, 0.85, 0.2)
		"potion":
			color = Color(1.0, 0.45, 0.55)
		"misc":
			color = Color(0.8, 0.8, 0.8)
	sprite.modulate = color
	_apply_icon()
	label.text = ("x%d" % count) if count > 1 else ""

## Ícone do item no chão (assets/sprites/items/<id>.png). Sem arte, fica o
## quadradinho colorido por categoria.
func _apply_icon() -> void:
	var tex := SpriteLookup.for_item(item_id)
	if tex == null:
		return
	sprite.texture = tex
	sprite.modulate = Color.WHITE
	sprite.scale = Vector2(0.6, 0.6)

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	var inv_node: Node = body.get_node_or_null("Inventory")
	if inv_node == null:
		return
	var inv: Inventory = inv_node as Inventory
	var leftover := inv.add_item(item_id, count)
	var picked := count - leftover
	if picked > 0:
		EventBus.item_picked_up.emit(item_id, picked)
	if leftover == 0:
		queue_free()
	else:
		count = leftover
		label.text = "x%d" % count
