extends SceneTree
## Gera `scenes/world/town_tiles.tscn` (cidade + arredores pintados em 2
## TileMapLayers) e, se pedido, `assets/tiles/world_tileset.tres` (TileSet
## com colisão, compartilhado por todos os mapas).
##
## Rodar (na raiz do projeto, depois de `--import`):
##   godot --headless --path . --script res://tools/build_town_tiles.gd
##   godot --headless --path . --script res://tools/build_town_tiles.gd -- --tileset
## (o TileSet só é regravado com `--tileset` ou se ainda não existir).
##
## Layout: cidade murada no centro (zona segura, sem mobs) com portões
## abertos ao norte, sul e leste; estrada em anel por fora da muralha;
## floresta densa com clareiras (CLEARINGS) ligadas ao anel por trilhas —
## é nas clareiras que ficam os spawners de world_town.tscn. A clareira
## "graveyard" tem a escada da Cripta e a "cave" a entrada da Caverna.
##
## v7 parte 2: o mapa `town` foi aposentado. town_tiles.tscn agora é só a
## FONTE da cidade da Floresta, copiada para o overworld (sem deslocamento)
## por tools/build_overworld.gd — depois de mudar a cidade aqui, rode o
## build_overworld.gd de novo. Atenção: `--tileset` aqui recria o TileSet só
## com a source 0; rode depois `build_overworld.gd -- --tileset` para pôr a
## source 1 (biomas) de volta.
##
## ATENÇÃO: rodar de novo SOBRESCREVE town_tiles.tscn (perde pinturas feitas
## à mão no editor). Depois que o mapa for editado no editor, trate a cena
## como fonte da verdade e não rode mais este script — ou ajuste o layout
## aqui e regenere.
##
## O atlas `world_tiles.png` (arte PixelLab, rodada v6) é montado por
## tools/build_tiles_v6.py a partir de assets/tiles/src_v6/. Os nomes e
## coordenadas em TILES precisam bater com LAYOUT de lá.

const ATLAS_PATH := "res://assets/tiles/world_tiles.png"
const TILESET_PATH := "res://assets/tiles/world_tileset.tres"
const SCENE_PATH := "res://scenes/world/town_tiles.tscn"
const TILE := 32
const SOURCE_ID := 0

# nome -> [coords no atlas, tipo de colisão]. Colisão: "" = nenhuma,
# "full" = tile inteiro, "obj" = caixa menor (objetos: árvore, fonte...).
const TILES := {
	"grass_0": [Vector2i(0, 0), ""], "grass_1": [Vector2i(1, 0), ""],
	"grass_2": [Vector2i(2, 0), ""], "grass_flowers_red": [Vector2i(3, 0), ""],
	"grass_flowers_yellow": [Vector2i(4, 0), ""], "grass_flowers_blue": [Vector2i(5, 0), ""],
	"dirt_0": [Vector2i(6, 0), ""], "dirt_1": [Vector2i(7, 0), ""],
	"paving_0": [Vector2i(0, 1), ""], "paving_1": [Vector2i(1, 1), ""],
	"wood_0": [Vector2i(2, 1), ""], "wood_1": [Vector2i(3, 1), ""],
	"limestone": [Vector2i(4, 1), ""], "shallow_water": [Vector2i(5, 1), ""],
	"deep_water": [Vector2i(6, 1), "full"], "deep_water_1": [Vector2i(7, 1), "full"],
	"town_wall_0": [Vector2i(0, 2), "full"], "town_wall_1": [Vector2i(1, 2), "full"],
	"house_wall_0": [Vector2i(2, 2), "full"], "house_wall_1": [Vector2i(3, 2), "full"],
	"stone_wall_0": [Vector2i(4, 2), "full"], "stone_wall_1": [Vector2i(5, 2), "full"],
	"brick_gray_0": [Vector2i(6, 2), "full"], "brick_gray_1": [Vector2i(7, 2), "full"],
	"dungeon_floor_0": [Vector2i(0, 3), ""], "dungeon_floor_1": [Vector2i(1, 3), ""],
	"crypt_floor_0": [Vector2i(2, 3), ""], "crypt_floor_1": [Vector2i(3, 3), ""],
	"dungeon_wall_0": [Vector2i(4, 3), "full"], "dungeon_wall_1": [Vector2i(5, 3), "full"],
	"crypt_wall_0": [Vector2i(6, 3), "full"], "door_closed": [Vector2i(7, 3), "full"],
	"tree_0": [Vector2i(0, 4), "obj"], "tree_1": [Vector2i(1, 4), "obj"],
	"bush_0": [Vector2i(2, 4), ""], "bush_1": [Vector2i(3, 4), ""],
	"fountain": [Vector2i(4, 4), "obj"], "statue": [Vector2i(5, 4), "obj"],
	"crate": [Vector2i(6, 4), "obj"], "door_open": [Vector2i(7, 4), ""],
	"stump": [Vector2i(0, 5), "obj"], "torch": [Vector2i(1, 5), ""],
	"chest": [Vector2i(2, 5), "obj"], "dead_tree": [Vector2i(3, 5), "obj"],
}

# Mapa total (células): x -50..49, y -40..39 (3200 x 2560 px). A câmera é
# limitada a esta área pelo WorldManager.
const MAP_MIN := Vector2i(-50, -40)
const MAP_MAX := Vector2i(49, 39)
# Borda de árvores sem falhas (fecha o mapa).
const BORDER := 3
# Muralha (anel com colisão). Interior jogável: x -19..18, y -10..9.
const WALL_MIN := Vector2i(-20, -11)
const WALL_MAX := Vector2i(19, 10)
# Estrada em anel por fora da muralha (faixa de 2 tiles na borda deste ret.).
const RING_MIN := Vector2i(-23, -14)
const RING_MAX := Vector2i(22, 13)
# Praça central pavimentada.
const PLAZA_MIN := Vector2i(-7, -5)
const PLAZA_MAX := Vector2i(6, 4)
# Casas: [canto min, canto max (paredes inclusas), célula da porta].
const HOUSES := [
	[Vector2i(-9, -10), Vector2i(-4, -7), Vector2i(-6, -7)],
	[Vector2i(3, -10), Vector2i(8, -7), Vector2i(5, -7)],
	[Vector2i(3, 5), Vector2i(8, 8), Vector2i(5, 5)],
	[Vector2i(-8, 5), Vector2i(-3, 8), Vector2i(-5, 5)],
]
# Lago: água funda + anel raso (raso é andável).
const LAKE_DEEP_MIN := Vector2i(-17, -5)
const LAKE_DEEP_MAX := Vector2i(-14, -3)
# Clareiras na floresta: id -> [centro (célula), raio, ponto de chegada no
# anel (a trilha vai na horizontal a partir do centro e depois na vertical)].
const CLEARINGS := {
	"north": [Vector2i(0, -24), 6, Vector2i(0, -14)],
	"northeast": [Vector2i(26, -26), 6, Vector2i(21, -14)],
	"east": [Vector2i(34, 0), 7, Vector2i(22, 0)],
	"southeast": [Vector2i(28, 24), 6, Vector2i(21, 13)],
	"south": [Vector2i(0, 24), 6, Vector2i(0, 13)],
	"southwest": [Vector2i(-28, 24), 6, Vector2i(-22, 13)],
	"west": [Vector2i(-35, 2), 6, Vector2i(-22, 2)],
	"graveyard": [Vector2i(-30, -25), 7, Vector2i(-22, -14)],
	# A caverna fica mais longe: a trilha sai da clareira nordeste.
	"cave": [Vector2i(40, -33), 5, Vector2i(26, -26)],
}
# Pontos que precisam ficar livres de árvores/objetos dentro da cidade
# (NPCs e PlayerSpawn de world_town.tscn, em pixels). Raio em células.
const KEEP_CLEAR_PX := [
	Vector2(0, 0), Vector2(-180, -60), Vector2(180, 60), Vector2(-320, 20),
	Vector2(80, -170), Vector2(-40, 170), Vector2(300, 90),
]
const KEEP_CLEAR_RADIUS := 3

var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.seed = 20261221
	var err := OK
	if "--tileset" in OS.get_cmdline_user_args() or not ResourceLoader.exists(TILESET_PATH):
		err = ResourceSaver.save(_build_tileset(), TILESET_PATH)
		if err != OK:
			push_error("Falha ao salvar TileSet: %d" % err)
			quit(1)
			return
		print("TileSet regravado: %s" % TILESET_PATH)
	var tileset: TileSet = load(TILESET_PATH)
	var root := _build_scene(tileset)
	var packed := PackedScene.new()
	packed.pack(root)
	err = ResourceSaver.save(packed, SCENE_PATH)
	if err != OK:
		push_error("Falha ao salvar cena: %d" % err)
		quit(1)
		return
	print("OK: %s gerado." % SCENE_PATH)
	root.free()
	quit(0)

func _build_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)  # layer 1 = "World"
	ts.set_physics_layer_collision_mask(0, 0)
	# Custom data "name" ajuda a identificar o tile no inspector do editor.
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, "name")
	ts.set_custom_data_layer_type(0, TYPE_STRING)
	var src := TileSetAtlasSource.new()
	src.texture = load(ATLAS_PATH)
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, SOURCE_ID)
	var h := TILE / 2.0
	for tile_name: String in TILES:
		var coords: Vector2i = TILES[tile_name][0]
		var col: String = TILES[tile_name][1]
		src.create_tile(coords)
		var data := src.get_tile_data(coords, 0)
		data.set_custom_data("name", tile_name)
		if col == "full":
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]))
		elif col == "obj":
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(-11, -8), Vector2(11, -8), Vector2(11, 14), Vector2(-11, 14)]))
	return ts

func _build_scene(tileset: TileSet) -> Node2D:
	var root := Node2D.new()
	root.name = "TownTiles"
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = tileset
	var objects := TileMapLayer.new()
	objects.name = "Objects"
	objects.tile_set = tileset
	# Contrato do minimapa: o chão de cada mapa fica no grupo
	# "minimap_ground" (persistente na cena).
	ground.add_to_group("minimap_ground", true)
	root.add_child(ground)
	root.add_child(objects)
	ground.owner = root
	objects.owner = root
	_paint(ground, objects)
	return root

func _put(layer: TileMapLayer, cell: Vector2i, tile_name: String) -> void:
	layer.set_cell(cell, SOURCE_ID, TILES[tile_name][0])

func _pick(names: Array, weights: Array) -> String:
	var total := 0.0
	for w in weights:
		total += w
	var r := _rng.randf() * total
	for i in names.size():
		r -= weights[i]
		if r <= 0.0:
			return names[i]
	return names[-1]

func _in_rect(c: Vector2i, a: Vector2i, b: Vector2i) -> bool:
	return c.x >= a.x and c.x <= b.x and c.y >= a.y and c.y <= b.y

func _is_road(c: Vector2i) -> bool:
	var inside := _in_rect(c, WALL_MIN + Vector2i.ONE, WALL_MAX - Vector2i.ONE)
	if not inside:
		return false
	# Estrada leste-oeste (para antes do lago) e norte-sul, 2 tiles de largura.
	if (c.y == -1 or c.y == 0) and c.x >= -12:
		return true
	if c.x == -1 or c.x == 0:
		return true
	return false

func _gate_cells() -> Array[Vector2i]:
	return [Vector2i(-1, WALL_MIN.y), Vector2i(0, WALL_MIN.y),
		Vector2i(-1, WALL_MAX.y), Vector2i(0, WALL_MAX.y),
		Vector2i(WALL_MAX.x, -1), Vector2i(WALL_MAX.x, 0)]

## Estrada em anel (faixa de 2 tiles) + trechos portão -> anel.
func _is_outer_road(c: Vector2i) -> bool:
	if _in_rect(c, RING_MIN, RING_MAX) and not _in_rect(c, RING_MIN + Vector2i(2, 2), RING_MAX - Vector2i(2, 2)):
		return true
	# Portões norte/sul (x -1..0) e leste (y -1..0) até o anel.
	if _in_rect(c, Vector2i(-1, RING_MIN.y), Vector2i(0, WALL_MIN.y)):
		return true
	if _in_rect(c, Vector2i(-1, WALL_MAX.y), Vector2i(0, RING_MAX.y)):
		return true
	if _in_rect(c, Vector2i(WALL_MAX.x, -1), Vector2i(RING_MAX.x, 0)):
		return true
	return false

## Trilha 2 tiles de largura: horizontal de `a` até x de `b`, depois vertical.
func _on_path(c: Vector2i, a: Vector2i, b: Vector2i) -> bool:
	var x0 := mini(a.x, b.x)
	var x1 := maxi(a.x, b.x)
	if c.x >= x0 and c.x <= x1 + 1 and (c.y == a.y or c.y == a.y + 1):
		return true
	var y0 := mini(a.y, b.y)
	var y1 := maxi(a.y, b.y)
	return c.y >= y0 and c.y <= y1 + 1 and (c.x == b.x or c.x == b.x + 1)

## Id da clareira que contém a célula ("" se nenhuma).
func _clearing_at(c: Vector2i) -> String:
	for id: String in CLEARINGS:
		var center: Vector2i = CLEARINGS[id][0]
		var r: int = CLEARINGS[id][1]
		if Vector2(c - center).length() <= r + 0.3:
			return id
	return ""

func _is_trail(c: Vector2i) -> bool:
	for id: String in CLEARINGS:
		if _on_path(c, CLEARINGS[id][0], CLEARINGS[id][2]):
			return true
	return false

## Arredores: anel, trilhas, clareiras e floresta.
func _paint_outside(ground: TileMapLayer, objects: TileMapLayer, c: Vector2i) -> void:
	var border := c.x < MAP_MIN.x + BORDER or c.x > MAP_MAX.x - BORDER \
		or c.y < MAP_MIN.y + BORDER or c.y > MAP_MAX.y - BORDER
	if border:
		_put(ground, c, _pick(["grass_0", "grass_1", "grass_2"], [5, 3, 2]))
		_put(objects, c, _pick(["tree_0", "tree_1"], [1, 1]))
		return
	if _is_outer_road(c) or _is_trail(c):
		_put(ground, c, _pick(["dirt_0", "dirt_1"], [3, 1]))
		return
	var clearing := _clearing_at(c)
	if clearing == "graveyard":
		_put(ground, c, _pick(["grass_2", "grass_1", "dirt_1"], [6, 3, 1]))
		return
	if clearing == "cave":
		_put(ground, c, _pick(["dirt_0", "dirt_1", "limestone"], [3, 2, 1]))
		return
	if clearing != "":
		_put(ground, c, _pick(
			["grass_0", "grass_1", "grass_2", "grass_flowers_red", "grass_flowers_yellow", "grass_flowers_blue"],
			[40, 25, 15, 3, 3, 3]))
		return
	_put(ground, c, _pick(["grass_0", "grass_1", "grass_2"], [5, 3, 2]))
	# Faixa limpa de 1 tile entre a muralha e o anel.
	if _in_rect(c, RING_MIN + Vector2i(2, 2), RING_MAX - Vector2i(2, 2)):
		return
	# Floresta: densa, com algumas falhas e arbustos (arbusto não colide).
	if _rng.randf() < 0.62:
		_put(objects, c, _pick(["tree_0", "tree_1", "bush_0", "dead_tree"], [6, 6, 2, 1]))

## Decoração especial das clareiras (lápides no cemitério da cripta, rochas
## em volta da caverna).
func _decorate_clearings(objects: TileMapLayer) -> void:
	var g: Vector2i = CLEARINGS["graveyard"][0]
	for off: Vector2i in [Vector2i(-4, -4), Vector2i(4, -4), Vector2i(-5, 1), Vector2i(5, 2), Vector2i(-2, 5)]:
		_put(objects, g + off, "statue")
	for off: Vector2i in [Vector2i(-6, -2), Vector2i(6, -2), Vector2i(0, -6)]:
		_put(objects, g + off, "dead_tree")
	var cv: Vector2i = CLEARINGS["cave"][0]
	for x in range(-3, 4):
		_put(objects, cv + Vector2i(x, -3), "stump" if absi(x) == 3 else "dead_tree")

func _keep_clear(c: Vector2i) -> bool:
	for p: Vector2 in KEEP_CLEAR_PX:
		var pc := Vector2i(floori(p.x / TILE), floori(p.y / TILE))
		if absi(pc.x - c.x) <= KEEP_CLEAR_RADIUS and absi(pc.y - c.y) <= KEEP_CLEAR_RADIUS:
			return true
	return false

func _paint(ground: TileMapLayer, objects: TileMapLayer) -> void:
	var house_cells := {}
	for h: Array in HOUSES:
		for x in range(h[0].x, h[1].x + 1):
			for y in range(h[0].y, h[1].y + 1):
				house_cells[Vector2i(x, y)] = true
	var lake_shallow_min: Vector2i = LAKE_DEEP_MIN - Vector2i.ONE
	var lake_shallow_max: Vector2i = LAKE_DEEP_MAX + Vector2i.ONE

	for x in range(MAP_MIN.x, MAP_MAX.x + 1):
		for y in range(MAP_MIN.y, MAP_MAX.y + 1):
			var c := Vector2i(x, y)
			var inside := _in_rect(c, WALL_MIN + Vector2i.ONE, WALL_MAX - Vector2i.ONE)
			var on_wall := _in_rect(c, WALL_MIN, WALL_MAX) and not inside
			# --- chão base
			if on_wall:
				_put(ground, c, _pick(["town_wall_0", "town_wall_1"], [3, 1]))
				continue
			if not inside:
				_paint_outside(ground, objects, c)
				continue
			if house_cells.has(c):
				continue  # pintado abaixo
			if _in_rect(c, LAKE_DEEP_MIN, LAKE_DEEP_MAX):
				_put(ground, c, _pick(["deep_water", "deep_water_1"], [3, 1]))
				continue
			if _in_rect(c, lake_shallow_min, lake_shallow_max):
				_put(ground, c, "shallow_water")
				continue
			if _in_rect(c, PLAZA_MIN, PLAZA_MAX):
				_put(ground, c, _pick(["paving_0", "paving_1"], [3, 1]))
				continue
			if _is_road(c):
				_put(ground, c, _pick(["dirt_0", "dirt_1"], [3, 1]))
				continue
			_put(ground, c, _pick(
				["grass_0", "grass_1", "grass_2", "grass_flowers_red", "grass_flowers_yellow", "grass_flowers_blue"],
				[50, 25, 15, 2, 2, 2]))
			# Decoração esparsa dentro da cidade, longe de spawns/NPCs e da praça.
			if _keep_clear(c) or _in_rect(c, PLAZA_MIN - Vector2i(2, 2), PLAZA_MAX + Vector2i(2, 2)):
				continue
			var r := _rng.randf()
			if r < 0.05:
				_put(objects, c, _pick(["tree_0", "tree_1"], [1, 1]))
			elif r < 0.09:
				_put(objects, c, _pick(["bush_0", "bush_1"], [1, 1]))

	# Portões abertos nas pontas das estradas (norte, sul, leste): sem
	# colisão, ligam a cidade ao anel externo.
	for c: Vector2i in _gate_cells():
		_put(ground, c, "door_open")

	# Casas: parede de tijolo + piso de madeira + porta aberta + móveis.
	for h: Array in HOUSES:
		var a: Vector2i = h[0]
		var b: Vector2i = h[1]
		var door: Vector2i = h[2]
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				var c := Vector2i(x, y)
				var edge := x == a.x or x == b.x or y == a.y or y == b.y
				if edge and c != door:
					_put(ground, c, _pick(["house_wall_0", "house_wall_1"], [2, 1]))
				else:
					_put(ground, c, _pick(["wood_0", "wood_1"], [1, 1]))
		_put(objects, door, "door_open")
		_put(objects, Vector2i(a.x + 1, a.y + 1), "crate")
		_put(objects, Vector2i(b.x - 1, a.y + 1), "chest")

	_decorate_clearings(objects)

	# Fonte e estátuas na praça (fora do spawn do player em 0,0).
	_put(objects, Vector2i(-1, -4), "fountain")
	_put(objects, Vector2i(-7, 4), "statue")
	_put(objects, Vector2i(6, 4), "statue")
