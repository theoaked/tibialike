extends Node
## Autoload `Grid`: grade de tiles estilo Tibia (contrato: docs/roadmap_v4.md).
##
## - `TILE = 32`, alinhada ao TileMap dos mapas: a célula `c` vai de
##   `c * 32` a `c * 32 + 32` e o centro é `c * 32 + 16`.
## - **Walkability** (estática, cacheada por mapa): a célula precisa ter chão
##   (camada `minimap_ground`), nenhum tile com polígono de colisão em
##   nenhuma `TileMapLayer` do mapa, e não pode estar coberta por um
##   `StaticBody2D` da layer World (paredes invisíveis, NPCs, baús).
##   Recalculada quando o mapa atual muda (`EventBus.map_changed` ou o nó
##   do mapa saiu da árvore); `invalidate()` força.
## - Jogador e invocação podem compartilhar a célula. Cada criatura
##   reserva o destino no início do passo e libera só a própria reserva.
## - O A* usa as mesmas direções e bloqueios do movimento na grade.
##
## Sem mapa (ex.: cena de teste solta), tudo é andável e não há A*.

const ALLOW_DIAGONAL := false
const TILE := 32
const HALF := 16.0
## Custo de tempo do passo diagonal (×) — ver GridMover.
const DIAGONAL_COST := 1.4
## Folga (px) ao testar se um StaticBody2D cobre uma célula: só bloqueia se
## invadir mais que isso pra dentro do tile (bordas encostadas não contam).
const STATIC_INSET := 4.0

## Os 8 vizinhos (ortogonais primeiro).
const DIRS8: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0),
	Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1),
]
## Os 8 vizinhos em anel (sentido horário a partir do norte) — vizinhos
## consecutivos no array são vizinhos no anel (arco do golpe melee).
const DIRS8_RING: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
	Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1),
]

## Cache estático por mapa (chave = cena do mapa):
## { rect: Rect2i, walk: PackedByteArray, astar: AStarGrid2D }
var _cache: Dictionary = {}

var _map: Node = null
var _dirty := true
var _probe_frame := -1
var _rebuild := false
var _has_map := false
var _rect := Rect2i()
var _walk := PackedByteArray()
var _astar: AStarGrid2D = null
## Vector2i -> Array de criaturas com reserva na célula.
var _occupants: Dictionary = {}
## instance_id -> Vector2i
var _cell_of: Dictionary = {}
## Tempo (ms) do último `_build_static` (checagens de carga).
var last_build_ms: float = 0.0
## O último `_build_static` leu a parte dos tiles do cache em disco?
var last_build_from_disk: bool = false
## v9 (Agente P): a parte "tiles" da walkability de mapa grande (o
## overworld: ~220 ms num laço por célula) fica em `user://cache/grid/`
## (um arquivo por mapa) com uma assinatura (hash dos `tile_map_data` +
## transform das camadas, caminho/data do TileSet e retângulo). Mudou o mapa ou as colisões do
## TileSet, muda a assinatura e recalcula. Corpos estáticos e A* são sempre
## refeitos (baratos). `false` desliga (checagens).
var disk_cache_enabled: bool = true
const DISK_CACHE_DIR := "user://cache/grid"
const DISK_CACHE_MIN_CELLS := 40000

func _ready() -> void:
	EventBus.map_changed.connect(func(_id): _dirty = true)

# ------------------------------------------------------------------ conversão

func world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / TILE), floori(pos.y / TILE))

func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * TILE + HALF, cell.y * TILE + HALF)

## Centro do tile que contém `pos`.
func snap(pos: Vector2) -> Vector2:
	return cell_to_world(world_to_cell(pos))

func is_centered(pos: Vector2) -> bool:
	return pos.is_equal_approx(snap(pos))

## Distância de Chebyshev (em tiles; diagonal conta 1).
static func cell_distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))

## Célula lógica de um nó: `get_cell()` se ele tiver (Player/Enemy — tile
## de destino durante o passo), senão o tile da posição.
func cell_of(node: Node) -> Vector2i:
	if node == null:
		return Vector2i.ZERO
	if node.has_method("get_cell"):
		return node.get_cell()
	return world_to_cell((node as Node2D).global_position) if node is Node2D else Vector2i.ZERO

## Direção (8 vizinhos) mais próxima de um vetor. ZERO se o vetor for nulo.
## `diag_ratio`: o eixo menor precisa valer pelo menos isto do maior pra
## virar diagonal (tan 22,5° ≈ 0,414 = setores iguais de 45°).
static func dir8(v: Vector2, diag_ratio: float = 0.414) -> Vector2i:
	if v.length() < 0.001:
		return Vector2i.ZERO
	var ax := absf(v.x)
	var ay := absf(v.y)
	var sx := 1 if v.x > 0.0 else -1
	var sy := 1 if v.y > 0.0 else -1
	if ax >= ay:
		return Vector2i(sx, sy if ay >= ax * diag_ratio else 0)
	return Vector2i(sx if ax >= ay * diag_ratio else 0, sy)

## A mira e os arcos de ataque continuam usando dir8.
static func move_dir(v: Vector2, vertical_tie: bool = false) -> Vector2i:
	if ALLOW_DIAGONAL:
		return dir8(v, 0.5)
	if absf(v.y) > absf(v.x) or (vertical_tie and is_equal_approx(absf(v.x), absf(v.y))):
		return Vector2i(0, int(signf(v.y)))
	return Vector2i(int(signf(v.x)), 0)

# ------------------------------------------------------------------ mapa

## Força recalcular no próximo acesso (ex.: depois de mexer em paredes).
## `clear_cache` também joga fora o cache estático do mapa.
func invalidate(clear_cache: bool = false) -> void:
	_dirty = true
	if clear_cache:
		_cache.clear()
		_rebuild = true  # reconstrói mesmo no mesmo mapa (mantém a ocupação)

func has_map() -> bool:
	_ensure()
	return _has_map

## Retângulo de células do mapa atual.
func get_rect() -> Rect2i:
	_ensure()
	return _rect

func _find_map() -> Node:
	var wm := get_node_or_null("/root/WorldManager")
	if wm and wm.has_method("get_current_map"):
		var m: Node = wm.get_current_map()
		if m != null and m.has_method("get_ground"):
			return m
	var tree := get_tree()
	return tree.get_first_node_in_group("game_map") if tree else null

func _ensure() -> void:
	if not _dirty and _has_map and is_instance_valid(_map) and _map.is_inside_tree():
		return
	# Sem mapa: procura de novo no máximo 1x por frame de física.
	var frame := Engine.get_physics_frames()
	if not _dirty and not _has_map and frame == _probe_frame:
		return
	_probe_frame = frame
	_dirty = false
	var m := _find_map()
	var same := m != null and m == _map
	if same and _has_map and m.is_inside_tree() and not _rebuild:
		return
	_rebuild = false
	_map = m
	if not same:
		_occupants.clear()
		_cell_of.clear()
	_has_map = false
	_astar = null
	if m == null or not m.is_inside_tree():
		_map = null
		return
	var key := String(m.scene_file_path)
	if key.is_empty():
		key = "%s#%d" % [String(m.get("map_id")), m.get_instance_id()]
	if not _cache.has(key):
		var tb := Time.get_ticks_usec()
		var built := _build_static(m)
		last_build_ms = (Time.get_ticks_usec() - tb) / 1000.0
		if built.is_empty():
			return
		_cache[key] = built
	var c: Dictionary = _cache[key]
	_rect = c["rect"]
	_walk = c["walk"]
	_astar = c["astar"]
	_has_map = true

func _build_static(m: Node) -> Dictionary:
	var ground: TileMapLayer = m.get_ground() if m.has_method("get_ground") else null
	if ground == null:
		return {}
	var layers: Array[TileMapLayer] = []
	for n in m.find_children("*", "TileMapLayer", true, false):
		# v9: pedaços do TileStreamer são cópias das camadas mestras.
		if not n.is_in_group("tile_chunk"):
			layers.append(n as TileMapLayer)
	var used := ground.get_used_rect()
	var origin := world_to_cell(ground.to_global(Vector2(used.position * TILE)) + Vector2(HALF, HALF))
	var rect := Rect2i(origin, used.size)
	var walk := PackedByteArray()
	walk.resize(rect.size.x * rect.size.y)
	var sig := ""
	if disk_cache_enabled and rect.size.x * rect.size.y > DISK_CACHE_MIN_CELLS:
		sig = _tiles_signature(layers, rect)
	var cache_name := cache_name_of(m)
	var cached := _load_walk(cache_name, sig, walk.size()) if not sig.is_empty() else PackedByteArray()
	last_build_from_disk = not cached.is_empty()
	if last_build_from_disk:
		walk = cached
	else:
		if not _fast_walk(ground, layers, rect, walk):
			for y in rect.size.y:
				for x in rect.size.x:
					var cell := rect.position + Vector2i(x, y)
					walk[y * rect.size.x + x] = 1 if _tile_walkable(ground, layers, cell_to_world(cell)) else 0
		if not sig.is_empty():
			_save_walk(cache_name, sig, walk)
	# Corpos estáticos da layer World (paredes invisíveis, NPCs, baús).
	for n in m.find_children("*", "StaticBody2D", true, false):
		var sb := n as StaticBody2D
		if (sb.collision_layer & 1) == 0:
			continue
		for cs in sb.get_children():
			if not (cs is CollisionShape2D) or (cs as CollisionShape2D).disabled or (cs as CollisionShape2D).shape == null:
				continue
			var shape_rect: Rect2 = (cs as CollisionShape2D).global_transform * (cs as CollisionShape2D).shape.get_rect()
			var c0 := world_to_cell(shape_rect.position)
			var c1 := world_to_cell(shape_rect.end)
			for cy in range(c0.y, c1.y + 1):
				for cx in range(c0.x, c1.x + 1):
					var cell := Vector2i(cx, cy)
					if not rect.has_point(cell):
						continue
					var tile_rect := Rect2(Vector2(cell * TILE), Vector2(TILE, TILE)).grow(-STATIC_INSET)
					if tile_rect.intersects(shape_rect):
						walk[(cy - rect.position.y) * rect.size.x + (cx - rect.position.x)] = 0
	var astar := AStarGrid2D.new()
	astar.region = rect
	astar.cell_size = Vector2(TILE, TILE)
	astar.offset = Vector2(HALF, HALF)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES if ALLOW_DIAGONAL else AStarGrid2D.DIAGONAL_MODE_NEVER
	var heuristic := AStarGrid2D.HEURISTIC_OCTILE if ALLOW_DIAGONAL else AStarGrid2D.HEURISTIC_MANHATTAN
	astar.default_compute_heuristic = heuristic
	astar.default_estimate_heuristic = heuristic
	astar.update()
	var w := rect.size.x
	var i := walk.find(0)
	while i >= 0:
		astar.set_point_solid(rect.position + Vector2i(i % w, floori(float(i) / w)), true)
		i = walk.find(0, i + 1)
	return {"rect": rect, "walk": walk, "astar": astar}

func _tiles_signature(layers: Array[TileMapLayer], rect: Rect2i) -> String:
	var parts: Array[String] = [str(rect)]
	for l in layers:
		var ts_path := l.tile_set.resource_path if l.tile_set else ""
		parts.append("%s|%d|%s|%s@%d" % [l.name, hash(l.tile_map_data), str(l.get_global_transform()),
			ts_path, FileAccess.get_modified_time(ts_path) if not ts_path.is_empty() else 0])
	return "|".join(parts).md5_text()

## Nome do arquivo de cache de um mapa (um arquivo por mapa; a assinatura
## vai dentro, então mapa regerado sobrescreve em vez de acumular).
func cache_name_of(m: Node) -> String:
	var key := String(m.scene_file_path)
	if key.is_empty():
		key = String(m.get("map_id")) if m.get("map_id") != null else String(m.name)
	return key.md5_text()

## Bytes de walkability salvos para `cache_name` com a assinatura `sig`
## (vazio = não tem ou a assinatura mudou). Arquivo: 32 bytes de assinatura
## (md5 em texto) + os bytes.
func _load_walk(cache_name: String, sig: String, size: int) -> PackedByteArray:
	var f := FileAccess.open(DISK_CACHE_DIR.path_join(cache_name + ".bin"), FileAccess.READ)
	if f == null:
		return PackedByteArray()
	var head := f.get_buffer(32).get_string_from_ascii()
	var data := f.get_buffer(f.get_length() - 32)
	f.close()
	return data if head == sig and data.size() == size else PackedByteArray()

func _save_walk(cache_name: String, sig: String, walk: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DISK_CACHE_DIR))
	var f := FileAccess.open(DISK_CACHE_DIR.path_join(cache_name + ".bin"), FileAccess.WRITE)
	if f:
		f.store_buffer(sig.to_ascii_buffer())
		f.store_buffer(walk)
		f.close()

## Caminho rápido (v7 parte 2, mapa grande): quando todas as camadas usam
## tiles de 32 px e só estão deslocadas por múltiplos de 32 (o normal), varre
## só as células USADAS de cada camada e guarda "tem colisão?" por tipo de
## tile — em vez de converter e consultar as N camadas em cada célula do
## retângulo. Mesmo resultado que `_tile_walkable`. false = caso fora do
## padrão (escala/rotação/tile de outro tamanho): usa o laço antigo.
func _fast_walk(ground: TileMapLayer, layers: Array[TileMapLayer], rect: Rect2i, walk: PackedByteArray) -> bool:
	var offsets: Array[Vector2i] = []
	for layer in layers:
		var off: Variant = _layer_offset(layer)
		if off == null:
			return false
		offsets.append(off)
	var g_off: Variant = _layer_offset(ground)
	if g_off == null:
		return false
	walk.fill(0)
	var w := rect.size.x
	var used_cells := ground.get_used_cells()
	var gr := ground.get_used_rect()
	if used_cells.size() == gr.size.x * gr.size.y and Rect2i(gr.position + g_off, gr.size) == rect:
		# v9: chão cobre o retângulo inteiro (o normal) — sem laço por célula.
		walk.fill(1)
	else:
		for c: Vector2i in used_cells:
			var cell: Vector2i = c + g_off - rect.position
			if cell.x >= 0 and cell.y >= 0 and cell.x < w and cell.y < rect.size.y:
				walk[cell.y * w + cell.x] = 1
	for li in layers.size():
		var layer := layers[li]
		var ts := layer.tile_set
		if ts == null or ts.get_physics_layers_count() == 0:
			continue
		var solid_cache := {}
		for c: Vector2i in layer.get_used_cells():
			var k := Vector4i(layer.get_cell_source_id(c), layer.get_cell_atlas_coords(c).x, layer.get_cell_atlas_coords(c).y, layer.get_cell_alternative_tile(c))
			var solid: bool
			if solid_cache.has(k):
				solid = solid_cache[k]
			else:
				var data := layer.get_cell_tile_data(c)
				solid = data != null and data.get_collision_polygons_count(0) > 0
				solid_cache[k] = solid
			if not solid:
				continue
			var cell: Vector2i = c + offsets[li] - rect.position
			if cell.x >= 0 and cell.y >= 0 and cell.x < w and cell.y < rect.size.y:
				walk[cell.y * w + cell.x] = 0
	return true

## Deslocamento (em células da grade) entre a célula da camada e a célula
## global, ou null se a camada não for "alinhada" (escala, rotação, tile ≠ 32).
func _layer_offset(layer: TileMapLayer) -> Variant:
	if layer.tile_set == null or layer.tile_set.tile_size != Vector2i(TILE, TILE):
		return null
	var xf := layer.get_global_transform()
	if not xf.x.is_equal_approx(Vector2.RIGHT) or not xf.y.is_equal_approx(Vector2.DOWN):
		return null
	var o := xf.origin / TILE
	if not o.is_equal_approx(o.round()):
		return null
	return Vector2i(o.round())

## Tile andável no ponto global `p`: tem chão e nenhuma camada tem colisão.
func _tile_walkable(ground: TileMapLayer, layers: Array[TileMapLayer], p: Vector2) -> bool:
	if ground.get_cell_tile_data(ground.local_to_map(ground.to_local(p))) == null:
		return false
	for layer in layers:
		var data := layer.get_cell_tile_data(layer.local_to_map(layer.to_local(p)))
		if data != null and layer.tile_set and layer.tile_set.get_physics_layers_count() > 0 \
				and data.get_collision_polygons_count(0) > 0:
			return false
	return true

# ------------------------------------------------------------------ consultas

## Terreno andável (estático: chão sem tile sólido nem corpo estático).
func is_walkable(cell: Vector2i) -> bool:
	_ensure()
	if not _has_map:
		return true
	if not _rect.has_point(cell):
		return false
	return _walk[(cell.y - _rect.position.y) * _rect.size.x + (cell.x - _rect.position.x)] == 1

## Retorna o primeiro ocupante que bloqueia a entrada de quem consulta.
func occupant(cell: Vector2i, except: Node = null) -> Node:
	_ensure()
	if not _occupants.has(cell):
		return null
	var bodies: Array = _occupants[cell]
	for i in range(bodies.size() - 1, -1, -1):
		var body: Node = bodies[i]
		if not is_instance_valid(body) or body.is_queued_for_deletion():
			bodies.remove_at(i)
			continue
		if body == except:
			continue
		if except != null and except.is_in_group("player") and body.is_in_group("ally"):
			continue
		return body
	if bodies.is_empty():
		_occupants.erase(cell)
	return null

func is_occupied(cell: Vector2i, except: Node = null) -> bool:
	return occupant(cell, except) != null

func has_reservation(cell: Vector2i, who: Node) -> bool:
	_ensure()
	return _cell_of.get(who.get_instance_id()) == cell

## Pode entrar: andável e livre (ignorando o próprio `who`).
func can_enter(cell: Vector2i, who: Node = null) -> bool:
	return is_walkable(cell) and not is_occupied(cell, who)

## Passos diagonais, quando habilitados, exigem os dois ortogonais livres de paredes.
func can_step(from: Vector2i, dir: Vector2i, who: Node = null) -> bool:
	if dir == Vector2i.ZERO or absi(dir.x) > 1 or absi(dir.y) > 1:
		return false
	if not ALLOW_DIAGONAL and dir.x != 0 and dir.y != 0:
		return false
	if not can_enter(from + dir, who):
		return false
	if dir.x != 0 and dir.y != 0:
		return is_walkable(from + Vector2i(dir.x, 0)) and is_walkable(from + Vector2i(0, dir.y))
	return true

## Reserva a célula para `who` (libera a anterior dele). false = ocupada.
func reserve(cell: Vector2i, who: Node) -> bool:
	_ensure()
	if is_occupied(cell, who):
		return false
	if has_reservation(cell, who):
		return true
	release_all(who)
	if not _occupants.has(cell):
		_occupants[cell] = []
	_occupants[cell].append(who)
	_cell_of[who.get_instance_id()] = cell
	return true

func release(cell: Vector2i, who: Node) -> void:
	if _occupants.has(cell):
		var bodies: Array = _occupants[cell]
		bodies.erase(who)
		if bodies.is_empty():
			_occupants.erase(cell)
	var id := who.get_instance_id()
	if _cell_of.get(id) == cell:
		_cell_of.erase(id)

## Libera qualquer célula de `who`.
func release_all(who: Node) -> void:
	var id := who.get_instance_id()
	if _cell_of.has(id):
		release(_cell_of[id], who)

## Célula reservada por `who` (ou `fallback`).
func reserved_cell(who: Node, fallback: Vector2i = Vector2i.ZERO) -> Vector2i:
	return _cell_of.get(who.get_instance_id(), fallback)

## Célula livre mais próxima de `cell` (anéis de Chebyshev até
## `max_radius`), preferindo a mais perto em distância real. Se nada
## servir, devolve a própria `cell`.
func nearest_free(cell: Vector2i, who: Node = null, max_radius: int = 8) -> Vector2i:
	_ensure()
	if can_enter(cell, who):
		return cell
	for r in range(1, max_radius + 1):
		var best := cell
		var best_d := INF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := cell + Vector2i(dx, dy)
				if can_enter(c, who):
					var d := Vector2(dx, dy).length_squared()
					if d < best_d:
						best_d = d
						best = c
		if best_d < INF:
			return best
	return cell

## Linha de visão entre dois tiles (Bresenham): nenhum tile não andável
## (parede, árvore, NPC...) no meio. Criaturas não bloqueiam.
func has_line_of_sight(a: Vector2i, b: Vector2i) -> bool:
	_ensure()
	if not _has_map:
		return true
	var x0 := a.x
	var y0 := a.y
	var dx := absi(b.x - a.x)
	var dy := -absi(b.y - a.y)
	var sx := 1 if a.x < b.x else -1
	var sy := 1 if a.y < b.y else -1
	var err := dx + dy
	while true:
		var c := Vector2i(x0, y0)
		if c != a and c != b and not is_walkable(c):
			return false
		if x0 == b.x and y0 == b.y:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy
	return true

## Caminho A* (lista de células, começando em `from`) até `to` — ou até o
## ponto alcançável mais próximo dele. Células ocupadas por outras
## criaturas (exceto `who` e a própria `to`) contam como bloqueio.
## Vazio = sem mapa / sem caminho.
func find_path(from: Vector2i, to: Vector2i, who: Node = null, ignore_occupants: bool = false) -> Array[Vector2i]:
	_ensure()
	var out: Array[Vector2i] = []
	if not _has_map or _astar == null:
		return out
	if not _rect.has_point(from) or not _rect.has_point(to) or not is_walkable(from):
		return out
	var toggled: Array[Vector2i] = []
	if not ignore_occupants:
		for c: Vector2i in _occupants.keys():
			if c == from or c == to or not _rect.has_point(c):
				continue
			if not is_occupied(c, who):
				continue
			if not _astar.is_point_solid(c):
				_astar.set_point_solid(c, true)
				toggled.append(c)
	var goal_was_solid := _astar.is_point_solid(to)
	var path := _astar.get_id_path(from, to, true)
	for c in toggled:
		_astar.set_point_solid(c, false)
	for p in path:
		out.append(Vector2i(p))
	if goal_was_solid and out.size() > 0 and out[-1] == to:
		out.remove_at(out.size() - 1)
	return out
