extends SceneTree
## Confere, em TODOS os mapas (`scenes/world/world_*.tscn`), se algum NPC /
## spawner / item no chão / baú / escada (MapExit) / spawn point ficou em
## cima (ou colado) de um tile com colisão (parede, água funda, árvore...)
## ou dentro de uma casa (piso de madeira). Também confere se algum spawner
## de mob ficou dentro de uma SafeZone (ex: dentro dos muros da cidade).
## v4 (grade): todos esses pontos precisam estar no CENTRO de um tile
## (`célula * 32 + 16`, ver `Grid`) e dois deles não podem dividir o mesmo
## tile (ex.: NPC em cima de spawner). Desalinhado → sugere o centro mais
## próximo que seja andável.
## Útil depois de mover nós no editor ou repintar/regerar um mapa.
##
##   godot --headless --path . --script res://tools/check_tile_collisions.gd
##
## Lê as cenas via SceneState (sem instanciar scripts de gameplay, que
## dependem de autoloads). Os tiles vêm da cena instanciada `*_tiles.tscn`
## filha da raiz do mapa. Sai com código 1 se achar problema.

const WORLDS := [
	# v7 parte 2: overworld (cidade da v6 + mundo grande; ~500 spawners).
	"res://scenes/world/world_overworld.tscn",
	"res://scenes/world/world_crypt.tscn",
	"res://scenes/world/world_cave.tscn",
	# v7 parte 4: dungeons por bioma (tools/build_dungeons_v7.gd).
	"res://scenes/world/world_dg_raizes.tscn",
	"res://scenes/world/world_dg_mina.tscn",
	"res://scenes/world/world_dg_catacumbas.tscn",
	"res://scenes/world/world_dg_forte.tscn",
	"res://scenes/world/world_dg_farol.tscn",
	"res://scenes/world/world_dg_tumba.tscn",
	"res://scenes/world/world_dg_ninho.tscn",
	"res://scenes/world/world_dg_cripta_gelo.tscn",
	"res://scenes/world/world_dg_wyrm.tscn",
	"res://scenes/world/world_dg_coracao.tscn",
	"res://scenes/world/world_dg_abismo.tscn",
]
const MARGIN := 14.0  # px de folga em volta do ponto (≈ meio corpo)
const TILE := 32
const INTERESTING_PROPS := [&"npc_id", &"mob_id", &"item_id", &"chest_id", &"target_map"]

var _done := false

func _process(_delta: float) -> bool:
	# Roda no 1º frame (não no _init) pra os autoloads já estarem
	# registrados — senão os scripts referenciados pela cena não compilam.
	if not _done:
		_done = true
		var problems := 0
		for w: String in WORLDS:
			problems += _check_world(w)
		print("TOTAL: %d problema(s) em %d mapa(s)." % [problems, WORLDS.size()])
		quit(1 if problems > 0 else 0)
	return false

func _check_world(world_path: String) -> int:
	var state := (load(world_path) as PackedScene).get_state()
	var tiles_root: Node = null
	var tiles_offset := Vector2.ZERO
	var points := {}
	var spawners := {}
	var safe_zones: Array[Rect2] = []
	for i in state.get_node_count():
		var path := String(state.get_node_path(i))
		var node_name := String(state.get_node_name(i))
		var pos := Vector2.ZERO
		var interesting := false
		var is_spawner := false
		var zone_size := Vector2.ZERO
		var is_zone := false
		for p in state.get_node_property_count(i):
			var prop := state.get_node_property_name(i, p)
			var val = state.get_node_property_value(i, p)
			if prop == &"position":
				pos = val
			elif prop in INTERESTING_PROPS:
				interesting = true
				if prop == &"mob_id":
					is_spawner = true
			elif prop == &"size" and val is Vector2:
				zone_size = val
			elif prop == &"script" and val is Script and String(val.resource_path).ends_with("safe_zone.gd"):
				interesting = false
				is_zone = true
		if state.get_node_type(i) == &"Marker2D":
			interesting = true
		var inst := state.get_node_instance(i)
		if inst and inst.resource_path.ends_with("_tiles.tscn") and path.count("/") == 1:
			tiles_root = inst.instantiate()
			tiles_offset = pos
		# Toda SafeZone (v7: uma por cidade/vilarejo, nome SafeZone_<id>).
		if is_zone and zone_size != Vector2.ZERO:
			safe_zones.append(Rect2(pos - zone_size / 2.0, zone_size))
		# Só filhos diretos da raiz (path "./Nome").
		if interesting and path.count("/") == 1:
			points[node_name] = pos
			if is_spawner:
				spawners[node_name] = pos
	if tiles_root == null:
		print("[%s] PROBLEMA: nenhuma cena *_tiles.tscn filha da raiz." % world_path)
		return 1
	var layers: Array[TileMapLayer] = []
	var has_minimap_ground := false
	for c in tiles_root.get_children():
		if c is TileMapLayer:
			layers.append(c)
			if c.is_in_group("minimap_ground"):
				has_minimap_ground = true
	var problems := 0
	if not has_minimap_ground:
		print("[%s] PROBLEMA: nenhum TileMapLayer no grupo minimap_ground." % world_path)
		problems += 1
	for node_name: String in points:
		var pos: Vector2 = points[node_name]
		for offset in [Vector2.ZERO, Vector2(MARGIN, 0), Vector2(-MARGIN, 0), Vector2(0, MARGIN), Vector2(0, -MARGIN)]:
			var hit := _solid_at(layers, pos + offset - tiles_offset)
			if hit != "":
				print("[%s] PROBLEMA: %s em %s encosta no tile '%s'" % [world_path, node_name, pos, hit])
				problems += 1
				break
		var floor_name := _floor_at(layers, pos - tiles_offset)
		if floor_name.begins_with("wood"):
			print("[%s] PROBLEMA: %s em %s está dentro de uma casa (piso '%s')" % [world_path, node_name, pos, floor_name])
			problems += 1
		elif floor_name == "":
			print("[%s] PROBLEMA: %s em %s está fora da área pintada" % [world_path, node_name, pos])
			problems += 1
	for node_name: String in spawners:
		for z: Rect2 in safe_zones:
			if z.has_point(spawners[node_name]):
				print("[%s] PROBLEMA: spawner %s em %s está dentro da zona segura" % [world_path, node_name, spawners[node_name]])
				problems += 1
	# Grade: centro do tile + 1 ponto por tile.
	var by_cell := {}
	for node_name: String in points:
		var pos: Vector2 = points[node_name]
		var cell := Vector2i(floori(pos.x / TILE), floori(pos.y / TILE))
		var center := Vector2(cell * TILE) + Vector2(TILE, TILE) / 2.0
		if not pos.is_equal_approx(center):
			print("[%s] PROBLEMA: %s em %s fora do centro do tile (sugestão: %s)" % [world_path, node_name, pos, _suggest(layers, pos, tiles_offset)])
			problems += 1
		if by_cell.has(cell):
			print("[%s] PROBLEMA: %s e %s no mesmo tile %s" % [world_path, by_cell[cell], node_name, cell])
			problems += 1
		else:
			by_cell[cell] = node_name
	print("[%s] %d pontos checados (%d spawners), %d problema(s)." % [world_path, points.size(), spawners.size(), problems])
	tiles_root.free()
	return problems

## Centro de tile andável (sem colisão, fora de casa, com chão) mais perto
## de `pos` — só pra sugerir a correção.
func _suggest(layers: Array[TileMapLayer], pos: Vector2, tiles_offset: Vector2) -> Vector2:
	var best := pos
	var best_d := INF
	var c0 := Vector2i(floori(pos.x / TILE), floori(pos.y / TILE))
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			var center := Vector2((c0 + Vector2i(dx, dy)) * TILE) + Vector2(TILE, TILE) / 2.0
			var local := center - tiles_offset
			var fl := _floor_at(layers, local)
			if _solid_at(layers, local) != "" or fl == "" or fl.begins_with("wood"):
				continue
			var d := center.distance_squared_to(pos)
			if d < best_d:
				best_d = d
				best = center
	return best

## Nome do tile com colisão nessa posição (local ao nó de tiles), ou "".
func _solid_at(layers: Array[TileMapLayer], pos: Vector2) -> String:
	for layer in layers:
		var data := layer.get_cell_tile_data(layer.local_to_map(pos))
		if data != null and data.get_collision_polygons_count(0) > 0:
			return String(data.get_custom_data("name"))
	return ""

## Nome do tile de chão (camada Ground) nessa posição, ou "".
func _floor_at(layers: Array[TileMapLayer], pos: Vector2) -> String:
	for layer in layers:
		if layer.name != "Ground":
			continue
		var data := layer.get_cell_tile_data(layer.local_to_map(pos))
		if data != null:
			return String(data.get_custom_data("name"))
	return ""
