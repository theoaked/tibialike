extends SceneTree
## Gerador do OVERWORLD (v7 parte 2, Agente G). Determinístico (seed fixa
## em data/world_layout.json): rodar de novo com o mesmo layout gera
## exatamente o mesmo mapa.
##
## Gera / atualiza:
##   - scenes/world/overworld_tiles.tscn   (Ground + Objects, ~600 x 450)
##   - scenes/world/world_overworld.tscn   (mapa `overworld`: NPCs e nós da
##     cidade da v6, placas, zonas seguras, entradas de dungeon, spawners e,
##     desde a v7 parte 5, os NPCs das cidades/vilarejos novos e os
##     cocheiros/barqueiros da viagem rápida — `npcs` e `travel` do layout)
##   - data/regions.json                   (regiões do overworld; Cripta e
##     Caverna ficam como estão)
##   - assets/tiles/world_tileset.tres      (source 1 = biome_tiles.png, com
##     colisão lida de assets/tiles/biome_tiles.json; só se ainda não existir
##     ou com `--tileset`)
##   - assets/tiles/biome_tiles.png         (PLACEHOLDER de cores chapadas,
##     só se o arquivo não existir ou com `--placeholder`; o Agente B
##     substitui pela arte real no mesmo layout)
##
## Rodar (na raiz do projeto):
##   godot --headless --path . --script res://tools/build_overworld.gd
##   (1ª vez sem biome_tiles.png: o script cria o placeholder e pede
##    `godot --headless --path . --import`; depois rode de novo)
## Opções (depois de `--`): --tileset (regrava a source 1), --placeholder
## (regrava o PNG placeholder e sai), --preview=<pasta> (PNG do mapa inteiro
## 1 px por célula + recortes 1:1 de uma cidade e de um vilarejo).
##
## Entrada: data/world_layout.json (biomas, assentamentos, acampamentos,
## entradas de dungeon, estradas, rios, lagos, cratera, biome_mobs, npcs,
## travel). Os NPCs são colocados DEPOIS dos spawners e não mexem no
## terreno, nas regiões nem nos spawners (só acrescentam nós e placas).
## A cidade da Floresta é a cidade da v6: as células de
## scenes/world/town_tiles.tscn (tools/build_town_tiles.gd) são copiadas
## SEM deslocamento (centro em 0,0), menos a borda de 3 células, que vira
## floresta do overworld; 4 corredores (N, S, L, O) ligam o anel da cidade
## às estradas. Assim posições salvas no mapa antigo `town` valem iguais no
## `overworld` (migração do save = só trocar o map_id).
##
## ATENÇÃO: sobrescreve as cenas acima (pinturas à mão no editor se perdem).

const LAYOUT_PATH := "res://data/world_layout.json"
const BIOME_JSON := "res://assets/tiles/biome_tiles.json"
const BIOME_PNG := "res://assets/tiles/biome_tiles.png"
const WORLD_PNG := "res://assets/tiles/world_tiles.png"
const TILESET_PATH := "res://assets/tiles/world_tileset.tres"
const TOWN_TILES := "res://scenes/world/town_tiles.tscn"
const TOWN_BUILDER := "res://tools/build_town_tiles.gd"
const TILES_SCENE := "res://scenes/world/overworld_tiles.tscn"
const WORLD_SCENE := "res://scenes/world/world_overworld.tscn"
const REGIONS_PATH := "res://data/regions.json"
const TILE := 32
const BIOME_SOURCE := 1

## Bloco da cidade da v6 (células globais) e a borda dele que é regerada.
const TOWN_MIN := Vector2i(-50, -40)
const TOWN_MAX := Vector2i(49, 39)
## Poste com o nome da cidade da v6 (praça central).
const TOWN_SIGN_CELL := Vector2i(-4, -5)
const TOWN_BORDER := 3
## Corredores do anel da cidade até a borda do bloco: [min, max] inclusivos.
const TOWN_CORRIDORS := {
	"n": [Vector2i(10, -40), Vector2i(11, -15)],
	"s": [Vector2i(12, 14), Vector2i(13, 39)],
	"e": [Vector2i(23, 10), Vector2i(49, 11)],
	"w": [Vector2i(-50, -8), Vector2i(-24, -7)],
}
## Ponta de cada corredor do lado de fora do bloco (início das estradas).
const TOWN_PORTS := {
	"n": Vector2i(10, -41), "s": Vector2i(12, 40), "e": Vector2i(50, 10), "w": Vector2i(-51, -8),
}

## Tamanhos (meia largura/altura, sem contar o centro).
const CITY_HALF := Vector2i(18, 14)
const RUIN_HALF := Vector2i(17, 14)
const VILLAGE_HALF := Vector2i(11, 9)
const CAMP_R := 7
const DUNGEON_R := 3

enum T { LAND, SEA_DEEP, SEA_SHALLOW, BEACH, MOUNTAIN, WATER, BANK, CRATER, LAVA, PASS, CRATER_WALL }
const BIOMES := ["forest", "plains", "desert", "snow", "cataclysm"]
enum B { FOREST, PLAINS, DESERT, SNOW, CATACLYSM }

## Região de chunk (células) para as regiões por bioma/faixa.
const REGION_CHUNK := 10
## Chunk dos spawners espalhados e chance por faixa.
const SPAWN_CHUNK := 21
const SPAWN_CHANCE := {"road": 0.5, "wild": 0.75, "deep": 0.85, "pass": 1.0, "rim": 0.95, "core": 1.0}
const SPAWN_MIN_DIST := 6
## Distância mínima (células) entre spawner e cidade/vilarejo/entrada.
const SPAWN_KEEPOUT := 10

const OBJ_NAMES := ["desert_rock", "cactus_0", "cactus_1", "palm_tree", "desert_skull", "snow_rock",
	"ice_crystal", "pine_snow_0", "pine_snow_1", "crystal_glow", "meteor_rock", "tall_tree_0",
	"tall_tree_1", "tribal_tent", "tribal_totem", "campfire", "well", "market_stall", "signpost",
	"barrel", "fence_h", "fence_v"]

## Cores do placeholder (e base das cores da prévia). Nome -> cor.
const PH_COLORS := {
	"plains_grass_0": Color(0.36, 0.52, 0.25), "plains_grass_1": Color(0.33, 0.49, 0.23),
	"plains_grass_2": Color(0.39, 0.55, 0.28), "plains_flowers": Color(0.38, 0.53, 0.26),
	"road_cobble_0": Color(0.52, 0.50, 0.46), "road_cobble_1": Color(0.48, 0.46, 0.42),
	"road_dirt_0": Color(0.50, 0.40, 0.27), "road_dirt_1": Color(0.47, 0.37, 0.25),
	"sand_0": Color(0.80, 0.72, 0.52), "sand_1": Color(0.77, 0.69, 0.49), "beach_sand": Color(0.84, 0.77, 0.58),
	"sea_shallow": Color(0.30, 0.55, 0.70), "sea_deep_0": Color(0.10, 0.24, 0.45), "sea_deep_1": Color(0.11, 0.26, 0.48),
	"dock_wood_0": Color(0.45, 0.32, 0.20), "dock_wood_1": Color(0.42, 0.30, 0.18),
	"desert_sand_0": Color(0.85, 0.65, 0.40), "desert_sand_1": Color(0.82, 0.62, 0.37),
	"desert_sand_2": Color(0.88, 0.68, 0.43), "dune_ridge": Color(0.75, 0.55, 0.32),
	"desert_rock": Color(0.50, 0.38, 0.28), "cracked_earth": Color(0.62, 0.45, 0.30),
	"oasis_water": Color(0.18, 0.45, 0.50), "sandstone_floor": Color(0.78, 0.64, 0.45),
	"sandstone_wall_0": Color(0.62, 0.48, 0.32), "sandstone_wall_1": Color(0.58, 0.45, 0.30),
	"adobe_wall_0": Color(0.66, 0.46, 0.33), "adobe_wall_1": Color(0.62, 0.43, 0.31),
	"cactus_0": Color(0.25, 0.50, 0.25), "cactus_1": Color(0.22, 0.46, 0.22), "palm_tree": Color(0.20, 0.45, 0.18),
	"desert_skull": Color(0.92, 0.90, 0.82),
	"snow_0": Color(0.90, 0.92, 0.95), "snow_1": Color(0.86, 0.89, 0.93), "snow_2": Color(0.93, 0.94, 0.97),
	"ice_0": Color(0.70, 0.82, 0.90), "frozen_water": Color(0.45, 0.62, 0.78), "snow_path": Color(0.75, 0.74, 0.72),
	"snow_rock": Color(0.52, 0.55, 0.60), "ice_crystal": Color(0.60, 0.85, 0.95),
	"snow_stone_wall_0": Color(0.50, 0.52, 0.56), "snow_stone_wall_1": Color(0.46, 0.48, 0.52),
	"timber_wall_0": Color(0.40, 0.28, 0.18), "timber_wall_1": Color(0.37, 0.26, 0.16),
	"pine_snow_0": Color(0.14, 0.32, 0.22), "pine_snow_1": Color(0.12, 0.29, 0.20),
	"ruin_wall_0": Color(0.42, 0.42, 0.42), "ruin_wall_1": Color(0.38, 0.38, 0.38),
	"scorched_earth_0": Color(0.28, 0.20, 0.17), "scorched_earth_1": Color(0.25, 0.18, 0.15),
	"ash_0": Color(0.36, 0.34, 0.33), "obsidian_0": Color(0.15, 0.12, 0.16), "obsidian_wall": Color(0.08, 0.06, 0.10),
	"lava": Color(0.90, 0.35, 0.08), "crystal_glow": Color(0.65, 0.30, 0.85), "meteor_rock": Color(0.30, 0.22, 0.22),
	"forest_floor_0": Color(0.24, 0.33, 0.17), "forest_floor_1": Color(0.22, 0.30, 0.15),
	"tall_tree_0": Color(0.10, 0.25, 0.10), "tall_tree_1": Color(0.12, 0.28, 0.10),
	"tribal_tent": Color(0.55, 0.35, 0.22), "tribal_totem": Color(0.45, 0.25, 0.15), "campfire": Color(0.95, 0.55, 0.15),
	"mountain_wall": Color(0.30, 0.28, 0.27),
	"well": Color(0.45, 0.45, 0.50), "market_stall": Color(0.60, 0.30, 0.25), "signpost": Color(0.55, 0.40, 0.25),
	"barrel": Color(0.45, 0.30, 0.18), "fence_h": Color(0.48, 0.35, 0.22), "fence_v": Color(0.48, 0.35, 0.22),
	"house_roof_0": Color(0.50, 0.22, 0.18), "house_roof_1": Color(0.42, 0.20, 0.17),
}

## Nós da cidade da v6 (eram do world_town.tscn), mesmas posições: o mapa
## antigo `town` está colado em 0,0. ExtResources: 1_enemy, 2_npc,
## 3_spawner, 4_pickup, 6_safe, 7_exit.
const TOWN_NODES := """
[node name="SafeZone" type="Node2D" parent="."]
script = ExtResource("6_safe")
size = Vector2(1280, 704)

[node name="PlayerSpawn" type="Marker2D" parent="." groups=["spawn_point"]]
position = Vector2(-16, -16)

[node name="FromCrypt" type="Marker2D" parent="." groups=["spawn_point"]]
position = Vector2(-944, -720)

[node name="FromCave" type="Marker2D" parent="." groups=["spawn_point"]]
position = Vector2(1296, -976)

[node name="CryptEntrance" type="Area2D" parent="."]
position = Vector2(-944, -784)
script = ExtResource("7_exit")
target_map = "crypt"
target_spawn = "PlayerSpawn"
prompt = "E para descer à Cripta"

[node name="CaveEntrance" type="Area2D" parent="."]
position = Vector2(1296, -1040)
script = ExtResource("7_exit")
target_map = "cave"
target_spawn = "PlayerSpawn"
prompt = "E para entrar na Caverna"

[node name="Merchant" parent="." instance=ExtResource("2_npc")]
position = Vector2(-176, -48)
npc_id = "merchant"
npc_name = "Vendedor"
dialogue_id = "merchant_greet"
shop_id = "general_store"

[node name="Villager" parent="." instance=ExtResource("2_npc")]
position = Vector2(176, 48)
npc_id = "villager"
npc_name = "Aldeã"
dialogue_id = "villager_greet"

[node name="Blacksmith" parent="." instance=ExtResource("2_npc")]
position = Vector2(-336, 16)
npc_id = "blacksmith"
npc_name = "Ferreiro"
dialogue_id = "blacksmith_greet"
shop_id = "blacksmith_shop"

[node name="Healer" parent="." instance=ExtResource("2_npc")]
position = Vector2(80, -176)
npc_id = "healer"
npc_name = "Curandeira"
dialogue_id = "healer_greet"
shop_id = "healer_shop"

[node name="Guard" parent="." instance=ExtResource("2_npc")]
position = Vector2(-48, 176)
npc_id = "guard"
npc_name = "Guarda"
dialogue_id = "guard_greet"

[node name="MageTrainer" parent="." instance=ExtResource("2_npc")]
position = Vector2(304, 80)
npc_id = "mage_trainer"
npc_name = "Mestre Arcano"
dialogue_id = "mage_trainer_greet"
shop_id = "mage_shop"

[node name="HerbPickup1" parent="." instance=ExtResource("4_pickup")]
position = Vector2(-976, 848)
item_id = "healing_herb"
count = 1

[node name="HerbPickup2" parent="." instance=ExtResource("4_pickup")]
position = Vector2(144, 848)
item_id = "healing_herb"
count = 1

[node name="HerbPickup3" parent="." instance=ExtResource("4_pickup")]
position = Vector2(-1104, 144)
item_id = "healing_herb"
count = 1

[node name="HerbPickup4" parent="." instance=ExtResource("4_pickup")]
position = Vector2(-816, 848)
item_id = "healing_herb"
count = 1
"""

## Spawners da cidade da v6: [nome, posição px, mob_id].
const TOWN_SPAWNERS := [
	["RatSpawn1", Vector2(-48, 784), "rat"], ["RatSpawn2", Vector2(80, 784), "rat"],
	["RatSpawn3", Vector2(16, 880), "rat"], ["SlimeSpawn1", Vector2(-944, 752), "slime"],
	["SlimeSpawn2", Vector2(-816, 816), "slime"], ["BatSpawn1", Vector2(-880, 688), "bat"],
	["WolfSpawn1", Vector2(-48, -752), "wolf"], ["WolfSpawn2", Vector2(80, -752), "wolf"],
	["SpiderSpawn1", Vector2(16, -848), "spider"], ["SpiderSpawn2", Vector2(-1168, 48), "spider"],
	["SpiderSpawn3", Vector2(-1040, 144), "spider"], ["SpiderSpawn4", Vector2(848, 752), "spider"],
	["SkeletonSpawn1", Vector2(-1040, -752), "skeleton"], ["SkeletonSpawn2", Vector2(-848, -816), "skeleton"],
	["BatSpawn2", Vector2(-1008, -848), "bat"], ["GoblinSpawn1", Vector2(784, -816), "goblin"],
	["GoblinSpawn2", Vector2(880, -752), "goblin"], ["GoblinArcherSpawn", Vector2(912, -880), "goblin_archer"],
	["GoblinSpawn3", Vector2(976, 816), "goblin"], ["TrollSpawn", Vector2(1168, 16), "troll"],
	["OrcSpawn", Vector2(1072, -80), "orc"],
]

var W := 600
var H := 450
var ORIGIN := Vector2i(-110, -230)

var _layout: Dictionary
var _rng := RandomNumberGenerator.new()
var _n_warp := FastNoiseLite.new()
var _n_detail := FastNoiseLite.new()
var _n_cluster := FastNoiseLite.new()
var _n_lava := FastNoiseLite.new()

# Tabela de tiles: código (índice) -> nome / source / coords / colisão.
var _names: Array[String] = []
var _src: PackedInt32Array = PackedInt32Array()
var _atlas: Array[Vector2i] = []
var _colt: PackedByteArray = PackedByteArray()  # 0 livre, 1 full, 2 obj
var _code_of: Dictionary = {}
var _code_by_src: Dictionary = {}

# Grades (índice = v * W + u).
var _biome := PackedByteArray()
var _terr := PackedByteArray()
var _ground := PackedInt32Array()
var _obj := PackedInt32Array()
var _road := PackedByteArray()      # 1 estrada, 2 trilha
var _foot := PackedByteArray()      # 1 estrutura (bloqueia estrada), 2 estrutura passável
var _keepout := PackedByteArray()   # 1 = sem spawner genérico
var _road_dist := PackedInt32Array()
var _walk := PackedByteArray()
var _reach := PackedByteArray()

## Plano de estruturas: célula global -> [ground_code, obj_code] (-1 = não mexe).
var _plan: Dictionary = {}
var _settle: Dictionary = {}        # id -> settlement dict (+ "half")
var _signs: Array = []              # {id, name, cell, kind}
var _safe_zones: Array = []         # {id, rect: Rect2i}
var _exits: Array = []              # {id, name, cell, map_id}
var _spawners: Array = []           # {name, cell, mob_id, pool}
var _spawn_cells: Dictionary = {}
var _camp_spawn: Array = []         # [cell, pool]
var _ruin_spawn: Array = []
var _passes: Array = []             # {id, name, a: Vector2i, b: Vector2i, rect: Rect2i}
var _astar: AStarGrid2D
## v7 parte 5: NPCs novos {node, npc_id, name, dialogue, shop, cell, place,
## travel_net, travel_stop, arrive} e células já ocupadas por NPC.
var _npcs: Array = []
var _npc_cells: Dictionary = {}

var _done := false
var _t0 := 0

func _process(_delta: float) -> bool:
	# 1º frame (não no _init): autoloads registrados, scripts compilam.
	if not _done:
		_done = true
		quit(_run())
	return false

func _run() -> int:
	_t0 = Time.get_ticks_msec()
	var args := OS.get_cmdline_user_args()
	var force_ph := "--placeholder" in args
	if force_ph or not FileAccess.file_exists(BIOME_PNG):
		_make_placeholder()
		print("Placeholder gravado em %s. Rode `godot --headless --path . --import` e depois este script de novo." % BIOME_PNG)
		return 0
	if not ResourceLoader.exists(BIOME_PNG):
		push_error("%s existe mas não foi importado: rode `godot --headless --path . --import`." % BIOME_PNG)
		return 1
	_layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	if _layout == null or _layout.is_empty():
		push_error("Layout inválido: %s" % LAYOUT_PATH)
		return 1
	W = int(_layout["size"][0])
	H = int(_layout["size"][1])
	ORIGIN = Vector2i(int(_layout["origin"][0]), int(_layout["origin"][1]))
	var seed_v := int(_layout.get("seed", 20261222))
	_rng.seed = seed_v
	for i in 4:
		var n: FastNoiseLite = [_n_warp, _n_detail, _n_cluster, _n_lava][i]
		n.seed = seed_v + i * 101
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_warp.frequency = 0.012
	_n_warp.fractal_octaves = 3
	_n_detail.frequency = 0.08
	_n_cluster.frequency = 0.05
	_n_lava.frequency = 0.07

	var err := _ensure_tileset("--tileset" in args)
	if err != OK:
		return 1
	_ensure_blend_source()
	_build_tile_table()
	_alloc()
	_step("tabelas")
	_compute_terrain()
	_step("terreno")
	_plan_structures()
	_step("estruturas")
	_build_roads()
	_step("estradas")
	_compute_road_distance()
	_paint_base()
	_paint_roads()
	_apply_plan()
	_decorate()
	_compute_blend()  # v9 (Agente P): transição entre biomas
	_step("pintura")
	_compute_walk_and_reach()
	_place_spawners()
	_step("spawners (%d)" % _spawners.size())
	_place_npcs()
	_step("npcs (%d)" % _npcs.size())
	err = _write_regions()
	if err != OK:
		return 1
	err = _write_tiles_scene()
	if err != OK:
		return 1
	err = _write_world_scene()
	if err != OK:
		return 1
	_step("cenas")
	for a in args:
		if a.begins_with("--preview="):
			_write_previews(a.substr("--preview=".length()))
	_step("fim")
	return 0

func _step(what: String) -> void:
	print("[build_overworld] %s: %d ms" % [what, Time.get_ticks_msec() - _t0])

# ===================================================================== tiles

func _ensure_tileset(force: bool) -> int:
	var ts: TileSet = load(TILESET_PATH)
	if ts == null:
		push_error("TileSet não encontrado: %s (rode build_town_tiles.gd -- --tileset)" % TILESET_PATH)
		return FAILED
	if ts.has_source(BIOME_SOURCE) and not force:
		return OK
	if ts.has_source(BIOME_SOURCE):
		ts.remove_source(BIOME_SOURCE)
	var bj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BIOME_JSON))
	var src := TileSetAtlasSource.new()
	src.texture = load(BIOME_PNG)
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, BIOME_SOURCE)
	var h := TILE / 2.0
	var tiles: Dictionary = bj["tiles"]
	for tile_name: String in tiles:
		var e: Array = tiles[tile_name]
		var coords := Vector2i(int(e[0]), int(e[1]))
		src.create_tile(coords)
		var data := src.get_tile_data(coords, 0)
		data.set_custom_data("name", tile_name)
		var col := String(e[2])
		if col == "full":
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]))
		elif col == "obj":
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(-11, -8), Vector2(11, -8), Vector2(11, 14), Vector2(-11, 14)]))
	var err := ResourceSaver.save(ts, TILESET_PATH)
	if err != OK:
		push_error("Falha ao salvar TileSet: %d" % err)
		return err
	print("TileSet: source %d (biome_tiles) gravada com %d tiles." % [BIOME_SOURCE, tiles.size()])
	return OK

func _build_tile_table() -> void:
	var town_script: Script = load(TOWN_BUILDER)
	var town_tiles: Dictionary = town_script.get_script_constant_map()["TILES"]
	for tile_name: String in town_tiles:
		var col := String(town_tiles[tile_name][1])
		_add_tile(tile_name, 0, town_tiles[tile_name][0], col)
	var bj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BIOME_JSON))
	var tiles: Dictionary = bj["tiles"]
	for tile_name: String in tiles:
		var e: Array = tiles[tile_name]
		_add_tile(tile_name, BIOME_SOURCE, Vector2i(int(e[0]), int(e[1])), String(e[2]))

func _add_tile(tile_name: String, source: int, coords: Vector2i, col: String) -> void:
	var code := _names.size()
	_names.append(tile_name)
	_src.append(source)
	_atlas.append(coords)
	_colt.append(1 if col == "full" else (2 if col == "obj" else 0))
	_code_of[tile_name] = code
	_code_by_src["%d:%d:%d" % [source, coords.x, coords.y]] = code

func _c(tile_name: String) -> int:
	if not _code_of.has(tile_name):
		push_error("tile desconhecido: %s" % tile_name)
		return -1
	return int(_code_of[tile_name])

## Sorteio ponderado de nome de tile -> código.
func _pick(names: Array, weights: Array) -> int:
	var total := 0.0
	for w in weights:
		total += float(w)
	var r := _rng.randf() * total
	for i in names.size():
		r -= float(weights[i])
		if r <= 0.0:
			return _c(names[i])
	return _c(names[-1])

# ===================================================================== grades

func _alloc() -> void:
	var n := W * H
	_biome.resize(n)
	_terr.resize(n)
	_ground.resize(n)
	_ground.fill(-1)
	_obj.resize(n)
	_obj.fill(-1)
	_road.resize(n)
	_foot.resize(n)
	_keepout.resize(n)
	_road_dist.resize(n)
	_walk.resize(n)
	_reach.resize(n)

func _in(g: Vector2i) -> bool:
	var u := g.x - ORIGIN.x
	var v := g.y - ORIGIN.y
	return u >= 0 and v >= 0 and u < W and v < H

func _idx(g: Vector2i) -> int:
	return (g.y - ORIGIN.y) * W + (g.x - ORIGIN.x)

func _cell(i: int) -> Vector2i:
	return Vector2i(i % W, i / W) + ORIGIN

func _in_town(g: Vector2i) -> bool:
	return g.x >= TOWN_MIN.x and g.x <= TOWN_MAX.x and g.y >= TOWN_MIN.y and g.y <= TOWN_MAX.y

func _in_town_core(g: Vector2i) -> bool:
	return g.x >= TOWN_MIN.x + TOWN_BORDER and g.x <= TOWN_MAX.x - TOWN_BORDER \
		and g.y >= TOWN_MIN.y + TOWN_BORDER and g.y <= TOWN_MAX.y - TOWN_BORDER

func _v2(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

func _settlement_half(s: Dictionary) -> Vector2i:
	match String(s["type"]):
		"city", "port":
			return CITY_HALF
		"ruin":
			return RUIN_HALF
	return VILLAGE_HALF

# ===================================================================== terreno

func _compute_terrain() -> void:
	var crater: Dictionary = _layout["crater"]
	var cc := _v2(crater["center"])
	var cr := float(crater["radius"])
	var ring := float(crater["ring"])
	var pass_dirs: Array = []
	for p: Dictionary in crater["passes"]:
		pass_dirs.append(Vector2(float(p["dir"][0]), float(p["dir"][1])).normalized())
	var rivers: Array = _layout.get("rivers", [])
	var lakes: Array = _layout.get("lakes", [])
	for v in H:
		for u in W:
			var g := Vector2i(u, v) + ORIGIN
			var i := v * W + u
			var nw := _n_warp.get_noise_2d(u, v)
			var nw2 := _n_warp.get_noise_2d(u + 1000, v + 500)
			# --- bioma (bordas orgânicas)
			var b: int = B.PLAINS
			var dcr := Vector2(g - cc).length() + _n_detail.get_noise_2d(u, v) * 2.0
			if dcr < cr + ring:
				b = B.CATACLYSM
			elif v < 125 + nw * 26.0:
				b = B.SNOW
			elif v > 320 + nw2 * 24.0 and u < 430 + nw * 20.0:
				b = B.DESERT
			elif u < 205 + nw2 * 26.0:
				b = B.FOREST
			_biome[i] = b
			# --- terreno
			var t: int = T.LAND
			var east := 572.0 + _n_warp.get_noise_1d(v * 1.7) * 12.0
			var south := 427.0 + _n_warp.get_noise_1d(u * 1.7 + 3000.0) * 10.0
			var dsea := minf(east - u, south - v)
			if dsea < -3.0:
				t = T.SEA_DEEP
			elif dsea < 0.0:
				t = T.SEA_SHALLOW
			elif dsea < 4.0:
				t = T.BEACH
			if u < 2 + absf(nw) * 4.0 or v < 2 + absf(nw2) * 4.0:
				t = T.MOUNTAIN
			if b == B.CATACLYSM:
				if dcr < cr:
					t = T.CRATER
					var nl := _n_lava.get_noise_2d(u, v)
					if dcr > 9.0 and nl > 0.42:
						t = T.LAVA
					elif dcr > 9.0 and _n_lava.get_noise_2d(u + 777, v - 333) > 0.55:
						t = T.CRATER_WALL
				else:
					t = T.MOUNTAIN
				for d: Vector2 in pass_dirs:
					var rel := Vector2(g - cc)
					var along := rel.dot(d)
					var perp := absf(rel.x * d.y - rel.y * d.x)
					if along > cr - 10.0 and along < cr + ring + 4.0 and perp <= 2.5:
						t = T.PASS
			if t == T.LAND or t == T.BEACH:
				for river: Array in rivers:
					var dr := _dist_polyline(Vector2(g), river)
					var wdeep := 1.6 + _n_detail.get_noise_2d(u * 0.5, v * 0.5) * 0.8
					if dr < wdeep:
						t = T.WATER
					elif dr < wdeep + 1.5:
						t = T.BANK
				for lk: Dictionary in lakes:
					var lc := _v2(lk["cell"])
					var lr := float(lk["r"]) + _n_detail.get_noise_2d(u, v) * 1.5
					var dl := Vector2(g - lc).length()
					if dl < lr:
						t = T.WATER
					elif dl < lr + 1.5 and t != T.WATER:
						t = T.BANK
			_terr[i] = t
	# Assentamentos/acampamentos/entradas: chão firme e bioma declarado.
	for s: Dictionary in _layout["settlements"]:
		var half := _settlement_half(s)
		if bool(s.get("town_block", false)):
			continue
		_force_area(_v2(s["cell"]), half + Vector2i(3, 3), BIOMES.find(String(s["biome"])), T.LAND)
	for c: Dictionary in _layout["camps"]:
		_force_area(_v2(c["cell"]), Vector2i(CAMP_R + 2, CAMP_R + 2), BIOMES.find(String(c["biome"])), T.LAND)
	for d: Dictionary in _layout["dungeons"]:
		var bi := BIOMES.find(String(d["biome"]))
		_force_area(_v2(d["cell"]), Vector2i(DUNGEON_R + 2, DUNGEON_R + 2), bi, T.CRATER if bi == B.CATACLYSM else T.LAND)
	# Passagens da cratera: corredor e retângulo da região.
	for p: Dictionary in crater["passes"]:
		var d := Vector2(float(p["dir"][0]), float(p["dir"][1])).normalized()
		var a := cc + Vector2i((d * (cr - 6.0)).round())
		var bb := cc + Vector2i((d * (cr + ring + 3.0)).round())
		var r := Rect2i(Vector2i(mini(a.x, bb.x), mini(a.y, bb.y)), Vector2i.ZERO).expand(Vector2i(maxi(a.x, bb.x), maxi(a.y, bb.y))).grow(3)
		_passes.append({"id": String(p["id"]), "name": String(p["name"]), "a": a, "b": bb, "rect": r})

func _force_area(c: Vector2i, half: Vector2i, b: int, t: int) -> void:
	for y in range(c.y - half.y, c.y + half.y + 1):
		for x in range(c.x - half.x, c.x + half.x + 1):
			var g := Vector2i(x, y)
			if not _in(g):
				continue
			var i := _idx(g)
			_biome[i] = b
			_terr[i] = t

func _dist_polyline(p: Vector2, pts: Array) -> float:
	var best := INF
	for k in pts.size() - 1:
		var a := Vector2(float(pts[k][0]), float(pts[k][1]))
		var b := Vector2(float(pts[k + 1][0]), float(pts[k + 1][1]))
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best

# ===================================================================== estruturas

func _plan_set(g: Vector2i, ground: int, obj: int, passable: bool) -> void:
	if not _in(g):
		return
	_plan[g] = [ground, obj]
	_foot[_idx(g)] = 2 if passable else 1

func _plan_structures() -> void:
	for s: Dictionary in _layout["settlements"]:
		var sid := String(s["id"])
		var c := _v2(s["cell"])
		var half := _settlement_half(s)
		var entry := s.duplicate()
		entry["half"] = half
		_settle[sid] = entry
		if bool(s.get("town_block", false)):
			_plan_town_block()
			# Poste na praça (canto noroeste, longe da fonte e dos NPCs); a
			# placa fica logo acima dele, como nas outras cidades.
			_plan_obj(TOWN_SIGN_CELL, "signpost")
			_signs.append({"id": sid, "name": String(s["name"]), "cell": TOWN_SIGN_CELL, "kind": "city", "post": true})
			continue
		match String(s["type"]):
			"city", "port":
				_plan_city(c, half, String(s["biome"]), String(s["type"]) == "port", false)
			"ruin":
				_plan_city(c, half, String(s["biome"]), false, true)
			_:
				_plan_village(c, half, String(s["biome"]))
		var sign_cell := c + Vector2i(-2, -2)
		_signs.append({"id": sid, "name": String(s["name"]), "cell": sign_cell, "kind": String(s["type"]), "post": true})
		if String(s["type"]) != "ruin":
			_safe_zones.append({"id": sid, "rect": Rect2i(c - half, half * 2 + Vector2i.ONE)})
		_mark_keepout(Rect2i(c - half, half * 2 + Vector2i.ONE).grow(SPAWN_KEEPOUT))
	for cp: Dictionary in _layout["camps"]:
		_plan_camp(cp)
	for d: Dictionary in _layout["dungeons"]:
		_plan_dungeon(d)
	_mark_keepout(Rect2i(TOWN_MIN, TOWN_MAX - TOWN_MIN + Vector2i.ONE).grow(2))

func _mark_keepout(r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var g := Vector2i(x, y)
			if _in(g):
				_keepout[_idx(g)] = 1

## Copia a cidade da v6 (town_tiles.tscn) sem deslocamento, menos a borda.
func _plan_town_block() -> void:
	var town: Node = (load(TOWN_TILES) as PackedScene).instantiate()
	var ground: TileMapLayer = town.get_node("Ground")
	var objects: TileMapLayer = town.get_node("Objects")
	var corridor := {}
	for k: String in TOWN_CORRIDORS:
		var a: Vector2i = TOWN_CORRIDORS[k][0]
		var b: Vector2i = TOWN_CORRIDORS[k][1]
		for y in range(a.y, b.y + 1):
			for x in range(a.x, b.x + 1):
				corridor[Vector2i(x, y)] = true
	for y in range(TOWN_MIN.y, TOWN_MAX.y + 1):
		for x in range(TOWN_MIN.x, TOWN_MAX.x + 1):
			var g := Vector2i(x, y)
			if corridor.has(g):
				_plan_set(g, _pick(["dirt_0", "dirt_1"], [3, 1]), -1, true)
				continue
			if not _in_town_core(g):
				continue
			var gc := _code_from_layer(ground, g)
			var oc := _code_from_layer(objects, g)
			_plan_set(g, gc, oc, false)
	town.free()

func _code_from_layer(layer: TileMapLayer, g: Vector2i) -> int:
	var s := layer.get_cell_source_id(g)
	if s < 0:
		return -1
	var ac := layer.get_cell_atlas_coords(g)
	return int(_code_by_src.get("%d:%d:%d" % [s, ac.x, ac.y], -1))

func _style(biome: String, ruin: bool) -> Dictionary:
	if ruin:
		return {"wall": ["ruin_wall_0", "ruin_wall_1"], "house": ["ruin_wall_0", "ruin_wall_1"],
			"street": ["snow_path", "snow_1"], "floor": ["snow_0", "snow_path"], "fence": false}
	match biome:
		"desert":
			return {"wall": ["sandstone_wall_0", "sandstone_wall_1"], "house": ["adobe_wall_0", "adobe_wall_1"],
				"street": ["sandstone_floor", "sandstone_floor"], "floor": ["wood_0", "wood_1"], "path": ["road_dirt_0", "road_dirt_1"]}
		"snow":
			return {"wall": ["snow_stone_wall_0", "snow_stone_wall_1"], "house": ["timber_wall_0", "timber_wall_1"],
				"street": ["snow_path", "snow_path"], "floor": ["wood_0", "wood_1"], "path": ["snow_path", "snow_path"]}
		"forest":
			return {"wall": ["town_wall_0", "town_wall_1"], "house": ["house_wall_0", "house_wall_1"],
				"street": ["paving_0", "paving_1"], "floor": ["wood_0", "wood_1"], "path": ["dirt_0", "dirt_1"]}
	return {"wall": ["stone_wall_0", "stone_wall_1"], "house": ["house_wall_0", "house_wall_1"],
		"street": ["road_cobble_0", "road_cobble_1"], "floor": ["wood_0", "wood_1"], "path": ["road_dirt_0", "road_dirt_1"]}

## Cidade murada (ou ruína): muralha com 4 portões, ruas em cruz, praça,
## casas (abertas com porta ou fechadas com telhado), poço e barracas.
func _plan_city(c: Vector2i, half: Vector2i, biome: String, port: bool, ruin: bool) -> void:
	var st := _style(biome, ruin)
	for dy in range(-half.y, half.y + 1):
		for dx in range(-half.x, half.x + 1):
			var g := c + Vector2i(dx, dy)
			var edge := absi(dx) == half.x or absi(dy) == half.y
			var street := absi(dx) <= 1 or absi(dy) <= 1
			var plaza := absi(dx) <= 5 and absi(dy) <= 4
			if edge:
				var gate := (absi(dy) == half.y and absi(dx) <= 1) or (absi(dx) == half.x and absi(dy) <= 1)
				if gate:
					_plan_set(g, _pick(st["street"], [3, 1]), -1, true)
				elif ruin and _rng.randf() < 0.28:
					_plan_set(g, _pick(st["floor"], [3, 1]), _c("snow_rock") if _rng.randf() < 0.3 else -1, false)
				else:
					_plan_set(g, _pick(st["wall"], [3, 1]), -1, false)
			elif street or plaza:
				_plan_set(g, _pick(st["street"], [3, 1]), -1, true)
			else:
				_plan_set(g, _pick(st["floor"], [3, 1]) if ruin else -1, -1, false)
	# Casas por quadrante.
	for sy in [-1, 1]:
		for sx in [-1, 1]:
			for x0 in [3, 11]:
				for y0 in [3, 8]:
					if x0 + 5 > half.x - 2 or y0 + 3 > half.y - 2:
						continue
					if x0 <= 6 and y0 <= 5:
						continue  # praça
					var xs := [sx * x0, sx * (x0 + 5)]
					var ys := [sy * y0, sy * (y0 + 3)]
					var a := c + Vector2i(mini(xs[0], xs[1]), mini(ys[0], ys[1]))
					var b := c + Vector2i(maxi(xs[0], xs[1]), maxi(ys[0], ys[1]))
					var door := Vector2i((a.x + b.x) / 2, a.y if sy > 0 else b.y)
					_plan_house(a, b, door, st, ruin)
	# Praça: poço, barracas, barris.
	_plan_obj(c + Vector2i(4, -3), "well")
	_plan_obj(c + Vector2i(2, -2), "barrel")
	if not ruin:
		_plan_obj(c + Vector2i(-4, 3), "market_stall")
		_plan_obj(c + Vector2i(4, 3), "market_stall")
		_plan_obj(c + Vector2i(-4, -3), "barrel")
	_plan_obj(c + Vector2i(-2, -2), "signpost")
	if port:
		_plan_dock(c, half)

func _plan_obj(g: Vector2i, tile_name: String) -> void:
	var cur: Array = _plan.get(g, [-1, -1])
	_plan_set(g, int(cur[0]), _c(tile_name), _colt[_c(tile_name)] == 0)

func _plan_house(a: Vector2i, b: Vector2i, door: Vector2i, st: Dictionary, ruin: bool) -> void:
	# O sorteio que antes fechava casas agora varia a mobília, mantendo
	# a sequência aleatória do terreno e dos encontros do resto do mundo.
	var crate_left := ruin or _rng.randf() < 0.5
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var g := Vector2i(x, y)
			var edge := x == a.x or x == b.x or y == a.y or y == b.y
			if ruin:
				if edge and g != door and _rng.randf() > 0.35:
					_plan_set(g, _pick(st["house"], [2, 1]), -1, false)
				else:
					_plan_set(g, _pick(st["floor"], [3, 1]), _c("snow_rock") if _rng.randf() < 0.06 else -1, false)
				continue
			if edge and g != door:
				_plan_set(g, _pick(st["house"], [2, 1]), -1, false)
			else:
				_plan_set(g, _pick(st["floor"], [1, 1]), -1, false)
	if ruin:
		return
	_plan_obj(door, "door_open")
	var inside_y := a.y + 1 if door.y >= b.y - 1 else b.y - 1
	_plan_obj(Vector2i(a.x + 1, inside_y), "crate" if crate_left else "barrel")
	_plan_obj(Vector2i(b.x - 1, inside_y), "barrel" if crate_left else "crate")

## Planta em L do lote sudoeste. Mantém a porta lateral na mesma célula
## da casa-base e deixa um corredor ao sul, junto à cerca.
func _extend_village_house(a: Vector2i, st: Dictionary) -> void:
	var wall := _c(st["house"][0])
	var boards := _c(st["floor"][0])
	for x in 5:
		_plan_set(a + Vector2i(x, -1), wall, -1, false)
		if x > 0 and x < 4:
			_plan_set(a + Vector2i(x, 0), boards, -1, false)
	# Desloca os móveis para o fundo e recua o canto sudoeste.
	for x in [1, 3]:
		var obj: int = _plan[a + Vector2i(x, 2)][1]
		_plan_set(a + Vector2i(x, 0), boards, obj, false)
	for x in 5:
		_plan_set(a + Vector2i(x, 2), boards if x == 3 else wall, -1, false)
		_plan_set(a + Vector2i(x, 3), -1 if x < 2 else (boards if x == 3 else wall), -1, false)
		if x >= 2:
			_plan_set(a + Vector2i(x, 4), wall, -1, false)

## Cais do porto: do portão leste até 8 células dentro do mar fundo, com um T.
func _plan_dock(c: Vector2i, half: Vector2i) -> void:
	var x := c.x + half.x + 1
	var deep := 0
	var last := x
	while _in(Vector2i(x, c.y)) and deep < 8:
		var t := int(_terr[_idx(Vector2i(x, c.y))])
		if t == T.SEA_DEEP:
			deep += 1
		for dy in range(-1, 2):
			_plan_set(Vector2i(x, c.y + dy), _pick(["dock_wood_0", "dock_wood_1"], [2, 1]), -1, true)
		last = x
		x += 1
	for xx in range(last - 2, last + 1):
		for dy in range(-4, 5):
			_plan_set(Vector2i(xx, c.y + dy), _pick(["dock_wood_0", "dock_wood_1"], [2, 1]), -1, true)
	_plan_obj(Vector2i(last, c.y - 4), "barrel")
	_plan_obj(Vector2i(last, c.y + 4), "barrel")

## Vilarejo: cerca com 4 aberturas, caminhos em cruz, 4 casas, poço e placa.
func _plan_village(c: Vector2i, half: Vector2i, biome: String) -> void:
	var st := _style(biome, false)
	for dy in range(-half.y, half.y + 1):
		for dx in range(-half.x, half.x + 1):
			var g := c + Vector2i(dx, dy)
			var path := absi(dx) <= 1 or absi(dy) <= 1
			var hedge := absi(dy) == half.y
			var vedge := absi(dx) == half.x
			if path:
				_plan_set(g, _pick(st["path"], [3, 1]), -1, true)
			elif hedge:
				_plan_set(g, -1, _c("fence_h"), false)
			elif vedge:
				_plan_set(g, -1, _c("fence_v"), false)
			else:
				_plan_set(g, -1, -1, absi(dx) <= 2 and absi(dy) <= 2)
	for sy in [-1, 1]:
		for sx in [-1, 1]:
			var xs := [sx * 3, sx * 7]
			var ys := [sy * 3, sy * 6]
			var a := c + Vector2i(mini(xs[0], xs[1]), mini(ys[0], ys[1]))
			var b := c + Vector2i(maxi(xs[0], xs[1]), maxi(ys[0], ys[1]))
			# Vão lateral junto à praça, afastado dos guardas e moradores.
			var door := Vector2i(a.x if sx > 0 else b.x, a.y + 1 if sy > 0 else b.y - 1)
			_plan_house(a, b, door, st, false)
			if sx < 0 and sy > 0:
				_extend_village_house(a, st)
	_plan_obj(c + Vector2i(2, -2), "well")
	_plan_obj(c + Vector2i(-2, -2), "signpost")
	_plan_obj(c + Vector2i(2, 2), "barrel")

## Acampamento tribal: clareira redonda, tendas em anel, totem e fogueiras.
func _plan_camp(cp: Dictionary) -> void:
	var c := _v2(cp["cell"])
	var biome := String(cp["biome"])
	var floor_names: Array = ["dirt_0", "dirt_1"] if biome == "forest" else ["cracked_earth", "desert_sand_1"]
	for dy in range(-CAMP_R, CAMP_R + 1):
		for dx in range(-CAMP_R, CAMP_R + 1):
			if Vector2(dx, dy).length() <= CAMP_R + 0.3:
				_plan_set(c + Vector2i(dx, dy), _pick(floor_names, [3, 1]), -1, true)
	for k in 6:
		var ang := TAU * k / 6.0 + 0.26
		_plan_obj(c + Vector2i((Vector2(cos(ang), sin(ang)) * 5.2).round()), "tribal_tent")
	_plan_obj(c, "tribal_totem")
	_plan_obj(c + Vector2i(-2, 1), "campfire")
	_plan_obj(c + Vector2i(2, -1), "campfire")
	for k in 5:
		var ang := TAU * k / 5.0
		var g := c + Vector2i((Vector2(cos(ang), sin(ang)) * 3.4).round())
		_camp_spawn.append([g, String(cp.get("mob_pool", biome + "_tribe"))])
	_signs.append({"id": String(cp["id"]), "name": String(cp["name"]), "cell": c + Vector2i(0, -CAMP_R - 1), "kind": "camp", "post": false})

## Entrada reservada de dungeon (parte 4): clareira, pedras e MapExit fechado.
func _plan_dungeon(d: Dictionary) -> void:
	var c := _v2(d["cell"])
	var biome := String(d["biome"])
	var fl: Array = {"forest": ["limestone", "dirt_1"], "plains": ["limestone", "road_dirt_0"],
		"desert": ["sandstone_floor", "cracked_earth"], "snow": ["ice_0", "snow_path"],
		"cataclysm": ["obsidian_0", "ash_0"]}[biome]
	var rock: String = {"forest": "stump", "plains": "stump", "desert": "desert_rock",
		"snow": "snow_rock", "cataclysm": "meteor_rock"}[biome]
	for dy in range(-DUNGEON_R, DUNGEON_R + 1):
		for dx in range(-DUNGEON_R, DUNGEON_R + 1):
			if Vector2(dx, dy).length() <= DUNGEON_R + 0.3:
				_plan_set(c + Vector2i(dx, dy), _pick(fl, [3, 1]), -1, true)
	for off: Vector2i in [Vector2i(-3, -3), Vector2i(3, -3), Vector2i(-3, 3), Vector2i(3, 3)]:
		_plan_set(c + off, _pick(fl, [3, 1]), _c(rock), false)
	_exits.append({"id": String(d["id"]), "name": String(d["name"]), "cell": c, "map_id": String(d["map_id"])})
	# v7 parte 4: dungeon com cena gerada (tools/build_dungeons_v7.gd) = aberta.
	var open := FileAccess.file_exists("res://scenes/world/world_%s.tscn" % String(d["map_id"]))
	var sign_name := String(d["name"]) if open else "%s (em breve)" % String(d["name"])
	_signs.append({"id": "dg_" + String(d["id"]), "name": sign_name, "cell": c + Vector2i(0, -2), "kind": "dungeon", "post": false})
	_mark_keepout(Rect2i(c - Vector2i(5, 5), Vector2i(11, 11)))

# ===================================================================== estradas

func _road_solid(i: int, trail: bool) -> bool:
	var t := int(_terr[i])
	if t == T.SEA_DEEP or t == T.SEA_SHALLOW or t == T.MOUNTAIN or t == T.CRATER_WALL:
		return true
	if not trail and (t == T.CRATER or t == T.LAVA or t == T.PASS):
		return true
	return _foot[i] == 1

func _road_weight(i: int, trail: bool) -> float:
	var t := int(_terr[i])
	if _road[i] == 1:
		return 0.3
	if _road[i] == 2:
		return 0.6
	var w := 1.0 + 1.4 * (_n_cluster.get_noise_2d(i % W, i / W) + 1.0) * 0.5
	match t:
		T.WATER:
			w += 7.0
		T.BANK:
			w += 2.0
		T.LAVA:
			w += 25.0
	if trail and _foot[i] == 2:
		w = 0.8
	return w

func _setup_astar(trail: bool) -> void:
	if _astar == null:
		_astar = AStarGrid2D.new()
		_astar.region = Rect2i(0, 0, W, H)
		_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
		_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
		_astar.update()
	for i in W * H:
		var p := Vector2i(i % W, i / W)
		var solid := _road_solid(i, trail)
		_astar.set_point_solid(p, solid)
		if not solid:
			_astar.set_point_weight_scale(p, _road_weight(i, trail))

func _path(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not _in(a) or not _in(b):
		return out
	for p in _astar.get_id_path(a - ORIGIN, b - ORIGIN):
		out.append(Vector2i(p) + ORIGIN)
	return out

func _endpoint(sid: String, other: Vector2i) -> Vector2i:
	var s: Dictionary = _settle[sid]
	if bool(s.get("town_block", false)):
		var best := Vector2i.ZERO
		var bd := INF
		for k: String in TOWN_PORTS:
			var p: Vector2i = TOWN_PORTS[k]
			var d := Vector2(p - other).length()
			if d < bd:
				bd = d
				best = p
		return best
	return _v2(s["cell"])

func _build_roads() -> void:
	_setup_astar(false)
	# Portas da cidade da v6 também são estrada.
	for k: String in TOWN_PORTS:
		_road[_idx(TOWN_PORTS[k])] = 1
	var failed := 0
	for pair: Array in _layout["roads"]:
		var sa: Dictionary = _settle[String(pair[0])]
		var sb: Dictionary = _settle[String(pair[1])]
		var ca := _v2(sa["cell"])
		var cb := _v2(sb["cell"])
		var a := _endpoint(String(pair[0]), cb)
		var b := _endpoint(String(pair[1]), ca)
		var main := String(sa["type"]) in ["city", "port"] and String(sb["type"]) in ["city", "port"]
		var path := _path(a, b)
		if path.is_empty():
			push_warning("estrada %s -> %s sem caminho" % [pair[0], pair[1]])
			failed += 1
			continue
		for g in path:
			for off: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var gg := g + off
				if not _in(gg):
					continue
				var i := _idx(gg)
				if _foot[i] != 0 or _road_solid(i, false):
					continue
				_road[i] = 1
				_astar.set_point_weight_scale(gg - ORIGIN, 0.3)
			_main_road[g] = main
	if failed > 0:
		push_warning("%d estrada(s) sem caminho" % failed)
	# Trilhas (1 célula): acampamentos, entradas, passagens da cratera.
	_setup_astar(true)
	var road_cells: Array[Vector2i] = []
	for i in W * H:
		if _road[i] == 1:
			road_cells.append(_cell(i))
	var targets: Array = []
	for cp: Dictionary in _layout["camps"]:
		targets.append(_v2(cp["cell"]) + Vector2i(0, 1))
	for d: Dictionary in _layout["dungeons"]:
		if String(d["biome"]) != "cataclysm":
			targets.append(_v2(d["cell"]))
	for p: Dictionary in _passes:
		targets.append(p["b"])
	for tgt: Vector2i in targets:
		_trail(tgt, _nearest(road_cells, tgt))
	# Dentro da cratera: da ponta interna de cada passagem às entradas.
	for d: Dictionary in _layout["dungeons"]:
		if String(d["biome"]) != "cataclysm":
			continue
		for p: Dictionary in _passes:
			_trail(_v2(d["cell"]), p["a"])
	for p: Dictionary in _passes:
		_trail(p["a"], p["b"])

var _main_road: Dictionary = {}

func _nearest(cells: Array[Vector2i], to: Vector2i) -> Vector2i:
	var best := to
	var bd := INF
	for g in cells:
		var d := Vector2(g - to).length_squared()
		if d < bd:
			bd = d
			best = g
	return best

func _trail(a: Vector2i, b: Vector2i) -> void:
	var path := _path(a, b)
	if path.is_empty():
		push_warning("trilha %s -> %s sem caminho" % [a, b])
		return
	for g in path:
		var i := _idx(g)
		if _foot[i] != 0 or _road[i] == 1:
			continue
		_road[i] = 2
		_astar.set_point_weight_scale(g - ORIGIN, 0.6)

## Distância (4-vizinhos, células) até a estrada mais próxima ou até um
## assentamento — define as faixas road/wild/deep das regiões.
func _compute_road_distance() -> void:
	_road_dist.fill(1 << 30)
	var queue := PackedInt32Array()
	for i in W * H:
		if _road[i] == 1:
			_road_dist[i] = 0
			queue.append(i)
	for sid: String in _settle:
		var s: Dictionary = _settle[sid]
		var c := _v2(s["cell"])
		var half: Vector2i = s["half"]
		if bool(s.get("town_block", false)):
			half = Vector2i(20, 11)
		for y in range(c.y - half.y, c.y + half.y + 1):
			for x in range(c.x - half.x, c.x + half.x + 1):
				var g := Vector2i(x, y)
				if _in(g) and _road_dist[_idx(g)] != 0:
					_road_dist[_idx(g)] = 0
					queue.append(_idx(g))
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var u := i % W
		var v := i / W
		var d := _road_dist[i] + 1
		if u > 0 and _road_dist[i - 1] > d:
			_road_dist[i - 1] = d
			queue.append(i - 1)
		if u < W - 1 and _road_dist[i + 1] > d:
			_road_dist[i + 1] = d
			queue.append(i + 1)
		if v > 0 and _road_dist[i - W] > d:
			_road_dist[i - W] = d
			queue.append(i - W)
		if v < H - 1 and _road_dist[i + W] > d:
			_road_dist[i + W] = d
			queue.append(i + W)

func _band_of_dist(d: int) -> String:
	var bd: Dictionary = _layout.get("band_distance", {"road": 14, "wild": 34})
	if d <= int(bd["road"]):
		return "road"
	if d <= int(bd["wild"]):
		return "wild"
	return "deep"

# ===================================================================== pintura

func _paint_base() -> void:
	var crater: Dictionary = _layout["crater"]
	var cc := _v2(crater["center"])
	var core := float(crater.get("core_radius", 24))
	for i in W * H:
		var u := i % W
		var v := i / W
		var b := int(_biome[i])
		var t := int(_terr[i])
		var code := -1
		match t:
			T.SEA_DEEP:
				code = _pick(["sea_deep_0", "sea_deep_1"], [3, 1])
			T.SEA_SHALLOW:
				code = _c("sea_shallow")
			T.BEACH:
				code = _pick(["beach_sand", "sand_0", "sand_1"], [5, 2, 1])
			T.MOUNTAIN:
				code = _c("mountain_wall")
			T.WATER:
				match b:
					B.SNOW:
						code = _c("frozen_water")
					B.DESERT:
						code = _c("oasis_water")
					_:
						code = _pick(["deep_water", "deep_water_1"], [3, 1])
			T.BANK:
				match b:
					B.SNOW:
						code = _c("ice_0")
					B.DESERT:
						code = _pick(["sand_0", "sand_1"], [1, 1])
					_:
						code = _c("shallow_water")
			T.LAVA:
				code = _c("lava")
			T.CRATER_WALL:
				code = _c("obsidian_wall")
			T.PASS:
				code = _pick(["ash_0", "scorched_earth_1"], [2, 1])
			T.CRATER:
				var dc := Vector2(_cell(i) - cc).length()
				if dc < core:
					code = _pick(["obsidian_0", "scorched_earth_1", "ash_0"], [3, 2, 1])
				elif _n_detail.get_noise_2d(u, v) > 0.25:
					code = _c("ash_0")
				else:
					code = _pick(["scorched_earth_0", "scorched_earth_1"], [3, 2])
			_:
				code = _land_ground(b, u, v, _road_dist[i])
		_ground[i] = code

# ===================================================================== transições (v9)

## v9 (Agente P) — transição entre biomas sem escadinha dura. Cada célula é
## 100% de um bioma, então a fronteira virava degraus retos entre dois
## chãos. Agora, por cima do chão, duas camadas SEM colisão
## (`BlendEdges`, `BlendCorners`) recebem tiles de mistura gerados por
## código (tools/build_biome_blend.py -> assets/tiles/biome_blend.png,
## source 2 do TileSet): na célula do bioma "mais fraco", a textura do
## vizinho "mais forte" invade com borda ondulada e pontilhada
## (neve > gelo > deserto > terra rachada > mata fechada > floresta >
## planície — `order` no biome_blend.json; vale também para as manchas
## dentro do bioma).
## Chão, objetos, `_walk`, regiões e spawners NÃO mudam (só camadas novas).
## Sem o atlas (biome_blend.png) o passo é pulado.
const BLEND_JSON := "res://assets/tiles/biome_blend.json"
const BLEND_PNG := "res://assets/tiles/biome_blend.png"
const BLEND_SOURCE := 2
## Famílias de chão que misturam (nome do tile -> família).
const BLEND_FAMILY_TILES := {
	"snow": ["snow_0", "snow_1", "snow_2"],
	"ice": ["ice_0"],
	"desert": ["desert_sand_0", "desert_sand_1", "desert_sand_2"],
	"cracked": ["cracked_earth"],
	"forest_floor": ["forest_floor_0", "forest_floor_1"],
	"forest": ["grass_0", "grass_1", "grass_2", "grass_flowers_red", "grass_flowers_yellow", "grass_flowers_blue"],
	"plains": ["plains_grass_0", "plains_grass_1", "plains_grass_2", "plains_flowers"],
}
var _blend_e := PackedInt32Array()      # por célula: índice em _blend_coords ou -1
var _blend_k := PackedInt32Array()
var _blend_coords: Array[Vector2i] = []
var _blend_index: Dictionary = {}       # "blend_<fam>_<e|k><m>" -> índice
var _blend_order: Array = []

func _ensure_blend_source() -> void:
	if not ResourceLoader.exists(BLEND_PNG) or not FileAccess.file_exists(BLEND_JSON):
		push_warning("Sem %s: rode tools/build_biome_blend.py e --import (transições puladas)." % BLEND_PNG)
		return
	var bj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BLEND_JSON))
	_blend_order = bj.get("order", ["snow", "desert", "forest", "plains"])
	var tiles: Dictionary = bj["tiles"]
	for tile_name: String in tiles:
		var e: Array = tiles[tile_name]
		_blend_index[tile_name] = _blend_coords.size()
		_blend_coords.append(Vector2i(int(e[0]), int(e[1])))
	var ts: TileSet = load(TILESET_PATH)
	if ts.has_source(BLEND_SOURCE):
		var old := ts.get_source(BLEND_SOURCE) as TileSetAtlasSource
		if old and old.texture and old.texture.resource_path == BLEND_PNG and old.get_tiles_count() == tiles.size():
			return
		ts.remove_source(BLEND_SOURCE)
	var src := TileSetAtlasSource.new()
	src.texture = load(BLEND_PNG)
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, BLEND_SOURCE)
	for tile_name: String in tiles:
		var coords: Vector2i = _blend_coords[_blend_index[tile_name]]
		src.create_tile(coords)
		src.get_tile_data(coords, 0).set_custom_data("name", tile_name)
	var err := ResourceSaver.save(ts, TILESET_PATH)
	if err != OK:
		push_error("Falha ao salvar TileSet (source %d): %d" % [BLEND_SOURCE, err])
	else:
		print("TileSet: source %d (biome_blend) gravada com %d tiles." % [BLEND_SOURCE, tiles.size()])

func _compute_blend() -> void:
	if _blend_coords.is_empty():
		return
	var n_fam := _blend_order.size()
	# Prioridade por código de tile (0 = não mistura); fam_of[p] = família.
	var prio := PackedByteArray()
	prio.resize(_names.size())
	prio.fill(0)
	var fam_of: Array[String] = []
	fam_of.resize(n_fam + 1)
	for k in n_fam:
		var fam := String(_blend_order[k])
		var p := n_fam - k
		fam_of[p] = fam
		for tn: String in BLEND_FAMILY_TILES.get(fam, []):
			if _code_of.has(tn):
				prio[_code_of[tn]] = p
	_blend_e.resize(W * H)
	_blend_e.fill(-1)
	_blend_k.resize(W * H)
	_blend_k.fill(-1)
	var card: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	# Canto c fica entre os lados c e c+1: NE = N+L, SE = L+S, SO = S+O, NO = O+N.
	var diag: Array[Vector2i] = [Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var n_e := 0
	var n_k := 0
	for i in W * H:
		var gc := _ground[i]
		if gc < 0 or prio[gc] == 0 or _foot[i] != 0:
			continue  # estruturas (cidades, vilas, acampamentos) ficam retas
		if _in_town(_cell(i)):
			continue
		var p := int(prio[gc])
		var u := i % W
		var v := i / W
		var np: Array[int] = [0, 0, 0, 0]
		var best := 0
		for s in 4:
			var uu := u + card[s].x
			var vv := v + card[s].y
			if uu < 0 or vv < 0 or uu >= W or vv >= H:
				continue
			var j2 := vv * W + uu
			var c2 := _ground[j2]
			np[s] = int(prio[c2]) if c2 >= 0 and _foot[j2] == 0 else 0
			if np[s] > p and np[s] > best:
				best = np[s]
		if best > 0:
			var m := 0
			for s in 4:
				if np[s] == best:
					m |= 1 << s
			_blend_e[i] = _blend_index["blend_%s_e%d" % [fam_of[best], m]]
			n_e += 1
		# Cantos: vizinho mais forte só na diagonal (os dois lados do canto
		# não são dessa família — senão a borda já cobre).
		var kbest := 0
		var dp: Array[int] = [0, 0, 0, 0]
		for c in 4:
			var uu := u + diag[c].x
			var vv := v + diag[c].y
			if uu < 0 or vv < 0 or uu >= W or vv >= H:
				continue
			var j3 := vv * W + uu
			var c3 := _ground[j3]
			var q := int(prio[c3]) if c3 >= 0 and _foot[j3] == 0 else 0
			if q > p and np[c] < q and np[(c + 1) % 4] < q:
				dp[c] = q
				kbest = maxi(kbest, q)
		if kbest > 0 and kbest >= best:
			var km := 0
			for c in 4:
				if dp[c] == kbest:
					km |= 1 << c
			_blend_k[i] = _blend_index["blend_%s_k%d" % [fam_of[kbest], km]]
			n_k += 1
	print("[build_overworld] transição de biomas: %d bordas, %d cantos" % [n_e, n_k])

func _land_ground(b: int, u: int, v: int, dist: int) -> int:
	var nd := _n_detail.get_noise_2d(u, v)
	var ncl := _n_cluster.get_noise_2d(u, v)
	match b:
		B.FOREST:
			if _band_of_dist(dist) == "deep" or ncl > 0.3:
				return _pick(["forest_floor_0", "forest_floor_1"], [3, 2])
			return _pick(["grass_0", "grass_1", "grass_2", "grass_flowers_red", "grass_flowers_yellow", "grass_flowers_blue"],
				[50, 25, 15, 1, 1, 1])
		B.DESERT:
			if absf(_n_cluster.get_noise_2d(u * 0.6, v * 1.8)) < 0.035:
				return _c("dune_ridge")
			if nd > 0.45:
				return _c("cracked_earth")
			return _pick(["desert_sand_0", "desert_sand_1", "desert_sand_2"], [5, 3, 2])
		B.SNOW:
			if nd > 0.5:
				return _c("ice_0")
			return _pick(["snow_0", "snow_1", "snow_2"], [5, 3, 2])
		B.CATACLYSM:
			return _pick(["scorched_earth_0", "ash_0"], [3, 1])
	return _pick(["plains_grass_0", "plains_grass_1", "plains_grass_2", "plains_flowers"], [50, 30, 20, 4])

func _road_tile(b: int, main: bool, trail: bool, t: int) -> int:
	if t == T.WATER or t == T.BANK:
		return _pick(["dock_wood_0", "dock_wood_1"], [2, 1])
	if t == T.LAVA:
		return _c("obsidian_0")
	match b:
		B.FOREST:
			return _pick(["dirt_0", "dirt_1"], [3, 1])
		B.DESERT:
			if main and not trail:
				return _c("sandstone_floor")
			return _pick(["road_dirt_0", "road_dirt_1"], [3, 1])
		B.SNOW:
			return _c("snow_path")
		B.CATACLYSM:
			return _pick(["ash_0", "obsidian_0"], [3, 1])
	if main and not trail:
		return _pick(["road_cobble_0", "road_cobble_1"], [3, 1])
	return _pick(["road_dirt_0", "road_dirt_1"], [3, 1])

func _paint_roads() -> void:
	# Estrada principal (cidade-cidade): o flag vale para a célula do
	# caminho e o alargamento 2x2 herda do vizinho.
	var main_cells := {}
	for g: Vector2i in _main_road:
		if _main_road[g]:
			for off: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				main_cells[g + off] = true
	for i in W * H:
		if _road[i] == 0:
			continue
		var g := _cell(i)
		var t := int(_terr[i])
		_ground[i] = _road_tile(int(_biome[i]), main_cells.has(g), _road[i] == 2, t)
		if t == T.LAVA or t == T.WATER or t == T.BANK or t == T.CRATER_WALL:
			_terr[i] = T.LAND if t != T.LAVA else T.CRATER

func _apply_plan() -> void:
	for g: Vector2i in _plan:
		var e: Array = _plan[g]
		var i := _idx(g)
		if int(e[0]) >= 0:
			_ground[i] = int(e[0])
		_obj[i] = int(e[1])

func _near_road(u: int, v: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var uu := u + dx
			var vv := v + dy
			if uu >= 0 and vv >= 0 and uu < W and vv < H and _road[vv * W + uu] != 0:
				return true
	return false

func _decorate() -> void:
	var oases: Array = []
	for lk: Dictionary in _layout.get("lakes", []):
		if String(lk["kind"]) == "oasis":
			oases.append([_v2(lk["cell"]), float(lk["r"])])
	for i in W * H:
		if _foot[i] != 0 or _road[i] != 0 or _obj[i] >= 0:
			continue
		var u := i % W
		var v := i / W
		var g := _cell(i)
		if _in_town(g):
			# Borda do bloco da cidade: floresta densa como era (fecha o mapa
			# antigo), menos onde os corredores passam.
			if not _near_road(u, v) and _rng.randf() < 0.55:
				_obj[i] = _pick(["tree_0", "tree_1", "bush_0", "dead_tree"], [6, 6, 2, 1])
			continue
		var t := int(_terr[i])
		if _near_road(u, v):
			continue
		var b := int(_biome[i])
		var cl := (_n_cluster.get_noise_2d(u, v) + 1.0) * 0.5  # 0..1, aglomera
		var r := _rng.randf()
		if t == T.CRATER:
			if r < 0.03:
				_obj[i] = _c("meteor_rock")
			elif r < 0.05:
				_obj[i] = _c("crystal_glow")
			continue
		if t == T.BEACH:
			if b == B.DESERT or b == B.PLAINS:
				if r < 0.012:
					_obj[i] = _c("palm_tree")
			continue
		if t != T.LAND and t != T.BANK:
			continue
		if t == T.BANK:
			continue
		var band := _band_of_dist(_road_dist[i])
		match b:
			B.FOREST:
				var dens: float = {"road": 0.10, "wild": 0.22, "deep": 0.34}[band] * (0.3 + 1.4 * cl)
				if r < dens:
					var gn := _names[_ground[i]]
					if gn.begins_with("forest_floor"):
						_obj[i] = _pick(["tall_tree_0", "tall_tree_1", "tree_1", "dead_tree"], [5, 5, 2, 1])
					else:
						_obj[i] = _pick(["tree_0", "tree_1", "bush_0", "bush_1", "dead_tree", "stump"], [6, 6, 2, 2, 1, 1])
			B.PLAINS:
				if r < 0.03 * (0.4 + 1.6 * cl):
					_obj[i] = _pick(["tree_0", "tree_1", "stump"], [4, 4, 1])
				elif r < 0.06:
					_obj[i] = _pick(["bush_0", "bush_1"], [1, 1])
			B.DESERT:
				var near_oasis := false
				for o: Array in oases:
					if Vector2(g - o[0]).length() < float(o[1]) + 5.0:
						near_oasis = true
				if near_oasis and r < 0.25:
					_obj[i] = _c("palm_tree")
				elif r < 0.022:
					_obj[i] = _pick(["cactus_0", "cactus_1"], [1, 1])
				elif r < 0.036:
					_obj[i] = _c("desert_rock")
				elif r < 0.042:
					_obj[i] = _c("desert_skull")
			B.SNOW:
				var sd: float = {"road": 0.06, "wild": 0.16, "deep": 0.26}[band] * (0.3 + 1.4 * cl)
				if r < sd:
					_obj[i] = _pick(["pine_snow_0", "pine_snow_1"], [1, 1])
				elif r < sd + 0.015:
					_obj[i] = _c("snow_rock")
				elif r < sd + 0.02:
					_obj[i] = _c("ice_crystal")

# ===================================================================== andável / spawners

func _blocked_code(code: int) -> bool:
	return code >= 0 and _colt[code] != 0

func _compute_walk_and_reach() -> void:
	for i in W * H:
		_walk[i] = 1 if _ground[i] >= 0 and not _blocked_code(_ground[i]) and not _blocked_code(_obj[i]) else 0
	# NPCs da cidade da v6 são StaticBody2D (bloqueiam a célula).
	for p: Vector2 in [Vector2(-176, -48), Vector2(176, 48), Vector2(-336, 16), Vector2(80, -176), Vector2(-48, 176), Vector2(304, 80)]:
		_walk[_idx(Vector2i(floori(p.x / TILE), floori(p.y / TILE)))] = 0
	_reach.fill(0)
	var start := _idx(Vector2i(-1, -1))
	var queue := PackedInt32Array([start])
	_reach[start] = 1
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var u := i % W
		var v := i / W
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var uu := u + d.x
			var vv := v + d.y
			if uu < 0 or vv < 0 or uu >= W or vv >= H:
				continue
			var j := vv * W + uu
			if _reach[j] == 0 and _walk[j] == 1:
				_reach[j] = 1
				queue.append(j)

func _spawn_ok(g: Vector2i, generic: bool) -> bool:
	if not _in(g):
		return false
	var i := _idx(g)
	if _reach[i] == 0 or _walk[i] == 0 or _road[i] != 0:
		return false
	if generic and (_keepout[i] == 1 or _foot[i] != 0 or _in_town(g)):
		return false
	var gn := _names[_ground[i]]
	if gn.begins_with("wood") or gn == "shallow_water" or gn == "sea_shallow" or gn.begins_with("dock"):
		return false
	for dy in range(-SPAWN_MIN_DIST + 1, SPAWN_MIN_DIST):
		for dx in range(-SPAWN_MIN_DIST + 1, SPAWN_MIN_DIST):
			if _spawn_cells.has(g + Vector2i(dx, dy)):
				return false
	# Nada a menos de 2 células de uma estrada (o mob fica fora dela).
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var gg := g + Vector2i(dx, dy)
			if _in(gg) and _road[_idx(gg)] == 1:
				return false
	return true

func _add_spawner(g: Vector2i, pool: String, rng: RandomNumberGenerator = null) -> bool:
	var mobs: Array = _layout["biome_mobs"].get(pool, [])
	if mobs.is_empty():
		push_warning("pool sem mobs: %s" % pool)
		return false
	var total := 0.0
	for m: Dictionary in mobs:
		total += float(m["weight"])
	var r := (rng if rng else _rng).randf() * total
	var mob := String(mobs[-1]["mob_id"])
	for m: Dictionary in mobs:
		r -= float(m["weight"])
		if r <= 0.0:
			mob = String(m["mob_id"])
			break
	_spawn_cells[g] = true
	_spawners.append({"name": "Spawn_%s_%03d" % [pool, _spawners.size() + 1], "cell": g, "mob_id": mob, "pool": pool})
	return true

func _place_spawners() -> void:
	# Acampamentos e ruína primeiro (posições fixas).
	for e: Array in _camp_spawn:
		var g: Vector2i = e[0]
		if _spawn_ok_relaxed(g):
			_add_spawner(g, e[1])
	for sid: String in _settle:
		var s: Dictionary = _settle[sid]
		if String(s["type"]) != "ruin":
			continue
		var c := _v2(s["cell"])
		var half: Vector2i = s["half"]
		var placed := 0
		var tries := 0
		while placed < 12 and tries < 400:
			tries += 1
			var g := c + Vector2i(_rng.randi_range(-half.x + 1, half.x - 1), _rng.randi_range(-half.y + 1, half.y - 1))
			if _spawn_ok_relaxed(g) and _add_spawner(g, "snow_ruin"):
				placed += 1
	# Espalhados: um candidato por chunk (chance pela faixa da região).
	for cy in range(0, H, SPAWN_CHUNK):
		for cx in range(0, W, SPAWN_CHUNK):
			for attempt in 2:
				var cg := Vector2i(cx + SPAWN_CHUNK / 2, cy + SPAWN_CHUNK / 2) + ORIGIN
				var key := _pool_at(cg)
				if key.is_empty():
					break
				var band := key.get_slice("_", 1)
				var chance: float = SPAWN_CHANCE.get(band, 0.6)
				if attempt == 1:
					chance = 0.45 if band in ["deep", "rim", "core"] else 0.0
				if _rng.randf() >= chance:
					continue
				for k in 16:
					var g := Vector2i(cx + _rng.randi_range(0, SPAWN_CHUNK - 1), cy + _rng.randi_range(0, SPAWN_CHUNK - 1)) + ORIGIN
					if not _spawn_ok(g, true):
						continue
					var pool := _pool_at(g)
					if pool.is_empty() or pool.ends_with("_tribe") or pool == "snow_ruin":
						continue
					_add_spawner(g, pool)
					break
	_reinforce_spawners()

## v7 parte 3: sub-regiões pequenas (coração e passagens da cratera, mata
## fechada) recebem poucos spawners pelo sorteio por chunk. `spawn_min` do
## layout ({pool: mínimo}) completa o que faltar, DEPOIS de todos os outros e
## com um RNG próprio (seed + 7) — assim os spawners anteriores (posições,
## nomes e mobs) não mudam quando o mínimo muda.
func _reinforce_spawners() -> void:
	var mins: Dictionary = _layout.get("spawn_min", {})
	if mins.is_empty():
		return
	var have := {}
	for sp: Dictionary in _spawners:
		have[sp["pool"]] = int(have.get(sp["pool"], 0)) + 1
	var cands := {}
	for pool: String in mins:
		if int(have.get(pool, 0)) < int(mins[pool]):
			cands[pool] = []
	if cands.is_empty():
		return
	for v in H:
		for u in W:
			var g := Vector2i(u, v) + ORIGIN
			var i := _idx(g)
			if _walk[i] == 0 or _reach[i] == 0:
				continue
			var pool := _pool_at(g)
			if cands.has(pool):
				cands[pool].append(g)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_layout.get("seed", 20261222)) + 7
	for pool: String in cands:
		var list: Array = cands[pool]
		var n := int(have.get(pool, 0))
		var tries := 0
		while n < int(mins[pool]) and tries < 4000 and not list.is_empty():
			tries += 1
			var g: Vector2i = list[rng.randi_range(0, list.size() - 1)]
			if _spawn_ok(g, true) and _add_spawner(g, pool, rng):
				n += 1
		if n < int(mins[pool]):
			push_warning("spawn_min: %s ficou com %d de %d" % [pool, n, mins[pool]])

## Como _spawn_ok, mas dentro de estruturas (acampamento/ruína).
func _spawn_ok_relaxed(g: Vector2i) -> bool:
	if not _in(g):
		return false
	var i := _idx(g)
	if _reach[i] == 0 or _walk[i] == 0:
		return false
	var gn := _names[_ground[i]]
	if gn.begins_with("wood"):
		return false
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if _spawn_cells.has(g + Vector2i(dx, dy)):
				return false
	return true

# ===================================================================== NPCs (v7 parte 5)

## Zona segura (células) de um assentamento; a do Bastião é a da v6.
func _safe_rect_of(sid: String) -> Rect2i:
	var s: Dictionary = _settle[sid]
	if bool(s.get("town_block", false)):
		return Rect2i(Vector2i(-20, -11), Vector2i(40, 22))
	var c := _v2(s["cell"])
	var half: Vector2i = s["half"]
	return Rect2i(c - half, half * 2 + Vector2i.ONE)

func _npc_ok(g: Vector2i) -> bool:
	if not _in(g):
		return false
	var i := _idx(g)
	if _walk[i] == 0 or _reach[i] == 0 or _npc_cells.has(g) or _spawn_cells.has(g):
		return false
	return _obj[i] < 0 or _names[_obj[i]] != "door_open"

## Célula livre mais próxima de `want` dentro de `rect` (anéis crescentes;
## empate = a primeira na ordem de varredura, determinístico).
func _npc_spot(want: Vector2i, rect: Rect2i, max_r: int = 12) -> Vector2i:
	for r in range(0, max_r + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var g := want + Vector2i(dx, dy)
				if rect.has_point(g) and _npc_ok(g):
					return g
	return Vector2i(-99999, -99999)

## Célula de chegada da viagem ao lado do NPC (sul, leste, oeste, norte...).
func _arrive_of(cell: Vector2i) -> Vector2i:
	for d: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		if _npc_ok(cell + d):
			return cell + d
	return cell

func _add_npc(e: Dictionary, cell: Vector2i, place: String, travel_stop: String) -> void:
	_walk[_idx(cell)] = 0
	_npc_cells[cell] = true
	var n := {"node": "NPC_" + String(e["id"]), "npc_id": String(e["id"]), "name": String(e["name"]),
		"dialogue": String(e.get("dialogue", "")), "shop": String(e.get("shop", "")), "cell": cell,
		"place": place, "travel_net": String(e.get("travel", "")), "travel_stop": travel_stop, "arrive": cell}
	if not String(n["travel_net"]).is_empty():
		var a := _arrive_of(cell)
		n["arrive"] = a
		_npc_cells[a] = true  # a chegada fica livre de outros NPCs
	_npcs.append(n)

func _place_npcs() -> void:
	# NPCs da cidade da v6 já ocupam as células deles (_compute_walk_and_reach).
	var npcs: Dictionary = _layout.get("npcs", {})
	for sid: String in npcs.keys():
		if sid.begins_with("_"):
			continue
		if not _settle.has(sid):
			push_warning("npcs: assentamento desconhecido '%s'" % sid)
			continue
		var c := _v2(_settle[sid]["cell"])
		var rect := _safe_rect_of(sid).grow(-1)
		for e: Dictionary in npcs[sid]:
			var want := c + _v2(e["at"])
			var cell := _npc_spot(want, rect)
			if not _in(cell):
				push_error("npcs: sem célula livre para %s em %s" % [e["id"], sid])
				continue
			if cell != want:
				print("  npc %s: %s ocupada -> %s" % [e["id"], want, cell])
			_add_npc(e, cell, sid, sid if e.has("travel") else "")
	# Fora dos assentamentos, as posições são células globais do mapa.
	for e: Dictionary in _layout.get("field_npcs", []):
		var cell := _v2(e["cell"])
		if not _npc_ok(cell):
			push_error("NPC %s em célula indisponível: %s" % [e["id"], cell])
			continue
		_add_npc(e, cell, "field", "")
	# Desembarques do barco: praia andável mais perto de `near`, longe de spawners.
	var travel: Dictionary = _layout.get("travel", {})
	for l: Dictionary in travel.get("landings", []):
		var near := _v2(l["near"])
		var best := Vector2i(-99999, -99999)
		for r in range(0, 30):
			if best.x > -99999:
				break
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					if best.x > -99999 or maxi(absi(dx), absi(dy)) != r:
						continue
					var g := near + Vector2i(dx, dy)
					if not _npc_ok(g) or int(_terr[_idx(g)]) != T.BEACH or _arrive_of(g) == g:
						continue
					var clear := true
					for sc: Vector2i in _spawn_cells:
						if absi(sc.x - g.x) <= 7 and absi(sc.y - g.y) <= 7:
							clear = false
							break
					if clear:
						best = g
		if best.x <= -99999:
			push_error("travel: sem praia livre para o desembarque %s" % l["id"])
			continue
		var e: Dictionary = (l["npc"] as Dictionary).duplicate()
		e["travel"] = "boat"
		_add_npc(e, best, String(l["id"]), String(l["id"]))
		_signs.append({"id": "land_" + String(l["id"]), "name": String(l["name"]), "cell": best + Vector2i(0, -2), "kind": "landing", "post": false})
		print("  desembarque %s: %s" % [l["id"], best])

# ===================================================================== regiões

## Chave de região/pool (sem as zonas seguras): acampamento, ruína,
## passagem, cratera, ou '<bioma>_<faixa>' do chunk de região.
func _pool_at(g: Vector2i) -> String:
	if not _in(g):
		return ""
	for cp: Dictionary in _layout["camps"]:
		if _camp_rect(cp).has_point(g):
			return String(cp.get("mob_pool", String(cp["biome"]) + "_tribe"))
	for sid: String in _settle:
		var s: Dictionary = _settle[sid]
		if String(s["type"]) == "ruin" and _ruin_rect(s).has_point(g):
			return "snow_ruin"
	for p: Dictionary in _passes:
		if (p["rect"] as Rect2i).has_point(g):
			return "cataclysm_pass"
	return _chunk_key(_chunk_of(g))

func _camp_rect(cp: Dictionary) -> Rect2i:
	return Rect2i(_v2(cp["cell"]) - Vector2i(10, 10), Vector2i(21, 21))

func _ruin_rect(s: Dictionary) -> Rect2i:
	var half: Vector2i = s["half"]
	return Rect2i(_v2(s["cell"]) - half - Vector2i(4, 4), half * 2 + Vector2i(9, 9))

func _chunk_of(g: Vector2i) -> Vector2i:
	return Vector2i((g.x - ORIGIN.x) / REGION_CHUNK, (g.y - ORIGIN.y) / REGION_CHUNK)

var _chunk_cache: Dictionary = {}

func _chunk_key(ch: Vector2i) -> String:
	if _chunk_cache.has(ch):
		return _chunk_cache[ch]
	# Bioma = o mais comum entre as células de terra do chunk; faixa pela
	# distância à estrada no centro do chunk.
	var counts := [0, 0, 0, 0, 0]
	var dist_sum := 0
	var n := 0
	for y in REGION_CHUNK:
		for x in REGION_CHUNK:
			var u := ch.x * REGION_CHUNK + x
			var v := ch.y * REGION_CHUNK + y
			if u >= W or v >= H:
				continue
			var i := v * W + u
			var t := int(_terr[i])
			var w := 1 if t != T.SEA_DEEP and t != T.SEA_SHALLOW else 0
			counts[int(_biome[i])] += w * 4 + 1
			dist_sum += mini(_road_dist[i], 200)
			n += 1
	var best := 0
	for b in 5:
		if counts[b] > counts[best]:
			best = b
	var key := ""
	if best == B.CATACLYSM:
		var cc := _v2(_layout["crater"]["center"])
		var center := Vector2i(ch.x * REGION_CHUNK + REGION_CHUNK / 2, ch.y * REGION_CHUNK + REGION_CHUNK / 2) + ORIGIN
		key = "cataclysm_core" if Vector2(center - cc).length() < float(_layout["crater"].get("core_radius", 24)) else "cataclysm_rim"
	else:
		key = "%s_%s" % [BIOMES[best], _band_of_dist(dist_sum / maxi(1, n))]
	_chunk_cache[ch] = key
	return key

func _region_level(biome: String, band: String) -> Array:
	return _layout["biomes"][biome]["bands"][band]["level"]

func _region_tier(biome: String, band: String) -> int:
	return int(_layout["biomes"][biome]["bands"][band]["tier"])

func _write_regions() -> int:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REGIONS_PATH))
	var kept: Array = []
	var town: Array = []
	for r: Dictionary in data.get("regions", []):
		var m := String(r.get("map", ""))
		var rid := String(r["id"])
		if m == "town" or (m == "overworld" and rid.begins_with("town_")):
			var rr := r.duplicate(true)
			rr["map"] = "overworld"
			if rid == "town_outskirts":
				rr["rects"] = [[TOWN_MIN.x, TOWN_MIN.y, TOWN_MAX.x - TOWN_MIN.x + 1, TOWN_MAX.y - TOWN_MIN.y + 1]]
				rr["priority"] = 5
			if rid == "town_walls":
				rr["name"] = String(_settle["bastiao"]["name"])
			town.append(rr)
		elif m != "overworld":
			kept.append(r)
	var out: Array = []
	# Zonas seguras (cidades e vilarejos; a ruína não).
	for z: Dictionary in _safe_zones:
		var s: Dictionary = _settle[z["id"]]
		var b := String(s["biome"])
		var rc: Rect2i = z["rect"]
		var lv: Array = _region_level(b, "road")
		out.append({"id": "ow_safe_%s" % z["id"], "name": String(s["name"]), "map": "overworld", "biome": b,
			"level": [int(lv[0]), int(lv[0])], "loot_tier": _region_tier(b, "road"), "priority": 100, "safe": true,
			"rects": [[rc.position.x, rc.position.y, rc.size.x, rc.size.y]]})
	for sid: String in _settle:
		var s: Dictionary = _settle[sid]
		if String(s["type"]) != "ruin":
			continue
		var rc := _ruin_rect(s)
		out.append({"id": "ow_ruin_%s" % sid, "name": String(s["name"]), "map": "overworld", "biome": "snow",
			"level": [58, 68], "loot_tier": 4, "priority": 50,
			"rects": [[rc.position.x, rc.position.y, rc.size.x, rc.size.y]]})
	for cp: Dictionary in _layout["camps"]:
		var rc := _camp_rect(cp)
		out.append({"id": "ow_camp_%s" % cp["id"], "name": String(cp["name"]), "map": "overworld", "biome": String(cp["biome"]),
			"level": cp["level"], "loot_tier": int(cp["tier"]), "priority": 20,
			"rects": [[rc.position.x, rc.position.y, rc.size.x, rc.size.y]]})
	for p: Dictionary in _passes:
		var rc: Rect2i = p["rect"]
		out.append({"id": "ow_pass_%s" % p["id"], "name": String(p["name"]), "map": "overworld", "biome": "cataclysm",
			"level": _region_level("cataclysm", "pass"), "loot_tier": _region_tier("cataclysm", "pass"), "priority": 15,
			"rects": [[rc.position.x, rc.position.y, rc.size.x, rc.size.y]]})
	out.append_array(town)
	# Fundo: bioma x faixa por chunk, retângulos fundidos.
	var cw := (W + REGION_CHUNK - 1) / REGION_CHUNK
	var chh := (H + REGION_CHUNK - 1) / REGION_CHUNK
	var keys: Array[String] = []
	var grid: Array = []
	for cy in chh:
		var row: Array = []
		for cx in cw:
			var k := _chunk_key(Vector2i(cx, cy))
			row.append(k)
			if not keys.has(k):
				keys.append(k)
		grid.append(row)
	var band_names := {"road": "estradas", "wild": "ermos", "deep": "profundezas", "rim": "bordas", "core": "coração"}
	var order: Array[String] = []
	for b: String in BIOMES:
		for band: String in ["road", "wild", "deep", "rim", "core"]:
			var k := "%s_%s" % [b, band]
			if keys.has(k):
				order.append(k)
	for k: String in order:
		var b := k.get_slice("_", 0)
		var band := k.get_slice("_", 1)
		var rects := _merge_rects(grid, k, cw, chh)
		var bname := String(_layout["biomes"][b]["name"])
		out.append({"id": "ow_%s" % k, "name": "%s — %s" % [bname, band_names[band]], "map": "overworld", "biome": b,
			"level": _region_level(b, band), "loot_tier": _region_tier(b, band), "priority": 0, "rects": rects})
	out.append_array(kept)
	data["regions"] = out
	var f := FileAccess.open(REGIONS_PATH, FileAccess.WRITE)
	if f == null:
		push_error("não abriu %s" % REGIONS_PATH)
		return FAILED
	f.store_string(_regions_json(data))
	f.close()
	print("regions.json: %d regiões (%d do overworld)" % [out.size(), out.size() - kept.size()])
	return OK

## Retângulos (em células) cobrindo os chunks de chave `k`: corridas
## horizontais fundidas verticalmente quando iguais.
func _merge_rects(grid: Array, k: String, cw: int, chh: int) -> Array:
	var open := {}  # "x0:x1" -> [x0, y0, x1, y1]
	var done: Array = []
	for cy in chh + 1:
		var runs := {}
		if cy < chh:
			var cx := 0
			while cx < cw:
				if grid[cy][cx] == k:
					var x0 := cx
					while cx < cw and grid[cy][cx] == k:
						cx += 1
					runs["%d:%d" % [x0, cx - 1]] = [x0, cx - 1]
				else:
					cx += 1
		var next_open := {}
		for key: String in open:
			if runs.has(key):
				var r: Array = open[key]
				r[3] = cy
				next_open[key] = r
			else:
				done.append(open[key])
		for key: String in runs:
			if not next_open.has(key):
				next_open[key] = [runs[key][0], cy, runs[key][1], cy]
		open = next_open
	var out: Array = []
	for r: Array in done:
		var x := int(r[0]) * REGION_CHUNK + ORIGIN.x
		var y := int(r[1]) * REGION_CHUNK + ORIGIN.y
		var wd := mini((int(r[2]) + 1) * REGION_CHUNK, W) - int(r[0]) * REGION_CHUNK
		var ht := mini((int(r[3]) + 1) * REGION_CHUNK, H) - int(r[1]) * REGION_CHUNK
		out.append([x, y, wd, ht])
	return out

## JSON legível: uma região por bloco, rects numa linha só.
func _regions_json(data: Dictionary) -> String:
	var lines: PackedStringArray = ["{", "\t\"_doc\": %s," % JSON.stringify(String(data.get("_doc", ""))), "\t\"regions\": ["]
	var regs: Array = data["regions"]
	for ri in regs.size():
		var r: Dictionary = regs[ri]
		var parts: PackedStringArray = []
		for key: String in r:
			parts.append("\t\t\t%s: %s" % [JSON.stringify(key), JSON.stringify(r[key])])
		lines.append("\t\t{")
		lines.append(",\n".join(parts))
		lines.append("\t\t}" + ("," if ri < regs.size() - 1 else ""))
	lines.append("\t]")
	lines.append("}")
	return "\n".join(lines) + "\n"

# ===================================================================== cenas

func _write_tiles_scene() -> int:
	var tileset: TileSet = load(TILESET_PATH)
	var root := Node2D.new()
	root.name = "OverworldTiles"
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = tileset
	var objects := TileMapLayer.new()
	objects.name = "Objects"
	objects.tile_set = tileset
	ground.add_to_group("minimap_ground", true)
	root.add_child(ground)
	# v9 (Agente P): transições entre biomas, entre o chão e os objetos.
	var blend_layers: Array[TileMapLayer] = []
	if not _blend_e.is_empty():
		for ln in ["BlendEdges", "BlendCorners"]:
			var bl := TileMapLayer.new()
			bl.name = ln
			bl.tile_set = tileset
			root.add_child(bl)
			bl.owner = root
			blend_layers.append(bl)
	root.add_child(objects)
	ground.owner = root
	objects.owner = root
	for i in W * H:
		var g := _cell(i)
		var gc := _ground[i]
		if gc >= 0:
			ground.set_cell(g, _src[gc], _atlas[gc])
		var oc := _obj[i]
		if oc >= 0:
			objects.set_cell(g, _src[oc], _atlas[oc])
		if not blend_layers.is_empty():
			if _blend_e[i] >= 0:
				blend_layers[0].set_cell(g, BLEND_SOURCE, _blend_coords[_blend_e[i]])
			if _blend_k[i] >= 0:
				blend_layers[1].set_cell(g, BLEND_SOURCE, _blend_coords[_blend_k[i]])
	var packed := PackedScene.new()
	packed.pack(root)
	var err := ResourceSaver.save(packed, TILES_SCENE)
	root.free()
	if err != OK:
		push_error("Falha ao salvar %s: %d" % [TILES_SCENE, err])
	return err

func _px(g: Vector2i) -> Vector2:
	return Vector2(g * TILE) + Vector2(TILE / 2.0, TILE / 2.0)

func _vec(p: Vector2) -> String:
	return "Vector2(%d, %d)" % [int(p.x), int(p.y)]

func _write_world_scene() -> int:
	var L: PackedStringArray = []
	L.append("[gd_scene format=3]")
	L.append("")
	L.append("[ext_resource type=\"PackedScene\" uid=\"uid://b1enemy00001\" path=\"res://scenes/enemies/enemy.tscn\" id=\"1_enemy\"]")
	L.append("[ext_resource type=\"PackedScene\" uid=\"uid://b1npc000001\" path=\"res://scenes/npcs/npc.tscn\" id=\"2_npc\"]")
	L.append("[ext_resource type=\"PackedScene\" uid=\"uid://b1spawner001\" path=\"res://scenes/world/enemy_spawner.tscn\" id=\"3_spawner\"]")
	L.append("[ext_resource type=\"PackedScene\" uid=\"uid://b1pickup0001\" path=\"res://scenes/world/item_pickup.tscn\" id=\"4_pickup\"]")
	L.append("[ext_resource type=\"PackedScene\" path=\"%s\" id=\"5_tiles\"]" % TILES_SCENE)
	L.append("[ext_resource type=\"Script\" path=\"res://scripts/world/game_map.gd\" id=\"5_map\"]")
	L.append("[ext_resource type=\"Script\" path=\"res://scripts/world/safe_zone.gd\" id=\"6_safe\"]")
	L.append("[ext_resource type=\"Script\" path=\"res://scripts/world/map_exit.gd\" id=\"7_exit\"]")
	L.append("")
	L.append("[node name=\"WorldOverworld\" type=\"Node2D\"]")
	L.append("script = ExtResource(\"5_map\")")
	L.append("map_id = \"overworld\"")
	L.append("display_name = \"%s\"" % String(_layout.get("world_name", "Mundo")))
	L.append("")
	L.append("[node name=\"OverworldTiles\" parent=\".\" instance=ExtResource(\"5_tiles\")]")
	L.append(TOWN_NODES)
	for e: Array in TOWN_SPAWNERS:
		L.append("[node name=\"%s\" parent=\".\" instance=ExtResource(\"3_spawner\")]" % e[0])
		L.append("position = %s" % _vec(e[1]))
		L.append("enemy_scene = ExtResource(\"1_enemy\")")
		L.append("mob_id = \"%s\"" % e[2])
		L.append("")
	# Zonas seguras das cidades/vilarejos novos.
	for z: Dictionary in _safe_zones:
		var rc: Rect2i = z["rect"]
		var center := Vector2(rc.position * TILE) + Vector2(rc.size * TILE) / 2.0
		L.append("[node name=\"SafeZone_%s\" type=\"Node2D\" parent=\".\"]" % z["id"])
		L.append("position = %s" % _vec(center))
		L.append("script = ExtResource(\"6_safe\")")
		L.append("size = %s" % _vec(Vector2(rc.size * TILE)))
		L.append("")
	# Entradas de dungeon (fechadas até o mapa existir em WorldManager.MAPS).
	for e: Dictionary in _exits:
		L.append("[node name=\"Dungeon_%s\" type=\"Area2D\" parent=\".\"]" % e["id"])
		L.append("position = %s" % _vec(_px(e["cell"])))
		L.append("script = ExtResource(\"7_exit\")")
		L.append("target_map = \"%s\"" % e["map_id"])
		L.append("target_spawn = \"PlayerSpawn\"")
		L.append("prompt = \"E: %s\"" % e["name"])
		L.append("")
		# Ponto de volta da dungeon (parte 4): uma célula ao sul da escada.
		L.append("[node name=\"FromDungeon_%s\" type=\"Marker2D\" parent=\".\" groups=[\"spawn_point\"]]" % e["id"])
		L.append("position = %s" % _vec(_px(e["cell"] + Vector2i(0, 1))))
		L.append("")
	# Placas com o nome do lugar.
	for s: Dictionary in _signs:
		var p := _px(s["cell"]) + (Vector2(0, -30) if bool(s["post"]) else Vector2.ZERO)
		var big := String(s["kind"]) in ["city", "port", "ruin"]
		var hw := 160 if big else 130
		L.append("[node name=\"Placa_%s\" type=\"Label\" parent=\".\" groups=[\"place_sign\"]]" % s["id"])
		L.append("z_index = 20")
		L.append("offset_left = %d" % int(p.x - hw))
		L.append("offset_top = %d" % int(p.y - 14))
		L.append("offset_right = %d" % int(p.x + hw))
		L.append("offset_bottom = %d" % int(p.y + 14))
		L.append("mouse_filter = 2")
		L.append("theme_override_colors/font_color = Color(0.9529412, 0.9019608, 0.76862746, 1)")
		L.append("theme_override_colors/font_outline_color = Color(0.08, 0.05, 0.02, 1)")
		L.append("theme_override_constants/outline_size = 5")
		L.append("theme_override_font_sizes/font_size = %d" % (18 if big else 14))
		L.append("text = %s" % JSON.stringify(String(s["name"])))
		L.append("horizontal_alignment = 1")
		L.append("vertical_alignment = 1")
		L.append("metadata/place_id = \"%s\"" % s["id"])
		L.append("metadata/place_kind = \"%s\"" % s["kind"])
		L.append("")
	# Spawners do overworld.
	for sp: Dictionary in _spawners:
		L.append("[node name=\"%s\" parent=\".\" instance=ExtResource(\"3_spawner\")]" % sp["name"])
		L.append("position = %s" % _vec(_px(sp["cell"])))
		L.append("enemy_scene = ExtResource(\"1_enemy\")")
		L.append("mob_id = \"%s\"" % sp["mob_id"])
		L.append("metadata/mob_pool = \"%s\"" % sp["pool"])
		L.append("")
	# NPCs das cidades/vilarejos novos e da viagem (v7 parte 5).
	for n: Dictionary in _npcs:
		L.append("[node name=\"%s\" parent=\".\" instance=ExtResource(\"2_npc\")]" % n["node"])
		L.append("position = %s" % _vec(_px(n["cell"])))
		L.append("npc_id = \"%s\"" % n["npc_id"])
		L.append("npc_name = %s" % JSON.stringify(n["name"]))
		L.append("dialogue_id = \"%s\"" % n["dialogue"])
		if not String(n["shop"]).is_empty():
			L.append("shop_id = \"%s\"" % n["shop"])
		L.append("metadata/place = \"%s\"" % n["place"])
		if not String(n["travel_net"]).is_empty():
			var a: Vector2i = n["arrive"]
			L.append("metadata/travel_net = \"%s\"" % n["travel_net"])
			L.append("metadata/travel_stop = \"%s\"" % n["travel_stop"])
			L.append("metadata/arrive_cell = Vector2i(%d, %d)" % [a.x, a.y])
		L.append("")
	var f := FileAccess.open(WORLD_SCENE, FileAccess.WRITE)
	if f == null:
		push_error("não abriu %s" % WORLD_SCENE)
		return FAILED
	f.store_string("\n".join(L))
	f.close()
	print("%s: %d spawners novos, %d placas, %d entradas reservadas, %d zonas seguras novas, %d NPCs novos." % [
		WORLD_SCENE, _spawners.size(), _signs.size(), _exits.size(), _safe_zones.size(), _npcs.size()])
	return OK

# ===================================================================== placeholder

func _make_placeholder() -> void:
	var bj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BIOME_JSON))
	var cols := int(bj["columns"])
	var rows := int(bj["rows"])
	var img := Image.create(cols * TILE, rows * TILE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tiles: Dictionary = bj["tiles"]
	for tile_name: String in tiles:
		var e: Array = tiles[tile_name]
		var ox := int(e[0]) * TILE
		var oy := int(e[1]) * TILE
		var col: Color = PH_COLORS.get(tile_name, Color(1, 0, 1))
		if tile_name in OBJ_NAMES:
			_ph_object(img, ox, oy, tile_name, col)
			continue
		for y in TILE:
			for x in TILE:
				var k := rng.randf_range(-0.035, 0.035)
				var c := Color(col.r + k, col.g + k, col.b + k)
				if tile_name.contains("wall") or tile_name.contains("roof"):
					# Fiadas de pedra / telhas.
					var row := y / 8
					var off := 8 if row % 2 == 1 else 0
					if y % 8 == 0 or (x + off) % 16 == 0:
						c = col.darkened(0.35)
				elif tile_name.begins_with("sea") or tile_name.contains("water") or tile_name == "lava":
					if (x + y * 2 + int(oy / 7)) % 13 == 0:
						c = col.lightened(0.25)
				elif tile_name.begins_with("road_cobble") or tile_name == "sandstone_floor":
					if x % 8 == 0 or y % 8 == 0:
						c = col.darkened(0.2)
				elif tile_name.begins_with("dock"):
					if y % 8 == 0:
						c = col.darkened(0.35)
				elif tile_name == "plains_flowers" and rng.randf() < 0.04:
					c = Color(0.95, 0.85, 0.3)
				img.set_pixel(ox + x, oy + y, c)
	img.save_png(ProjectSettings.globalize_path(BIOME_PNG))

func _ph_object(img: Image, ox: int, oy: int, tile_name: String, col: Color) -> void:
	var dark := col.darkened(0.45)
	for y in TILE:
		for x in TILE:
			var p := Vector2(x - 15.5, y - 15.5)
			var on := false
			var c := col
			if tile_name.contains("tree") or tile_name.begins_with("pine") or tile_name.begins_with("cactus"):
				if tile_name.begins_with("pine"):
					on = y >= 3 and y <= 24 and absf(p.x) <= (y - 3) * 0.55
				elif tile_name.begins_with("cactus"):
					on = (absf(p.x) <= 3 and y >= 5 and y <= 28) or (y >= 12 and y <= 15 and absf(p.x) <= 9) \
						or (absf(absf(p.x) - 8) <= 1.5 and y >= 7 and y <= 15)
				else:
					on = Vector2(p.x, p.y + 4).length() <= 12.0
				if not on and absf(p.x) <= 2 and y >= 22 and y <= 30:
					on = true
					c = Color(0.35, 0.22, 0.12)
			elif tile_name.contains("rock") or tile_name == "desert_skull":
				var rr := 6.0 if tile_name == "desert_skull" else 11.0
				on = Vector2(p.x, p.y * 1.4 - 3.0).length() <= rr
			elif tile_name == "ice_crystal" or tile_name == "crystal_glow":
				on = absf(p.x) * 1.6 + absf(p.y + 2) <= 13.0
			elif tile_name == "tribal_tent":
				on = y >= 4 and y <= 28 and absf(p.x) <= (y - 4) * 0.6
				if on and absf(p.x) <= 2 and y >= 20:
					c = dark
			elif tile_name == "tribal_totem":
				on = absf(p.x) <= 5 and y >= 2 and y <= 30
				if on and y % 7 < 2:
					c = dark
			elif tile_name == "campfire":
				on = p.length() <= 9.0
				if on and p.length() > 6.5:
					c = Color(0.3, 0.3, 0.3)
			elif tile_name == "well":
				on = p.length() <= 12.0 and p.length() >= 7.0
				if p.length() < 7.0:
					on = true
					c = Color(0.1, 0.15, 0.25)
			elif tile_name == "market_stall":
				on = absf(p.x) <= 14 and y >= 6 and y <= 26
				if on and y < 14 and (x / 4) % 2 == 0:
					c = Color(0.9, 0.85, 0.7)
			elif tile_name == "signpost":
				on = (absf(p.x) <= 1.5 and y >= 10) or (absf(p.x) <= 11 and y >= 6 and y <= 14)
			elif tile_name == "barrel":
				on = absf(p.x) <= 9 and y >= 6 and y <= 28
				if on and (y == 10 or y == 23):
					c = dark
			elif tile_name == "fence_h":
				on = (y >= 12 and y <= 14) or (y >= 20 and y <= 22) or (x % 10 < 3 and y >= 8 and y <= 26)
			elif tile_name == "fence_v":
				on = (x >= 12 and x <= 14) or (x >= 18 and x <= 20) or (y % 10 < 3 and x >= 8 and x <= 24)
			else:
				on = p.length() <= 10.0
			if on:
				img.set_pixel(ox + x, oy + y, c)

# ===================================================================== prévias

func _atlas_images() -> Dictionary:
	var out := {}
	out[0] = Image.load_from_file(ProjectSettings.globalize_path(WORLD_PNG))
	out[BIOME_SOURCE] = Image.load_from_file(ProjectSettings.globalize_path(BIOME_PNG))
	for k in out:
		(out[k] as Image).convert(Image.FORMAT_RGBA8)
	return out

func _write_previews(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var atl := _atlas_images()
	var avg: Array[Color] = []
	for code in _names.size():
		var im: Image = atl[_src[code]]
		var r := Color(0, 0, 0, 0)
		var n := 0.0
		for y in TILE:
			for x in TILE:
				var c := im.get_pixel(_atlas[code].x * TILE + x, _atlas[code].y * TILE + y)
				if c.a > 0.5:
					r += c
					n += 1.0
		avg.append(Color(r.r / n, r.g / n, r.b / n) if n > 0 else Color.MAGENTA)
	var full := Image.create(W, H, false, Image.FORMAT_RGB8)
	for i in W * H:
		var c := Color.BLACK
		if _ground[i] >= 0:
			c = avg[_ground[i]]
		if _obj[i] >= 0:
			c = avg[_obj[i]].darkened(0.15)
		full.set_pixel(i % W, i / W, c)
	for sp: Dictionary in _spawners:
		var g: Vector2i = sp["cell"] - ORIGIN
		full.set_pixel(g.x, g.y, Color(1, 0.1, 0.1))
	full.save_png(dir.path_join("overworld_full_raw.png"))
	var names: Array = []
	for sid: String in _settle:
		var s: Dictionary = _settle[sid]
		var g := _v2(s["cell"]) - ORIGIN
		names.append({"name": String(s["name"]), "x": g.x, "y": g.y, "type": String(s["type"]), "biome": String(s["biome"])})
	for cp: Dictionary in _layout["camps"]:
		var g := _v2(cp["cell"]) - ORIGIN
		names.append({"name": String(cp["name"]), "x": g.x, "y": g.y, "type": "camp", "biome": String(cp["biome"])})
	for d: Dictionary in _layout["dungeons"]:
		var g := _v2(d["cell"]) - ORIGIN
		names.append({"name": String(d["name"]), "x": g.x, "y": g.y, "type": "dungeon", "biome": String(d["biome"])})
	var f := FileAccess.open(dir.path_join("overworld_names.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(names, "\t"))
	f.close()
	_crop_1to1(atl, _v2(_settle["altarrubra"]["cell"]), Vector2i(23, 18), dir.path_join("crop_city_altarrubra.png"))
	_crop_1to1(atl, _v2(_settle["musgo"]["cell"]), Vector2i(15, 12), dir.path_join("crop_village_musgo.png"))
	_crop_1to1(atl, Vector2i(0, 0), Vector2i(55, 45), dir.path_join("crop_town_block.png"))
	print("prévias em %s" % dir)

func _crop_1to1(atl: Dictionary, c: Vector2i, half: Vector2i, path: String) -> void:
	var size := (half * 2 + Vector2i.ONE) * TILE
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)
	for dy in range(-half.y, half.y + 1):
		for dx in range(-half.x, half.x + 1):
			var g := c + Vector2i(dx, dy)
			if not _in(g):
				continue
			var i := _idx(g)
			var dst := Vector2i(dx + half.x, dy + half.y) * TILE
			for code in [_ground[i], _obj[i]]:
				if code < 0:
					continue
				var src_img: Image = atl[_src[code]]
				img.blend_rect(src_img, Rect2i(_atlas[code] * TILE, Vector2i(TILE, TILE)), dst)
			if _spawn_cells.has(g):
				img.fill_rect(Rect2i(dst + Vector2i(12, 12), Vector2i(8, 8)), Color(1, 0, 0))
	img.save_png(path)
