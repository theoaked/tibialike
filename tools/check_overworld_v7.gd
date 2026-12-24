extends SceneTree
## Checagem headless do OVERWORLD (v7 parte 2, Agente G — item G6):
##  - layout (data/world_layout.json): assentamentos por bioma/tipo do
##    contrato, acampamentos, entradas de dungeon, nomes únicos;
##  - tamanho do mapa (~600 x 450), source 1 do TileSet = biome_tiles.json
##    (colisões batem), PNG do atlas no layout 8 x 9;
##  - toda cidade/vilarejo/acampamento/entrada (e a Cripta/Caverna)
##    alcançável a pé a partir do spawn (BFS na grade real do jogo);
##    cratera cercada por montanhas com 1–2 passagens;
##  - regiões cobrindo todo tile andável; seguras nas cidades/vilarejos, não
##    na ruína; level perto da estrada < longe; acampamentos mais fortes;
##  - spawners: várias centenas, nenhum em tile bloqueado, mob existente e
##    da lista biome_mobs do pool, região de caça coerente com o pool;
##  - placas com o nome do lugar (cor clara); entradas de dungeon abertas
##    (v7 parte 4) com ponto de volta `FromDungeon_<id>`;
##  - Cripta/Caverna: descer e voltar para o overworld no ponto certo;
##  - save antigo (v2, mapa `town`) migra para `overworld` na mesma posição.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_overworld_v7.gd -- --save-path=<tmp>/
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

const LAYOUT_PATH := "res://data/world_layout.json"
const BIOME_JSON := "res://assets/tiles/biome_tiles.json"
const EXPECTED := {
	# bioma: [cidades (city+port+ruin), vilarejos]
	"forest": [1, 3], "desert": [1, 5], "plains": [2, 6], "snow": [2, 3], "cataclysm": [0, 0],
}

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _layout: Dictionary
var _toasts: Array[String] = []

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 200000:
		printerr("check_overworld_v7: tempo esgotado")
		quit(1)
	if not _started:
		_started = true
		_run.call_deferred()
	return false

func _g(n: String) -> Node:
	return root.get_node("/root/" + n)

func _check(cond: bool, msg: String) -> void:
	if cond:
		_oks += 1
	else:
		_fails.append(msg)
		printerr("FALHOU: ", msg)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _wait_s(t: float) -> void:
	await create_timer(t, true).timeout

func _v2(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_overworld_v7: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	_layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	_g("EventBus").toast_requested.connect(func(m: String) -> void: _toasts.append(m))
	_check_layout()
	_check_tileset()
	await _check_game()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_overworld_v7: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# ---------------------------------------------------------------- layout

func _check_layout() -> void:
	print("=== layout")
	var count := {}
	var names := {}
	var ports := 0
	var ruins := 0
	for s: Dictionary in _layout["settlements"]:
		var b := String(s["biome"])
		if not count.has(b):
			count[b] = [0, 0]
		var t := String(s["type"])
		if t == "village":
			count[b][1] += 1
		else:
			count[b][0] += 1
		ports += 1 if t == "port" else 0
		ruins += 1 if t == "ruin" else 0
		_check(not names.has(String(s["name"])) and String(s["name"]).length() > 3, "nome único: %s" % s["name"])
		names[String(s["name"])] = true
	for b: String in EXPECTED:
		_check(count.get(b, [0, 0]) == EXPECTED[b], "%s: cidades/vilarejos %s (esperado %s)" % [b, count.get(b, [0, 0]), EXPECTED[b]])
	_check(ports == 1, "1 cidade portuária (%d)" % ports)
	var ruin_biome := ""
	for s: Dictionary in _layout["settlements"]:
		if String(s["type"]) == "ruin":
			ruin_biome = String(s["biome"])
		if String(s["type"]) == "port":
			_check(String(s["biome"]) == "plains", "porto nas planícies")
	_check(ruins == 1 and ruin_biome == "snow", "1 ruína, na neve")
	var camps := {}
	for c: Dictionary in _layout["camps"]:
		camps[String(c["biome"])] = int(camps.get(String(c["biome"]), 0)) + 1
	for b in ["forest", "desert"]:
		_check(int(camps.get(b, 0)) >= 2 and int(camps.get(b, 0)) <= 3, "%s: 2–3 acampamentos tribais (%d)" % [b, camps.get(b, 0)])
	var dg := {}
	for d: Dictionary in _layout["dungeons"]:
		dg[String(d["biome"])] = int(dg.get(String(d["biome"]), 0)) + 1
		# v7 parte 4: as 11 entradas abriram (mapa registrado e cena existe).
		var mid := String(d["map_id"])
		var wmaps: Dictionary = _g("WorldManager").MAPS
		_check(wmaps.has(mid) and ResourceLoader.exists(String(wmaps[mid])), "entrada %s aberta (mapa %s registrado e com cena)" % [d["id"], mid])
	for b in ["forest", "plains", "desert", "snow", "cataclysm"]:
		_check(int(dg.get(b, 0)) >= 2 and int(dg.get(b, 0)) <= 3, "%s: 2–3 entradas de dungeon (%d)" % [b, dg.get(b, 0)])
	var mobs: Node = _g("MobDB")
	var bad := []
	for k: String in _layout["biome_mobs"]:
		for e: Dictionary in _layout["biome_mobs"][k]:
			var mob: Dictionary = mobs.get_mob(String(e["mob_id"]))
			if mob.is_empty() or not mob.get("boss", {}).is_empty():
				bad.append("%s:%s" % [k, e["mob_id"]])
	_check(bad.is_empty(), "biome_mobs só com mobs existentes e sem chefes %s" % [bad])
	var sz: Array = _layout["size"]
	_check(int(sz[0]) >= 550 and int(sz[1]) >= 400, "mapa grande %s" % [sz])

func _check_tileset() -> void:
	print("=== tileset")
	var ts: TileSet = load("res://assets/tiles/world_tileset.tres")
	_check(ts.has_source(0) and ts.has_source(1), "TileSet com source 0 e 1")
	var bj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BIOME_JSON))
	var src := ts.get_source(1) as TileSetAtlasSource
	var tex_ok := src != null and src.texture != null and src.texture.get_size() == Vector2(256, 288)
	_check(tex_ok, "biome_tiles.png 256 x 288 (8 x 9 de 32 px)")
	var wrong := []
	for n: String in bj["tiles"]:
		var e: Array = bj["tiles"][n]
		var co := Vector2i(int(e[0]), int(e[1]))
		if src == null or not src.has_tile(co):
			wrong.append(n)
			continue
		var data := src.get_tile_data(co, 0)
		var has_col := data.get_collision_polygons_count(0) > 0
		if String(data.get_custom_data("name")) != n or has_col != (String(e[2]) != ""):
			wrong.append(n)
	_check(wrong.is_empty(), "source 1: nomes e colisões batem com o JSON %s" % [wrong])

# ---------------------------------------------------------------- jogo

func _new_game(cls: String) -> void:
	if is_instance_valid(_main):
		_main.queue_free()
		await _wait(3)
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	paused = false
	var t0 := Time.get_ticks_msec()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	var t1 := Time.get_ticks_msec()
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("class_chosen"):
			c._on_chosen(cls)
	await _wait(3)
	var t2 := Time.get_ticks_msec()
	_g("Grid").is_walkable(Vector2i.ZERO)
	var t3 := Time.get_ticks_msec()
	print("tempo: main+overworld %d ms, primeiros frames %d ms, grade %d ms" % [t1 - t0, t2 - t1, t3 - t2])

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _unpause() -> void:
	var lu: Node = _main.get_node_or_null("PerkLevelUpPanel")
	if lu:
		lu._pending = false
		lu.close()
	paused = false

func _check_game() -> void:
	await _new_game("knight")
	var wm: Node = _g("WorldManager")
	var wr: Node = _g("WorldRegions")
	var grid: Node = _g("Grid")
	var world: Node = wm.get_current_map()
	_check(wm.current_map_id == "overworld" and world.get("map_id") == "overworld", "partida nova no overworld (%s)" % wm.current_map_id)
	var p := _player()
	var relief := world.get_node("OverworldRelief")
	_check(_main.y_sort_enabled and world.y_sort_enabled and relief.y_sort_enabled
		and p.z_index == world.z_index + relief.z_index, "jogador e cenário compartilham a ordenação por Y")
	var pc: Vector2i = grid.world_to_cell(p.global_position)
	_check(String(wr.region_at("overworld", pc).get("id", "")) == "town_walls", "player nasce na cidade da Floresta (%s)" % [pc])
	var rect: Rect2i = grid.get_rect()
	print("overworld: %s células" % rect.size)
	_check(rect.size.x >= 550 and rect.size.y >= 400, "tamanho do overworld %s" % rect.size)
	# --- BFS na grade real
	var reach := _bfs(grid, pc, rect)
	for npc in get_nodes_in_group("npc"):
		var cell: Vector2i = grid.world_to_cell(npc.global_position)
		var accessible := false
		for d in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
			if rect.has_point(cell + d) and reach[_i(rect, cell + d)] == 1:
				accessible = true
				break
		_check(accessible, "NPC acessível a pé: " + npc.npc_id)
	var caches := get_nodes_in_group("chest")
	_check(caches.size() == 25, "25 baús de exploração")
	var unique := {}
	for chest in caches:
		var cell: Vector2i = grid.world_to_cell(chest.global_position)
		var id: String = chest.chest_id
		var region: Dictionary = wr.region_at("overworld", cell)
		_check(not unique.has(cell) and not grid.is_walkable(cell), id + " ocupa uma célula própria")
		unique[cell] = true
		_check(reach[_i(rect, cell + Vector2i.DOWN)] == 1, id + " acessível a pé pelo sul")
		_check(not region.is_empty() and not wr.is_safe(region), id + " fora das cidades")
		for entry in wm.get_chest_items(id):
			var item: Dictionary = _g("ItemDB").get_item(entry.item_id)
			if item.get("rarity") == "legendary":
				_check(wr.level_range(region).x >= 55 and item.biome == wr.biome(region), id + " lendário de área avançada")
			elif item.get("rarity") == "epic":
				_check(wr.level_range(region).x >= 40, id + " épico de área avançada")
	var targets := []
	for s: Dictionary in _layout["settlements"]:
		targets.append([String(s["name"]), _v2(s["cell"])])
	for c: Dictionary in _layout["camps"]:
		targets.append([String(c["name"]), _v2(c["cell"]) + Vector2i(0, 1)])
	for d: Dictionary in _layout["dungeons"]:
		targets.append([String(d["name"]), _v2(d["cell"])])
	for n in ["CryptEntrance", "CaveEntrance"]:
		targets.append([n, grid.world_to_cell((world.get_node(n) as Node2D).global_position)])
	for t: Array in targets:
		var c: Vector2i = t[1]
		_check(rect.has_point(c) and reach[_i(rect, c)] == 1, "alcançável a pé: %s %s" % [t[0], c])
	# --- cratera: anel de montanhas com 1–2 passagens
	var cr: Dictionary = _layout["crater"]
	var cc := _v2(cr["center"])
	var rad := float(cr["radius"]) + float(cr["ring"]) * 0.5
	var arcs := 0
	var prev := false
	var first := false
	for k in 720:
		var ang := TAU * k / 720.0
		var c := cc + Vector2i((Vector2(cos(ang), sin(ang)) * rad).round())
		var w: bool = grid.is_walkable(c)
		if k == 0:
			first = w
		elif w and not prev:
			arcs += 1
		prev = w
	if first and not prev:
		arcs += 1
	elif first and prev and arcs == 0:
		arcs = 1
	_check(arcs >= 1 and arcs <= 2, "cratera: %d passagem(ns) pelo anel de montanhas" % arcs)
	# --- regiões cobrem todo tile andável
	var cover := PackedByteArray()
	cover.resize(rect.size.x * rect.size.y)
	for r: Dictionary in wr.regions:
		if String(r.get("map", "")) != "overworld":
			continue
		for rc in r.get("rects", []):
			var rr := Rect2i(int(rc[0]), int(rc[1]), int(rc[2]), int(rc[3])).intersection(rect)
			for y in range(rr.position.y, rr.end.y):
				for x in range(rr.position.x, rr.end.x):
					cover[(y - rect.position.y) * rect.size.x + (x - rect.position.x)] = 1
	var uncovered := 0
	var walkable := 0
	for y in rect.size.y:
		for x in rect.size.x:
			var c := rect.position + Vector2i(x, y)
			if grid.is_walkable(c):
				walkable += 1
				if cover[y * rect.size.x + x] == 0:
					uncovered += 1
	_check(uncovered == 0, "regiões cobrem os %d tiles andáveis (%d sem região)" % [walkable, uncovered])
	# --- seguras / ruína / acampamentos / level por distância da estrada
	for s: Dictionary in _layout["settlements"]:
		var r: Dictionary = wr.region_at("overworld", _v2(s["cell"]))
		if String(s["type"]) == "ruin":
			_check(not r.is_empty() and not wr.is_safe(r), "ruína %s não é segura (%s)" % [s["name"], r.get("id", "-")])
		else:
			_check(wr.is_safe(r), "%s segura (%s)" % [s["name"], r.get("id", "-")])
	for b in ["forest", "plains", "desert", "snow"]:
		var road: Dictionary = wr.get_region("ow_%s_road" % b)
		var deep: Dictionary = wr.get_region("ow_%s_deep" % b)
		var wild: Dictionary = wr.get_region("ow_%s_wild" % b)
		_check(not road.is_empty() and not wild.is_empty(), "%s: regiões de estrada e ermos" % b)
		if not road.is_empty() and not wild.is_empty():
			_check(wr.level_range(road).x < wr.level_range(wild).x, "%s: level perto da estrada < longe" % b)
		if not deep.is_empty():
			_check(wr.level_range(wild).x < wr.level_range(deep).x, "%s: profundezas mais fortes que os ermos" % b)
		var lv: Array = _layout["biomes"][b]["level"]
		_check(wr.level_range(road).x == int(lv[0]), "%s: estrada no level mínimo do bioma (%d)" % [b, int(lv[0])])
	for c: Dictionary in _layout["camps"]:
		var r: Dictionary = wr.region_at("overworld", _v2(c["cell"]))
		var road: Dictionary = wr.get_region("ow_%s_road" % c["biome"])
		_check(String(r.get("id", "")) == "ow_camp_%s" % c["id"] and wr.level_range(r).x > wr.level_range(road).y, "acampamento %s mais forte (%s)" % [c["name"], wr.level_range(r)])
	var core: Dictionary = wr.region_at("overworld", cc)
	_check(wr.biome(core) == "cataclysm" and wr.tier(core) == 5 and wr.level_range(core).y == 100, "centro da cratera: cataclismo tier 5 até nv 100")
	# --- spawners
	var spawners := get_nodes_in_group("enemy_spawner")
	_check(spawners.size() >= 300, "várias centenas de spawners (%d)" % spawners.size())
	var mobs: Node = _g("MobDB")
	var bad_walk := 0
	var bad_reach := 0
	var bad_pool := 0
	var bad_region := 0
	var with_mob := 0
	var bad_level := 0
	for sp: Node2D in spawners:
		var c: Vector2i = grid.world_to_cell(sp.global_position)
		if not grid.is_walkable(c):
			bad_walk += 1
			printerr("spawner em tile bloqueado: %s %s" % [sp.name, c])
		elif reach[_i(rect, c)] == 0:
			bad_reach += 1
		var r: Dictionary = wr.region_of_node(sp)
		if r.is_empty() or wr.is_safe(r):
			bad_region += 1
			printerr("spawner fora de região de caça: %s %s" % [sp.name, r.get("id", "-")])
		if sp.has_meta("mob_pool"):
			var pool := String(sp.get_meta("mob_pool"))
			var ids := []
			for e: Dictionary in _layout["biome_mobs"].get(pool, []):
				ids.append(String(e["mob_id"]))
			if not ids.has(String(sp.mob_id)) or mobs.get_mob(String(sp.mob_id)).is_empty():
				bad_pool += 1
			var rid := String(r.get("id", ""))
			var expect_ok := rid == "ow_" + pool or (pool.ends_with("_tribe") and rid.begins_with("ow_camp_")) \
				or (pool == "snow_ruin" and rid.begins_with("ow_ruin_")) or (pool == "cataclysm_pass" and rid.begins_with("ow_pass_"))
			if not expect_ok:
				bad_region += 1
				printerr("pool %s em região %s (%s)" % [pool, rid, sp.name])
		var mob: Node = sp.get_current()
		if mob:
			with_mob += 1
			var lr: Vector2i = wr.level_range(r)
			if int(mob.level) < lr.x or int(mob.level) > lr.y:
				bad_level += 1
	_check(bad_walk == 0, "nenhum spawner em tile bloqueado (%d)" % bad_walk)
	_check(bad_reach == 0, "spawners alcançáveis a pé (%d fora)" % bad_reach)
	_check(bad_pool == 0, "mob de cada spawner vem do seu pool em biome_mobs (%d errados)" % bad_pool)
	_check(bad_region == 0, "spawners em região de caça coerente com o pool (%d errados)" % bad_region)
	_check(with_mob > 0 and bad_level == 0, "mobs vivos (%d) com level na faixa da região (%d fora)" % [with_mob, bad_level])
	# --- placas
	var signs := get_nodes_in_group("place_sign")
	# v7 parte 5: + 1 placa por desembarque do barco (travel.landings).
	var expected_signs: int = _layout["settlements"].size() + _layout["camps"].size() + _layout["dungeons"].size() \
		+ _layout.get("travel", {}).get("landings", []).size()
	_check(signs.size() == expected_signs, "placas com nome: %d (esperado %d)" % [signs.size(), expected_signs])
	var sign_names := {}
	var dark := 0
	for s: Label in signs:
		sign_names[s.text] = true
		if s.get_theme_color("font_color").get_luminance() < 0.6 or s.get_theme_constant("outline_size") < 2:
			dark += 1
	_check(dark == 0, "placas em cor clara com contorno (%d escuras)" % dark)
	for s: Dictionary in _layout["settlements"]:
		_check(sign_names.has(String(s["name"])), "placa de %s" % s["name"])
	# --- entradas de dungeon (v7 parte 4: abertas; ida e volta de cada uma
	# em tools/check_dungeons_v7.gd)
	_unpause()
	for d: Dictionary in _layout["dungeons"]:
		var ex: Node = world.get_node_or_null("Dungeon_%s" % d["id"])
		_check(ex != null and ex.is_open() and String(ex.target_map) == String(d["map_id"]), "entrada %s aberta, leva a %s" % [d["id"], d["map_id"]])
		var back: Node2D = world.get_node_or_null("FromDungeon_%s" % d["id"]) as Node2D
		_check(back != null and back.is_in_group("spawn_point") and grid.is_walkable(grid.world_to_cell(back.global_position))
			and grid.world_to_cell(back.global_position) == _v2(d["cell"]) + Vector2i(0, 1),
			"ponto de volta FromDungeon_%s ao sul da escada, andável" % d["id"])
		_check(not sign_names.has("%s (em breve)" % d["name"]) and sign_names.has(String(d["name"])), "placa de %s sem 'em breve'" % d["name"])
	# --- Cripta e Caverna: ir e voltar
	for pair in [["crypt", "ExitToTown", Vector2(-944, -720)], ["cave", "ExitToTown", Vector2(1296, -976)]]:
		wm.load_map_now(pair[0])
		await _wait(6)
		_unpause()
		_check(wm.current_map_id == pair[0], "entrou em %s" % pair[0])
		_check(not _main.y_sort_enabled, "preserva a ordem das camadas em %s" % pair[0])
		var exit: Node = wm.get_current_map().get_node_or_null(pair[1])
		if exit == null:
			for n in get_nodes_in_group("map_exit"):
				if wm.get_current_map().is_ancestor_of(n):
					exit = n
		_check(exit != null and String(exit.target_map) == "overworld", "%s: saída leva ao overworld" % pair[0])
		if exit:
			exit.activate()
			for i in 120:
				await process_frame
				if not wm.is_changing() and wm.current_map_id == "overworld":
					break
			await _wait(4)
			_unpause()
			_check(wm.current_map_id == "overworld", "%s → overworld" % pair[0])
			_check(_main.y_sort_enabled, "restaura a ordenação por Y ao voltar de %s" % pair[0])
			_check(_player().global_position.distance_to(pair[2]) < 48.0, "%s: volta perto da entrada (%s)" % [pair[0], _player().global_position])
	# --- migração de save
	await _check_migration()

func _bfs(grid: Node, start: Vector2i, rect: Rect2i) -> PackedByteArray:
	var reach := PackedByteArray()
	reach.resize(rect.size.x * rect.size.y)
	var q: Array[Vector2i] = [start]
	reach[_i(rect, start)] = 1
	var head := 0
	while head < q.size():
		var c: Vector2i = q[head]
		head += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if not rect.has_point(n):
				continue
			var k := _i(rect, n)
			if reach[k] == 0 and grid.is_walkable(n):
				reach[k] = 1
				q.append(n)
	return reach

func _i(rect: Rect2i, c: Vector2i) -> int:
	return (c.y - rect.position.y) * rect.size.x + (c.x - rect.position.x)

func _check_migration() -> void:
	print("=== migração de save")
	var ss: Node = _g("SaveSystem")
	var wm: Node = _g("WorldManager")
	_check(ss.save_game(), "salva")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ss.save_path))
	# v9: o save novo é a versão 4 (personagem sem classe); o que importa
	# aqui é ser ≥ 3 (formato overworld).
	_check(int(data["version"]) >= 3 and String(data["world"]["map_id"]) == "overworld", "save novo: versão ≥ 3, mapa overworld")
	data["version"] = 2
	data["world"]["map_id"] = "town"
	data["world"]["collected_pickups"] = {"town:HerbPickup1": 1.0}
	var old_pos := Vector2(-912, -720)
	data["player"]["position"] = [old_pos.x, old_pos.y]
	var f := FileAccess.open(ss.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	var mig: Dictionary = ss.migrate(data)
	_check(String(mig["world"]["map_id"]) == "overworld" and mig["world"]["collected_pickups"].has("overworld:HerbPickup1"), "migrate(): town → overworld e ids de pickup")
	wm.load_map_now("crypt")
	await _wait(4)
	_check(ss.load_game(), "carrega save v2 do mapa town")
	await _wait(6)
	_unpause()
	_check(wm.current_map_id == "overworld", "save antigo cai no overworld (%s)" % wm.current_map_id)
	_check(_player().global_position.distance_to(old_pos) < 2.0, "posição antiga preservada (%s vs %s)" % [_player().global_position, old_pos])
	_check(wm.collected_pickups.has("overworld:HerbPickup1"), "pickup coletado migrado")
	_check(wm.has_map("town") and wm.resolve_map_id("town") == "overworld", "'town' é apelido de 'overworld'")
