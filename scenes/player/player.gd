extends CharacterBody2D
## Player top-down 4-way. Stats filho mantém HP/Mana/Stamina/XP. MeleeArea
## detecta inimigos próximos para o swing. Segurar `attack` mantém
## golpeando em cooldown enquanto houver stamina.

@export var speed: float = 140.0
@export var attack_stamina_cost: float = 15.0
@export var melee_damage: int = 12
@export var attack_cooldown: float = 0.6

@onready var stats: Stats = $Stats
@onready var inventory: Inventory = $Inventory
@onready var melee_area: Area2D = $MeleeArea

var _attack_cd: float = 0.0
var _spawn_position: Vector2

func _ready() -> void:
	add_to_group("player")
	_spawn_position = global_position
	stats.damaged.connect(_on_damaged)
	stats.died.connect(_on_died)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	# Loadout inicial pra dar pro player algo testável (poções).
	inventory.add_item("small_health_potion", 2)
	inventory.add_item("small_mana_potion", 1)

func _physics_process(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = dir * speed
	move_and_slide()
	if Input.is_action_pressed("attack") and _attack_cd <= 0.0:
		_try_attack()

func _try_attack() -> void:
	if not stats.spend_stamina(attack_stamina_cost):
		return
	_attack_cd = attack_cooldown
	for body in melee_area.get_overlapping_bodies():
		if body.is_in_group("enemy") and body.has_node("Stats"):
			(body.get_node("Stats") as Stats).take_damage(melee_damage, self)

func _on_damaged(amount: int, source: Node) -> void:
	EventBus.player_damaged.emit(amount, source)

func _on_enemy_killed(_enemy: Node, xp_reward: int) -> void:
	stats.add_xp(xp_reward)

func _on_died() -> void:
	# MVP: morre, respawna no spawn original com HP cheio. Será substituído
	# por tela de game-over / load do save mais pra frente.
	push_warning("Player morreu — respawnando no spawn inicial.")
	EventBus.player_died.emit()
	global_position = _spawn_position
	stats.heal(stats.max_hp)
