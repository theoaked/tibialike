extends CharacterBody2D
class_name Enemy
## AI básica de inimigo: parado fora do aggro range; persegue o player até
## o attack range; ataca em cooldown enquanto encostado. Ao morrer, emite
## `EventBus.enemy_killed` (player escuta para ganhar XP) e remove-se.

const PICKUP_SCENE := preload("res://scenes/world/item_pickup.tscn")

@export var enemy_id: String = "rat"
@export var move_speed: float = 60.0
@export var aggro_range: float = 220.0
@export var attack_range: float = 28.0
@export var attack_damage: int = 4
@export var attack_cooldown: float = 1.4
@export var xp_reward: int = 25

@onready var stats: Stats = $Stats
@onready var hp_bar: ProgressBar = $HPBar
@onready var melee_fx: Node2D = $MeleeFX
@onready var body: ColorRect = $Body

const HURT_FLASH_COLOR := Color(1, 1, 1, 1)
const HURT_FLASH_DURATION := 0.12

var _target: Node2D
var _attack_cd: float = 0.0
var _base_color: Color
var _hurt_tween: Tween

func _ready() -> void:
	add_to_group("enemy")
	_base_color = body.color
	stats.died.connect(_on_died)
	stats.hp_changed.connect(_on_hp_changed)
	stats.damaged.connect(_on_damaged)
	hp_bar.max_value = stats.max_hp
	hp_bar.value = stats.hp
	hp_bar.visible = false

func _physics_process(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
	if not is_instance_valid(_target):
		_target = get_tree().get_first_node_in_group("player")
	if _target == null:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	var to_target := _target.global_position - global_position
	var distance := to_target.length()
	if distance > aggro_range:
		velocity = Vector2.ZERO
	elif distance > attack_range:
		velocity = to_target.normalized() * move_speed
	else:
		velocity = Vector2.ZERO
		if _attack_cd <= 0.0:
			_attack_cd = attack_cooldown
			melee_fx.play(to_target)
			if _target.has_node("Stats"):
				(_target.get_node("Stats") as Stats).take_damage(attack_damage, self)
	move_and_slide()

func _on_damaged(_amount: int, _source: Node) -> void:
	if _hurt_tween:
		_hurt_tween.kill()
	body.color = HURT_FLASH_COLOR
	_hurt_tween = create_tween()
	_hurt_tween.tween_property(body, "color", _base_color, HURT_FLASH_DURATION)

func _on_hp_changed(cur: int, mx: int) -> void:
	hp_bar.max_value = mx
	hp_bar.value = cur
	hp_bar.visible = cur < mx

func _on_died() -> void:
	_spawn_loot()
	EventBus.enemy_killed.emit(self, xp_reward)
	queue_free()

func _spawn_loot() -> void:
	var parent := get_parent()
	if parent == null:
		return
	for entry: Dictionary in MobDB.get_loot(enemy_id):
		var pickup := PICKUP_SCENE.instantiate()
		pickup.item_id = entry.get("item_id", "")
		pickup.count = int(entry.get("count", 1))
		# Pequena dispersão pra evitar pickups exatamente sobrepostos quando
		# há múltiplos drops do mesmo mob.
		pickup.global_position = global_position + Vector2(
			randf_range(-12.0, 12.0),
			randf_range(-12.0, 12.0)
		)
		parent.add_child(pickup)
