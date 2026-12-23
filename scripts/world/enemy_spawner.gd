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
##
## Dormência (v7 parte 2 — mundo grande): em mapa grande (maior lado >
## `DORMANT_MIN_MAP_CELLS` células, ex. o overworld 600×450) o spawner só
## mantém mob vivo quando o player está a até `active_radius` células
## (distância de Chebyshev). Longe disso ele fica DORMENTE: não instancia
## mob e, se o player se afastar mais que `active_radius + despawn_margin`,
## o mob que estiver fora de combate (vida cheia, sem voltar pro spawn) é
## recolhido em silêncio (sem loot/XP, sem timer de respawn) e renasce na
## hora quando o player voltar a chegar perto. Se o mob morreu e o timer de
## respawn acaba com o spawner dormente, o renascimento fica pendente até o
## player se aproximar. A checagem roda 2×/s por spawner (Timer, fase
## aleatória), então centenas de spawners não pesam no frame. Mapas
## pequenos (cidade antiga, dungeons) ficam sempre ativos, como antes.
## `EnemySpawner.dormancy_enabled = false` desliga tudo (testes).

const DEFAULT_ENEMY := preload("res://scenes/enemies/enemy.tscn")
const BossBehavior := preload("res://scripts/world/boss_behavior.gd")

const RESPAWN_NORMAL_MIN := 90.0
const RESPAWN_NORMAL_MAX := 180.0
const RESPAWN_PER_LEVEL := 9.0
const RESPAWN_ELITE := 300.0
const RESPAWN_BOSS := 600.0
## Volta pro spawn um pouco mais rápido do que anda.
const RETURN_SPEED_MULT := 1.4
## v10: os mobs perseguem bem mais longe antes de voltar pro spawn
## (leash efetivo = leash_range × LEASH_MULT; vale pros mapas já gerados).
const LEASH_MULT := 2.0
## Se ficar preso voltando (parede/árvore), teleporta depois disto.
const RETURN_STUCK_TIME := 4.0
## Mapa com o maior lado (em células) até isto: spawners sempre ativos.
const DORMANT_MIN_MAP_CELLS := 160
## Intervalo (s) da checagem de distância ao player.
const ACTIVITY_CHECK := 0.5

## Liga/desliga a dormência em todos os spawners (testes).
static var dormancy_enabled: bool = true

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

## Raio (células, Chebyshev) em que o spawner acorda e cria o mob.
@export var active_radius: int = 40
## Folga além do raio antes de recolher o mob (evita liga/desliga na borda).
@export var despawn_margin: int = 8

## Level do último mob criado (0 = ainda nenhum).
var last_level: int = 0
## Dormente = player longe (num mapa grande): sem mob instanciado.
var dormant: bool = true
## Mob recolhidos por dormência (contador para testes/diagnóstico).
var recalled_count: int = 0

var _current: Node = null
var _timer: Timer
var _returning: bool = false
var _return_time: float = 0.0
var _return_limit: float = RETURN_STUCK_TIME
## Spawn devido (spawn_on_ready, timer de respawn ou mob recolhido) esperando
## o player chegar perto.
var _pending: bool = false
var _check_timer: Timer
## -1 = ainda não sabe; 0/1 = mapa pequeno/grande (cache).
var _big_map: int = -1

func _ready() -> void:
	add_to_group("enemy_spawner")
	position = Grid.snap(position)
	if enemy_scene == null:
		enemy_scene = DEFAULT_ENEMY
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(_on_respawn_due)
	add_child(_timer)
	_check_timer = Timer.new()
	_check_timer.one_shot = false
	_check_timer.timeout.connect(_on_check_timer)
	add_child(_check_timer)
	# Fase aleatória: os spawners não checam todos no mesmo frame.
	_check_timer.start(randf_range(0.05, ACTIVITY_CHECK))
	EventBus.enemy_killed.connect(_on_enemy_killed)
	set_physics_process(false)
	if spawn_on_ready:
		_pending = true
		if not _dormancy_applies():
			_spawn_now()
		else:
			# Adiado: no _ready do mapa novo o WorldManager ainda não
			# posicionou o player no spawn point.
			update_activity.call_deferred()
	else:
		dormant = false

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
## Normal: usa o level REAL do último mob (o sorteado na região); sem mob
## ainda, o base do mobs.json.
func get_respawn_delay() -> float:
	if respawn_delay >= 0.0:
		return respawn_delay
	match get_rank():
		"boss":
			return RESPAWN_BOSS
		"elite":
			return RESPAWN_ELITE
	var lv := last_level if last_level > 0 else get_level()
	return clampf(RESPAWN_NORMAL_MIN + (lv - 1) * RESPAWN_PER_LEVEL,
		RESPAWN_NORMAL_MIN, RESPAWN_NORMAL_MAX)

## Mob vivo deste spawner (ou null).
func get_current() -> Node:
	return _current if is_instance_valid(_current) else null

# ------------------------------------------------------------------ dormência

## Quantos spawners têm mob vivo agora (diagnóstico / check_perf_v7).
static func count_active(tree: SceneTree) -> int:
	var n := 0
	for sp in tree.get_nodes_in_group("enemy_spawner"):
		if sp.has_method("get_current") and sp.get_current() != null:
			n += 1
	return n

## A dormência vale aqui? (ligada + spawner dentro de um GameMap grande)
func _dormancy_applies() -> bool:
	if not dormancy_enabled:
		return false
	if _big_map < 0:
		_big_map = 0
		var n: Node = get_parent()
		while n != null:
			if n is GameMap:
				var r: Rect2 = (n as GameMap).get_world_rect()
				_big_map = 1 if maxf(r.size.x, r.size.y) / float(Grid.TILE) > DORMANT_MIN_MAP_CELLS else 0
				break
			n = n.get_parent()
	return _big_map == 1

func _on_check_timer() -> void:
	if _check_timer.wait_time != ACTIVITY_CHECK:
		_check_timer.wait_time = ACTIVITY_CHECK
	update_activity()

## Acorda/adormece conforme a distância do player. Chamado 2×/s pelo timer
## (e pode ser chamado à mão em testes).
func update_activity() -> void:
	if not is_inside_tree():
		return
	var near := true
	if _dormancy_applies():
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			var d := Grid.cell_distance(Grid.world_to_cell(global_position), Grid.cell_of(player))
			near = d <= (active_radius if dormant else active_radius + despawn_margin)
	if near:
		dormant = false
		if _pending and _timer.is_stopped() and get_current() == null:
			_spawn_now()
		return
	dormant = true
	var mob := get_current()
	if mob != null and _can_recall(mob):
		_recall(mob)

## Mob fora de combate: vivo, não está voltando pro spawn, vida cheia.
func _can_recall(mob: Node) -> bool:
	if _returning or not mob.is_inside_tree() or not mob.is_in_group("enemy"):
		return false
	var st := mob.get_node_or_null("Stats") as Stats
	return st == null or (not st.is_dead and st.hp >= st.max_hp)

## Remove o mob sem morte/loot/timer; renasce quando o player voltar.
func _recall(mob: Node) -> void:
	if mob.tree_exited.is_connected(_on_enemy_freed):
		mob.tree_exited.disconnect(_on_enemy_freed)
	_current = null
	_returning = false
	set_physics_process(false)
	_pending = true
	recalled_count += 1
	Grid.release_all(mob)
	mob.queue_free()

func _on_respawn_due() -> void:
	_pending = true
	update_activity()

func _spawn_now() -> void:
	_pending = false
	_spawn()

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
	set_physics_process(true)

func _on_enemy_freed() -> void:
	_current = null
	_returning = false
	# Spawner pode estar saindo da árvore junto (cena fechando) — checa.
	if not is_inside_tree():
		return
	set_physics_process(false)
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
		if mob.global_position.distance_to(global_position) > leash_range * LEASH_MULT or _in_safe_zone(mob.global_position):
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
	if mob.has_method("disengage"):
		mob.disengage()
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
