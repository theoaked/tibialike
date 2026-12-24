extends Node
## Autoload `WorldManager`: troca o mapa atual dentro de `main.tscn`
## mantendo Player, HUD e painéis. Também guarda o estado do mundo que vai
## no save: mapa atual, baús abertos e chefes derrotados.
##
## API:
##   change_map(map_id, spawn_point_name)  — com fade de tela (assíncrono)
##   load_map_now(map_id, spawn_point_name) — sem fade, síncrono (load do save)
##   current_map_id / get_current_map()
##   is_chest_opened(id) / mark_chest_opened(id) / get_chest_items(id, class)
##   register_boss_kill(mob_id) / boss_kills(mob_id)
##   mark_pickup_collected(id) / pickup_respawn_left(id) — itens de mapa
##     (ex: ervas) coletados ficam fora até PICKUP_RESPAWN s de jogo
##   serialize() / deserialize(data)   — chamados pelo SaveSystem
## Signals: `EventBus.map_changed(map_id)`, `EventBus.chest_opened`,
## `EventBus.boss_defeated`.
##
## Mapas: `scenes/world/world_<map_id>.tscn` (raiz com `game_map.gd`).
## v7 parte 2: o mapa principal é o `overworld` (gerado por
## tools/build_overworld.gd). O antigo `town` foi aposentado — a cidade dele
## está colada no overworld nas MESMAS coordenadas, então `town` é só um
## apelido (MAP_ALIASES) para saves antigos e saídas antigas.
## Ao trocar, o mapa antigo é liberado inteiro (mobs, corpos, drops e
## projéteis de inimigo moram nele) e os projéteis/FX do player soltos no
## Main também são removidos. Mapa recarregado = mobs e chefe renascem.
##
## v9 (Agente P) — carga do mapa grande: toda `TileMapLayer` com mais de
## `STREAM_MIN_CELLS` células no maior lado que entra na árvore (mapa do
## main.tscn no boot ou troca de mapa) vira "mestra" desligada
## (`enabled = false`: só dados) e ganha um `TileStreamer` irmão
## (scripts/world/tile_streamer.gd) que desenha/colide por chunks perto do
## player. A `PackedScene` do overworld fica em memória (`_scene_cache`)
## para a volta de dungeon não reler o .tscn de 4,7 MB. Ver
## tools/check_pending_v9.gd para os tempos.

const MAPS := {
	"overworld": "res://scenes/world/world_overworld.tscn",
	"crypt": "res://scenes/world/world_crypt.tscn",
	"cave": "res://scenes/world/world_cave.tscn",
	# v7 parte 4: dungeons por bioma (geradas por tools/build_dungeons_v7.gd;
	# entrada `Dungeon_<id>` no overworld, volta em `FromDungeon_<id>`).
	"dg_raizes": "res://scenes/world/world_dg_raizes.tscn",
	"dg_mina": "res://scenes/world/world_dg_mina.tscn",
	"dg_catacumbas": "res://scenes/world/world_dg_catacumbas.tscn",
	"dg_forte": "res://scenes/world/world_dg_forte.tscn",
	"dg_farol": "res://scenes/world/world_dg_farol.tscn",
	"dg_tumba": "res://scenes/world/world_dg_tumba.tscn",
	"dg_ninho": "res://scenes/world/world_dg_ninho.tscn",
	"dg_cripta_gelo": "res://scenes/world/world_dg_cripta_gelo.tscn",
	"dg_wyrm": "res://scenes/world/world_dg_wyrm.tscn",
	"dg_coracao": "res://scenes/world/world_dg_coracao.tscn",
	"dg_abismo": "res://scenes/world/world_dg_abismo.tscn",
}
## Ids antigos -> id atual (mesmas coordenadas).
const MAP_ALIASES := {"town": "overworld"}
const DEFAULT_MAP := "overworld"
const DEFAULT_SPAWN := "PlayerSpawn"
const CHESTS_PATH := "res://data/chests.json"
const LEGENDARY_CHEST_LEVEL := 55
const FADE_TIME := 0.25
## Segundos de jogo (sem pausa) até um pickup de mapa coletado voltar.
const PICKUP_RESPAWN := 600.0
## Camada de tiles com maior lado acima disto (células) é desenhada por
## chunks (TileStreamer). Mesmo limite da dormência dos spawners.
const STREAM_MIN_CELLS := 160
const TileStreamer := preload("res://scripts/world/tile_streamer.gd")
## Mapas cuja PackedScene fica em memória (carga pesada, volta frequente).
const KEEP_SCENES: Array[String] = ["overworld"]

var current_map_id: String = DEFAULT_MAP
## chest_id -> true
var opened_chests: Dictionary = {}
## mob_id -> quantas vezes o chefe foi derrotado
var bosses_defeated: Dictionary = {}
## Relógio de jogo (s): só anda com a árvore despausada. Vai no save.
var play_time: float = 0.0
## id persistente do ItemPickup ("<map_id>:<caminho>") -> play_time da coleta
var collected_pickups: Dictionary = {}

var _chests: Dictionary = {}
var _changing: bool = false
## Incrementado a cada troca pedida; o change_map com fade só aplica a dele
## se ninguém trocou o mapa no meio (ex: load do save durante o fade).
var _swap_serial: int = 0
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
## map_id -> PackedScene (KEEP_SCENES)
var _scene_cache: Dictionary = {}
## map_id -> true: carga em thread pedida no boot (KEEP_SCENES)
var _threaded: Dictionary = {}
## Liga/desliga o streaming de tiles (checagens medem o antes/depois).
var tile_streaming: bool = true
## Tempos da última troca de mapa (ms): load, instantiate, add, total.
var last_swap_ms: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_chests()
	_build_fade()
	EventBus.player_died.connect(_on_player_died)
	get_tree().node_added.connect(_on_node_added)

func _process(delta: float) -> void:
	if not get_tree().paused:
		play_time += delta

## Fecha a carga em thread pendente (sair no meio dela gera erro de parse).
func _exit_tree() -> void:
	for id in _threaded.keys():
		ResourceLoader.load_threaded_get(MAPS[id])
	_threaded.clear()

# ------------------------------------------------------------------ mapas

func is_changing() -> bool:
	return _changing

func has_map(map_id: String) -> bool:
	return MAPS.has(resolve_map_id(map_id))

## Id atual de um mapa (aplica MAP_ALIASES: "town" -> "overworld").
func resolve_map_id(map_id: String) -> String:
	return String(MAP_ALIASES.get(map_id, map_id))

## Mapa atual (nó `World` do Main) ou null.
func get_current_map() -> Node:
	var main := _get_main()
	return main.get_node_or_null("World") if main else null

## Troca de mapa com fade. Seguro de chamar de dentro de callbacks de física
## (body_entered): a troca real acontece depois do fade-out.
func change_map(map_id: String, spawn_point_name: String = DEFAULT_SPAWN) -> void:
	if _changing:
		return
	map_id = resolve_map_id(map_id)
	if not MAPS.has(map_id):
		push_error("WorldManager.change_map: mapa desconhecido '%s'." % map_id)
		return
	_changing = true
	_swap_serial += 1
	var serial := _swap_serial
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, FADE_TIME)
	await tw.finished
	# Fora do flush de física: liberar/adicionar corpos aqui é seguro.
	await get_tree().physics_frame
	# Um load (F9) durante o fade já trocou o mapa: não sobrescreve.
	if serial == _swap_serial:
		_swap_map(map_id, spawn_point_name)
	var tw2 := create_tween()
	tw2.tween_property(_fade_rect, "color:a", 0.0, FADE_TIME)
	await tw2.finished
	_changing = false

## Troca imediata, sem fade (usada pelo load do save e por testes).
## `force` recarrega mesmo se já estiver no mapa (load do save: mobs, chefe,
## corpos e itens de chão voltam ao estado salvo).
func load_map_now(map_id: String, spawn_point_name: String = DEFAULT_SPAWN, force: bool = false) -> void:
	map_id = resolve_map_id(map_id)
	if not MAPS.has(map_id):
		push_warning("WorldManager: mapa '%s' desconhecido — usando %s." % [map_id, DEFAULT_MAP])
		map_id = DEFAULT_MAP
	_swap_serial += 1
	_swap_map(map_id, spawn_point_name, force)

## Chamado pelo Main no boot: o mapa inicial (World do main.tscn) já está
## na árvore — só sincroniza id, câmera e avisa os ouvintes.
func attach_initial_map() -> void:
	var world := get_current_map()
	if world == null:
		return
	if world.get("map_id") != null:
		current_map_id = resolve_map_id(String(world.get("map_id")))
	var player := get_tree().get_first_node_in_group("player")
	if player:
		_apply_camera_limits(player, world)
	_ensure_streamers_in(world)
	_preload_kept_scenes()
	EventBus.map_changed.emit(current_map_id)

## Mapas de KEEP_SCENES ficam em memória; o que não estiver no cache de
## recursos carrega numa thread (a 1ª volta de dungeon não relê o .tscn).
func _preload_kept_scenes() -> void:
	for id in KEEP_SCENES:
		if _scene_cache.has(id) or _threaded.has(id):
			continue
		var path: String = MAPS[id]
		if ResourceLoader.has_cached(path):
			_scene_cache[id] = load(path)
		elif ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
			_threaded[id] = true

func _swap_map(map_id: String, spawn_point_name: String, force: bool = false) -> void:
	var main := _get_main()
	if main == null:
		push_error("WorldManager: Main não encontrado.")
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var old := main.get_node_or_null("World")
	var same_map: bool = old != null and old.get("map_id") == map_id and not force
	if not same_map:
		_clear_loose_nodes(main, old)
		var index: int = old.get_index() if old else 0
		if old:
			main.remove_child(old)
			old.queue_free()
		var t0 := Time.get_ticks_usec()
		var scene := _get_scene(map_id)
		var t1 := Time.get_ticks_usec()
		var world := scene.instantiate()
		var t2 := Time.get_ticks_usec()
		world.name = "World"
		main.add_child(world)
		main.move_child(world, index)
		_ensure_streamers_in(world)
		var t3 := Time.get_ticks_usec()
		last_swap_ms = {"load": (t1 - t0) / 1000.0, "instantiate": (t2 - t1) / 1000.0, "add": (t3 - t2) / 1000.0}
	current_map_id = map_id
	var world_now := main.get_node_or_null("World")
	if player:
		var sp: Node2D = world_now.get_spawn_point(spawn_point_name) if world_now and world_now.has_method("get_spawn_point") else null
		if sp == null and world_now and world_now.has_method("get_spawn_point"):
			sp = world_now.get_spawn_point(DEFAULT_SPAWN)
		if sp:
			player.global_position = sp.global_position
		if player is CharacterBody2D:
			(player as CharacterBody2D).velocity = Vector2.ZERO
		_apply_camera_limits(player, world_now)
		if world_now:
			for st in world_now.find_children("TileStreamer", "", true, false):
				st.focus_now(player.global_position)
	if not same_map and world_now:
		var title := String(world_now.get("display_name")) if world_now.get("display_name") != null else map_id
		EventBus.toast_requested.emit(title)
	EventBus.map_changed.emit(map_id)

func _get_scene(map_id: String) -> PackedScene:
	if _scene_cache.has(map_id):
		return _scene_cache[map_id]
	if _threaded.has(map_id):
		_threaded.erase(map_id)
		var got := ResourceLoader.load_threaded_get(MAPS[map_id]) as PackedScene
		if got:
			_scene_cache[map_id] = got
			return got
	var scene := load(MAPS[map_id]) as PackedScene
	if map_id in KEEP_SCENES:
		_scene_cache[map_id] = scene
	return scene

# ------------------------------------------------------------------ tiles por chunk

## Camada grande entrando na árvore: desliga (só dados) e agenda o
## TileStreamer do pai. Pedaços do próprio streamer não contam.
func _on_node_added(n: Node) -> void:
	if not tile_streaming or not (n is TileMapLayer) or n.is_in_group(TileStreamer.GROUP):
		return
	var layer := n as TileMapLayer
	if not layer.enabled or layer.tile_set == null:
		return
	var r := layer.get_used_rect()
	if maxi(r.size.x, r.size.y) <= STREAM_MIN_CELLS:
		return
	layer.enabled = false
	layer.set_meta("tile_streamed", true)
	# No meio do enter_tree o pai está ocupado: cria o streamer depois.
	_ensure_streamer.call_deferred(layer.get_parent())

## Cria (uma vez) os streamers das camadas desligadas dentro de `root_node`.
func _ensure_streamers_in(root_node: Node) -> void:
	var parents: Array[Node] = []
	for n in root_node.find_children("*", "TileMapLayer", true, false):
		if n.has_meta("tile_streamed") and not parents.has(n.get_parent()):
			parents.append(n.get_parent())
	for p in parents:
		_ensure_streamer(p)

func _ensure_streamer(parent: Node) -> Node:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var existing := parent.get_node_or_null("TileStreamer")
	if existing:
		return existing
	var layers: Array[TileMapLayer] = []
	for c in parent.get_children():
		if c is TileMapLayer and c.has_meta("tile_streamed"):
			layers.append(c)
	if layers.is_empty():
		return null
	var st := TileStreamer.new()
	st.name = "TileStreamer"
	st.setup(layers)
	parent.add_child(st)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player:
		st.focus_now(player.global_position)
	return st

## Remove projéteis/FX soltos no Main (o player adiciona os dele no
## current_scene) e qualquer coisa marcada como projétil/corpo. Só mexe em
## Node2D criados em runtime (owner != Main) — nós de `main.tscn` ficam.
func _clear_loose_nodes(main: Node, old_world: Node) -> void:
	for child in main.get_children():
		if child == old_world or child.is_in_group("player") or child.owner == main:
			continue
		if child is Node2D:
			child.queue_free()
	for group in ["projectile", "corpse", "vfx"]:
		for n in get_tree().get_nodes_in_group(group):
			n.queue_free()

## Limita a câmera do player à área pintada do mapa.
func _apply_camera_limits(player: Node, world: Node) -> void:
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam == null or world == null or not world.has_method("get_world_rect"):
		return
	var r: Rect2 = world.get_world_rect()
	if r.size == Vector2.ZERO:
		return
	cam.limit_left = int(r.position.x)
	cam.limit_top = int(r.position.y)
	cam.limit_right = int(r.end.x)
	cam.limit_bottom = int(r.end.y)
	cam.reset_smoothing()

func _on_player_died() -> void:
	# O player volta pro spawn dele (na cidade). Se morreu numa dungeon,
	# leva ele pra cidade de verdade. Deferred: o player.gd reposiciona
	# logo depois de emitir player_died.
	var world := get_current_map()
	if world and bool(world.get("is_dungeon")):
		change_map.call_deferred(DEFAULT_MAP, DEFAULT_SPAWN)

# ------------------------------------------------------------------ baús

func _load_chests() -> void:
	var f := FileAccess.open(CHESTS_PATH, FileAccess.READ)
	if f == null:
		push_error("WorldManager: não consegui abrir %s" % CHESTS_PATH)
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("WorldManager: %s não é um JSON object válido" % CHESTS_PATH)
		return
	_chests = parsed

func get_chest(chest_id: String) -> Dictionary:
	return _chests.get(chest_id, {})

## Antes da construção do Grid, para que os baús bloqueiem a própria célula.
func place_exploration_chests(world: Node2D) -> void:
	var scene := load("res://scenes/world/chest.tscn") as PackedScene
	for id in _chests:
		var cell: Array = _chests[id].get("cell", [])
		if cell.size() != 2:
			continue
		var chest := scene.instantiate() as Chest
		chest.name = id
		chest.chest_id = id
		chest.position = Grid.cell_to_world(Vector2i(int(cell[0]), int(cell[1])))
		world.add_child(chest)

## Itens do baú para a classe: `gold` + `items` + `by_class[class_id]`.
func get_chest_items(chest_id: String, class_id: String = "") -> Array:
	var def := get_chest(chest_id)
	var out: Array = []
	if int(def.get("gold", 0)) > 0:
		out.append({"item_id": "gold_coin", "count": int(def["gold"])})
	for e in def.get("items", []):
		out.append({"item_id": String(e.get("item_id", "")), "count": int(e.get("count", 1))})
	for e in def.get("by_class", {}).get(class_id, []):
		out.append({"item_id": String(e.get("item_id", "")), "count": int(e.get("count", 1))})
	var cell: Array = def.get("cell", [])
	if def.get("legendary", false) and cell.size() == 2:
		var region := WorldRegions.region_at("overworld", Vector2i(int(cell[0]), int(cell[1])))
		if not WorldRegions.is_safe(region) and WorldRegions.level_range(region).x >= LEGENDARY_CHEST_LEVEL:
			var pool := LegendaryRegistry.available(WorldRegions.loot_biome(region))
			if not pool.is_empty():
				out.append({"item_id": pool[abs(chest_id.hash()) % pool.size()], "count": 1})
	return out

func is_chest_opened(chest_id: String) -> bool:
	return bool(opened_chests.get(chest_id, false))

func mark_chest_opened(chest_id: String) -> void:
	opened_chests[chest_id] = true

# ------------------------------------------------------------------ pickups

func mark_pickup_collected(pickup_id: String) -> void:
	if not pickup_id.is_empty():
		collected_pickups[pickup_id] = play_time

## Segundos até o pickup voltar (0 = disponível).
func pickup_respawn_left(pickup_id: String) -> float:
	if pickup_id.is_empty() or not collected_pickups.has(pickup_id):
		return 0.0
	var left := PICKUP_RESPAWN - (play_time - float(collected_pickups[pickup_id]))
	if left <= 0.0:
		collected_pickups.erase(pickup_id)
		return 0.0
	return left

# ------------------------------------------------------------------ chefes

func register_boss_kill(mob_id: String) -> void:
	bosses_defeated[mob_id] = int(bosses_defeated.get(mob_id, 0)) + 1
	var mob_name := String(MobDB.get_mob(mob_id).get("name", mob_id))
	EventBus.toast_requested.emit("Chefe derrotado: %s!" % mob_name)
	EventBus.boss_defeated.emit(mob_id, current_map_id)

func boss_kills(mob_id: String) -> int:
	return int(bosses_defeated.get(mob_id, 0))

# ------------------------------------------------------------------ save

func serialize() -> Dictionary:
	return {
		"map_id": current_map_id,
		"opened_chests": opened_chests.duplicate(),
		"bosses_defeated": bosses_defeated.duplicate(),
		"play_time": play_time,
		"collected_pickups": collected_pickups.duplicate(),
	}

## Restaura o estado do mundo e carrega o mapa salvo (sem fade). Saves
## antigos sem `world` caem na cidade.
func deserialize(data: Dictionary) -> void:
	opened_chests = data.get("opened_chests", {}).duplicate()
	bosses_defeated = {}
	var bd: Dictionary = data.get("bosses_defeated", {})
	for k in bd.keys():
		bosses_defeated[String(k)] = int(bd[k])
	play_time = float(data.get("play_time", 0.0))
	collected_pickups = {}
	var cp: Dictionary = data.get("collected_pickups", {})
	for k in cp.keys():
		collected_pickups[String(k)] = float(cp[k])
	load_map_now(String(data.get("map_id", DEFAULT_MAP)), DEFAULT_SPAWN, true)

## Partida nova: zera o estado do mundo e volta pra cidade.
func clear_progress() -> void:
	play_time = 0.0
	opened_chests.clear()
	bosses_defeated.clear()
	collected_pickups.clear()

func reset() -> void:
	clear_progress()
	load_map_now(DEFAULT_MAP, DEFAULT_SPAWN)

# ------------------------------------------------------------------ util

func _get_main() -> Node:
	var scene := get_tree().current_scene
	if scene and scene.has_node("World"):
		return scene
	return null

func _build_fade() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_layer.add_child(_fade_rect)
