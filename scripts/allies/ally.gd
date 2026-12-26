extends CharacterBody2D
## Aliado invocado (v9, Agente T2): esqueleto, espectro, lobo, urso, corvos,
## armas espectrais, totem... Montado inteiro por código (`setup(def, dono)`
## antes do `add_child`) — sem .tscn.
##
## IA na grade (mesmas regras do player/mobs: `GridMover`, 1 criatura por
## tile, A* do `Grid`):
##  - alvo = mira travada do dono (se perto dele) > alvo atual vivo > inimigo
##    vivo mais perto do aliado ou do dono (até `AGGRO_TILES`);
##  - melee: ataca num dos 8 vizinhos; à distância (`ranged`): atira com linha
##    de visão até `range` px (projétil da equipe do player — não acerta o
##    player nem outros aliados);
##  - sem alvo: segue o dono (fica a até `FOLLOW_TILES`); longe demais
##    (`TELEPORT_TILES`, ou outro mapa) reaparece ao lado dele;
##  - `static` (totem): não anda; a cada `pulse.every` s faz o pulso
##    (`strike` = raio no inimigo mais perto, `heal` = cura dono/aliados).
## Some ao morrer, quando `duration` acaba, ao trocar de mapa (é filho do
## mapa atual) ou com `dismiss()`.
##
## Camadas: layer 7 (bit 64, "Ally"), sem máscara. Projéteis hostis acertam
## o grupo "ally" (hook em projectile.gd); projéteis/golpes/áreas do player
## só procuram o grupo "enemy" — o player nunca fere aliados. Mobs escolhem
## entre player e aliados pelo mais perto (hook em enemy.gd).
##
## Visual: `CharacterVisual` com a sheet do mob `mob` (a propriedade
## `enemy_id` faz o Visual se montar como mob) + `tint`/`scale`; ou `draw`
## = "totem" / "blade" (desenhado aqui).

const ALLY_LAYER := 64
const AGGRO_TILES := 6
const FOLLOW_TILES := 2
const TELEPORT_TILES := 12
const REPATH_WAIT := 0.35
const StatsScript := preload("res://scripts/combat/stats.gd")
const VisualScript := preload("res://scripts/visual/character_visual.gd")
const ProjectileScene := preload("res://scenes/combat/projectile.tscn")
const U := preload("res://scripts/abilities/arcane_util.gd")

signal stepped(cell: Vector2i)
signal dismissed

## Lido pelo CharacterVisual (monta a sheet do mob). Também é o mob de
## origem (MobDB) para efeitos que olham `enemy_id`.
var enemy_id: String = ""
var ally_kind: String = ""        # id da magia que invocou (limite por tipo)
var display_name: String = "Aliado"
var owner_player: Node2D
var damage: int = 5
var attack_cooldown: float = 1.2
var move_speed: float = 120.0
var ranged: Dictionary = {}       # {range, speed, fx, color, element}
var element: String = ""
var is_static: bool = false
var pulse: Dictionary = {}        # totem: {kind, every, radius, amount}
var draw_kind: String = ""        # "" | "totem" | "blade"
var tint: Color = Color.WHITE
var visual_scale: float = 1.0
var life_left: float = 60.0
var max_hp_value: int = 50
var defense_value: int = 0

var stats: Node
var _mover: GridMover
var _target: Node2D
var _attack_cd := 0.0
var _pulse_t := 0.0
var _path: Array[Vector2i] = []
var _path_goal := Vector2i(-99999, -99999)
var _repath_wait := 0.0
var _dying := false
var _t := 0.0
const TOTEM := preload("res://assets/sprites/fx/storm_totem.png")
const BLADE := preload("res://assets/sprites/fx/spectral_blade.png")
const CRYSTAL := Vector2(0, -31)
var _flash := 0.0

var current_cell: Vector2i:
	get:
		return _mover.cell if _mover else Grid.world_to_cell(global_position)

## Configura antes do add_child. `def` = bloco `summon` da magia já com os
## números finais (hp, damage...). Ver scripts/abilities/summon.gd.
func setup(def: Dictionary, player: Node2D) -> void:
	owner_player = player
	ally_kind = String(def.get("kind", ""))
	enemy_id = String(def.get("mob", ""))
	display_name = String(def.get("name", "Aliado"))
	damage = maxi(1, int(def.get("damage", 5)))
	attack_cooldown = float(def.get("attack_cooldown", 1.2))
	move_speed = float(def.get("speed", 120.0))
	ranged = def.get("ranged", {})
	element = String(def.get("element", ""))
	is_static = bool(def.get("static", false))
	pulse = def.get("pulse", {})
	draw_kind = String(def.get("draw", ""))
	tint = U.color_of(def.get("tint", []), Color.WHITE)
	visual_scale = float(def.get("scale", 1.0))
	life_left = float(def.get("duration", 60.0))
	max_hp_value = maxi(1, int(def.get("hp", 50)))
	defense_value = int(def.get("defense", 0))

func _ready() -> void:
	add_to_group("ally")
	name = "Ally_%s_%d" % [ally_kind, get_instance_id()]
	collision_layer = ALLY_LAYER
	collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(18, 18)
	shape.shape = rect
	add_child(shape)
	stats = StatsScript.new()
	stats.name = "Stats"
	stats.max_hp = max_hp_value
	stats.max_mana = 0.0
	stats.max_stamina = 0.0
	stats.mana_regen_per_sec = 0.0
	stats.stamina_regen_per_sec = 0.0
	add_child(stats)
	stats.defense = defense_value
	stats.died.connect(_on_died)
	if draw_kind.is_empty() and not enemy_id.is_empty():
		var vis := VisualScript.new()
		vis.name = "Visual"
		add_child(vis)
		vis.scale = Vector2(visual_scale, visual_scale)
		vis.modulate = tint
	_mover = GridMover.new(self)
	tree_exiting.connect(func(): Grid.release_all(self))
	_pulse_t = float(pulse.get("every", 1.5)) * 0.5
	if is_static:
		U.spawn_fx("totem_raise", global_position)

func get_cell() -> Vector2i:
	if _mover == null or _mover.needs_sync():
		return Grid.world_to_cell(global_position)
	return _mover.cell

func is_moving() -> bool:
	return _mover != null and _mover.moving

func is_alive() -> bool:
	return not _dying and stats != null and not bool(stats.get("is_dead"))

## Some (sem animação de morte longa): fim do tempo, limite, troca de mapa.
func dismiss() -> void:
	if _dying:
		return
	_dying = true
	remove_from_group("ally")
	Grid.release_all(self)
	U.spawn_fx("summon_fade", global_position)
	dismissed.emit()
	queue_free()

func _on_died() -> void:
	if _dying:
		return
	_dying = true
	remove_from_group("ally")
	Grid.release_all(self)
	dismissed.emit()
	var vis := get_node_or_null("Visual")
	if vis and vis.has_method("play_death"):
		vis.call("play_death")
		get_tree().create_timer(0.8, false).timeout.connect(queue_free)
	else:
		queue_free()

func _physics_process(delta: float) -> void:
	_t += delta
	_flash = maxf(_flash - delta * 5.0, 0.0)
	if draw_kind != "":
		queue_redraw()
	if _dying:
		return
	life_left -= delta
	if life_left <= 0.0 or owner_player == null or not is_instance_valid(owner_player):
		dismiss()
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_repath_wait = maxf(0.0, _repath_wait - delta)
	if _mover.needs_sync():
		_mover.sync()
	var left := _mover.tick(delta)
	if left >= 0.0:
		stepped.emit(_mover.cell)
	if is_static:
		_tick_pulse(delta)
	elif not _mover.moving:
		_think(maxf(left, 0.0))
	velocity = _mover.velocity()

# --- IA -------------------------------------------------------------------------

func _think(left: float) -> void:
	var pcell := Grid.cell_of(owner_player)
	var my := _mover.cell
	if Grid.cell_distance(my, pcell) > TELEPORT_TILES:
		_teleport_near_owner()
		return
	_target = _choose_target()
	if _target == null:
		if Grid.cell_distance(my, pcell) > FOLLOW_TILES:
			_advance_toward(pcell, left)
		return
	var tc := Grid.cell_of(_target)
	var to := _target.global_position - global_position
	if ranged.is_empty():
		if Grid.cell_distance(my, tc) <= 1:
			_attack(to)
		else:
			_advance_toward(tc, left)
		return
	if to.length() <= float(ranged.get("range", 220.0)) and (not Grid.has_map() or Grid.has_line_of_sight(my, tc)):
		_attack(to)
	else:
		_advance_toward(tc, left)

## Alvo: mira travada do dono > alvo atual > inimigo mais perto.
func _choose_target() -> Node2D:
	var limit := AGGRO_TILES * Grid.TILE
	if owner_player.has_method("get_locked_target"):
		var lk: Variant = owner_player.call("get_locked_target")
		if _valid_enemy(lk) and (lk as Node2D).global_position.distance_to(owner_player.global_position) <= limit * 1.5:
			return lk as Node2D
	if _valid_enemy(_target) and _target.global_position.distance_to(owner_player.global_position) <= limit * 1.5:
		return _target
	var best: Node2D = null
	var best_d := INF
	for e in get_tree().get_nodes_in_group("enemy"):
		if not _valid_enemy(e):
			continue
		var n := e as Node2D
		var d := minf(n.global_position.distance_to(global_position), n.global_position.distance_to(owner_player.global_position))
		if d <= limit and d < best_d:
			best = n
			best_d = d
	return best

func _valid_enemy(n: Variant) -> bool:
	if n == null or not is_instance_valid(n) or not (n is Node2D) or not (n as Node).is_in_group("enemy"):
		return false
	var st := (n as Node).get_node_or_null("Stats")
	return st != null and not bool(st.get("is_dead"))

func _attack(to: Vector2) -> void:
	var vis := get_node_or_null("Visual")
	if _attack_cd > 0.0:
		if vis and vis.has_method("face"):
			vis.call("face", to)
		return
	_attack_cd = attack_cooldown
	if not ranged.is_empty():
		if vis and vis.has_method("play_shoot"):
			vis.call("play_shoot", to)
		_shoot(to)
		return
	if vis and vis.has_method("play_attack"):
		vis.call("play_attack", to)
	U.hit(self, _target, damage, element)

func _shoot(to: Vector2) -> void:
	var proj := ProjectileScene.instantiate()
	proj.set("fx_id", String(ranged.get("fx", "magic_bolt")))
	proj.global_position = global_position
	var c := U.color_of(ranged.get("color", []), Color(0.7, 0.6, 1.0))
	proj.call("setup", to, damage, float(ranged.get("speed", 300.0)), float(ranged.get("range", 240.0)) + 40.0, self, c)
	U.world_parent(get_tree()).add_child(proj)

func _advance_toward(goal: Vector2i, left: float) -> bool:
	var my := _mover.cell
	if goal == my:
		return false
	if not Grid.has_map():
		var d := Grid.dir8(Vector2(goal - my))
		if my + d == goal and Grid.is_occupied(goal, self):
			return false
		if _mover.try_step(d, move_speed):
			if left > 0.0:
				_mover.tick(left)
			return true
		return false
	if _repath_wait > 0.0:
		return false
	if _path.size() < 2 or _path_goal != goal or _path[0] != my:
		_path = Grid.find_path(my, goal, self)
		_path_goal = goal
	if _path.size() >= 2:
		var nxt: Vector2i = _path[1]
		if nxt == goal and Grid.is_occupied(goal, self):
			return false
		if _mover.try_step(nxt - my, move_speed):
			_path.remove_at(0)
			if left > 0.0:
				_mover.tick(left)
			return true
	_path.clear()
	_repath_wait = REPATH_WAIT
	return false

func _teleport_near_owner() -> void:
	var c := Grid.nearest_free(Grid.cell_of(owner_player) + Vector2i(1, 0), self, 6)
	_path.clear()
	_mover.teleport(Grid.cell_to_world(c))
	U.spawn_fx("summon_fade", global_position)

# --- Totem ------------------------------------------------------------------------

func _tick_pulse(delta: float) -> void:
	if pulse.is_empty():
		return
	_pulse_t -= delta
	if _pulse_t > 0.0:
		return
	_pulse_t = float(pulse.get("every", 1.5))
	var radius := float(pulse.get("radius", 160.0))
	match String(pulse.get("kind", "strike")):
		"strike":
			var near := U.enemies_near(get_tree(), global_position, radius)
			for i in mini(int(pulse.get("targets", 1)), near.size()):
				var e: Node2D = near[i]
				_flash = 1.0
				U.bolt(global_position + CRYSTAL, e.global_position, Color(0.7, 0.8, 1.0))
				U.hit(owner_player if is_instance_valid(owner_player) else self, e, damage, "lightning")
		"heal":
			var amount := int(pulse.get("amount", damage))
			for n in [owner_player] + get_tree().get_nodes_in_group("ally"):
				if n is Node2D and is_instance_valid(n) and (n as Node2D).global_position.distance_to(global_position) <= radius:
					var st := (n as Node).get_node_or_null("Stats")
					if st and not bool(st.get("is_dead")):
						st.call("heal", amount)
			U.spawn_fx("heal_pulse", global_position, {"radius": radius})

# --- Desenho (totem / arma espectral) -------------------------------------------

func _draw() -> void:
	match draw_kind:
		"totem":
			draw_set_transform(Vector2(1, 9), 0, Vector2(1, .32))
			draw_circle(Vector2.ZERO, 15, Color(0.08, 0.05, 0.14, .44))
			draw_set_transform(Vector2.ZERO)
			draw_texture(TOTEM, Vector2(-20, -36))
			var glow := .5 + .5 * sin(_t * 4.0)
			for radius in [5, 8, 11]:
				draw_circle(CRYSTAL, radius + _flash * 3, Color(tint, .04 + glow * .05 + _flash * .15))
			for i in 6:
				var progress := fposmod(_t * .67 + i * .37, 1.0)
				var offset := Vector2(sin(_t * 2.0 + i * 8) * 11, 8 - progress * 21)
				draw_rect(Rect2(CRYSTAL + offset.round(), Vector2.ONE), Color(.74, .95, 1, sin(progress * PI)))
		"blade":
			var phase := _t * 5.0 + float(get_instance_id() % 7)
			draw_set_transform(Vector2(0, 9), 0, Vector2(1, .35))
			draw_circle(Vector2.ZERO, 9, Color(tint, .38))
			var attack := 1.0 - clampf((attack_cooldown - _attack_cd) / .25, 0, 1)
			var facing := -1.0 if is_instance_valid(_target) and _target.global_position.x < global_position.x else 1.0
			var angle := facing * (.6 + sin(phase * .42) * .15 + attack * 1.24)
			draw_set_transform(Vector2(facing * 4 * attack, -9 + sin(phase) * 2), angle, Vector2.ONE)
			draw_texture(BLADE, Vector2(-8, -19), Color(1, 1, 1, .93))
			for i in 3:
				var f := fposmod(_t + i * .34, 1)
				draw_rect(Rect2(Vector2(sin(phase + i) * 5, 3 - f * 23).round(), Vector2.ONE), Color(.9, 1, 1, sin(PI * f)))
			draw_set_transform(Vector2.ZERO)
