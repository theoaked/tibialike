extends SceneTree
## Checagem das pendências da v9 (Agente P).
##
##   APPDATA=<tmp> godot --headless --fixed-fps 60 --path . --script res://tools/check_pending_v9.gd -- --save-path=<tmp>/
##
## Sem `--headless` e com `--shots=<pasta>` grava screenshots (placas antes /
## depois; fronteiras de bioma com as camadas de transição escondidas =
## "antes" e visíveis = "depois").
## `--fixed-fps 60` é opcional aqui (os tempos medidos são de relógio).
##
## O que confere:
##  1. Carga do overworld: tempos do boot e da volta de dungeon (2×) com o
##     streaming de tiles (WorldManager/TileStreamer), PackedScene em memória
##     e cache em disco do Grid/MapRender; e o MESMO caminho com tudo
##     desligado ("modo antigo") para comparação. Tetos (ms, ver TETO_*):
##     escolhidos ~2× acima do medido nesta máquina e bem abaixo do antigo
##     (boot ~1,5 s no 1º frame, volta ~1,5 s), para pegar regressão sem
##     falhar por variação de máquina.
##     Streaming: camadas mestras desligadas, pedaços perto do player,
##     teleporte carrega o anel próximo no mesmo frame, projétil do player
##     bate num tile sólido (colisão dos pedaços), Grid do cache em disco =
##     Grid recalculado.
##  2. Placas: grupo de 6 mobs colados — sem sobreposição entre as placas
##     visíveis (e o modo antigo sobrepunha), alvo travado sempre visível.
##  3. Aviso de região perigosa some ao entrar numa cidade (região safe).
##  4. Transições de bioma: BFS da partida até todas as cidades (regiões
##     safe do overworld) continua achando caminho.
##  5. Projétil do Xamã Presa-Rubra com a cor do rastro (fire_trail).
##  6. HUD: orbes e linha de XP deixam o clique passar (mouse_filter
##     IGNORE; hover em cima não devolve Control), tooltip no selo de nível.
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

## Volta de dungeon -> overworld: troca síncrona + 3 frames (ms).
const TETO_VOLTA := 700.0
## Boot: 1º frame depois de instanciar o main.tscn (ms). Com o cache em
## disco ~0,4 s; a frio (1ª vez depois de regerar o mapa: Grid + MapRender
## recalculados e gravados) ~0,85 s. Antes: ~1,5 s sempre.
const TETO_BOOT_FRAME := 1200.0
## Frame mais longo andando/teleportando depois de carregado (ms).
const TETO_FRAME_STREAM := 60.0

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _main: Node
var _shots := ""
var _report: Array[String] = []
var _last_us := 0
var _frame_ms: Array[float] = []
var _measuring := false

func _process(_delta: float) -> bool:
	var now := Time.get_ticks_usec()
	if _measuring and _last_us > 0:
		_frame_ms.append((now - _last_us) / 1000.0)
	_last_us = now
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

func _note(msg: String) -> void:
	_report.append(msg)
	print("  ", msg)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_pending_v9: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	await _boot()
	await _check_load_times()
	await _check_streaming()
	await _check_nameplates()
	await _check_warning()
	await _check_city_paths()
	_check_shaman()
	await _check_hud_clicks()
	await _shots_transitions()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("---- números (check_pending_v9) ----")
	for r in _report:
		print(r)
	print("check_pending_v9: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# ---------------------------------------------------------------- util

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _tp(pos: Vector2) -> void:
	var p := _player()
	var gm = p.get("_mover")
	if gm:
		gm.teleport(pos)
	else:
		p.global_position = pos

func _hud() -> Node:
	return _main.get_node("HUD")

func _map() -> Node:
	return _g("WorldManager").get_current_map()

func _unpause() -> void:
	var lu: Node = _main.get_node_or_null("PerkLevelUpPanel")
	if lu and lu.has_method("close"):
		lu.set("_pending", false)
		lu.close()
	paused = false

func _shot(file: String) -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	await _wait(3)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(_shots.path_join(file))
	print("screenshot: ", _shots.path_join(file))

## Espera em tempo de jogo (vale com ou sem --fixed-fps).
func _seconds(t: float) -> void:
	await create_timer(t, true, false, false).timeout

func _max(a: Array) -> float:
	var m := 0.0
	for v in a:
		m = maxf(m, float(v))
	return m

func _streamer() -> Node:
	var m := _map()
	if m == null:
		return null
	var list := m.find_children("TileStreamer", "", true, false)
	return list[0] if not list.is_empty() else null

# ---------------------------------------------------------------- 1. carga

func _boot() -> void:
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	paused = false
	var t0 := Time.get_ticks_usec()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	var sync := (Time.get_ticks_usec() - t0) / 1000.0
	_frame_ms.clear()
	_last_us = Time.get_ticks_usec()
	_measuring = true
	await _wait(4)
	_measuring = false
	var first: float = _frame_ms[0] if not _frame_ms.is_empty() else 0.0
	_note("boot: main.tscn %.0f ms (síncrono: carrega e instancia tudo) + 1º frame %.0f ms (Grid %.0f ms%s, MapRender %s)" % [
		sync, first, _g("Grid").last_build_ms, " do disco" if _g("Grid").last_build_from_disk else "", _maprender_note()])
	_check(first <= TETO_BOOT_FRAME, "boot: 1º frame %.0f ms ≤ %.0f ms" % [first, TETO_BOOT_FRAME])
	for c in _main.get_children():
		if c.has_signal("class_chosen"):
			c._on_chosen("knight")
	await _wait(3)
	_unpause()

func _maprender_note() -> String:
	var MR = load("res://scenes/ui/map_render.gd")
	var parts: Array[String] = []
	for k in MR._cache.keys():
		var e: Dictionary = MR._cache[k]
		parts.append("%.0f ms%s" % [float(e["ms"]), " do disco" if bool(e.get("from_disk", false)) else ""])
	return ", ".join(parts) if not parts.is_empty() else "—"

## Troca de mapa medida: síncrono + `frames` frames.
func _measure_swap(map_id: String, spawn: String, frames: int = 3) -> Dictionary:
	_frame_ms.clear()
	var t0 := Time.get_ticks_usec()
	_g("WorldManager").load_map_now(map_id, spawn)
	var sync := (Time.get_ticks_usec() - t0) / 1000.0
	_last_us = Time.get_ticks_usec()
	_measuring = true
	await _wait(frames)
	_measuring = false
	var total := (Time.get_ticks_usec() - t0) / 1000.0
	return {"sync": sync, "frames": _frame_ms.duplicate(), "total": total, "parts": _g("WorldManager").last_swap_ms.duplicate()}

func _fmt(r: Dictionary) -> String:
	var fr: Array = (r["frames"] as Array).map(func(x): return "%.0f" % float(x))
	return "%.0f ms (síncrono %.0f [load %.0f, instancia %.0f, add %.0f] + frames %s)" % [
		r["total"], r["sync"], float(r["parts"].get("load", 0)), float(r["parts"].get("instantiate", 0)),
		float(r["parts"].get("add", 0)), ", ".join(fr)]

func _check_load_times() -> void:
	print("=== 1. carga do overworld")
	var wm := _g("WorldManager")
	# Novo (streaming + cache).
	var vals: Array[float] = []
	for dg in ["dg_raizes", "dg_mina"]:
		await _measure_swap(dg, "PlayerSpawn")
		await _wait(5)
		var r := await _measure_swap("overworld", "FromDungeon_" + dg)
		_note("volta %s -> overworld: %s" % [dg, _fmt(r)])
		vals.append(float(r["total"]))
		await _wait(10)
	for v in vals:
		_check(v <= TETO_VOLTA, "volta de dungeon %.0f ms ≤ %.0f ms" % [v, TETO_VOLTA])
	# Modo antigo, para comparar: sem streaming, sem PackedScene em memória,
	# sem cache (memória/disco) do Grid e do MapRender.
	var MR = load("res://scenes/ui/map_render.gd")
	wm.tile_streaming = false
	wm._scene_cache.clear()
	_g("Grid").disk_cache_enabled = false
	MR.disk_cache_enabled = false
	await _measure_swap("dg_raizes", "PlayerSpawn")
	await _wait(5)
	_g("Grid").invalidate(true)
	MR.clear_cache()
	var old := await _measure_swap("overworld", "FromDungeon_dg_raizes", 3)
	await _wait(3)
	_note("modo antigo (sem streaming/caches), 1ª volta: %s; Grid %.0f ms" % [_fmt(old), _g("Grid").last_build_ms])
	await _measure_swap("dg_raizes", "PlayerSpawn")
	await _wait(5)
	var old2 := await _measure_swap("overworld", "FromDungeon_dg_raizes", 3)
	_note("modo antigo, volta com Grid/MapRender já em memória: %s" % _fmt(old2))
	_check(float(old2["total"]) > vals[-1], "modo antigo (%.0f ms) mais lento que o novo (%.0f ms)" % [old2["total"], vals[-1]])
	# Religa tudo e recarrega o overworld no modo novo.
	wm.tile_streaming = true
	_g("Grid").disk_cache_enabled = true
	MR.disk_cache_enabled = true
	await _measure_swap("dg_raizes", "PlayerSpawn")
	await _wait(3)
	await _measure_swap("overworld", "FromDungeon_dg_raizes")
	await _wait(10)
	_check(_streamer() != null, "overworld novo de volta com TileStreamer")

# ---------------------------------------------------------------- 1b. streaming

func _check_streaming() -> void:
	print("=== 1b. streaming de tiles")
	var st := _streamer()
	if st == null:
		_check(false, "TileStreamer no overworld")
		return
	var masters: Array = st.sources
	var mnames: Array = masters.map(func(l): return String(l.name))
	_check(mnames.has("Ground") and mnames.has("Objects") and mnames.find("Ground") < mnames.find("Objects"),
		"camadas mestras na ordem de desenho (Ground ... Objects): %s" % str(mnames))
	for l: TileMapLayer in masters:
		_check(not l.enabled, "mestra %s desligada (só dados)" % l.name)
	var ground: TileMapLayer = _map().get_ground()
	_check(ground != null and ground in masters, "GameMap.get_ground() continua sendo a mestra")
	await _wait(30)
	var p := _player()
	var pc: Vector2i = st.chunk_of_cell(ground.local_to_map(ground.to_local(p.global_position)))
	_check(st.is_chunk_loaded(pc), "chunk do player carregado")
	var n_loaded: int = st.loaded.size()
	var total_chunks := ceili(ground.get_used_rect().size.x / 32.0) * ceili(ground.get_used_rect().size.y / 32.0)
	_note("chunks carregados: %d de %d (%.0f%% do mapa)" % [n_loaded, total_chunks, 100.0 * n_loaded / total_chunks])
	_check(n_loaded <= 25 and n_loaded >= 9, "5×5 chunks no máximo em volta do player (%d)" % n_loaded)
	var chunk_cells := 0
	for layers in st.loaded.values():
		for l: TileMapLayer in layers:
			chunk_cells += l.get_used_cells().size()
	var all_cells := 0
	for l: TileMapLayer in masters:
		all_cells += l.get_used_cells().size()
	_note("células nos pedaços: %d (mapa inteiro: %d em %d camadas)" % [chunk_cells, all_cells, masters.size()])
	# Teleporte longe: anel próximo no mesmo frame.
	var far := p.global_position + Vector2(32 * 200, 32 * 60)
	_frame_ms.clear()
	_last_us = Time.get_ticks_usec()
	_measuring = true
	_tp(far)
	await _wait(1)
	var fc: Vector2i = st.chunk_of_cell(ground.local_to_map(ground.to_local(p.global_position)))
	_check(st.is_chunk_loaded(fc), "teleporte: chunk novo carregado já no 1º frame")
	await _wait(40)
	# Anda 3 chunks para o lado (mede o frame com o streaming da fila).
	for i in 96:
		_tp(p.global_position + Vector2(32, 0))
		await _wait(1)
	_measuring = false
	var mx := _max(_frame_ms.slice(1))
	_note("streaming: frame mais longo depois do teleporte/andando %.1f ms" % mx)
	_check(mx <= TETO_FRAME_STREAM, "frame com streaming %.1f ms ≤ %.0f ms" % [mx, TETO_FRAME_STREAM])
	var c_now: Vector2i = st.chunk_of_cell(ground.local_to_map(ground.to_local(p.global_position)))
	var far_ok := true
	for k: Vector2i in st.loaded.keys():
		if maxi(absi(k.x - c_now.x), absi(k.y - c_now.y)) > 3:
			far_ok = false
	_check(far_ok, "chunks longe (> 3) descarregados")
	_tp(Vector2(-16, -16))
	await _wait(30)
	await _check_projectile_wall(st, ground)
	_check_grid_cache()

## Projétil do player bate num tile sólido (água funda/árvore) perto do player.
func _check_projectile_wall(st: Node, ground: TileMapLayer) -> void:
	var masters: Array = st.sources
	var p := _player()
	var pc: Vector2i = ground.local_to_map(ground.to_local(p.global_position))
	var found := false
	var start := Vector2.ZERO
	var dir := Vector2i.ZERO
	var wall := Vector2i.ZERO
	for r in range(3, 14):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if found or maxi(absi(dx), absi(dy)) != r:
					continue
				var c := pc + Vector2i(dx, dy)
				if not _solid_tile(masters, c):
					continue
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var clear := true
					for k in range(1, 5):
						if _solid_tile(masters, c - d * k) or not _g("Grid").is_walkable(c - d * k):
							clear = false
					if clear:
						found = true
						dir = d
						wall = c
						start = ground.to_global(ground.map_to_local(c - d * 4))
						break
	_check(found, "achou um tile sólido perto da partida para o teste do projétil")
	if not found:
		return
	var proj: Node2D = (load("res://scenes/combat/projectile.tscn") as PackedScene).instantiate()
	proj.global_position = start
	proj.setup(Vector2(dir), 1, 300.0, 32 * 12, p, Color.WHITE)
	_main.add_child(proj)
	var wall_pos := ground.to_global(ground.map_to_local(wall))
	var passed := false
	for i in 90:
		await physics_frame
		if not is_instance_valid(proj) or proj.is_queued_for_deletion():
			break
		if (proj.global_position - wall_pos).dot(Vector2(dir)) > 20.0:
			passed = true
	var gone := not is_instance_valid(proj) or proj.is_queued_for_deletion()
	_check(gone and not passed, "projétil do player para no tile sólido %s (colisão dos pedaços)" % wall)
	if is_instance_valid(proj):
		proj.queue_free()

func _solid_tile(layers: Array, c: Vector2i) -> bool:
	for l: TileMapLayer in layers:
		var td := l.get_cell_tile_data(c)
		if td != null and td.get_collision_polygons_count(0) > 0:
			return true
	return false

func _check_grid_cache() -> void:
	var grid := _g("Grid")
	var m := _map()
	var ground: TileMapLayer = m.get_ground()
	var layers: Array[TileMapLayer] = []
	for n in m.find_children("*", "TileMapLayer", true, false):
		if not n.is_in_group("tile_chunk"):
			layers.append(n)
	var used := ground.get_used_rect()
	var rect := Rect2i(used.position, used.size)
	var fresh := PackedByteArray()
	fresh.resize(rect.size.x * rect.size.y)
	grid._fast_walk(ground, layers, rect, fresh)
	var sig: String = grid._tiles_signature(layers, rect)
	var disk: PackedByteArray = grid._load_walk(grid.cache_name_of(m), sig, fresh.size())
	_check(not disk.is_empty(), "Grid: cache em disco do overworld existe")
	_check(disk == fresh, "Grid: cache em disco = walkability recalculada")

# ---------------------------------------------------------------- 2. placas

func _check_nameplates() -> void:
	print("=== 2. placas de nome")
	var layer: Node = _hud().nameplates
	var p := _player()
	# Lugar aberto perto da cidade (sem mobs de spawner por perto).
	var base := p.global_position
	var map := _map()
	var es := load("res://scenes/enemies/enemy.tscn") as PackedScene
	var mobs: Array[Node2D] = []
	var ids := ["wolf", "tribal_shaman", "bandit", "plains_wolf", "wild_boar", "tribal_warrior"]
	var cells := [Vector2i(-1, 3), Vector2i(0, 3), Vector2i(1, 3), Vector2i(-1, 4), Vector2i(0, 4), Vector2i(1, 4)]
	for i in 6:
		var e: Node2D = es.instantiate()
		var mid: String = ids[i] if _g("MobDB").has_method("get_mob") and not _g("MobDB").get_mob(ids[i]).is_empty() else "wolf"
		e.set("enemy_id", mid)
		e.global_position = base + Vector2(cells[i] * 32)
		map.add_child(e)
		mobs.append(e)
	await _wait(3)
	for e in mobs:
		e.set_physics_process(false)
		e.set_process(false)
		layer.attach(e)
	# Antes: sem empilhar.
	layer.declutter = false
	await _wait(50)
	var before: int = layer.layout_overlaps()
	_note("placas, modo antigo: %d pares sobrepostos em 6 mobs" % before)
	await _shot("placas_antes.png")
	layer.declutter = true
	await _wait(60)
	var after: int = layer.layout_overlaps()
	var shown := 0
	var hidden := 0
	for e in mobs:
		var pl = layer.get_plate(e)
		if pl and pl.is_shown() and not pl.suppressed:
			shown += 1
		elif pl and pl.suppressed:
			hidden += 1
	_note("placas, novo: %d pares sobrepostos; %d visíveis, %d escondidas (excesso)" % [after, shown, hidden])
	await _shot("placas_depois.png")
	_check(before > 0, "cenário de teste sobrepunha no modo antigo (%d)" % before)
	_check(after == 0, "nenhuma placa visível sobreposta (%d)" % after)
	_check(shown >= 3, "pelo menos 3 placas continuam visíveis (%d)" % shown)
	# Alvo travado: a do meio de baixo (a mais escondível).
	var locked: Node2D = mobs[4]
	locked.add_to_group("target_locked")
	await _wait(40)
	var lp = layer.get_plate(locked)
	_check(lp != null and lp.is_shown() and not lp.suppressed and lp.stack_target == 0.0, "alvo travado visível e no lugar")
	_check(layer.layout_overlaps() == 0, "com alvo travado: sem sobreposição (%d)" % layer.layout_overlaps())
	await _shot("placas_alvo.png")
	locked.remove_from_group("target_locked")
	# Bolo maior (12): o excesso some, o resto não sobrepõe.
	for i in 6:
		var e2: Node2D = es.instantiate()
		e2.set("enemy_id", ids[i])
		e2.global_position = base + Vector2(Vector2i(-1 + i % 3, 5 + i / 3) * 32)
		map.add_child(e2)
		mobs.append(e2)
	await _wait(3)
	for e in mobs:
		e.set_physics_process(false)
		layer.attach(e)
	await _wait(80)
	var shown12 := 0
	var hidden12 := 0
	for e in mobs:
		var pl = layer.get_plate(e)
		if pl and pl.is_shown() and not pl.suppressed:
			shown12 += 1
		elif pl and pl.suppressed:
			hidden12 += 1
	_note("placas, 12 mobs: %d pares sobrepostos; %d visíveis, %d escondidas" % [layer.layout_overlaps(), shown12, hidden12])
	_check(layer.layout_overlaps() == 0 and shown12 >= 4, "12 mobs: sem sobreposição e ≥ 4 placas visíveis")
	await _shot("placas_12.png")
	for e in mobs:
		e.queue_free()
	await _wait(3)

# ---------------------------------------------------------------- 3. aviso

func _region_center(r: Dictionary) -> Vector2:
	var rc: Array = r["rects"][0]
	return Vector2((float(rc[0]) + float(rc[2]) / 2.0) * 32.0, (float(rc[1]) + float(rc[3]) / 2.0) * 32.0)

func _check_warning() -> void:
	print("=== 3. aviso de perigo")
	var wr := _g("WorldRegions")
	var grid := _g("Grid")
	var lvl := int(_player().get_node("Stats").get("level"))
	var danger: Dictionary = {}
	var safe: Dictionary = {}
	for r: Dictionary in wr.regions:
		if String(r.get("map", "")) != "overworld" or (r.get("rects", []) as Array).is_empty():
			continue
		if danger.is_empty() and not wr.is_safe(r) and wr.level_range(r).x - lvl >= 4:
			var c := _region_center(r)
			if wr.region_at_world("overworld", c).get("id") == r["id"] and grid.is_walkable(grid.world_to_cell(c)):
				danger = r
		if safe.is_empty() and wr.is_safe(r) and String(r["id"]) != "town_walls":
			var c2 := _region_center(r)
			if wr.region_at_world("overworld", c2).get("id") == r["id"]:
				safe = r
	_check(not danger.is_empty() and not safe.is_empty(), "achou região perigosa e cidade para o teste")
	if danger.is_empty() or safe.is_empty():
		return
	wr._last_warn.clear()
	_tp(_region_center(danger))
	await _seconds(0.6)
	_check(wr.is_warning_visible(), "aviso aparece em %s" % danger["name"])
	var sc: Vector2 = grid.cell_to_world(grid.nearest_free(grid.world_to_cell(_region_center(safe)), _player(), 6))
	_tp(sc)
	await _seconds(0.7)  # 0,25 s de poll + 0,2 s de fade
	_check(not wr.is_warning_visible(), "aviso some ao entrar em %s (safe) — antes ficava 3,5 s" % safe["name"])
	_note("aviso: %s -> %s: some em ≤ 0,7 s" % [danger["name"], safe["name"]])
	_tp(Vector2(-16, -16))
	await _wait(20)

# ---------------------------------------------------------------- 4. caminhos

func _check_city_paths() -> void:
	print("=== 4. caminhos até as cidades")
	var grid := _g("Grid")
	var wr := _g("WorldRegions")
	var from: Vector2i = grid.world_to_cell(Vector2(-16, -16))
	from = grid.nearest_free(from, null, 4)
	var n := 0
	var ok := 0
	for r: Dictionary in wr.regions:
		if String(r.get("map", "")) != "overworld" or not wr.is_safe(r) or (r.get("rects", []) as Array).is_empty():
			continue
		n += 1
		var rc: Array = r["rects"][0]
		var rect := Rect2i(int(rc[0]), int(rc[1]), int(rc[2]), int(rc[3]))
		var target := Vector2i(-99999, 0)
		var center := rect.get_center()
		for rad in range(0, maxi(rect.size.x, rect.size.y)):
			for dy in range(-rad, rad + 1):
				for dx in range(-rad, rad + 1):
					var c := center + Vector2i(dx, dy)
					if target.x == -99999 and rect.has_point(c) and grid.is_walkable(c):
						target = c
			if target.x != -99999:
				break
		var path: Array = grid.find_path(from, target, null, true) if target.x != -99999 else []
		if not path.is_empty() and path[-1] == target:
			ok += 1
		else:
			_check(false, "sem caminho até %s" % r["name"])
	_note("caminhos da partida até %d/%d cidades/regiões safe" % [ok, n])
	_check(n > 5 and ok == n, "todas as regiões safe alcançáveis (%d/%d)" % [ok, n])

# ---------------------------------------------------------------- 5. xamã

func _check_shaman() -> void:
	print("=== 5. projétil do xamã")
	var mob: Dictionary = _g("MobDB").get_mob("tribal_shaman")
	var rg: Dictionary = mob.get("ranged", {})
	var c: Array = rg.get("color", [0, 0, 0])
	var fx := String(rg.get("fx", ""))
	var trail_id := String(_g("VFX").projectile_vfx(fx).get("trail", ""))
	var vfx_data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/vfx.json"))
	var tc: Array = vfx_data["effects"][trail_id]["color"] if vfx_data is Dictionary and vfx_data.has("effects") and vfx_data["effects"].has(trail_id) else []
	if tc.is_empty() and vfx_data is Dictionary:
		for k in vfx_data.keys():
			if vfx_data[k] is Dictionary and vfx_data[k].has(trail_id):
				tc = vfx_data[k][trail_id].get("color", [])
	_check(not tc.is_empty(), "achou a cor do rastro %s" % trail_id)
	if tc.is_empty():
		return
	var d := Vector3(float(c[0]) - float(tc[0]), float(c[1]) - float(tc[1]), float(c[2]) - float(tc[2])).length()
	_note("xamã: projétil %s, rastro %s %s (distância %.2f)" % [str(c), trail_id, str(tc.slice(0, 3)), d])
	_check(d <= 0.08, "cor do projétil do xamã = cor do rastro (%.2f)" % d)

# ---------------------------------------------------------------- 6. HUD

func _check_hud_clicks() -> void:
	print("=== 6. clique sobre orbe/XP")
	var hud := _hud()
	for c: Control in [hud.hp_orb, hud.mana_orb, hud.xp_line]:
		_check(c.mouse_filter == Control.MOUSE_FILTER_IGNORE, "%s deixa o clique passar (IGNORE)" % c.name)
	var tip := String(hud.level_badge.tooltip_text)
	_check(tip.contains("Nível") and tip.contains("Vida") and tip.contains("Mana"), "selo de nível com o resumo (nível, vida, mana)")
	var vp := root
	# Controle primeiro: o selo de nível (PASS, tem o tooltip) captura o
	# hover — prova que o evento simulado atualiza o hover da GUI.
	var hb := await _hover_at(hud.level_badge.get_global_rect().get_center())
	_check(hb == hud.level_badge, "hover no selo de nível pega o selo (tooltip) — veio %s (pausado: %s)" % [hb.get_path() if hb else "nenhum", paused])
	for c: Control in [hud.hp_orb, hud.mana_orb, hud.xp_line]:
		var h := await _hover_at(c.get_global_rect().get_center())
		_check(h == null or not (h == c or c.is_ancestor_of(h)), "mouse sobre %s não conta como Control (hover: %s)" % [c.name, h.name if h else "nenhum"])
	await _hover_at(Vector2(640, 300))

func _hover_at(pos: Vector2) -> Control:
	# HUD (CanvasLayer) -> janela: push_input desfaz o stretch da janela.
	var screen: Vector2 = root.get_final_transform() * pos
	var ev := InputEventMouseMotion.new()
	ev.position = screen
	ev.global_position = screen
	ev.relative = Vector2(4, 4)
	root.push_input(ev)
	await _wait(2)
	await _seconds(0.05)
	return root.gui_get_hovered_control()

# ---------------------------------------------------------------- transições

## Pontos de partida (célula) para achar fronteiras: floresta|planície|neve,
## planície|deserto, deserto (terra rachada), floresta (mata fechada).
const BORDER_SEEDS := {
	"floresta_planicie_neve": Vector2i(95, -106),
	"planicie_deserto": Vector2i(150, 90),
	"deserto_rachado": Vector2i(200, 150),
	"floresta_mata": Vector2i(-80, 60),
}

## Fronteira de bioma (camada BlendEdges com tile) mais perto de `seed`.
func _find_blend_cell(seed: Vector2i) -> Vector2i:
	var m := _map()
	var be: TileMapLayer = null
	for n in m.find_children("BlendEdges", "TileMapLayer", true, false):
		if not n.is_in_group("tile_chunk"):
			be = n
	if be == null:
		return seed
	for r in 40:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := seed + Vector2i(dx, dy)
				if be.get_cell_source_id(c) >= 0 and _g("Grid").is_walkable(c):
					return c
	return seed

## Screenshots: a mesma fronteira com as camadas de transição escondidas
## ("antes" = escadinha) e visíveis ("depois").
func _shots_transitions() -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	var grid := _g("Grid")
	for k: String in BORDER_SEEDS.keys():
		var c := _find_blend_cell(BORDER_SEEDS[k])
		_tp(grid.cell_to_world(grid.nearest_free(c, _player(), 8)))
		await _wait(40)
		var st := _streamer()
		var bins: Array = []
		if st:
			for b in st.get_children():
				if String(b.name).begins_with("Chunks_Blend"):
					bins.append(b)
		for b in bins:
			b.visible = false
		await _shot("transicao_%s_antes.png" % k)
		for b in bins:
			b.visible = true
		await _shot("transicao_%s_depois.png" % k)
