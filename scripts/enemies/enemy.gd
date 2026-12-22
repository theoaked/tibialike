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
## Grade (v4, estilo Tibia — ver `Grid`/`GridMover`): anda tile a tile, 1
## criatura por tile (reserva o destino no início do passo). Persegue com
## A* (`Grid.find_path`, desviando de paredes e de outras criaturas),
## recalculando só quando o alvo muda de tile, a cada `PATH_REFRESH_STEPS`
## passos ou quando o próximo passo é bloqueado. Melee = alvo num dos 8
## tiles vizinhos. Ranged = atira se o alvo está a ≤ `attack_range` px com
## linha de visão (`Grid.has_line_of_sight`); se o alvo chega a menos de
## `RANGED_MIN_TILES`, recua um tile. Velocidade em tiles/s =
## `move_speed × slow / 32` (o BossBehavior muda `move_speed` na fúria).
## O leash do EnemySpawner chama `return_tick` com a física desligada.
##
## Hooks visuais (opcionais, via nó filho "Visual"): set_motion(velocity),
## play_attack(dir), play_shoot(dir), play_hurt(), play_death() →
## signal death_finished.

const CORPSE_SCENE := preload("res://scenes/combat/corpse.tscn")
const PROJECTILE_SCENE := preload("res://scenes/combat/projectile.tscn")
## Espera máxima pelo `death_finished` do Visual antes de trocar pelo corpo.
const DEATH_ANIM_TIMEOUT := 2.0
## Recalcula o caminho pelo menos a cada N passos.
const PATH_REFRESH_STEPS := 4
## Sem caminho/passo possível: espera isto (s) antes de rodar o A* de novo.
const REPATH_FAIL_WAIT := 0.35
## Mob à distância recua se o alvo chegar mais perto que isto (tiles).
const RANGED_MIN_TILES := 4
## Colisão (CharacterBody2D) no máximo deste tamanho — cabe no tile. Só
## serve pra projéteis/áreas; o movimento é pela grade.
const MAX_COLLISION := 26.0

## Emitido ao terminar cada passo (célula nova). Contrato v4.
signal stepped(cell: Vector2i)

@export var enemy_id: String = "rat"
@export var move_speed: float = 60.0
@export var aggro_range: float = 220.0
## Só vale para mobs ranged (distância de tiro em px). Corpo a corpo, na
## grade v4, ataca quando está num tile vizinho (cell_distance <= 1).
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

## Tile lógico atual (durante o passo = tile de destino). Contrato v4.
var current_cell: Vector2i:
	get:
		return _mover.cell if _mover else Grid.world_to_cell(global_position)
var _mover: GridMover
var _path: Array[Vector2i] = []
var _path_goal := Vector2i(-99999, -99999)
var _steps_since_path := 0
var _repath_wait := 0.0

func _ready() -> void:
	add_to_group("enemy")
	_mover = GridMover.new(self)
	tree_exiting.connect(func(): Grid.release_all(self))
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
		# v4: cabe num tile (o visual pode ser maior, ex.: troll/chefes).
		var k := minf(1.0, MAX_COLLISION / maxf(w, h))
		w *= k
		h *= k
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
		# Termina o passo em andamento (o corpo fica no centro do tile).
		_mover.tick(delta)
		velocity = Vector2.ZERO
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_repath_wait = maxf(0.0, _repath_wait - delta)
	if _slow_time > 0.0:
		_slow_time = maxf(0.0, _slow_time - delta)
		if _slow_time == 0.0:
			_slow_factor = 1.0
	if _mover.needs_sync():
		_mover.sync()
	var left := _mover.tick(delta)
	if left >= 0.0:
		_steps_since_path += 1
		stepped.emit(_mover.cell)
	if not _mover.moving:
		_think(maxf(left, 0.0))
	velocity = _mover.velocity()
	_visual_call("set_motion", [velocity])

## Velocidade atual (px/s) com lentidão.
func get_move_speed() -> float:
	return move_speed * _slow_factor

## Tile lógico (destino durante o passo).
func get_cell() -> Vector2i:
	if _mover == null or _mover.needs_sync():
		return Grid.world_to_cell(global_position)
	return _mover.cell

func is_moving() -> bool:
	return _mover != null and _mover.moving

## Decide o próximo passo/ataque (só parado no centro de um tile).
func _think(left: float) -> void:
	if not is_instance_valid(_target):
		_target = get_tree().get_first_node_in_group("player")
	if _target == null:
		return
	var to_target := _target.global_position - global_position
	var distance := to_target.length()
	if distance > aggro_range:
		_path.clear()
		return
	var my := _mover.cell
	var tc := Grid.cell_of(_target)
	var cd := Grid.cell_distance(my, tc)
	if _ranged.is_empty():
		if cd <= 1:
			_try_attack(to_target)
		else:
			_advance_toward(tc, left, get_move_speed())
		return
	# À distância: atira com linha de visão; recua se o alvo colar.
	if distance <= attack_range and Grid.has_line_of_sight(my, tc):
		if cd < RANGED_MIN_TILES and _attack_cd > 0.0 and _step_away(tc, left):
			return
		_try_attack(to_target)
	else:
		_advance_toward(tc, left, get_move_speed())

func _try_attack(to_target: Vector2) -> void:
	if _attack_cd > 0.0:
		_visual_call("face", [to_target])
		return
	_attack_cd = attack_cooldown
	if not _ranged.is_empty():
		_visual_call("play_shoot", [to_target])
		_shoot(to_target)
	else:
		_visual_call("play_attack", [to_target])
		melee_fx.play(to_target)
		if _target.has_node("Stats"):
			(_target.get_node("Stats") as Stats).take_damage(attack_damage, self)

## Um passo do caminho A* até `goal` (o tile do alvo pode estar ocupado por
## ele — o caminho termina ao lado). Sem mapa: passo guloso.
func _advance_toward(goal: Vector2i, left: float, px_speed: float) -> bool:
	var my := _mover.cell
	if goal == my:
		return false
	if not Grid.has_map():
		return _greedy_step(goal, left, px_speed)
	if _repath_wait > 0.0:
		return false  # última busca não achou passo: espera um pouco
	if _path.size() < 2 or _path_goal != goal or _path[0] != my or _steps_since_path >= PATH_REFRESH_STEPS:
		_repath(goal)
	for attempt in 2:
		if _path.size() >= 2:
			var nxt: Vector2i = _path[1]
			if nxt == goal and Grid.is_occupied(goal, self):
				return false  # já está ao lado do alvo
			if _mover.try_step(nxt - my, px_speed):
				_path.remove_at(0)
				if left > 0.0:
					_mover.tick(left)
				return true
		if attempt == 0:
			_repath(goal)  # bloqueado (outra criatura entrou no caminho)
	# Sem passo possível (cercado / alvo inalcançável): não refaz o A* todo
	# frame.
	_repath_wait = REPATH_FAIL_WAIT
	return false

func _repath(goal: Vector2i) -> void:
	_path = Grid.find_path(_mover.cell, goal, self)
	_path_goal = goal
	_steps_since_path = 0

## Sem A* (sem mapa): tenta a direção do alvo e as 2 vizinhas.
func _greedy_step(goal: Vector2i, left: float, px_speed: float) -> bool:
	var d := Grid.dir8(Vector2(goal - _mover.cell))
	var i := Grid.DIRS8_RING.find(d)
	var tries: Array[Vector2i] = [d]
	if i >= 0:
		tries.append(Grid.DIRS8_RING[(i + 1) % 8])
		tries.append(Grid.DIRS8_RING[(i + 7) % 8])
	for t in tries:
		if _mover.cell + t == goal:
			continue
		if _mover.try_step(t, px_speed):
			if left > 0.0:
				_mover.tick(left)
			return true
	return false

## Recua um tile para longe de `from_cell` (mob à distância), preferindo
## tiles que mantêm a linha de visão.
func _step_away(from_cell: Vector2i, left: float) -> bool:
	var my := _mover.cell
	var cur := Vector2(my - from_cell).length()
	var best := Vector2i.ZERO
	var best_score := -INF
	for d: Vector2i in Grid.DIRS8:
		var c := my + d
		if not Grid.can_step(my, d, self):
			continue
		var dist := Vector2(c - from_cell).length()
		if dist <= cur:
			continue
		var score := dist + (2.0 if Grid.has_line_of_sight(c, from_cell) else 0.0)
		if score > best_score:
			best_score = score
			best = d
	if best == Vector2i.ZERO:
		return false
	if _mover.try_step(best, get_move_speed()):
		if left > 0.0:
			_mover.tick(left)
		return true
	return false

## Leash (EnemySpawner, com a física do mob desligada): anda pela grade até
## `home` a `move_speed × speed_mult`. true = chegou (ou o tile de casa está
## ocupado e já está ao lado).
func return_tick(delta: float, home: Vector2i, speed_mult: float) -> bool:
	_repath_wait = maxf(0.0, _repath_wait - delta)
	if _mover.needs_sync():
		_mover.sync()
	var left := _mover.tick(delta)
	if left >= 0.0:
		_steps_since_path += 1
		stepped.emit(_mover.cell)
	var arrived := false
	if not _mover.moving:
		var my := _mover.cell
		if my == home or (Grid.cell_distance(my, home) <= 1 and not Grid.can_enter(home, self)):
			arrived = true
		else:
			_advance_toward(home, maxf(left, 0.0), move_speed * speed_mult)
	velocity = _mover.velocity()
	_visual_call("set_motion", [velocity])
	return arrived

## Teleporta para o tile livre mais próximo de `pos` (leash travado etc.).
func grid_teleport(pos: Vector2) -> void:
	_path.clear()
	_mover.teleport(pos)
	velocity = Vector2.ZERO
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
	# O tile fica livre na hora (corpo no chão não bloqueia).
	Grid.release_all(self)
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
		# No centro do tile lógico do mob.
		var center := Grid.cell_to_world(get_cell())
		corpse.position = (parent as Node2D).to_local(center) if parent is Node2D else center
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
