extends CharacterBody2D
class_name Enemy
## AI básica de inimigo: parado fora do aggro range; persegue o player até
## o attack range; ataca em cooldown enquanto encostado. Ao morrer, emite
## `EventBus.enemy_killed` (player escuta para ganhar XP) e remove-se.
##
## Mobs com bloco `ranged` em mobs.json (goblin_archer, necromancer) param
## no `attack_range` (maior) e disparam um Projectile hostil em vez de bater.

const PICKUP_SCENE := preload("res://scenes/world/item_pickup.tscn")
const PROJECTILE_SCENE := preload("res://scenes/combat/projectile.tscn")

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
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

const HURT_FLASH_COLOR := Color(1, 1, 1, 1)
const HURT_FLASH_DURATION := 0.12

var _target: Node2D
var _attack_cd: float = 0.0
var _base_color: Color
var _hurt_tween: Tween
# Config de ataque à distância (`ranged` do mobs.json). Vazio = melee.
var _ranged: Dictionary = {}
# Lentidão temporária (ice_lance). Multiplica move_speed enquanto ativa.
var _slow_factor: float = 1.0
var _slow_time: float = 0.0

func _ready() -> void:
	add_to_group("enemy")
	stats.died.connect(_on_died)
	stats.hp_changed.connect(_on_hp_changed)
	stats.damaged.connect(_on_damaged)
	# Aplicar config DEPOIS de conectar signals: _apply_mob_config chama
	# stats.refresh() pra a HPBar receber os valores corretos.
	_apply_mob_config()
	_base_color = body.color
	hp_bar.max_value = stats.max_hp
	hp_bar.value = stats.hp
	hp_bar.visible = false

## Aplica a definição do mob (MobDB) — stats de combate, cor/tamanho do
## Body e shape de colisão. Permite que um único enemy.tscn vire qualquer
## mob baseado no `enemy_id` (que o spawner pré-seta antes do _ready).
func _apply_mob_config() -> void:
	var mob := MobDB.get_mob(enemy_id)
	if mob.is_empty():
		return
	move_speed = float(mob.get("move_speed", move_speed))
	aggro_range = float(mob.get("aggro_range", aggro_range))
	attack_range = float(mob.get("attack_range", attack_range))
	attack_damage = int(mob.get("attack_damage", attack_damage))
	attack_cooldown = float(mob.get("attack_cooldown", attack_cooldown))
	xp_reward = int(mob.get("xp_reward", xp_reward))
	_ranged = mob.get("ranged", {})
	stats.defense = int(mob.get("defense", 0))
	var max_hp_override := int(mob.get("max_hp", 0))
	if max_hp_override > 0:
		stats.max_hp = max_hp_override
		stats.hp = max_hp_override
		stats.refresh()
	var visual: Dictionary = mob.get("visual", {})
	if visual.has("body_color"):
		var c: Array = visual["body_color"]
		var alpha := float(c[3]) if c.size() > 3 else 1.0
		body.color = Color(float(c[0]), float(c[1]), float(c[2]), alpha)
	if visual.has("body_size"):
		var sz: Array = visual["body_size"]
		var w := float(sz[0])
		var h := float(sz[1])
		body.offset_left = -w / 2.0
		body.offset_top = -h / 2.0
		body.offset_right = w / 2.0
		body.offset_bottom = h / 2.0
		# Duplicar a shape porque ela vem como sub_resource compartilhada
		# entre todas as instâncias de enemy.tscn — modificar in-place
		# bagunçaria os outros mobs.
		var rect := collision_shape.shape.duplicate() as RectangleShape2D
		rect.size = Vector2(w, h)
		collision_shape.shape = rect
		# HPBar acima do body. Largura proporcional ao mob.
		var bar_w := maxf(28.0, w + 8.0)
		var bar_y := -h / 2.0 - 6.0
		hp_bar.offset_left = -bar_w / 2.0
		hp_bar.offset_right = bar_w / 2.0
		hp_bar.offset_top = bar_y - 4.0
		hp_bar.offset_bottom = bar_y

func _physics_process(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
	if _slow_time > 0.0:
		_slow_time = maxf(0.0, _slow_time - delta)
		if _slow_time == 0.0:
			_slow_factor = 1.0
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
		velocity = to_target.normalized() * move_speed * _slow_factor
	else:
		velocity = Vector2.ZERO
		if _attack_cd <= 0.0:
			_attack_cd = attack_cooldown
			if not _ranged.is_empty():
				_shoot(to_target)
			else:
				melee_fx.play(to_target)
				$Visual.play_attack(to_target)
				if _target.has_node("Stats"):
					(_target.get_node("Stats") as Stats).take_damage(attack_damage, self)
	move_and_slide()

## Dispara um projétil hostil na direção do alvo. Adicionado ao parent
## (mapa), não ao mob — o projétil não deve seguir o movimento do dono.
func _shoot(to_target: Vector2) -> void:
	var parent := get_parent()
	if parent == null:
		return
	$Visual.play_shoot(to_target)
	var color_arr: Array = _ranged.get("color", [1.0, 0.3, 0.3])
	var proj := PROJECTILE_SCENE.instantiate() as Projectile
	proj.hostile = true
	# Sprite do projétil (assets/sprites/fx/<fx>.png); sem PNG, fica a cor.
	proj.fx_id = String(_ranged.get("fx", "enemy_arrow"))
	proj.global_position = global_position
	proj.setup(
		to_target,
		attack_damage,
		float(_ranged.get("projectile_speed", 240.0)),
		float(_ranged.get("projectile_range", attack_range + 80.0)),
		self,
		Color(float(color_arr[0]), float(color_arr[1]), float(color_arr[2]))
	)
	parent.add_child(proj)

## Lentidão temporária (chamada pelo Projectile de ice_lance). Se já está
## lento, mantém o efeito mais forte e renova a duração.
func apply_slow(factor: float, duration: float) -> void:
	_slow_factor = minf(_slow_factor, clampf(factor, 0.05, 1.0))
	_slow_time = maxf(_slow_time, duration)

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
		# `chance` opcional (0.0-1.0, default 1.0 = sempre dropa).
		if randf() > float(entry.get("chance", 1.0)):
			continue
		# `only_during_quest` opcional: item de quest que só cai enquanto a
		# quest está ativa (ex: amuleto do troll).
		var quest_gate := String(entry.get("only_during_quest", ""))
		if not quest_gate.is_empty() and QuestLog.get_status_string(quest_gate) != "active":
			continue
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
