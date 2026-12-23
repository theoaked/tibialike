extends Node2D
## Streaming de tiles por chunks (v9, Agente P) — mapa grande (overworld
## 600 × 450). Criado pelo WorldManager; não vai em cena nenhuma.
##
## Por que: um `TileMapLayer` de 270 mil células custa ~0,7 s no 1º frame
## (quadrantes de desenho + corpos de colisão) toda vez que entra na árvore.
## Agora as camadas "mestras" da cena (`Ground` e `Objects`) continuam com
## TODOS os dados — Grid, MapRender, minimapa, `GameMap.get_ground()`,
## `get_world_rect()` e as checagens leem delas como antes — mas ficam com
## `enabled = false` (sem desenho nem colisão). Este nó cria, perto do
## player, cópias de pedaços de `CHUNK × CHUNK` células (mesmas
## propriedades e transform da mestra) que desenham e colidem de verdade
## (projéteis batem neles: `collision_mask` 1, como antes).
##
## - Raio: chunks até `RADIUS` (Chebyshev, em chunks) do chunk do player
##   ficam carregados (≥ 64 células além do chunk do player — cobre a tela e
##   o raio de atividade dos spawners, 40 + 8 células). Os do anel
##   `SYNC_RADIUS` carregam no mesmo frame (teleporte/carga); os demais
##   entram aos poucos (orçamento `BUDGET_US` por frame). Saem além de
##   `KEEP` (folga contra liga/desliga na borda).
## - Ordem de desenho: um contêiner por camada mestra (todos os pedaços de
##   chão antes de todos os de objeto), na mesma posição da mestra.
## - Os bytes (`tile_map_data`) de cada pedaço ficam em cache: recarregar
##   um chunk é uma cópia em C++.
## - Pedaços ficam no grupo `tile_chunk` (Grid e MapRender ignoram) e têm
##   nome `chunk_<camada>_<x>_<y>` (nada de outro "Ground" na cena).

const CHUNK := 32
const RADIUS := 2
const KEEP := 3
const SYNC_RADIUS := 1
const BUDGET_US := 4000
const GROUP := "tile_chunk"
## Propriedades copiadas da camada mestra para os pedaços.
const COPY_PROPS: Array[String] = [
	"tile_set", "position", "rotation", "scale", "skew", "z_index",
	"z_as_relative", "y_sort_enabled", "y_sort_origin", "modulate",
	"self_modulate", "texture_filter", "texture_repeat", "material",
	"use_parent_material", "light_mask", "visibility_layer",
	"rendering_quadrant_size", "collision_enabled", "use_kinematic_bodies",
	"collision_visibility_mode", "physics_quadrant_size",
	"navigation_enabled", "x_draw_order_reversed", "occlusion_enabled",
]

var sources: Array[TileMapLayer] = []
## Chunks carregados: Vector2i -> Array[TileMapLayer] (um por mestra)
var loaded: Dictionary = {}
## Estatística (checagens): chunks criados desde o início.
var loads_total := 0

var _bins: Array[Node2D] = []
var _bytes: Dictionary = {}
var _queue: Array[Vector2i] = []
var _center := Vector2i(2147483647, 2147483647)
## Faixa de chunks com dados (das células usadas das mestras).
var _crect := Rect2i()
var _player: Node2D = null

## `layers`: camadas mestras (mesmo pai), na ordem de desenho.
func setup(layers: Array[TileMapLayer]) -> void:
	sources = layers
	var used := Rect2i()
	for l in layers:
		var r := l.get_used_rect()
		used = r if used.size == Vector2i.ZERO else used.merge(r)
	var c0 := _chunk_of(used.position)
	var c1 := _chunk_of(used.end - Vector2i.ONE)
	_crect = Rect2i(c0, c1 - c0 + Vector2i.ONE)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for l in sources:
		var bin := Node2D.new()
		bin.name = "Chunks_" + String(l.name)
		add_child(bin)
		_bins.append(bin)

func _process(_delta: float) -> void:
	var p := _focus()
	if p == null:
		return
	update_now(p.global_position, false)
	var t0 := Time.get_ticks_usec()
	while not _queue.is_empty() and Time.get_ticks_usec() - t0 < BUDGET_US:
		_load(_queue.pop_front())

## Foco novo (troca de mapa / teleporte): anel próximo já, resto na fila.
func focus_now(pos: Vector2) -> void:
	_center = Vector2i(2147483647, 2147483647)
	update_now(pos, false)

## Carrega/descarrega em volta da posição global `pos`. `full`: carrega o
## raio inteiro agora (sem fila).
func update_now(pos: Vector2, full: bool = true) -> void:
	if sources.is_empty() or _bins.is_empty():
		return
	var m := sources[0]
	var c := _chunk_of(m.local_to_map(m.to_local(pos)))
	if c == _center and not full:
		return
	_center = c
	# Descarrega o que ficou longe.
	for k: Vector2i in loaded.keys():
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > KEEP:
			for layer: TileMapLayer in loaded[k]:
				layer.queue_free()
			loaded.erase(k)
	# Anel próximo: já; o resto: fila (mais perto primeiro).
	_queue.clear()
	var later: Array[Vector2i] = []
	for dy in range(-RADIUS, RADIUS + 1):
		for dx in range(-RADIUS, RADIUS + 1):
			var k := c + Vector2i(dx, dy)
			if loaded.has(k) or not _crect.has_point(k):
				continue
			if full or maxi(absi(dx), absi(dy)) <= SYNC_RADIUS:
				_load(k)
			else:
				later.append(k)
	later.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - c).length_squared() < (b - c).length_squared())
	_queue = later

func is_chunk_loaded(chunk: Vector2i) -> bool:
	return loaded.has(chunk)

## Chunk de uma célula da camada mestra.
func chunk_of_cell(cell: Vector2i) -> Vector2i:
	return _chunk_of(cell)

func _chunk_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / CHUNK), floori(float(cell.y) / CHUNK))

func _focus() -> Node2D:
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player:
		return _player
	return get_viewport().get_camera_2d()

func _load(k: Vector2i) -> void:
	if loaded.has(k):
		return
	var made: Array[TileMapLayer] = []
	for i in sources.size():
		var src := sources[i]
		var key := Vector3i(i, k.x, k.y)
		var bytes: PackedByteArray
		if _bytes.has(key):
			bytes = _bytes[key]
		else:
			bytes = _extract(src, k)
			_bytes[key] = bytes
		if bytes.size() <= 2:
			continue  # pedaço vazio nesta camada
		var layer := TileMapLayer.new()
		for prop in COPY_PROPS:
			layer.set(prop, src.get(prop))
		layer.name = "chunk_%s_%d_%d" % [String(src.name), k.x, k.y]
		layer.add_to_group(GROUP)
		layer.tile_map_data = bytes
		_bins[i].add_child(layer)
		made.append(layer)
	loaded[k] = made
	loads_total += 1

## Bytes de `tile_map_data` com só as células do chunk `k` da camada.
func _extract(src: TileMapLayer, k: Vector2i) -> PackedByteArray:
	var tmp := TileMapLayer.new()
	tmp.tile_set = src.tile_set
	var base := k * CHUNK
	for y in CHUNK:
		for x in CHUNK:
			var cell := base + Vector2i(x, y)
			var sid := src.get_cell_source_id(cell)
			if sid >= 0:
				tmp.set_cell(cell, sid, src.get_cell_atlas_coords(cell), src.get_cell_alternative_tile(cell))
	var out := tmp.tile_map_data
	tmp.free()
	return out
