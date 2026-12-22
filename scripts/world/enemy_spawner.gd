extends Node2D
class_name EnemySpawner
## Spawner de inimigos. Mantém 1 instância viva na sua posição. Quando o
## mob morre/é removido (`tree_exited`), arma um Timer e instancia outro.
##
## Como configurar: instancie no mapa (SÓ fora dos muros da cidade ou em
## dungeon), defina `mob_id` e, se quiser, `respawn_delay`.
##
## Respawn (`respawn_delay` < 0 = automático, pelo rank/level do mobs.json):
##   normal → 90 s + 9 s por level acima do 1 (máx. 180 s)
##   elite  → 300 s
##   boss   → 600 s (na prática renasce quando o jogador sai e volta à
##            dungeon: o WorldManager recria o mapa inteiro).
##
## Leash: se o mob se afastar mais que `leash_range` px do spawner (ou
## entrar numa `SafeZone`, ex: dentro dos muros), ele larga o alvo, volta
## andando pro spawn e recupera a vida. O spawner pilota o mob nesse
## trecho (desliga o _physics_process dele e chama `Enemy.return_tick`, que
## anda pela grade até o tile do spawner).
##
## Grade (v4): o spawner se centraliza no tile em que está e o mob nasce no
## tile livre mais próximo dele (reservado pelo GridMover do mob).
##
## Level (v7): a cada spawn sorteia o level do mob na faixa da região onde
## o spawner está (`WorldRegions.region_at`, data/regions.json) e pré-seta
## `Enemy.level` (os stats escalam pela fórmula do enemy.gd). `fixed_level`
## > 0 ignora a região. Fora de qualquer região (ou em zona segura) o mob
## nasce no level base do mobs.json.

const DEFAULT_ENEMY := preload("res://scenes/enemies/enemy.tscn")
const BossBehavior := preload("res://scripts/world/boss_behavior.gd")

const RESPAWN_NORMAL_MIN := 90.0
const RESPAWN_NORMAL_MAX := 180.0
const RESPAWN_PER_LEVEL := 9.0
const RESPAWN_ELITE := 300.0
const RESPAWN_BOSS := 600.0
## Volta pro spawn um pouco mais rápido do que anda.
const RETURN_SPEED_MULT := 1.4
## Se ficar preso voltando (parede/árvore), teleporta depois disto.
const RETURN_STUCK_TIME := 4.0

@export var enemy_scene: PackedScene
## Sobrescreve `enemy_id` da instância antes dela entrar na árvore. Vazio
## = usa o que vier configurado na cena. Permite reusar a mesma enemy.tscn
## pra spawners de mobs diferentes (rato/aranha/lobo/...).
@export var mob_id: String = ""
## Segundos até renascer. < 0 = automático pelo rank/level (ver acima).
@export var respawn_delay: float = -1.0
@export var spawn_on_ready: bool = true
## Distância máxima (px) que o mob persegue a partir do spawner. 0 = sem leash.
@export var leash_range: float = 360.0
## Level fixo do mob (> 0). 0 = sorteia na faixa da região (v7).
@export var fixed_level: int = 0

## Level do último mob criado (0 = ainda nenhum).
var last_level: int = 0

var _current: Node = null
var _timer: Timer
var _returning: bool = false
var _return_time: float = 0.0
var _return_limit: float = RETURN_STUCK_TIME

func _ready() -> void:
	add_to_group("enemy_spawner")
	position = Grid.snap(position)
	if enemy_scene == null:
		enemy_scene = DEFAULT_ENEMY
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_spawn)
	add_child(_timer)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	if spawn_on_ready:
		_spawn()

## Rank do mob ("normal" | "elite" | "boss"), lido do mobs.json.
func get_rank() -> String:
	return String(MobDB.get_mob(mob_id).get("rank", "normal")) if not mob_id.is_empty() else "normal"

## Level BASE do mob (mobs.json) — usado no tempo de respawn.
func get_level() -> int:
	return int(MobDB.get_mob(mob_id).get("level", 1)) if not mob_id.is_empty() else 1

## Região onde o spawner está ({} = nenhuma).
func get_region() -> Dictionary:
	return WorldRegions.region_of_node(self)

## Level para o próximo spawn: fixo, sorteado na região ou base.
func roll_spawn_level() -> int:
	if fixed_level > 0:
		return fixed_level
	var r := get_region()
	if r.is_empty() or WorldRegions.is_safe(r):
		return get_level()
	return WorldRegions.roll_level(r)

## Delay efetivo de respawn (export ou automático).
func get_respawn_delay() -> float:
	if respawn_delay >= 0.0:
		return respawn_delay
	match get_rank():
		"boss":
			return RESPAWN_BOSS
		"elite":
			return RESPAWN_ELITE
	return clampf(RESPAWN_NORMAL_MIN + (get_level() - 1) * RESPAWN_PER_LEVEL,
		RESPAWN_NORMAL_MIN, RESPAWN_NORMAL_MAX)

## Mob vivo deste spawner (ou null).
func get_current() -> Node:
	return _current if is_instance_valid(_current) else null

func _spawn() -> void:
	if enemy_scene == null:
		push_error("EnemySpawner em %s sem enemy_scene." % str(get_path()))
		return
	_current = enemy_scene.instantiate()
	# Pré-setar enemy_id ANTES de entrar na árvore garante que o _ready do
	# enemy chame _apply_mob_config com o mob certo.
	if not mob_id.is_empty():
		_current.set("enemy_id", mob_id)
	last_level = roll_spawn_level()
	_current.set("level", last_level)
	var parent := get_parent()
	if parent == null:
		push_error("[Spawner %s] sem parent." % name)
		return
	if not MobDB.get_mob(mob_id).get("boss", {}).is_empty():
		var behavior := BossBehavior.new()
		behavior.name = "BossBehavior"
		behavior.config = MobDB.get_mob(mob_id)["boss"]
		_current.add_child(behavior)
	_returning = false
	# Posição antes de entrar na árvore: o mob já nasce centralizado no tile
	# (o GridMover dele pega o tile livre mais próximo, se este estiver
	# ocupado). call_deferred porque durante o _ready inicial do mapa o
	# parent ainda está montando seus filhos e bloqueia add_child imediato.
	(_current as Node2D).position = position
	parent.add_child.call_deferred(_current)
	_current.tree_exited.connect(_on_enemy_freed)

func _on_enemy_freed() -> void:
	_current = null
	_returning = false
	# Spawner pode estar saindo da árvore junto (cena fechando) — checa.
	if not is_inside_tree():
		return
	_timer.start(get_respawn_delay())

func _on_enemy_killed(enemy: Node, _xp: int) -> void:
	if enemy != _current or not is_inside_tree():
		return
	if get_rank() == "boss":
		WorldManager.register_boss_kill(mob_id)

# ------------------------------------------------------------------ leash

func _physics_process(delta: float) -> void:
	var mob := _current as CharacterBody2D
	if mob == null or not is_instance_valid(mob) or not mob.is_inside_tree() or leash_range <= 0.0:
		return
	# Morrendo (animação de morte tocando; o Enemy sai do grupo "enemy"):
	# não pilota mais — senão o corpo "deslizava" de volta pro spawn.
	if not mob.is_in_group("enemy"):
		_returning = false
		return
	if not _returning:
		if mob.global_position.distance_to(global_position) > leash_range or _in_safe_zone(mob.global_position):
			_start_return(mob)
		return
	_return_time += delta
	if _return_time >= _return_limit or not mob.has_method("return_tick"):
		_finish_return(mob)
		return
	if mob.return_tick(delta, Grid.world_to_cell(global_position), RETURN_SPEED_MULT):
		_finish_return(mob)

func _start_return(mob: CharacterBody2D) -> void:
	_returning = true
	_return_time = 0.0
	# Tempo de sobra pra andar de volta pela grade (mob lento longe de casa
	# não teleporta à toa); mínimo RETURN_STUCK_TIME.
	var speed := float(mob.get("move_speed")) if mob.get("move_speed") != null else 60.0
	var dist := mob.global_position.distance_to(global_position)
	_return_limit = maxf(RETURN_STUCK_TIME, dist / maxf(1.0, speed * RETURN_SPEED_MULT) * 1.8)
	mob.set_physics_process(false)

func _finish_return(mob: CharacterBody2D) -> void:
	_returning = false
	# Travou no caminho (ou não é Enemy): teleporta pro tile livre mais
	# perto de casa. Chegou (em casa ou ao lado, se a casa está ocupada):
	# fica onde está.
	var home := Grid.world_to_cell(global_position)
	if mob.has_method("grid_teleport"):
		if Grid.cell_distance(Grid.cell_of(mob), home) > 1:
			mob.grid_teleport(global_position)
	else:
		mob.global_position = global_position
	mob.velocity = Vector2.ZERO
	var stats := mob.get_node_or_null("Stats") as Stats
	if stats and not stats.is_dead:
		stats.heal(stats.max_hp)
	mob.set_physics_process(true)

func _in_safe_zone(point: Vector2) -> bool:
	for z in get_tree().get_nodes_in_group("safe_zone"):
		if z.has_method("contains") and z.contains(point):
			return true
	return false
