extends Area2D
## Item dropado no chão. Quando o player encosta, é adicionado ao Inventory
## dele e o pickup se remove. Se o inventário estiver cheio, o pickup
## permanece no chão (player precisa usar/dropar algo pra liberar slot).
##
## Pickups colocados no mapa pelo editor (ex: ervas da cidade) são
## persistentes: ao serem coletados o WorldManager guarda o id estável
## (`<map_id>:<caminho do nó no mapa>`) e eles ficam escondidos até
## `WorldManager.PICKUP_RESPAWN` s de jogo — inclusive depois de recarregar
## o mapa (voltar da dungeon) ou do load do save. Pickups criados em runtime
## (sobra de recompensa/baú com mochila cheia) não têm id e somem de vez.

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
	if ItemDB.is_legendary(item_id):
		_add_legendary_glow()
	if item_data.has("quest_until"):
		EventBus.quest_completed.connect(_check_quest)
		QuestLog.restored.connect(_check_quest)
	_respawn()

func _check_quest(_quest: String = "") -> void:
	_set_active(not QuestLog.is_retired_item(item_id) and WorldManager.pickup_respawn_left(get_persist_id()) <= 0.0)

## Id estável do pickup no mapa ("" = não persiste). Só nós salvos na cena
## do mapa (owner = raiz do mapa, que tem `map_id`).
func get_persist_id() -> String:
	if owner == null or owner.get("map_id") == null:
		return ""
	return "%s:%s" % [String(owner.get("map_id")), String(owner.get_path_to(self))]

func _set_active(active: bool) -> void:
	visible = active
	set_deferred("monitoring", active)

func _schedule_respawn(seconds: float) -> void:
	get_tree().create_timer(seconds, false).timeout.connect(_respawn)

func _respawn() -> void:
	if WorldManager.pickup_respawn_left(get_persist_id()) > 0.0:
		_set_active(false)
		_schedule_respawn(WorldManager.pickup_respawn_left(get_persist_id()))
		return
	_check_quest()

## Ícone do item no chão (assets/sprites/items/<id>.png). Sem arte, fica o
## quadradinho colorido por categoria.
func _apply_icon() -> void:
	var tex := SpriteLookup.for_item(item_id)
	if tex == null:
		return
	sprite.texture = tex
	sprite.modulate = Color.WHITE
	sprite.scale = Vector2(0.6, 0.6)

## v7: lendário no chão — brilho laranja pulsando atrás do ícone e
## faíscas subindo (some junto com o pickup).
func _add_legendary_glow() -> void:
	var c := ItemDB.LEGENDARY_COLOR
	var glow := Sprite2D.new()
	glow.name = "LegendaryGlow"
	glow.texture = VFX.texture("glow")
	glow.material = VFX.additive_material()
	glow.modulate = Color(c.r, c.g, c.b, 0.75)
	glow.scale = Vector2(0.55, 0.55)
	glow.show_behind_parent = true
	add_child(glow)
	move_child(glow, 0)
	var tw := glow.create_tween().set_loops()
	tw.tween_property(glow, "scale", Vector2(0.75, 0.75), 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(glow, "scale", Vector2(0.55, 0.55), 0.6).set_trans(Tween.TRANS_SINE)
	var sparks := VFX.make_particles({"texture": "star", "amount": 5, "life": 1.0, "one_shot": false,
		"emission": "rect", "rect": [14, 6], "direction": "up", "spread": 15, "speed": [6, 14],
		"scale": [0.25, 0.45], "color": [1, 0.7, 0.2, 1.0], "additive": true}, {})
	sparks.name = "LegendarySparks"
	add_child(sparks)
	sparks.emitting = true

func _on_body_entered(body: Node) -> void:
	if not visible or not body.is_in_group("player"):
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
		var pid := get_persist_id()
		if pid.is_empty():
			queue_free()
		else:
			WorldManager.mark_pickup_collected(pid)
			_set_active(false)
			_schedule_respawn(WorldManager.PICKUP_RESPAWN)
	else:
		count = leftover
		label.text = "x%d" % count
