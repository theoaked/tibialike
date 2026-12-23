extends SceneTree
## Gera as 11 dungeons por bioma da v7 (parte 4): para cada entrada de
## `data/world_layout.json` → `dungeons`, escreve
##   scenes/world/dg_<id>_tiles.tscn   (TileMapLayers Ground + Objects)
##   scenes/world/world_dg_<id>.tscn   (GameMap: PlayerSpawn, saídas,
##                                      spawners, chefe, baú)
## e as regiões `dg_<id>*` em data/regions.json (as outras ficam).
##
## Rodar (na raiz do projeto, depois de `--import`):
##   godot --headless --path . --script res://tools/build_dungeons_v7.gd
##   godot --headless --path . --script res://tools/build_dungeons_v7.gd -- raizes tumba
##   ... -- --preview=C:/temp/dg     (PNG 1 px por célula de cada dungeon)
##
## Determinístico: a mesma `seed` do tema gera sempre o mesmo mapa.
##
## O que vem de onde:
##  - DADOS (world_layout.json → dungeons): nome, bioma, faixas de level
##    (`level` = salas comuns, `deep_level` = salas fundas, `boss_level`),
##    tiers de loot (`tier`, `boss_tier`), chefe (`boss`, mob de mobs.json)
##    e população (`mobs`: mob_id + weight).
##  - TEMA (THEMES, aqui): grade de salas, formato, tiles de chão/parede,
##    poças (água/lava/gelo — bloqueiam), decoração, tochas, seed.
##
## Layout: grade de `cols × rows` "vagas" de SLOT células; cada vaga tem uma
## sala (tamanho sorteado). As salas são ligadas por uma árvore aleatória
## (DFS) a partir da entrada (vaga da esquerda, linha do meio) + alguns
## laços extras; a sala do chefe é a MAIS LONGE da entrada na árvore, ocupa
## a vaga inteira e só tem uma porta. Corredores em L de 3 tiles de largura.
## Profundidade ≥ metade da maior = "salas fundas" (região `dg_<id>_deep`).
## Depois de pintar, um BFS confere que a sala do chefe e todos os
## spawners são alcançáveis a partir do PlayerSpawn (senão o script falha).

const TILESET_PATH := "res://assets/tiles/world_tileset.tres"
const BIOME_JSON := "res://assets/tiles/biome_tiles.json"
const LAYOUT_PATH := "res://data/world_layout.json"
const REGIONS_PATH := "res://data/regions.json"
const TILE := 32
const SLOT := Vector2i(14, 12)
const LOOP_CHANCE := 0.3

## Atlas world_tiles (source 0): nome -> [coluna, linha, colide?].
const W0 := {
	"dirt_0": [6, 0, false], "dirt_1": [7, 0, false],
	"paving_0": [0, 1, false], "paving_1": [1, 1, false], "limestone": [4, 1, false],
	"shallow_water": [5, 1, false], "deep_water": [6, 1, true],
	"town_wall_0": [0, 2, true], "town_wall_1": [1, 2, true],
	"stone_wall_0": [4, 2, true], "stone_wall_1": [5, 2, true],
	"brick_gray_0": [6, 2, true], "brick_gray_1": [7, 2, true],
	"dungeon_floor_0": [0, 3, false], "dungeon_floor_1": [1, 3, false],
	"crypt_floor_0": [2, 3, false], "crypt_floor_1": [3, 3, false],
	"dungeon_wall_0": [4, 3, true], "dungeon_wall_1": [5, 3, true], "crypt_wall_0": [6, 3, true],
	"bush_0": [2, 4, false], "bush_1": [3, 4, false],
	"statue": [5, 4, true], "crate": [6, 4, true],
	"stump": [0, 5, true], "torch": [1, 5, false], "dead_tree": [3, 5, true],
}

## Tema visual de cada dungeon (por id). floor/wall = [[nomes], [pesos]].
## hazard = tile de poça (bloqueia) e a chance de uma sala ter poça.
## decor = objetos com colisão nos cantos das salas; scatter = enfeites sem
## colisão espalhados no chão.
const THEMES := {
	"raizes": {"seed": 4101, "grid": Vector2i(3, 3), "shape": "ellipse",
		"floor": [["road_dirt_0", "dirt_0", "forest_floor_0"], [4, 2, 1]],
		"wall": [["stone_wall_0", "stone_wall_1", "mountain_wall"], [4, 2, 3]],
		"hazard": ["deep_water", 0.3], "decor": ["stump", "dead_tree"], "scatter": [["bush_0", "bush_1"], 0.04],
		"torch": 0.05},
	"mina": {"seed": 4102, "grid": Vector2i(4, 3), "shape": "rect",
		"floor": [["dirt_0", "dirt_1", "limestone"], [6, 3, 2]],
		"wall": [["stone_wall_0", "stone_wall_1", "dungeon_wall_0"], [5, 3, 2]],
		"hazard": ["", 0.0], "decor": ["crate", "barrel"], "scatter": [[], 0.0], "torch": 0.2},
	"catacumbas": {"seed": 4103, "grid": Vector2i(4, 3), "shape": "rect",
		"floor": [["crypt_floor_0", "crypt_floor_1"], [3, 1]],
		"wall": [["crypt_wall_0", "brick_gray_0", "brick_gray_1"], [6, 1.75, 0.25]],
		"hazard": ["", 0.0], "decor": ["statue"], "scatter": [["desert_skull"], 0.015], "torch": 0.18},
	"forte": {"seed": 4104, "grid": Vector2i(4, 3), "shape": "rect",
		"floor": [["road_cobble_0", "road_cobble_1", "paving_0"], [5, 4, 1]],
		"wall": [["timber_wall_0", "timber_wall_1", "stone_wall_0"], [4, 2, 3]],
		"hazard": ["", 0.0], "decor": ["barrel", "crate", "campfire", "market_stall"], "scatter": [[], 0.0],
		"torch": 0.15},
	"farol": {"seed": 4105, "grid": Vector2i(3, 3), "shape": "rect",
		"floor": [["dock_wood_0", "dock_wood_1", "beach_sand", "sea_shallow"], [4, 3, 2, 1]],
		"wall": [["stone_wall_0", "stone_wall_1", "brick_gray_0"], [5, 3, 2]],
		"hazard": ["sea_deep_0", 0.55], "decor": ["barrel", "crate"], "scatter": [[], 0.0], "torch": 0.12},
	"tumba": {"seed": 4106, "grid": Vector2i(4, 3), "shape": "rect",
		"floor": [["sandstone_floor", "desert_sand_0"], [5, 1]],
		"wall": [["sandstone_wall_0", "sandstone_wall_1"], [3, 2]],
		"hazard": ["", 0.0], "decor": ["statue"], "scatter": [["desert_skull"], 0.02], "torch": 0.2},
	"ninho": {"seed": 4107, "grid": Vector2i(3, 3), "shape": "ellipse",
		"floor": [["desert_sand_0", "desert_sand_1", "desert_sand_2", "sandstone_floor"], [4, 3, 2, 1]],
		"wall": [["mountain_wall", "sandstone_wall_1"], [3, 1]],
		"hazard": ["", 0.0], "decor": ["desert_rock"], "scatter": [["desert_skull"], 0.03], "torch": 0.03},
	"cripta_gelo": {"seed": 4108, "grid": Vector2i(4, 3), "shape": "rect",
		"floor": [["ice_0", "crypt_floor_0", "snow_path"], [3, 3, 2]],
		"wall": [["snow_stone_wall_0", "snow_stone_wall_1", "ruin_wall_0"], [4, 3, 1]],
		"hazard": ["frozen_water", 0.25], "decor": ["ice_crystal", "statue"], "scatter": [[], 0.0],
		"torch": 0.1},
	"wyrm": {"seed": 4109, "grid": Vector2i(4, 3), "shape": "ellipse",
		"floor": [["snow_0", "snow_1", "snow_2", "ice_0"], [4, 3, 2, 2]],
		"wall": [["snow_stone_wall_1", "mountain_wall"], [2, 3]],
		"hazard": ["frozen_water", 0.45], "decor": ["snow_rock", "ice_crystal"], "scatter": [[], 0.0],
		"torch": 0.03},
	"coracao": {"seed": 4110, "grid": Vector2i(4, 3), "shape": "ellipse",
		"floor": [["ash_0", "scorched_earth_0"], [7, 1]],
		"wall": [["obsidian_wall"], [1]],
		"hazard": ["lava", 0.5], "decor": ["crystal_glow", "meteor_rock"], "scatter": [[], 0.0], "torch": 0.05},
	"abismo": {"seed": 4111, "grid": Vector2i(4, 3), "shape": "ellipse",
		"floor": [["ash_0", "scorched_earth_0"], [6, 1]],
		"wall": [["mountain_wall"], [1]],
		"hazard": ["lava", 0.45], "decor": ["meteor_rock", "crystal_glow"], "scatter": [[], 0.0], "torch": 0.04},
}

var _rng := RandomNumberGenerator.new()
var _b1: Dictionary = {}   # nome -> [col, linha, colide?] (source 1)
var _preview_dir := ""
var _regions_out: Array = []

func _init() -> void:
	var only: Array = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--preview="):
			_preview_dir = a.substr(10)
		elif not a.begins_with("--"):
			only.append(a)
	var bj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BIOME_JSON))
	for n: String in bj["tiles"]:
		var t: Array = bj["tiles"][n]
		_b1[n] = [int(t[0]), int(t[1]), String(t[2]) != ""]
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	var tileset: TileSet = load(TILESET_PATH)
	var fails := 0
	var done: Array = []
	for d: Dictionary in layout["dungeons"]:
		var id := String(d["id"])
		if not only.is_empty() and not (id in only):
			continue
		if not THEMES.has(id):
			push_error("dungeon %s sem tema em THEMES" % id)
			fails += 1
			continue
		if _build_dungeon(d, THEMES[id], tileset) != OK:
			fails += 1
		done.append(id)
	if fails == 0:
		_write_regions(done)
	print("build_dungeons_v7: %d dungeon(s), %d falha(s)." % [done.size(), fails])
	quit(1 if fails > 0 else 0)

# ------------------------------------------------------------------ tiles

func _tile(n: String) -> Array:
	if W0.has(n):
		return [0, Vector2i(W0[n][0], W0[n][1]), bool(W0[n][2])]
	if _b1.has(n):
		return [1, Vector2i(_b1[n][0], _b1[n][1]), bool(_b1[n][2])]
	push_error("tile desconhecido: %s" % n)
	return [0, Vector2i(0, 3), false]

func _pick(spec: Array) -> String:
	var names: Array = spec[0]
	var weights: Array = spec[1]
	var total := 0.0
	for w in weights:
		total += float(w)
	var r := _rng.randf() * total
	for i in names.size():
		r -= float(weights[i])
		if r <= 0.0:
			return names[i]
	return names[-1]

func _pick_mob(mobs: Array) -> String:
	var total := 0.0
	for e: Dictionary in mobs:
		total += float(e["weight"])
	var r := _rng.randf() * total
	for e: Dictionary in mobs:
		r -= float(e["weight"])
		if r <= 0.0:
			return String(e["mob_id"])
	return String(mobs[-1]["mob_id"])

# ------------------------------------------------------------------ layout

func _build_dungeon(d: Dictionary, th: Dictionary, tileset: TileSet) -> int:
	var id := String(d["id"])
	_rng.seed = int(th["seed"])
	var grid: Vector2i = th["grid"]
	var size := Vector2i(grid.x * SLOT.x + 2, grid.y * SLOT.y + 2)
	# Salas por vaga.
	var rooms := {}
	for j in grid.y:
		for i in grid.x:
			var w := _rng.randi_range(7, 11)
			var h := _rng.randi_range(6, 9)
			var o := Vector2i(2 + i * SLOT.x, 2 + j * SLOT.y)
			var free := SLOT - Vector2i(2, 2)
			rooms[Vector2i(i, j)] = Rect2i(o + Vector2i(_rng.randi_range(0, free.x - w), _rng.randi_range(0, free.y - h)), Vector2i(w, h))
	var entrance := Vector2i(0, grid.y / 2)
	# Árvore (DFS aleatório) a partir da entrada.
	var edges: Array = []
	var seen := {entrance: true}
	var stack: Array = [entrance]
	while not stack.is_empty():
		var cur: Vector2i = stack[-1]
		var opts: Array = []
		for dv: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var n := cur + dv
			if n.x >= 0 and n.y >= 0 and n.x < grid.x and n.y < grid.y and not seen.has(n):
				opts.append(n)
		if opts.is_empty():
			stack.pop_back()
			continue
		var nx: Vector2i = opts[_rng.randi_range(0, opts.size() - 1)]
		seen[nx] = true
		edges.append([cur, nx])
		stack.append(nx)
	var depth := _tree_depth(entrance, edges)
	var boss := entrance
	for s: Vector2i in depth:
		if int(depth[s]) > int(depth[boss]) or (int(depth[s]) == int(depth[boss]) and s.x > boss.x):
			boss = s
	var maxd := int(depth[boss])
	# Laços extras (nunca para a sala do chefe: ela tem uma porta só).
	for j in grid.y:
		for i in grid.x:
			for dv: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				var a := Vector2i(i, j)
				var b := a + dv
				if b.x >= grid.x or b.y >= grid.y or a == boss or b == boss:
					continue
				if _has_edge(edges, a, b):
					continue
				if _rng.randf() < LOOP_CHANCE:
					edges.append([a, b])
	# Sala do chefe = vaga inteira; entrada com tamanho mínimo.
	rooms[boss] = Rect2i(Vector2i(2 + boss.x * SLOT.x, 2 + boss.y * SLOT.y), SLOT - Vector2i(2, 2))
	var re: Rect2i = rooms[entrance]
	rooms[entrance] = Rect2i(re.position, Vector2i(maxi(re.size.x, 9), maxi(re.size.y, 7)))
	# Escava.
	var floor_c := {}   # Vector2i -> true
	var corridor := {}
	var rect_shape := String(th["shape"]) == "rect"
	for s: Vector2i in rooms:
		var r: Rect2i = rooms[s]
		var c := r.get_center()
		for x in range(r.position.x, r.end.x):
			for y in range(r.position.y, r.end.y):
				if not rect_shape and s != boss and s != entrance:
					var rx := r.size.x / 2.0
					var ry := r.size.y / 2.0
					var dd := pow((x + 0.5 - r.position.x - rx) / rx, 2) + pow((y + 0.5 - r.position.y - ry) / ry, 2)
					if dd + _rng.randf_range(-0.15, 0.1) > 1.0 and absi(x - c.x) > 1 and absi(y - c.y) > 1:
						continue
				floor_c[Vector2i(x, y)] = true
	for e: Array in edges:
		var a: Vector2i = rooms[e[0]].get_center()
		var b: Vector2i = rooms[e[1]].get_center()
		var pts: Array
		if (e[0] as Vector2i).y == (e[1] as Vector2i).y:
			var mx := (a.x + b.x) / 2
			pts = [a, Vector2i(mx, a.y), Vector2i(mx, b.y), b]
		else:
			var my := (a.y + b.y) / 2
			pts = [a, Vector2i(a.x, my), Vector2i(b.x, my), b]
		for k in range(pts.size() - 1):
			_carve(floor_c, corridor, pts[k], pts[k + 1])
	# Poças (bloqueiam): longe dos corredores; nunca na entrada/chefe.
	var hazard := {}
	var hz_name := String(th["hazard"][0])
	if hz_name != "":
		for s: Vector2i in rooms:
			if s == boss or s == entrance or _rng.randf() >= float(th["hazard"][1]):
				continue
			# Os corredores cruzam o meio da sala: a poça vai num "quadrante"
			# (melhor de 8 centros sorteados = o que cobre mais células).
			var r: Rect2i = rooms[s]
			var rad := _rng.randf_range(1.6, 2.6)
			var best: Array = []
			for k in 8:
				var hc := Vector2i(_rng.randi_range(r.position.x + 1, r.end.x - 2), _rng.randi_range(r.position.y + 1, r.end.y - 2))
				var cells: Array = []
				for x in range(hc.x - 3, hc.x + 4):
					for y in range(hc.y - 3, hc.y + 4):
						var p := Vector2i(x, y)
						if Vector2(p - hc).length() <= rad and floor_c.has(p) and r.has_point(p) and not _near(corridor, p, 1):
							cells.append(p)
				if cells.size() > best.size():
					best = cells
			if best.size() >= 3:
				for p: Vector2i in best:
					hazard[p] = true
	# Objetos com colisão nos cantos das salas comuns.
	var decor := {}
	var decor_names: Array = th["decor"]
	for s: Vector2i in rooms:
		if s == boss or s == entrance:
			continue
		var r: Rect2i = rooms[s]
		for corner: Vector2i in [r.position + Vector2i(1, 1), Vector2i(r.end.x - 2, r.position.y + 1),
				Vector2i(r.position.x + 1, r.end.y - 2), r.end - Vector2i(2, 2)]:
			if _all_free_around(floor_c, hazard, corner) and not _near(corridor, corner, 1):
				decor[corner] = decor_names[_rng.randi_range(0, decor_names.size() - 1)]
	# Pontos: entrada, saída, chefe, baú.
	var used := {}
	var walk := func(p: Vector2i) -> bool:
		return floor_c.has(p) and not hazard.has(p) and not decor.has(p)
	var r0: Rect2i = rooms[entrance]
	var exit_cell := Vector2i(r0.position.x + 1, r0.get_center().y)
	var spawn_cell := exit_cell + Vector2i(2, 0)
	var rb: Rect2i = rooms[boss]
	var bc := rb.get_center()
	var boss_cell := bc
	var chest_cell := Vector2i(rb.end.x - 3, rb.position.y + 2)
	var boss_exit := Vector2i(rb.end.x - 3, rb.end.y - 3)
	for p: Vector2i in [exit_cell, spawn_cell, boss_cell, chest_cell, boss_exit]:
		used[p] = true
	# Spawners.
	var mobs: Array = d["mobs"]
	var spawners: Array = []   # [nome, célula, mob_id, fundo?]
	var keys: Array = rooms.keys()
	keys.sort()
	var count := {}
	for s: Vector2i in keys:
		if s == boss or s == entrance:
			continue
		var r: Rect2i = rooms[s]
		var n := 2 if r.size.x * r.size.y < 72 else 3
		var tries := 0
		var placed := 0
		while placed < n and tries < 200:
			tries += 1
			var p := Vector2i(_rng.randi_range(r.position.x + 1, r.end.x - 2), _rng.randi_range(r.position.y + 1, r.end.y - 2))
			if not walk.call(p) or used.has(p) or _near(hazard, p, 1) or _near(used, p, 2) or _near(decor, p, 1):
				continue
			used[p] = true
			var mob := _pick_mob(mobs)
			count[mob] = int(count.get(mob, 0)) + 1
			spawners.append(["%sSpawn%d" % [_camel(mob), count[mob]], p, mob, int(depth[s]) * 2 >= maxd])
			placed += 1
	# BFS da entrada: chefe, baú, saídas e spawners alcançáveis; bolsões
	# isolados (atrás de poça) viram poça.
	var reach := _bfs(spawn_cell, walk, size)
	for p: Vector2i in floor_c:
		if walk.call(p) and not reach.has(p):
			hazard[p] = true
	var ok := true
	for p: Vector2i in [exit_cell, boss_cell, chest_cell, boss_exit]:
		if not reach.has(p):
			push_error("%s: ponto %s inalcançável" % [id, p])
			ok = false
	for sp: Array in spawners:
		if not reach.has(sp[1]):
			push_error("%s: spawner %s inalcançável" % [id, sp[0]])
			ok = false
	if not ok:
		return FAILED
	# Pinta.
	var root := Node2D.new()
	root.name = "Dg%sTiles" % _camel(id)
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
	var paint := {}  # célula -> nome do chão (prévia)
	var objs := {}
	var scatter: Array = th["scatter"]
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			var nm: String
			if hazard.has(c):
				nm = hz_name
			elif floor_c.has(c):
				nm = _pick(th["floor"])
			else:
				nm = _pick(th["wall"])
			var t := _tile(nm)
			ground.set_cell(c, t[0], t[1])
			paint[c] = nm
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			var on := ""
			if decor.has(c):
				on = decor[c]
			elif not floor_c.has(c) and floor_c.has(c + Vector2i.DOWN) and not hazard.has(c + Vector2i.DOWN) and _rng.randf() < float(th["torch"]):
				on = "torch"
			elif walk.call(c) and not used.has(c) and not corridor.has(c) and not (scatter[0] as Array).is_empty() and _rng.randf() < float(scatter[1]):
				on = scatter[0][_rng.randi_range(0, scatter[0].size() - 1)]
			if on != "":
				var t := _tile(on)
				objects.set_cell(c, t[0], t[1])
				objs[c] = on
	var tiles_path := "res://scenes/world/dg_%s_tiles.tscn" % id
	var packed := PackedScene.new()
	packed.pack(root)
	var err := ResourceSaver.save(packed, tiles_path)
	root.free()
	if err != OK:
		push_error("Falha ao salvar %s: %d" % [tiles_path, err])
		return err
	err = _write_world(d, tiles_path, exit_cell, spawn_cell, boss_cell, chest_cell, boss_exit, spawners)
	if err != OK:
		return err
	# Regiões.
	var deep_rects: Array = []
	for s: Vector2i in keys:
		if s != boss and int(depth[s]) * 2 >= maxd:
			var r: Rect2i = rooms[s]
			deep_rects.append([r.position.x - 1, r.position.y - 1, r.size.x + 2, r.size.y + 2])
	var dname := String(d["name"])
	var bl := int(d["boss_level"])
	_regions_out.append({"id": "dg_%s" % id, "name": dname, "map": String(d["map_id"]), "biome": "dungeon",
		"loot_biome": String(d["biome"]), "level": _ivec(d["level"]), "loot_tier": int(d["tier"]), "priority": 0, "rects": []})
	_regions_out.append({"id": "dg_%s_deep" % id, "name": "Fundo: %s" % dname, "map": String(d["map_id"]), "biome": "dungeon",
		"loot_biome": String(d["biome"]), "level": _ivec(d["deep_level"]), "loot_tier": int(d["tier"]), "priority": 10, "rects": deep_rects})
	_regions_out.append({"id": "dg_%s_boss" % id, "name": "Covil: %s" % dname, "map": String(d["map_id"]), "biome": "dungeon",
		"loot_biome": String(d["biome"]), "level": [maxi(1, bl - 2), bl], "loot_tier": int(d["boss_tier"]), "priority": 20,
		"rects": [[rb.position.x - 1, rb.position.y - 1, rb.size.x + 2, rb.size.y + 2]]})
	if _preview_dir != "":
		_preview(id, size, paint, objs, spawners, spawn_cell, exit_cell, boss_cell, chest_cell, tileset)
	print("%s: %dx%d, %d salas, chefe na vaga %s (prof. %d), %d spawners, %d poças." % [
		id, size.x, size.y, rooms.size(), boss, maxd, spawners.size(), hazard.size()])
	return OK

func _tree_depth(start: Vector2i, edges: Array) -> Dictionary:
	var depth := {start: 0}
	var q: Array = [start]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for e: Array in edges:
			for k in 2:
				if e[k] == c and not depth.has(e[1 - k]):
					depth[e[1 - k]] = int(depth[c]) + 1
					q.append(e[1 - k])
	return depth

func _ivec(a: Array) -> Array:
	return [int(a[0]), int(a[1])]

func _has_edge(edges: Array, a: Vector2i, b: Vector2i) -> bool:
	for e: Array in edges:
		if (e[0] == a and e[1] == b) or (e[0] == b and e[1] == a):
			return true
	return false

func _carve(cells: Dictionary, corridor: Dictionary, a: Vector2i, b: Vector2i) -> void:
	for x in range(mini(a.x, b.x) - 1, maxi(a.x, b.x) + 2):
		for y in range(mini(a.y, b.y) - 1, maxi(a.y, b.y) + 2):
			cells[Vector2i(x, y)] = true
			corridor[Vector2i(x, y)] = true

func _near(cells: Dictionary, p: Vector2i, r: int) -> bool:
	for dx in range(-r, r + 1):
		for dy in range(-r, r + 1):
			if cells.has(p + Vector2i(dx, dy)):
				return true
	return false

func _all_free_around(floor_c: Dictionary, hazard: Dictionary, c: Vector2i) -> bool:
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var p := c + Vector2i(dx, dy)
			if not floor_c.has(p) or hazard.has(p):
				return false
	return true

func _bfs(start: Vector2i, walk: Callable, size: Vector2i) -> Dictionary:
	var seen := {start: true}
	var q: Array = [start]
	var head := 0
	while head < q.size():
		var c: Vector2i = q[head]
		head += 1
		for dv: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var n := c + dv
			if n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y or seen.has(n) or not walk.call(n):
				continue
			seen[n] = true
			q.append(n)
	return seen

func _camel(s: String) -> String:
	var out := ""
	for part in s.split("_"):
		out += part.capitalize().replace(" ", "")
	return out

func _px(c: Vector2i) -> String:
	return "Vector2(%d, %d)" % [c.x * TILE + TILE / 2, c.y * TILE + TILE / 2]

# ------------------------------------------------------------------ cena

func _write_world(d: Dictionary, tiles_path: String, exit_cell: Vector2i, spawn_cell: Vector2i,
		boss_cell: Vector2i, chest_cell: Vector2i, boss_exit: Vector2i, spawners: Array) -> int:
	var id := String(d["id"])
	var map_id := String(d["map_id"])
	var L: PackedStringArray = []
	L.append("[gd_scene load_steps=7 format=3]")
	L.append("")
	L.append("[ext_resource type=\"PackedScene\" uid=\"uid://b1enemy00001\" path=\"res://scenes/enemies/enemy.tscn\" id=\"1_enemy\"]")
	L.append("[ext_resource type=\"PackedScene\" uid=\"uid://b1spawner001\" path=\"res://scenes/world/enemy_spawner.tscn\" id=\"2_spawner\"]")
	L.append("[ext_resource type=\"PackedScene\" path=\"%s\" id=\"3_tiles\"]" % tiles_path)
	L.append("[ext_resource type=\"Script\" path=\"res://scripts/world/game_map.gd\" id=\"4_map\"]")
	L.append("[ext_resource type=\"Script\" path=\"res://scripts/world/map_exit.gd\" id=\"5_exit\"]")
	L.append("[ext_resource type=\"PackedScene\" uid=\"uid://b1chest00001\" path=\"res://scenes/world/chest.tscn\" id=\"6_chest\"]")
	L.append("")
	L.append("[node name=\"WorldDg%s\" type=\"Node2D\"]" % _camel(id))
	L.append("script = ExtResource(\"4_map\")")
	L.append("map_id = \"%s\"" % map_id)
	L.append("display_name = %s" % JSON.stringify(String(d["name"])))
	L.append("is_dungeon = true")
	L.append("metadata/generated_by = \"tools/build_dungeons_v7.gd\"")
	L.append("")
	L.append("[node name=\"Tiles\" parent=\".\" instance=ExtResource(\"3_tiles\")]")
	L.append("")
	L.append("[node name=\"PlayerSpawn\" type=\"Marker2D\" parent=\".\" groups=[\"spawn_point\"]]")
	L.append("position = %s" % _px(spawn_cell))
	L.append("")
	for e: Array in [["ExitToOverworld", exit_cell], ["ExitBossRoom", boss_exit]]:
		L.append("[node name=\"%s\" type=\"Area2D\" parent=\".\"]" % e[0])
		L.append("position = %s" % _px(e[1]))
		L.append("script = ExtResource(\"5_exit\")")
		L.append("target_map = \"overworld\"")
		L.append("target_spawn = \"FromDungeon_%s\"" % id)
		L.append("prompt = \"E para sair\"")
		L.append("stairs_style = \"up\"")
		L.append("")
	for sp: Array in spawners:
		L.append("[node name=\"%s\" parent=\".\" instance=ExtResource(\"2_spawner\")]" % sp[0])
		L.append("position = %s" % _px(sp[1]))
		L.append("enemy_scene = ExtResource(\"1_enemy\")")
		L.append("mob_id = \"%s\"" % sp[2])
		L.append("leash_range = 260.0")
		L.append("")
	L.append("[node name=\"BossSpawn\" parent=\".\" instance=ExtResource(\"2_spawner\")]")
	L.append("position = %s" % _px(boss_cell))
	L.append("enemy_scene = ExtResource(\"1_enemy\")")
	L.append("mob_id = \"%s\"" % String(d["boss"]))
	L.append("leash_range = 300.0")
	L.append("fixed_level = %d" % int(d["boss_level"]))
	L.append("")
	L.append("[node name=\"RewardChest\" parent=\".\" instance=ExtResource(\"6_chest\")]")
	L.append("position = %s" % _px(chest_cell))
	L.append("chest_id = \"dg_%s_reward\"" % id)
	L.append("")
	var path := "res://scenes/world/world_%s.tscn" % map_id
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("não abriu %s" % path)
		return FAILED
	f.store_string("\n".join(L))
	f.close()
	return OK

# ------------------------------------------------------------------ regiões

func _write_regions(ids: Array) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REGIONS_PATH))
	var keep: Array = []
	for r: Dictionary in data.get("regions", []):
		var rid := String(r["id"])
		var drop := false
		for id: String in ids:
			if rid == "dg_" + id or rid.begins_with("dg_%s_" % id):
				drop = true
		if not drop:
			keep.append(r)
	keep.append_array(_regions_out)
	data["regions"] = keep
	var lines: PackedStringArray = ["{", "\t\"_doc\": %s," % JSON.stringify(String(data.get("_doc", ""))), "\t\"regions\": ["]
	for ri in keep.size():
		var r: Dictionary = keep[ri]
		var parts: PackedStringArray = []
		for key: String in r:
			parts.append("\t\t\t%s: %s" % [JSON.stringify(key), JSON.stringify(r[key])])
		lines.append("\t\t{")
		lines.append(",\n".join(parts))
		lines.append("\t\t}" + ("," if ri < keep.size() - 1 else ""))
	lines.append("\t]")
	lines.append("}")
	var f := FileAccess.open(REGIONS_PATH, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("regions.json: %d regiões (%d das dungeons v7 regravadas)." % [keep.size(), _regions_out.size()])

# ------------------------------------------------------------------ prévia

var _avg_cache := {}

func _avg(tileset: TileSet, nm: String) -> Color:
	if _avg_cache.has(nm):
		return _avg_cache[nm]
	var t := _tile(nm)
	var src := tileset.get_source(t[0]) as TileSetAtlasSource
	var img := src.texture.get_image()
	if img.is_compressed():
		img.decompress()
	var acc := Vector4.ZERO
	var n := 0.0
	var co: Vector2i = t[1]
	for y in TILE:
		for x in TILE:
			var c := img.get_pixel(co.x * TILE + x, co.y * TILE + y)
			if c.a > 0.5:
				acc += Vector4(c.r, c.g, c.b, 1)
				n += 1
	var col := Color(acc.x / maxf(n, 1), acc.y / maxf(n, 1), acc.z / maxf(n, 1))
	_avg_cache[nm] = col
	return col

func _preview(id: String, size: Vector2i, paint: Dictionary, objs: Dictionary, spawners: Array,
		spawn_cell: Vector2i, exit_cell: Vector2i, boss_cell: Vector2i, chest_cell: Vector2i, tileset: TileSet) -> void:
	DirAccess.make_dir_recursive_absolute(_preview_dir)
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	for c: Vector2i in paint:
		var col := _avg(tileset, paint[c])
		if objs.has(c) and String(objs[c]) != "torch":
			col = col.lerp(_avg(tileset, objs[c]), 0.6)
		img.set_pixelv(c, col)
	for sp: Array in spawners:
		img.set_pixelv(sp[1], Color(1, 0.15, 0.15))
	img.set_pixelv(spawn_cell, Color(0.2, 1, 0.3))
	img.set_pixelv(exit_cell, Color(0.2, 0.6, 1))
	img.set_pixelv(boss_cell, Color(1, 0.2, 1))
	img.set_pixelv(chest_cell, Color(1, 0.9, 0.1))
	img.save_png(_preview_dir.path_join("dg_%s.png" % id))
	var big := img.duplicate() as Image
	big.resize(size.x * 6, size.y * 6, Image.INTERPOLATE_NEAREST)
	big.save_png(_preview_dir.path_join("dg_%s_x6.png" % id))
