extends SceneTree
## Gera os tiles das dungeons: `scenes/world/crypt_tiles.tscn` e
## `scenes/world/cave_tiles.tscn` (2 TileMapLayers: Ground + Objects),
## usando o TileSet compartilhado `assets/tiles/world_tileset.tres`.
##
## Rodar (na raiz do projeto, depois de `--import`):
##   godot --headless --path . --script res://tools/build_dungeons.gd
##   godot --headless --path . --script res://tools/build_dungeons.gd -- crypt
##
## Só os TILES são gerados. Spawners, baú, escadas (MapExit) e spawn points
## ficam em `scenes/world/world_<id>.tscn`, posicionados à mão nas salas
## abaixo (centro da célula em px = célula * 32 + 16). Depois de mexer no
## layout, rode `tools/check_tile_collisions.gd` para conferir que nada
## ficou dentro de parede.
##
## Layout: o retângulo inteiro começa como parede; salas e corredores são
## escavados. Salas da cripta são retangulares; as da caverna, elípticas
## com borda irregular. Corredores = polilinhas (segmentos retos) de 3 tiles
## de largura.

const TILESET_PATH := "res://assets/tiles/world_tileset.tres"
const SOURCE_ID := 0

# Mesmo layout do atlas (ver tools/build_town_tiles.gd → TILES).
const T := {
	"dirt_0": Vector2i(6, 0), "dirt_1": Vector2i(7, 0),
	"limestone": Vector2i(4, 1),
	"stone_wall_0": Vector2i(4, 2), "stone_wall_1": Vector2i(5, 2),
	"brick_gray_0": Vector2i(6, 2), "brick_gray_1": Vector2i(7, 2),
	"dungeon_floor_0": Vector2i(0, 3), "dungeon_floor_1": Vector2i(1, 3),
	"crypt_floor_0": Vector2i(2, 3), "crypt_floor_1": Vector2i(3, 3),
	"dungeon_wall_0": Vector2i(4, 3), "dungeon_wall_1": Vector2i(5, 3),
	"crypt_wall_0": Vector2i(6, 3),
	"statue": Vector2i(5, 4), "crate": Vector2i(6, 4),
	"stump": Vector2i(0, 5), "torch": Vector2i(1, 5),
}

const DUNGEONS := {
	"crypt": {
		"scene": "res://scenes/world/crypt_tiles.tscn",
		"root_name": "CryptTiles",
		"size": Vector2i(60, 40),
		"seed": 1301,
		"room_shape": "rect",
		"floor": [["crypt_floor_0", "crypt_floor_1"], [3, 1]],
		# brick_gray_1 = nicho com caveira: raro (~3% das paredes; v6 QA).
		# Só os pesos mudam: o _pick sorteia 1 randf por célula do mesmo
		# jeito, então chão, tochas e colisão saem idênticos.
		"wall": [["crypt_wall_0", "brick_gray_0", "brick_gray_1"], [6, 1.75, 0.25]],
		"torch_chance": 0.18,
		"corner_decor": "statue",
		# [min, max] inclusivos (células). 0 = entrada, último = chefe.
		"rooms": [
			[Vector2i(2, 16), Vector2i(11, 23)],
			[Vector2i(17, 4), Vector2i(28, 12)],
			[Vector2i(17, 27), Vector2i(28, 35)],
			[Vector2i(33, 15), Vector2i(44, 24)],
			[Vector2i(49, 3), Vector2i(57, 12)],
			[Vector2i(48, 24), Vector2i(58, 37)],
		],
		"corridors": [
			[Vector2i(11, 19), Vector2i(14, 19), Vector2i(14, 8), Vector2i(17, 8)],
			[Vector2i(14, 19), Vector2i(14, 31), Vector2i(17, 31)],
			[Vector2i(28, 8), Vector2i(31, 8), Vector2i(31, 17), Vector2i(33, 17)],
			[Vector2i(28, 31), Vector2i(31, 31), Vector2i(31, 22), Vector2i(33, 22)],
			[Vector2i(44, 19), Vector2i(46, 19), Vector2i(46, 7), Vector2i(49, 7)],
			[Vector2i(53, 12), Vector2i(53, 24)],
		],
	},
	"cave": {
		"scene": "res://scenes/world/cave_tiles.tscn",
		"root_name": "CaveTiles",
		"size": Vector2i(80, 50),
		"seed": 2207,
		"room_shape": "ellipse",
		"floor": [["dirt_0", "dirt_1", "limestone"], [8, 3, 1]],
		"wall": [["dungeon_wall_0", "dungeon_wall_1"], [10, 1]],
		"torch_chance": 0.06,
		"corner_decor": "crate",
		"rooms": [
			[Vector2i(2, 20), Vector2i(12, 29)],
			[Vector2i(18, 4), Vector2i(31, 15)],
			[Vector2i(18, 33), Vector2i(31, 45)],
			[Vector2i(37, 18), Vector2i(49, 31)],
			[Vector2i(55, 3), Vector2i(67, 14)],
			[Vector2i(55, 35), Vector2i(67, 46)],
			[Vector2i(69, 17), Vector2i(78, 33)],
		],
		"corridors": [
			[Vector2i(10, 24), Vector2i(15, 24), Vector2i(15, 9), Vector2i(20, 9)],
			[Vector2i(15, 24), Vector2i(15, 39), Vector2i(20, 39)],
			[Vector2i(29, 9), Vector2i(34, 9), Vector2i(34, 21), Vector2i(39, 21)],
			[Vector2i(29, 39), Vector2i(34, 39), Vector2i(34, 28), Vector2i(39, 28)],
			[Vector2i(47, 24), Vector2i(52, 24), Vector2i(52, 8), Vector2i(57, 8)],
			[Vector2i(52, 24), Vector2i(52, 40), Vector2i(57, 40)],
			[Vector2i(65, 8), Vector2i(73, 8), Vector2i(73, 19)],
			[Vector2i(65, 40), Vector2i(73, 40), Vector2i(73, 31)],
		],
	},
}

var _rng := RandomNumberGenerator.new()

func _init() -> void:
	var only := OS.get_cmdline_user_args()
	var tileset: TileSet = load(TILESET_PATH)
	for id: String in DUNGEONS:
		if not only.is_empty() and not (id in only):
			continue
		var def: Dictionary = DUNGEONS[id]
		_rng.seed = int(def["seed"])
		var root := _build(def, tileset)
		var packed := PackedScene.new()
		packed.pack(root)
		var err := ResourceSaver.save(packed, def["scene"])
		root.free()
		if err != OK:
			push_error("Falha ao salvar %s: %d" % [def["scene"], err])
			quit(1)
			return
		print("OK: %s gerado." % def["scene"])
	quit(0)

func _build(def: Dictionary, tileset: TileSet) -> Node2D:
	var root := Node2D.new()
	root.name = def["root_name"]
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = tileset
	ground.add_to_group("minimap_ground", true)
	var objects := TileMapLayer.new()
	objects.name = "Objects"
	objects.tile_set = tileset
	root.add_child(ground)
	root.add_child(objects)
	ground.owner = root
	objects.owner = root
	_paint(def, ground, objects)
	return root

func _put(layer: TileMapLayer, cell: Vector2i, tile_name: String) -> void:
	layer.set_cell(cell, SOURCE_ID, T[tile_name])

func _pick(spec: Array) -> String:
	var names: Array = spec[0]
	var weights: Array = spec[1]
	var total := 0.0
	for w in weights:
		total += w
	var r := _rng.randf() * total
	for i in names.size():
		r -= weights[i]
		if r <= 0.0:
			return names[i]
	return names[-1]

func _paint(def: Dictionary, ground: TileMapLayer, objects: TileMapLayer) -> void:
	var size: Vector2i = def["size"]
	var cells := {}  # Vector2i -> true
	for room: Array in def["rooms"]:
		var a: Vector2i = room[0]
		var b: Vector2i = room[1]
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				if def["room_shape"] == "ellipse":
					var cx := (a.x + b.x) / 2.0
					var cy := (a.y + b.y) / 2.0
					var rx := (b.x - a.x) / 2.0 + 0.5
					var ry := (b.y - a.y) / 2.0 + 0.5
					var d := pow((x - cx) / rx, 2) + pow((y - cy) / ry, 2)
					if d + _rng.randf_range(-0.15, 0.1) > 1.0:
						continue
				cells[Vector2i(x, y)] = true
	for poly: Array in def["corridors"]:
		for i in range(poly.size() - 1):
			_carve_segment(cells, poly[i], poly[i + 1])
	# Chão / parede.
	for x in range(size.x):
		for y in range(size.y):
			var c := Vector2i(x, y)
			if cells.has(c):
				_put(ground, c, _pick(def["floor"]))
			else:
				_put(ground, c, _pick(def["wall"]))
	# Tochas na parede logo acima de chão (só visual, sem colisão).
	for x in range(size.x):
		for y in range(size.y - 1):
			var c := Vector2i(x, y)
			if not cells.has(c) and cells.has(c + Vector2i.DOWN) and _rng.randf() < float(def["torch_chance"]):
				_put(objects, c, "torch")
	# Decoração nos cantos das salas (exceto entrada e sala do chefe).
	var rooms: Array = def["rooms"]
	for i in range(1, rooms.size() - 1):
		var a: Vector2i = rooms[i][0]
		var b: Vector2i = rooms[i][1]
		for corner: Vector2i in [a + Vector2i(1, 1), Vector2i(b.x - 1, a.y + 1), Vector2i(a.x + 1, b.y - 1), b - Vector2i(1, 1)]:
			if cells.has(corner) and _all_floor_around(cells, corner):
				_put(objects, corner, def["corner_decor"])

func _all_floor_around(cells: Dictionary, c: Vector2i) -> bool:
	# Só decora se a célula tem chão nos 4 vizinhos (não fecha passagem
	# estreita na borda irregular da caverna).
	for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if not cells.has(c + d):
			return false
	return true

## Escava um segmento reto (horizontal ou vertical) de 3 tiles de largura.
func _carve_segment(cells: Dictionary, a: Vector2i, b: Vector2i) -> void:
	var x0 := mini(a.x, b.x)
	var x1 := maxi(a.x, b.x)
	var y0 := mini(a.y, b.y)
	var y1 := maxi(a.y, b.y)
	for x in range(x0 - 1, x1 + 2):
		for y in range(y0 - 1, y1 + 2):
			cells[Vector2i(x, y)] = true
