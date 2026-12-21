extends SceneTree
## Confere se algum NPC / spawner / item no chão / PlayerSpawn do
## world_town.tscn ficou em cima (ou colado) de um tile com colisão (parede,
## água funda, árvore...) ou dentro de uma casa (piso de madeira).
## Útil depois de mover nós no editor ou repintar o mapa.
##
##   godot --headless --path . --script res://tools/check_tile_collisions.gd
##
## Lê a cena via SceneState (sem instanciar scripts de gameplay, que dependem
## de autoloads indisponíveis no modo --script). Sai com código 1 se achar
## problema.

const WORLD := "res://scenes/world/world_town.tscn"
const TILES := "res://scenes/world/town_tiles.tscn"
const MARGIN := 14.0  # px de folga em volta do ponto (≈ meio corpo)

var _done := false

func _process(_delta: float) -> bool:
	# Roda no 1º frame (não no _init) pra os autoloads já estarem
	# registrados — senão os scripts referenciados pela cena não compilam.
	if not _done:
		_done = true
		_run()
	return false

func _run() -> void:
	var tiles_root: Node = (load(TILES) as PackedScene).instantiate()
	var layers: Array[TileMapLayer] = []
	for c in tiles_root.get_children():
		if c is TileMapLayer:
			layers.append(c)
	var state := (load(WORLD) as PackedScene).get_state()
	var tiles_offset := Vector2.ZERO
	var points := {}
	for i in state.get_node_count():
		var path := String(state.get_node_path(i))
		var node_name := String(state.get_node_name(i))
		var pos := Vector2.ZERO
		var interesting := false
		for p in state.get_node_property_count(i):
			var prop := state.get_node_property_name(i, p)
			var val = state.get_node_property_value(i, p)
			if prop == &"position":
				pos = val
			elif prop in [&"npc_id", &"mob_id", &"item_id"]:
				interesting = true
		if state.get_node_type(i) == &"Marker2D":
			interesting = true
		if node_name == "TownTiles":
			tiles_offset = pos
		# Só filhos diretos da raiz (path "./Nome").
		if interesting and path.count("/") == 1:
			points[node_name] = pos
	var problems := 0
	for node_name: String in points:
		var pos: Vector2 = points[node_name]
		for offset in [Vector2.ZERO, Vector2(MARGIN, 0), Vector2(-MARGIN, 0), Vector2(0, MARGIN), Vector2(0, -MARGIN)]:
			var hit := _solid_at(layers, pos + offset - tiles_offset)
			if hit != "":
				print("PROBLEMA: %s em %s encosta no tile '%s'" % [node_name, pos, hit])
				problems += 1
				break
		var floor_name := _floor_at(layers, pos - tiles_offset)
		if floor_name.begins_with("wood"):
			print("PROBLEMA: %s em %s está dentro de uma casa (piso '%s')" % [node_name, pos, floor_name])
			problems += 1
	print("%d pontos checados, %d problema(s)." % [points.size(), problems])
	tiles_root.free()
	quit(1 if problems > 0 else 0)

## Nome do tile com colisão nessa posição (local ao TownTiles), ou "".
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
