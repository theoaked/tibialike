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
##
## LEVEL DO MOB (v7). Cada mob tem um `level` próprio. O EnemySpawner sorteia
## o level na faixa da região (`WorldRegions`, data/regions.json) ou usa o
## `fixed_level` dele; mob sem level pré-setado (lacaio de chefe, mob posto à
## mão) usa o level base do mobs.json "puxado" para dentro da faixa da região
## (clamp); fora de qualquer região = level base. Os números do mobs.json são
## os stats NO level base (`level` do mobs.json). A escala é uma fórmula única:
##
##   f(L)   = 1 + 0.04·(L−1) + 0.002·(L−1)²          (f(1) = 1)
##   razão  = f(level) / f(level_base)
##   HP     = max_hp × razão          dano = attack_damage × razão
##   XP     = xp_reward × razão       defesa = defense × √razão
##   velocidade = move_speed × clamp(1 + 0.003·(level − base), 0.9, 1.15)
##   cooldown de ataque, alcance e aggro não mudam.
##
## f(L): 1→1,00 | 5→1,19 | 10→1,52 | 20→2,48 | 30→3,84 | 60→10,32 | 100→24,56
## Nos níveis baixos cresce ~5%/level (parecido com o HP do player, que sobe
## linear por level), então luta "do mesmo level" fica parecida; o termo
## quadrático faz um mob nv 60 matar um player nv 10 em poucos golpes.
## Tabela de exemplo no relatório da v7 e em tools/check_regions_v7.gd.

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
## v10: depois de engajar (alvo entrou no aggro_range), persegue até
## aggro_range × CHASE_MULT antes de desistir.
const CHASE_MULT := 2.2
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
## Level real do mob (v7). 0 = automático (região/base; ver topo do script).
## O EnemySpawner pré-seta antes do _ready.
@export var level: int = 0

## Coeficientes da fórmula de escala (ver topo do script).
const LEVEL_LINEAR := 0.04
const LEVEL_QUAD := 0.002
const LEVEL_SPEED_PER := 0.003
const LEVEL_SPEED_MIN := 0.9
const LEVEL_SPEED_MAX := 1.15

## Level base do mobs.json (onde os stats do JSON valem).
var base_level: int = 1
## Rank do mobs.json ("normal" | "elite" | "boss").
var rank: String = "normal"
## Região (WorldRegions) onde o mob nasceu ({} = nenhuma).
var region: Dictionary = {}

@onready var stats: Stats = $Stats
@onready var hp_bar: ProgressBar = $HPBar
@onready var melee_fx: Node2D = $MeleeFX
@onready var body: ColorRect = get_node_or_null("Body") as ColorRect
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

const HURT_FLASH_COLOR := Color(1, 1, 1, 1)
const HURT_FLASH_DURATION := 0.12

const EnemyVoice := preload("res://scripts/enemies/enemy_voice.gd")
var _voice: EnemyVoice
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
	_voice = EnemyVoice.new(enemy_id, rank == "boss")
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
		if level <= 0:
			level = 1
		base_level = level
		stats.level = level
		return
	base_level = maxi(1, int(mob.get("level", 1)))
	rank = String(mob.get("rank", "normal"))
	_resolve_level()
	var ratio := level_ratio(level, base_level)
	move_speed = float(mob.get("move_speed", move_speed)) * speed_mult(level, base_level)
	aggro_range = float(mob.get("aggro_range", aggro_range))
	attack_range = float(mob.get("attack_range", attack_range))
	attack_damage = maxi(1, int(round(float(mob.get("attack_damage", attack_damage)) * ratio)))
	attack_cooldown = float(mob.get("attack_cooldown", attack_cooldown))
	xp_reward = maxi(1, int(round(float(mob.get("xp_reward", xp_reward)) * ratio)))
	_ranged = mob.get("ranged", {})
	stats.defense = int(round(float(mob.get("defense", 0)) * sqrt(ratio)))
	stats.level = level
	var max_hp_base := int(mob.get("max_hp", 0))
	if max_hp_base <= 0:
		max_hp_base = stats.max_hp
	var scaled_hp := maxi(1, int(round(max_hp_base * ratio)))
	stats.max_hp = scaled_hp
	stats.hp = scaled_hp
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

## Decide o level real: pré-setado (spawner) > base puxado para a faixa da
## região > base.
func _resolve_level() -> void:
	region = _region_here()
	if level > 0:
		return
	level = base_level
	if not region.is_empty() and not WorldRegions.is_safe(region):
		var r := WorldRegions.level_range(region)
		level = clampi(base_level, r.x, r.y)

func _region_here() -> Dictionary:
	return WorldRegions.region_of_node(self)

## f(L) da fórmula de escala (ver topo do script).
static func level_factor(lv: int) -> float:
	var n := float(maxi(1, lv) - 1)
	return 1.0 + LEVEL_LINEAR * n + LEVEL_QUAD * n * n

## Multiplicador de HP/dano/XP de um mob de level base `base` no level `lv`.
static func level_ratio(lv: int, base: int) -> float:
	return level_factor(lv) / level_factor(base)

static func speed_mult(lv: int, base: int) -> float:
	return clampf(1.0 + LEVEL_SPEED_PER * (lv - base), LEVEL_SPEED_MIN, LEVEL_SPEED_MAX)

## Stats previstos de `mob_id` no level `lv` (UI/testes): {hp, damage, xp, defense, speed}.
static func stats_at_level(mob_id: String, lv: int) -> Dictionary:
	var mob := MobDB.get_mob(mob_id)
	var base := maxi(1, int(mob.get("level", 1)))
	var ratio := level_ratio(lv, base)
	return {
		"hp": maxi(1, int(round(float(mob.get("max_hp", 100)) * ratio))),
		"damage": maxi(1, int(round(float(mob.get("attack_damage", 4)) * ratio))),
		"xp": maxi(1, int(round(float(mob.get("xp_reward", 25)) * ratio))),
		"defense": int(round(float(mob.get("defense", 0)) * sqrt(ratio))),
		"speed": float(mob.get("move_speed", 60.0)) * speed_mult(lv, base),
	}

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
	_target = _pick_target()
	if _target == null:
		_path.clear()
		return
	# v9 (T1, scripts/abilities): alvo invisível = perde o aggro e não vê;
	# provocado (meta v9_taunted) persegue mesmo fora do aggro_range.
	var taunted := has_meta(&"v9_taunted")
	if _target.has_meta(&"v9_invisible") and not taunted:
		_path.clear()
		return
	var to_target := _target.global_position - global_position
	var distance := to_target.length()
	if distance <= aggro_range:
		if not _engaged:
			_voice.play(global_position, EnemyVoice.Cue.ALERT)
		_engaged = true
	elif not taunted and (not _engaged or distance > aggro_range * CHASE_MULT):
		_engaged = false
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

## v9 (T2): alvo = o mais perto entre o player e os aliados invocados
## (grupo "ally", só dentro do aggro). Player com o modificador
## `untargetable` (forma de sombra) é ignorado.
func _pick_target() -> Node2D:
	var best: Node2D = null
	var best_d := INF
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p != null:
		var pst := p.get_node_or_null("Stats")
		if pst == null or not pst.has_method("get_mod") or float(pst.call("get_mod", "untargetable")) <= 0.0:
			best = p
			best_d = global_position.distance_to(p.global_position)
	for a in get_tree().get_nodes_in_group("ally"):
		if not (a is Node2D) or not a.has_method("is_alive") or not a.call("is_alive"):
			continue
		var d := global_position.distance_to((a as Node2D).global_position)
		if d <= aggro_range and d < best_d:
			best = a
			best_d = d
	return best

## v10: perseguindo (alvo já entrou no aggro). O leash do spawner zera.
var _engaged := false

func disengage() -> void:
	_engaged = false

func _try_attack(to_target: Vector2) -> void:
	if _attack_cd > 0.0:
		_visual_call("face", [to_target])
		return
	_attack_cd = attack_cooldown
	_voice.play(global_position, EnemyVoice.Cue.ATTACK)
	if not _ranged.is_empty():
		var shot := "bow"
		match _ranged.get("fx", "enemy_arrow"):
			"dark_bolt": shot = "shadow"
			"fire_bolt": shot = "fire"
			"ice_lance": shot = "ice"
		GameAudio.at(shot, global_position, -6, .86)
		_visual_call("play_shoot", [to_target])
		_shoot(to_target)
	else:
		GameAudio.at(_voice.melee_sound(), global_position, -7, .84)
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
	var d := Grid.move_dir(Vector2(goal - _mover.cell))
	var i := Grid.DIRS8_RING.find(d)
	var tries: Array[Vector2i] = [d]
	if i >= 0:
		var offset := 1 if Grid.ALLOW_DIAGONAL else 2
		tries.append(Grid.DIRS8_RING[(i + offset) % 8])
		tries.append(Grid.DIRS8_RING[(i + 8 - offset) % 8])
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
	GameAudio.at("hit", global_position, -3)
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
	_voice.play(global_position, EnemyVoice.Cue.DEATH)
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
## `only_during_quest`, mais o loot do tier da região (v7). Entradas iguais
## são somadas.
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
		# Lendários passam exclusivamente pelo sorteio único de chefes.
		if QuestLog.is_retired_item(item_id) or ItemDB.is_legendary(item_id):
			continue
		var merged := false
		for existing: Dictionary in out:
			if existing["item_id"] == item_id:
				existing["count"] = int(existing["count"]) + count
				merged = true
				break
		if not merged:
			out.append({"item_id": item_id, "count": count})
	_add_region_loot(out)
	return out

## v7: loot extra do tier da região (data/loot_tiers.json) + chance de
## lendário do bioma (contrato com o Agente L). Bônus se o mob tem level
## acima do player. Fora de região (ou zona segura) não soma nada.
func _add_region_loot(out: Array) -> void:
	if region.is_empty() or WorldRegions.is_safe(region):
		return
	var plv := _player_level()
	var extra := WorldRegions.roll_tier_loot(WorldRegions.tier(region), rank, level, plv, null, WorldRegions.loot_biome(region))
	var leg := WorldRegions.roll_legendary(region, rank, level, plv)
	if not leg.is_empty():
		extra.append({"item_id": leg, "count": 1})
		WorldRegions.mark_legendary_found(leg)
	for e: Dictionary in extra:
		var merged := false
		for ex: Dictionary in out:
			if ex["item_id"] == e["item_id"]:
				ex["count"] = int(ex["count"]) + int(e["count"])
				merged = true
				break
		if not merged:
			out.append(e)

func _player_level() -> int:
	var p: Node = get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var st: Node = p.get_node_or_null("Stats") if p else null
	return int(st.get("level")) if st else 1
