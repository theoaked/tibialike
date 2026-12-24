extends StaticBody2D
class_name Chest
## Baú de recompensa ou exploração. Abre UMA vez por save: o estado fica
## no WorldManager (`opened_chests`) e vai junto no save. Conteúdo fixo em
## `data/chests.json` (`chest_id` → gold / items / by_class).
##
## Abrir: chegar perto e apertar `interact` (E). Os itens vão direto pro
## inventário (o que não couber cai no chão) + toast. Emite
## `EventBus.chest_opened(chest_id, items)`.

const INTERACT_RANGE := 52.0
const ATLAS := preload("res://assets/tiles/world_tiles.png")
const CHEST_REGION := Rect2(64, 160, 32, 32)  # tile "chest" (2,5) no atlas
const PICKUP_SCENE := preload("res://scenes/world/item_pickup.tscn")

@export var chest_id: String = ""

@onready var sprite: Sprite2D = $Sprite2D
@onready var label: Label = $Label

var _player_near: bool = false

func _ready() -> void:
	add_to_group("chest")
	add_to_group("interactable")
	collision_layer = 1
	collision_mask = 0
	var tex := AtlasTexture.new()
	tex.atlas = ATLAS
	tex.region = CHEST_REGION
	sprite.texture = tex
	_refresh_look()

func is_opened() -> bool:
	return WorldManager.is_chest_opened(chest_id)

func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var near := player != null and player.global_position.distance_to(global_position) <= INTERACT_RANGE
	if near != _player_near:
		_player_near = near
		_refresh_look()

func _refresh_look() -> void:
	var opened := is_opened()
	sprite.modulate = Color(0.55, 0.5, 0.45) if opened else Color.WHITE
	label.text = "Vazio" if opened else "Abrir (E / A)"
	label.visible = _player_near

## Interface `interactable`: o Player escolhe o alvo mais próximo e chama
## interact() (E / botão A / clique).
var interact_range: float = INTERACT_RANGE

func interact(_player: Node = null) -> void:
	open()

## Abre o baú (também usado pelos testes). Retorna os itens entregues
## (vazio se já estava aberto).
func open() -> Array:
	if is_opened():
		EventBus.toast_requested.emit("O baú está vazio.")
		return []
	var player := get_tree().get_first_node_in_group("player")
	var inv: Inventory = player.get_node_or_null("Inventory") as Inventory if player else null
	if inv == null:
		return []
	var items := WorldManager.get_chest_items(chest_id, PlayerClassDB.chest_class(GameState.player_class))
	if WorldManager.get_chest(chest_id).has("cell") and not inv.can_fit_all(items):
		EventBus.toast_requested.emit("Mochila cheia. Libere espaço e volte para abrir o baú.")
		return []
	var names: Array[String] = []
	for entry: Dictionary in items:
		var item_id := String(entry.get("item_id", ""))
		var count := int(entry.get("count", 1))
		var leftover := inv.add_item(item_id, count)
		if ItemDB.is_legendary(item_id) and leftover == 0:
			LegendaryRegistry.mark_found(item_id)
		if leftover > 0:
			_drop(item_id, leftover)
		var item_name := String(ItemDB.get_item(item_id).get("name", item_id))
		names.append(("%d %s" % [count, item_name]) if count > 1 else item_name)
	WorldManager.mark_chest_opened(chest_id)
	EventBus.chest_opened.emit(chest_id, items)
	EventBus.toast_requested.emit("Baú aberto: %s" % ", ".join(names))
	_refresh_look()
	return items

func _drop(item_id: String, count: int) -> void:
	var pickup := PICKUP_SCENE.instantiate()
	pickup.item_id = item_id
	pickup.count = count
	pickup.position = position + Vector2(randf_range(-10, 10), 26)
	get_parent().add_child.call_deferred(pickup)
	EventBus.toast_requested.emit("Inventário cheio — item deixado no chão.")
