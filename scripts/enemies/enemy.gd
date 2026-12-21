extends CharacterBody2D
class_name Enemy
## AI básica de inimigo: parado fora do aggro range; persegue o player até
## o attack range; ataca em cooldown enquanto encostado. Ao morrer: rola o
## loot, emite `EventBus.enemy_killed` (XP / quests kill), toca a animação de
## morte do `Visual` (CharacterVisual, se existir) e deixa um `Corpse`
## lootável no lugar com o loot rolado. Não dropa mais pickups no chão.
##
## Mobs com bloco `ranged` em mobs.json (goblin_archer, necromancer) param
## no `attack_range` (maior) e disparam um Projectile hostil em vez de bater.
##
## Hooks visuais (opcionais, via nó filho "Visual"): set_motion(velocity),
## play_attack(dir), play_shoot(dir), play_hurt(), play_death() →
## signal death_finished.

const CORPSE_SCENE := preload("res://scenes/combat/corpse.tscn")
const PROJECTILE_SCENE := preload("res://scenes/combat/projectile.tscn")
## Espera máxima pelo `death_finished` do Visual antes de trocar pelo corpo.
const DEATH_ANIM_TIMEOUT := 2.0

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
@onready var body: ColorRect = get_node_or_null("Body") as ColorRect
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
# Morte em andamento (animação tocando); evita processar IA/morrer 2x.
var _dying: bool = false
var _corpse_spawned: bool = false

func _ready() -> void:
	add_to_group("enemy")
	stats.died.connect(_on_died)
	stats.hp_changed.connect(_on_hp_changed)
	stats.damaged.connect(_on_damaged)
	# Aplicar config DEPOIS de conectar signals: _apply_mob_config chama
	# stats.refresh() pra a HPBar receber os valores corretos.
	_apply_mob_config()
	_base_color = body.color if body else Color.WHITE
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
	if visual.has("body_color") and body:
		var c: Array = visual["body_color"]
		var alpha := float(c[3]) if c.size() > 3 else 1.0
		body.color = Color(float(c[0]), float(c[1]), float(c[2]), alpha)
	if visual.has("body_size"):
		var sz: Array = visual["body_size"]
		var w := float(sz[0])
		var h := float(sz[1])
		if body:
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
	if _dying:
		return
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
				_visual_call("play_shoot", [to_target])
				_shoot(to_target)
			else:
				_visual_call("play_attack", [to_target])
				melee_fx.play(to_target)
				if _target.has_node("Stats"):
					(_target.get_node("Stats") as Stats).take_damage(attack_damage, self)
	move_and_slide()
	_visual_call("set_motion", [velocity])

## Chama um método do CharacterVisual (nó filho "Visual") se existir.
func _visual_call(method: String, args: Array = []) -> void:
	var visual := get_node_or_null("Visual")
	if visual and visual.has_method(method):
		visual.callv(method, args)

## Dispara um projétil hostil na direção do alvo. Adicionado ao parent
## (mapa), não ao mob — o projétil não deve seguir o movimento do dono.
func _shoot(to_target: Vector2) -> void:
	var parent := get_parent()
	if parent == null:
		return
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

## O Visual já escuta Stats.damaged e chama play_hurt sozinho; aqui só o
## flash do placeholder (Body) quando não há Visual/arte.
func _on_damaged(_amount: int, _source: Node) -> void:
	if body == null or not body.visible:
		return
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
	if _dying:
		return
	_dying = true
	# Rola o loot ANTES do enemy_killed: `only_during_quest` precisa ver a
	# quest ainda ativa (o abate pode completá-la).
	var loot := roll_loot()
	EventBus.enemy_killed.emit(self, xp_reward)
	# Sai da IA/colisão/alvos durante a animação de morte.
	remove_from_group("enemy")
	velocity = Vector2.ZERO
	collision_shape.set_deferred("disabled", true)
	if hp_bar:
		hp_bar.visible = false
	var visual := get_node_or_null("Visual")
	if visual and visual.has_method("play_death") and visual.has_signal("death_finished"):
		visual.connect("death_finished", _finish_death.bind(loot), CONNECT_ONE_SHOT)
		visual.call("play_death")
		# Garantia: se o sinal nunca vier, troca pelo corpo mesmo assim.
		get_tree().create_timer(DEATH_ANIM_TIMEOUT, false).timeout.connect(_finish_death.bind(loot))
	else:
		_finish_death(loot)

## Troca o mob por um Corpse com o loot rolado e se remove.
func _finish_death(loot: Array) -> void:
	if _corpse_spawned:
		return
	_corpse_spawned = true
	var parent := get_parent()
	if parent != null:
		var corpse := CORPSE_SCENE.instantiate() as Corpse
		corpse.mob_id = enemy_id
		corpse.loot = loot
		corpse.position = position
		parent.add_child.call_deferred(corpse)
	queue_free()

## Loot do mob rolado agora: [{item_id, count}], respeitando `chance` e
## `only_during_quest`. Entradas iguais são somadas.
func roll_loot() -> Array:
	var out: Array = []
	for entry: Dictionary in MobDB.get_loot(enemy_id):
		# `chance` opcional (0.0-1.0, default 1.0 = sempre dropa).
		if randf() > float(entry.get("chance", 1.0)):
			continue
		# `only_during_quest` opcional: item de quest que só cai enquanto a
		# quest está ativa (ex: amuleto do troll).
		var quest_gate := String(entry.get("only_during_quest", ""))
		if not quest_gate.is_empty() and QuestLog.get_status_string(quest_gate) != "active":
			continue
		var item_id := String(entry.get("item_id", ""))
		var count := int(entry.get("count", 1))
		if item_id.is_empty() or count <= 0 or not ItemDB.has_item(item_id):
			continue
		var merged := false
		for existing: Dictionary in out:
			if existing["item_id"] == item_id:
				existing["count"] = int(existing["count"]) + count
				merged = true
				break
		if not merged:
			out.append({"item_id": item_id, "count": count})
	return out
