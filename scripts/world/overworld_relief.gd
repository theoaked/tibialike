extends Node2D
## Apresentação do overworld. Lê as camadas mestras mesmo nas bordas dos
## chunks. A física e o minimapa continuam usando as células originais.
const ATLAS := preload("res://assets/tiles/relief.png")
const HOUSES := preload("res://assets/tiles/houses.png")
## Colunas de build_houses.py. Cada planta cobre inclusive a porta e as
## quinas. A abertura está na mesma célula usada por Grid.
const ENTRIES := [Vector2i(0,1), Vector2i(0,2), Vector2i(4,2), Vector2i(4,2),
	Vector2i(2,0), Vector2i(3,0), Vector2i(2,3), Vector2i(3,3)]
const WING := 2
const OUTWARD := [Vector2i.LEFT, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.RIGHT,
	Vector2i.UP, Vector2i.UP, Vector2i.DOWN, Vector2i.DOWN]
const HOUSE_WALLS := ["house_wall", "adobe_wall", "timber_wall"]
# Ordem das linhas de build_houses.py, repetida para o segundo acabamento.
const HOUSE_BIOMES := ["forest", "desert", "snow", "plains"]
const CORNER_UV := [Vector2.ZERO, Vector2(0,64), Vector2(0,128), Vector2.ZERO]
const WORLD := preload("res://assets/tiles/world_tiles.png")
const BIOMES := preload("res://assets/tiles/biome_tiles.png")
const STYLES := {
	"town_wall": 0, "stone_wall": 0,
	"sandstone_wall": 2, "snow_stone_wall": 4,
}
const TREES := {
	"tree_0": 0, "tree_1": 1, "tall_tree_0": 2, "tall_tree_1": 3,
	"pine_snow_0": 4, "pine_snow_1": 5, "fountain": 6,
}
const DETAILS := {"well": 0, "signpost": 1, "bush_0": 2, "bush_1": 3}
var ground: TileMapLayer
var objects: TileMapLayer
var _area := Rect2i()
var _rows: Array[Node2D] = []
var _walls := {}
var _houses := {}
var _doors := {}
var _passages := {}
var _props := {}
var _edges_by_cell := {}
var _accents := {}
var _stalls := {}
var _floor := Node2D.new()
var _door_fronts := Node2D.new()
const SIDES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

func setup(tiles: Node) -> void:
	add_to_group("overworld_relief")
	ground = tiles.get_node("Ground")
	objects = tiles.get_node("Objects")
	_index_houses()
	# Só o desenho de Objects é substituído. O streamer copia self_modulate.
	objects.self_modulate.a = 0.0
	y_sort_enabled = true
	_floor.z_index = -1
	_floor.draw.connect(_draw_floor)
	add_child(_floor)
	_door_fronts.z_index = 1
	_door_fronts.draw.connect(_draw_door_fronts)
	add_child(_door_fronts)
	for npc in tiles.get_parent().get_children():
		if not npc is NPC:
			continue
		var counter := ground.local_to_map(npc.position) + Vector2i.DOWN
		if _tile(objects, counter) == "market_stall":
			npc.name_label.position.y = -59
			_stalls[counter] = 6 if npc.shop_id.get_slice("_", 1) in ["forja", "armas"] else 7
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_delta: float) -> void:
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	var cells := Rect2i(Vector2i((view.position / 32).floor()), Vector2i((view.size / 32).ceil()) + Vector2i.ONE)
	if not _area.encloses(cells.grow(2)) or _area.size.x > cells.size.x + 20:
		_area = cells.grow(7)
		_refresh()

func _tile(layer: TileMapLayer, cell: Vector2i) -> String:
	var data := layer.get_cell_tile_data(cell)
	return String(data.get_custom_data("name")) if data else ""

func _index_houses() -> void:
	# As portas das muralhas ficam no chão. As residências têm uma
	# entrada em Objects. Um vão sempre tem piso por dentro e rua por fora.
	for door in objects.get_used_cells_by_id(0, Vector2i(7, 4)):
		var found := false
		for plan in ENTRIES.size():
			var normal: Vector2i = OUTWARD[plan]
			if not _tile(ground, door - normal).begins_with("wood_"):
				continue
			var origin: Vector2i = door - ENTRIES[plan]
			var width := 5 if plan < 4 else 6
			var material := _tile(ground, origin).trim_suffix("_0").trim_suffix("_1")
			if material not in HOUSE_WALLS:
				continue
			var corners := [Vector2i(width-1,0), Vector2i(0,3), Vector2i(width-1,3)]
			if plan == WING:
				corners.append_array([Vector2i(2,5), Vector2i(4,5)])
			var matched := true
			for offset: Vector2i in corners:
				if not _tile(ground, origin + offset).begins_with(material):
					matched = false
					break
			if matched:
				# Mesmo tile de colisão na floresta e na planície. A região
				# decide a arquitetura e a posição mantém o acabamento estável.
				var region := WorldRegions.region_at("overworld", door)
				var biome := HOUSE_BIOMES.find(WorldRegions.biome(region))
				# As portas opostas de uma aldeia ficam a seis células uma
				# da outra. Alternar por lote mantém os dois estilos na praça.
				var finish := (floori(door.x / 6.0) + floori(door.y / 8.0)) & 1
				var style := maxi(biome, 0) + finish * HOUSE_BIOMES.size()
				_houses[origin] = Rect2(plan * 192, style * 192, width * 32, 192 if plan == WING else 128)
				_doors[door] = normal
				for cell in [door - normal, door, door + normal]:
					_passages[cell] = door
				found = true
				break
		if not found:
			push_warning("Planta de casa desconhecida na entrada %s" % door)

func doorway_offset(world_position: Vector2) -> Vector2:
	# A escada recua para cima e para a esquerda. Acompanhar a projeção
	# só no desenho, voltando ao centro da grade nos dois extremos do passo.
	var pos := ground.to_local(world_position)
	var cell := ground.local_to_map(pos)
	if not _passages.has(cell):
		return Vector2.ZERO
	var door: Vector2i = _passages[cell]
	var delta := pos - ground.map_to_local(door)
	var normal: Vector2i = _doors[door]
	var lateral := normal.x != 0
	var depth := delta.x if lateral else delta.y
	var weight := smoothstep(-32.0, -6.0, depth) * (1.0 - smoothstep(4.0, 32.0, depth))
	var offset := Vector2(0, -8) if lateral else Vector2(-16, -4)
	return (offset * weight).round()

func _piece(canvas: Node2D, p: Vector2, col: int, row: int) -> void:
	canvas.draw_texture_rect_region(ATLAS, Rect2(p - Vector2(16, 16), Vector2(64, 64)),
		Rect2(col * 64, row * 64, 64, 64))

func _edges(cell: Vector2i, key: String) -> void:
	for side in 4:
		var other := _tile(ground, cell + SIDES[side])
		var kind := -1
		match key:
			"dirt", "road_dirt":
				if other.begins_with("grass_"):
					kind = 0
				elif other.begins_with("plains_"):
					kind = 1
				elif other.begins_with("desert_sand") or other == "dune_ridge":
					kind = 6
			"snow_path":
				if other in ["snow_0", "snow_1", "snow_2", "ice_0"]:
					kind = 5
			"sea_shallow", "oasis_water":
				if other in ["sand_0", "sand_1", "beach_sand", "desert_sand_0", "desert_sand_1", "desert_sand_2", "dune_ridge"]:
					kind = 7
			"shallow_water":
				if other.begins_with("grass_"):
					kind = 2
			"deep_water", "sea_deep":
				if other in ["shallow_water", "sea_shallow"]:
					kind = 3
			"paving", "road_cobble", "sandstone_floor":
				if not other.begins_with(key):
					kind = 4
		if kind >= 0:
			var variant := hash(cell) & 3
			_floor.draw_texture_rect_region(ATLAS, Rect2(Vector2(cell * 32), Vector2(32, 32)),
				Rect2(kind * 32 + (variant % 2) * 256, 1280 + (variant >> 1) * 128 + side * 32, 32, 32))

func _refresh() -> void:
	_walls.clear()
	_props.clear()
	_edges_by_cell.clear()
	_accents.clear()
	for y in range(_area.position.y, _area.end.y):
		for x in range(_area.position.x, _area.end.x):
			var cell := Vector2i(x, y)
			var key := _tile(ground, cell).trim_suffix("_0").trim_suffix("_1")
			if STYLES.has(key):
				_walls[cell] = STYLES[key]
			elif key in ["paving", "road_cobble", "sandstone_floor", "snow_path", "dirt", "road_dirt", "shallow_water", "deep_water", "sea_deep", "sea_shallow", "oasis_water"]:
				_edges_by_cell[cell] = key
			elif key == "door_open":
				_props[cell] = key
			var prop := _tile(objects, cell)
			if prop == "door_open":
				continue
			if not prop.is_empty():
				_props[cell] = prop
			elif (hash(cell) & 7) == 0:
				match key:
					"grass", "grass_2", "forest_floor", "plains_grass", "plains_grass_2":
						_accents[cell] = (hash(cell) >> 4) & 1
					"road_dirt", "dirt", "desert_sand", "desert_sand_2", "sand":
						if (hash(cell) & 8) == 0:
							_accents[cell] = 2
					"road_cobble", "paving", "sandstone_floor":
						_accents[cell] = 3
					"shallow_water", "oasis_water":
						_accents[cell] = 4
					"snow", "snow_2", "snow_path":
						_accents[cell] = 5
	# Uma fileira por altura visível, reutilizada ao andar ou trocar o zoom.
	while _rows.size() < _area.size.y:
		var row := Node2D.new()
		row.draw.connect(_draw_row.bind(row))
		_rows.append(row)
		add_child(row)
	for i in _rows.size():
		var row := _rows[i]
		row.visible = i < _area.size.y
		row.position.y = (_area.position.y + i) * 32 + 15
		row.queue_redraw()
	_floor.queue_redraw()
	_door_fronts.queue_redraw()

func _draw_door_fronts() -> void:
	# A ombreira e a lanterna encobrem só os pixels que cruzam a parede.
	# O recorte é fixo, inclusive entre dois passos da grade.
	for origin: Vector2i in _houses:
		var src: Rect2 = _houses[origin]
		var plan := int(src.position.x / 192)
		var cell: Vector2i = origin + ENTRIES[plan]
		if _area.has_point(cell):
			_door_fronts.draw_texture_rect_region(HOUSES, Rect2(Vector2(cell * 32), Vector2(32,32)),
				Rect2(plan * 32, src.position.y + 160, 32, 32))

func _draw_floor() -> void:
	# Os cantos de fora da projeção deixam ver o terreno circundante.
	for origin: Vector2i in _houses:
		var src: Rect2 = _houses[origin]
		var bounds := Rect2i(origin, Vector2i(src.size / 32))
		if not _area.intersects(bounds):
			continue
		var biome := int(src.position.y / 192) % HOUSE_BIOMES.size()
		var base := WORLD if biome == 0 else BIOMES
		var uv: Vector2 = CORNER_UV[biome]
		var corners := [Vector2i(bounds.end.x-1, origin.y), origin + Vector2i(0,3)]
		if bounds.size.y == 6:
			corners.append(origin + Vector2i(2,5))
		for cell: Vector2i in corners:
			_floor.draw_texture_rect_region(base, Rect2(Vector2(cell*32), Vector2(32,32)), Rect2(uv, Vector2(32,32)))
	for cell: Vector2i in _accents:
		var seed_value := hash(cell)
		var offset := Vector2((seed_value >> 8) % 10 - 5, (seed_value >> 12) % 10 - 5)
		var width := -32 if seed_value & 64 else 32
		_floor.draw_texture_rect_region(ATLAS, Rect2(Vector2(cell * 32) + offset, Vector2(width, 32)),
			Rect2(_accents[cell] * 32, 512, 32, 32))
	for cell: Vector2i in _edges_by_cell:
		_edges(cell, _edges_by_cell[cell])
	for door: Vector2i in _doors:
		var normal: Vector2i = _doors[door]
		var cell := door + normal
		if _area.has_point(cell):
			var direction := SIDES.find(normal)
			_floor.draw_texture_rect_region(HOUSES, Rect2(Vector2(cell * 32), Vector2(32,32)),
				Rect2(direction * 32, 128, 32, 32))
	if _area.has_point(Vector2i.ZERO) and _tile(ground, Vector2i.ZERO).begins_with("paving"):
		_floor.draw_texture_rect_region(ATLAS, Rect2(-64, -64, 128, 128), Rect2(384, 512, 128, 128))
	# A variação de luz é ancorada no mundo. Não muda ao rolar a câmera.
	for y in range(floori(_area.position.y / 16.0), ceili(_area.end.y / 16.0)):
		for x in range(floori(_area.position.x / 16.0), ceili(_area.end.x / 16.0)):
			_floor.draw_texture_rect_region(ATLAS, Rect2(x * 512, y * 512, 512, 512), Rect2(0, 768, 512, 512))
	for cell: Vector2i in _walls:
		_piece(_floor, Vector2(cell * 32), 0, 7)
	for origin: Vector2i in _houses:
		var src: Rect2 = _houses[origin]
		var target := Rect2(Vector2(origin * 32), src.size)
		if not target.intersects(Rect2(_area.position * 32, _area.size * 32)):
			continue
		# A sombra acompanha os recuos da fachada, inclusive no anexo em L.
		var shadow := Rect2(target.position + Vector2(7,8), target.size)
		_floor.draw_texture_rect_region(HOUSES, shadow, src, Color(0.08,0.06,0.14,0.28))
		_floor.draw_texture_rect_region(HOUSES, target, src)
	for cell: Vector2i in _props:
		var prop: String = _props[cell]
		if prop != "door_open":
			_piece(_floor, Vector2(cell * 32), 1 if TREES.has(prop) else 2 if _large(prop) else 3, 7)

func _draw_row(row: Node2D) -> void:
	var y := floori(row.position.y / 32.0)
	row.draw_set_transform(-row.position)
	for x in range(_area.position.x, _area.end.x):
		var cell := Vector2i(x, y)
		if _walls.has(cell):
			_wall(row, cell, _walls)
	for x in range(_area.position.x, _area.end.x):
		var cell := Vector2i(x, y)
		if not _props.has(cell):
			continue
		var p := Vector2(cell * 32)
		var prop: String = _props[cell]
		if TREES.has(prop):
			var col: int = TREES[prop]
			if col < 4 and hash(cell) & 1:
				col = (col + 2) % 4
			_piece(row, p, col, 6)
			continue
		if DETAILS.has(prop):
			_piece(row, p, DETAILS[prop], 10)
			continue
		if prop == "door_open":
			var style: int = _walls.get(cell + Vector2i.LEFT, -1)
			if style >= 0 and style == _walls.get(cell + Vector2i.RIGHT):
				_piece(row, p, 3, style)
			_piece(row, p, 7, 6)
			continue
		if prop == "market_stall":
			var col: int = _stalls.get(cell, 7)
			row.draw_texture_rect_region(ATLAS, Rect2(p - Vector2(16, 64), Vector2(64, 96)), Rect2(col * 64, 640, 64, 96))
			continue
		var tex := WORLD if objects.get_cell_source_id(cell) == 0 else BIOMES
		var src := Rect2(Vector2(objects.get_cell_atlas_coords(cell) * 32), Vector2(32, 32))
		var size := 48 if _large(prop) else 32
		row.draw_texture_rect_region(tex, Rect2(p + Vector2((32-size)/2.0, 32-size), Vector2(size, size)), src)

func _large(prop: String) -> bool:
	return prop in ["statue", "market_stall", "well", "palm_tree", "tribal_tent", "dead_tree"]

func _wall(row: Node2D, cell: Vector2i, walls: Dictionary) -> void:
	var p := Vector2(cell * 32)
	var style: int = walls[cell]
	var west: bool = walls.get(cell + Vector2i.LEFT) == style
	var east: bool = walls.get(cell + Vector2i.RIGHT) == style
	var north: bool = walls.get(cell + Vector2i.UP) == style
	var south: bool = walls.get(cell + Vector2i.DOWN) == style
	if south:
		_piece(row, p, 4, style)
	else:
		var window := west and east and posmod(cell.x, 4) == 0
		_piece(row, p, int(window), style)
	if not west:
		if not south:
			_piece(row, p, 2, style)
		elif not north:
			_piece(row, p, 7, style)
	if not north or not south:
		_piece(row, p, 3, style)
	if west and east and posmod(cell.x, 8) == 2:
		_piece(row, p, 4, 7)
