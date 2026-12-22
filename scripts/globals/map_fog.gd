extends Node
## Autoload `MapFog` (v7 parte 2): névoa do mapa-múndi — lembra quais áreas
## de cada mapa o jogador já viu. O mapa-múndi (tecla M) escurece o resto.
##
## Como funciona: o mapa é dividido em quadradinhos de `CELL` × `CELL`
## células. A cada `POLL` s, os quadradinhos num raio de `REVEAL_RADIUS`
## células em volta do player ficam "visitados" (1 byte por quadradinho; o
## overworld 600 × 450 dá 150 × 113 ≈ 17 mil bytes, que comprimidos viram
## poucas centenas no save).
##
## Save: `serialize()` / `deserialize(data)` — o SaveSystem guarda em
## `"map_fog"` (save sem o campo = nada visitado). Formato:
##   {"v": 1, "cell": 4, "maps": {map_id: {"origin": [x, y], "size": [w, h],
##     "len": n, "data": base64(deflate(bytes))}}}
## `origin`/`size` em quadradinhos (célula / CELL).
##
## API: reveal(map_id, cell, radius) / is_revealed(map_id, cell) /
##   revealed_ratio(map_id) / fog_image(map_id, img_origin, img_size) /
##   reset() / serialize() / deserialize(data)
## Signal: revealed(map_id) — algo novo foi descoberto.

signal revealed(map_id: String)

## Células por quadradinho de névoa.
const CELL := 4
## Raio (células) descoberto em volta do player — um pouco mais que meia tela.
const REVEAL_RADIUS := 14
const POLL := 0.2
const SAVE_VERSION := 1

## map_id -> {origin: Vector2i, size: Vector2i, bits: PackedByteArray}
var _maps: Dictionary = {}
var _poll_t := 0.0
var _last_cell := Vector2i(-999999, -999999)
var _last_map := ""

func _process(delta: float) -> void:
	_poll_t -= delta
	if _poll_t > 0.0:
		return
	_poll_t = POLL
	var player := get_tree().get_first_node_in_group("player") as Node2D if is_inside_tree() else null
	if player == null:
		return
	var map_id := _current_map_id()
	if map_id.is_empty():
		return
	var cell := Vector2i(floori(player.global_position.x / 32.0), floori(player.global_position.y / 32.0))
	if map_id == _last_map and cell == _last_cell:
		return
	_last_map = map_id
	_last_cell = cell
	reveal(map_id, cell, REVEAL_RADIUS)

## Descobre um disco de `radius` células em volta de `cell`. Retorna true
## se algo novo apareceu.
func reveal(map_id: String, cell: Vector2i, radius: int = REVEAL_RADIUS) -> bool:
	var m := _ensure_map(map_id)
	if m.is_empty():
		return false
	var origin: Vector2i = m["origin"]
	var sz: Vector2i = m["size"]
	var bits: PackedByteArray = m["bits"]
	var c0 := _fog_of(cell - Vector2i(radius, radius)) - origin
	var c1 := _fog_of(cell + Vector2i(radius, radius)) - origin
	var center := Vector2(cell) + Vector2(0.5, 0.5)
	var r2 := float(radius * radius)
	var changed := false
	for fy in range(maxi(0, c0.y), mini(sz.y - 1, c1.y) + 1):
		for fx in range(maxi(0, c0.x), mini(sz.x - 1, c1.x) + 1):
			var i := fy * sz.x + fx
			if bits[i] != 0:
				continue
			# Centro do quadradinho dentro do disco.
			var fc := (Vector2(fx + origin.x, fy + origin.y) + Vector2(0.5, 0.5)) * CELL
			if fc.distance_squared_to(center) <= r2 + CELL * CELL * 0.5:
				bits[i] = 1
				changed = true
	if changed:
		m["bits"] = bits
		revealed.emit(map_id)
	return changed

func is_revealed(map_id: String, cell: Vector2i) -> bool:
	var m: Dictionary = _maps.get(map_id, {})
	if m.is_empty():
		return false
	var f := _fog_of(cell) - (m["origin"] as Vector2i)
	var sz: Vector2i = m["size"]
	if f.x < 0 or f.y < 0 or f.x >= sz.x or f.y >= sz.y:
		return false
	return (m["bits"] as PackedByteArray)[f.y * sz.x + f.x] != 0

## Fração (0..1) do mapa já visitada.
func revealed_ratio(map_id: String) -> float:
	var m: Dictionary = _maps.get(map_id, {})
	if m.is_empty():
		return 0.0
	var bits: PackedByteArray = m["bits"]
	if bits.is_empty():
		return 0.0
	return float(bits.count(1)) / float(bits.size())

## Imagem da névoa alinhada a um pré-render (1 px por célula com a célula
## `img_origin` no canto): 1 px por QUADRADINHO, alfa 1 = não visitado.
## Desenhe esticada por CELL (filtro linear deixa a borda suave).
## Devolve {image, origin_cells: Vector2i (célula do canto da imagem)}.
func fog_image(map_id: String, img_origin: Vector2i, img_size: Vector2i) -> Dictionary:
	var f0 := _fog_of(img_origin)
	var f1 := _fog_of(img_origin + img_size - Vector2i.ONE)
	var w := f1.x - f0.x + 1
	var h := f1.y - f0.y + 1
	var data := PackedByteArray()
	data.resize(w * h * 2)
	var m: Dictionary = _maps.get(map_id, {})
	var origin: Vector2i = m.get("origin", Vector2i.ZERO)
	var sz: Vector2i = m.get("size", Vector2i.ZERO)
	var bits: PackedByteArray = m.get("bits", PackedByteArray())
	for y in h:
		for x in w:
			var fx := f0.x + x - origin.x
			var fy := f0.y + y - origin.y
			var seen := fx >= 0 and fy >= 0 and fx < sz.x and fy < sz.y and bits[fy * sz.x + fx] != 0
			var o := (y * w + x) * 2
			data[o] = 0
			data[o + 1] = 0 if seen else 255
	return {
		"image": Image.create_from_data(w, h, false, Image.FORMAT_LA8, data),
		"origin_cells": f0 * CELL,
	}

## Partida nova / load sem névoa.
func reset() -> void:
	_maps.clear()
	_last_map = ""
	_last_cell = Vector2i(-999999, -999999)

# ------------------------------------------------------------------ save

func serialize() -> Dictionary:
	var maps := {}
	for id: String in _maps.keys():
		var m: Dictionary = _maps[id]
		var bits: PackedByteArray = m["bits"]
		maps[id] = {
			"origin": [m["origin"].x, m["origin"].y],
			"size": [m["size"].x, m["size"].y],
			"len": bits.size(),
			"data": Marshalls.raw_to_base64(bits.compress(FileAccess.COMPRESSION_DEFLATE)),
		}
	return {"v": SAVE_VERSION, "cell": CELL, "maps": maps}

func deserialize(data: Variant) -> void:
	reset()
	if not (data is Dictionary):
		return
	if int(data.get("cell", CELL)) != CELL:
		return  # resolução diferente: recomeça do zero
	var maps: Dictionary = data.get("maps", {})
	for id in maps.keys():
		var e: Dictionary = maps[id]
		var o: Array = e.get("origin", [0, 0])
		var s: Array = e.get("size", [0, 0])
		var sz := Vector2i(int(s[0]), int(s[1]))
		var n := int(e.get("len", sz.x * sz.y))
		if sz.x <= 0 or sz.y <= 0 or n != sz.x * sz.y:
			continue
		var raw := Marshalls.base64_to_raw(String(e.get("data", "")))
		var bits := raw.decompress(n, FileAccess.COMPRESSION_DEFLATE) if raw.size() > 0 else PackedByteArray()
		if bits.size() != n:
			continue
		_maps[String(id)] = {"origin": Vector2i(int(o[0]), int(o[1])), "size": sz, "bits": bits}

# ------------------------------------------------------------------ util

func _fog_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / CELL), floori(float(cell.y) / CELL))

## Grade do mapa (criada na 1ª visita, do tamanho do chão do mapa atual).
func _ensure_map(map_id: String) -> Dictionary:
	if _maps.has(map_id):
		return _maps[map_id]
	var rect := _map_cells(map_id)
	if rect.size.x <= 0 or rect.size.y <= 0:
		return {}
	var f0 := _fog_of(rect.position)
	var f1 := _fog_of(rect.end - Vector2i.ONE)
	var sz := f1 - f0 + Vector2i.ONE
	var bits := PackedByteArray()
	bits.resize(sz.x * sz.y)
	bits.fill(0)
	_maps[map_id] = {"origin": f0, "size": sz, "bits": bits}
	return _maps[map_id]

## Retângulo do mapa em células (só dá pra saber com o mapa carregado).
func _map_cells(map_id: String) -> Rect2i:
	var wm := get_node_or_null("/root/WorldManager")
	var map: Node = wm.get_current_map() if wm and wm.has_method("get_current_map") else null
	if map == null or not map.has_method("get_world_rect") or String(map.get("map_id")) != map_id:
		return Rect2i()
	var r: Rect2 = map.get_world_rect()
	var p := Vector2i(floori(r.position.x / 32.0), floori(r.position.y / 32.0))
	var e := Vector2i(ceili(r.end.x / 32.0), ceili(r.end.y / 32.0))
	return Rect2i(p, e - p)

func _current_map_id() -> String:
	var wm := get_node_or_null("/root/WorldManager")
	return String(wm.get("current_map_id")) if wm else ""
