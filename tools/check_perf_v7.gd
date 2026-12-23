extends SceneTree
## Checagem de desempenho da v7 / parte 2 (Agente P): mundo grande.
##
## >>> RODE COM `--fixed-fps 60` (antes do --script). Sem ele a checagem
## >>> recusa rodar e sai com código 1 explicando o motivo.
##
## Monta um mapa SINTÉTICO do tamanho do overworld (600 × 450 células, ~400
## spawners, ~330 regiões injetadas no WorldRegions — nada disso é salvo em
## disco), troca o mapa do jogo por ele e anda com o player de ponta a ponta
## (diagonal + reta) medindo o tempo de cada frame. Também confere:
##  - spawners dormentes: mobs vivos limitados, mob longe recolhido, respawn
##    pendente acorda quando o player chega, respawn usa o level real;
##  - `WorldRegions.region_at` indexado = busca linear antiga (mesmo
##    resultado) e o custo de um lote de consultas;
##  - pré-render do mapa (MapRender), minimapa e mapa-múndi (abre/pausa/
##    fecha, nomes do world_layout em vários formatos, biomas);
##  - névoa (MapFog): descoberta andando, serialize/deserialize.
##
##   APPDATA=<tmp> godot --headless --fixed-fps 60 --path . --script res://tools/check_perf_v7.gd -- --save-path=<tmp>/
##
## `--fixed-fps 60` faz cada frame valer 1/60 s de jogo (o player anda o
## mapa inteiro em ~8000 frames sem esperar 2 min de relógio). Sem ele a
## caminhada não chega ao fim no limite de frames (headless roda sem vsync e
## os frames ficam curtos demais), por isso a checagem exige a opção.
## Opcional (sem --headless): `--shots=<pasta>` salva screenshots do
## minimapa e do mapa-múndi (mapa atual e sintético).
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

const W := 600
const H := 450
const N_SPAWNERS := 400
const N_SUBREGIONS := 300
const MAP_ID := "synthetic"
## Limite de mobs vivos ao mesmo tempo (o raio de 40 células cobre ~4% do mapa).
const MAX_ALIVE := 90
const WALK_FRAME_LIMIT := 14000
const REGION_QUERIES := 100000

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _shots := ""
var _report: Array[String] = []

var _measuring := false
var _last_us := 0
var _frame_us: Array[int] = []
## Delta do último _process: com `--fixed-fps 60` é sempre 1/60 exato.
var _last_delta := 0.0

func _process(delta: float) -> bool:
	_frames += 1
	_last_delta = delta
	var now := Time.get_ticks_usec()
	if _measuring and _last_us > 0:
		_frame_us.append(now - _last_us)
	_last_us = now
	if _frames > 200000:
		printerr("check_perf_v7: tempo esgotado")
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

func _note(msg: String) -> void:
	_report.append(msg)
	print("  ", msg)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_perf_v7: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	# O Godot não repassa `--fixed-fps` em OS.get_cmdline_args(): detecta pelo
	# delta, que com a opção é sempre exatamente 1/60.
	await _wait(3)
	if not is_equal_approx(_last_delta, 1.0 / 60.0):
		printerr("check_perf_v7: rode com `--fixed-fps 60` (ex.: godot --headless --fixed-fps 60 --path . --script res://tools/check_perf_v7.gd -- --save-path=<tmp>/). Sem ele a caminhada de ponta a ponta não termina no limite de frames e os números não valem.")
		quit(1)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	_check_input_map()
	await _new_game("knight")
	await _check_current_map()
	await _check_synthetic()
	_g("WorldRegions").reload()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("---- números (check_perf_v7) ----")
	for r in _report:
		print(r)
	print("check_perf_v7: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# ---------------------------------------------------------------- input

func _check_input_map() -> void:
	_check(InputMap.has_action("world_map"), "ação world_map existe")
	_check(_has_key("world_map", KEY_M), "mapa-múndi na tecla M")
	_check(_has_joy("world_map", JOY_BUTTON_RIGHT_STICK), "mapa-múndi no R3")
	_check(_has_key("toggle_minimap", KEY_N), "minimapa na tecla N")
	_check(not _has_key("toggle_minimap", KEY_M), "M não alterna mais o minimapa")

func _has_key(action: String, key: Key) -> bool:
	if not InputMap.has_action(action):
		return false
	for e in InputMap.action_get_events(action):
		if e is InputEventKey and ((e as InputEventKey).physical_keycode == key or (e as InputEventKey).keycode == key):
			return true
	return false

func _has_joy(action: String, b: JoyButton) -> bool:
	if not InputMap.has_action(action):
		return false
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == b:
			return true
	return false

# ---------------------------------------------------------------- jogo

func _new_game(cls: String) -> void:
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	paused = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("class_chosen"):
			c._on_chosen(cls)
	await _wait(3)
	_unpause()

func _unpause() -> void:
	var lu: Node = _main.get_node_or_null("PerkLevelUpPanel")
	if lu and lu.has_method("close"):
		lu.set("_pending", false)
		lu.close()
	paused = false

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _tp(p: Node2D, pos: Vector2) -> void:
	var gm = p.get("_mover")
	if gm:
		gm.teleport(pos)
	else:
		p.global_position = pos

func _hud() -> Node:
	return _main.get_node("HUD")

func _world_map() -> Node:
	return _hud().get_node("WorldMap")

## v8: o mapa-múndi é a aba "map" do menu de personagem (HUD/CharacterMenu),
## que segura a pausa e recebe a entrada (atalhos/Esc; o resto vai para o
## `tab_input` do mapa). Sem menu, o próprio WorldMap.
func _pause_holder(wm: Node) -> Node:
	var m := _hud().get_node_or_null("CharacterMenu")
	return m if m else wm

func _map_input(wm: Node, ev: InputEvent) -> void:
	_pause_holder(wm)._unhandled_input(ev)

func _shot(file: String) -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	await _wait(3)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(_shots.path_join(file))
	print("screenshot: ", _shots.path_join(file))

# ---------------------------------------------------------------- mapa atual

func _check_current_map() -> void:
	print("=== mapa atual (%s)" % _g("WorldManager").current_map_id)
	var mm: Node = _hud().minimap
	mm.reload()
	_check(mm.texture != null, "minimapa do mapa atual tem fundo")
	_check_grid_fast_path(_g("WorldManager").get_current_map())
	var p := _player()
	# Dá uma volta pra névoa abrir um pouco.
	var start := p.global_position
	for off in [Vector2(0, 0), Vector2(-500, 300), Vector2(500, 300), Vector2(0, -400), Vector2(0, 0)]:
		_tp(p, start + off)
		await _wait(16)
	await _shot("minimap_town.png")
	var wm := _world_map()
	_check(wm != null, "HUD tem o WorldMap")
	wm.open()
	await _wait(2)
	_check(wm.is_open() and paused, "mapa-múndi abre e pausa")
	_check(load("res://scenes/ui/ui_pause.gd").holds(_pause_holder(wm)), "mapa-múndi segura a pausa (UIPause; v8: pelo menu de personagem)")
	await _shot("world_map_town.png")
	wm.close()
	await _wait(2)
	_check(not wm.is_open() and not paused, "mapa-múndi fecha e despausa")
	# Pela ação (tecla M).
	var ev := InputEventAction.new()
	ev.action = "world_map"
	ev.pressed = true
	_map_input(wm, ev)
	await _wait(1)
	_check(wm.is_open(), "ação world_map abre")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	_map_input(wm, esc)
	await _wait(1)
	_check(not wm.is_open() and not paused, "ui_cancel (Esc/B) fecha")

# ---------------------------------------------------------------- mapa sintético

func _check_synthetic() -> void:
	print("=== mapa sintético %d×%d" % [W, H])
	var t0 := Time.get_ticks_msec()
	var built := _build_synthetic()
	var map: Node2D = built["map"]
	_note("mapa sintético montado em %d ms (%d spawners)" % [Time.get_ticks_msec() - t0, built["spawners"]])
	# Regiões sintéticas.
	var wr: Node = _g("WorldRegions")
	var list: Array = wr.regions.duplicate()
	list.append_array(_synthetic_regions())
	t0 = Time.get_ticks_usec()
	wr.set_regions(list)
	var n_syn := 0
	for r: Dictionary in wr.regions:
		if String(r.get("map", "")) == MAP_ID:
			n_syn += 1
	_note("WorldRegions: %d regiões (%d no mapa sintético), índice em %.1f ms" % [wr.regions.size(), n_syn, (Time.get_ticks_usec() - t0) / 1000.0])
	_check(n_syn >= 300, "≥ 300 regiões sintéticas (%d)" % n_syn)
	_check_regions_batch()
	# Troca o mapa do jogo pelo sintético.
	var p := _player()
	var old: Node = _main.get_node("World")
	var idx := old.get_index()
	_main.remove_child(old)
	old.queue_free()
	_tp(p, Vector2(6 * 32 + 16, 6 * 32 + 16))
	_main.add_child(map)
	_main.move_child(map, idx)
	_g("WorldManager").current_map_id = MAP_ID
	_g("WorldManager")._apply_camera_limits(p, map)
	t0 = Time.get_ticks_usec()
	_g("Grid").invalidate()
	var has_map: bool = _g("Grid").has_map()
	_note("Grid (andabilidade + A*) do mapa grande: %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	_check(has_map and _g("Grid").get_rect().size == Vector2i(W, H), "Grid reconhece o mapa %s" % _g("Grid").get_rect())
	_check_grid_fast_path(map)
	_g("EventBus").map_changed.emit(MAP_ID)
	await _wait(5)
	# Pré-render.
	var ground: TileMapLayer = map.get_ground()
	t0 = Time.get_ticks_usec()
	var img: Dictionary = load("res://scenes/ui/map_render.gd").build(ground)
	_note("MapRender (pré-render 1 px/célula) do mapa grande: %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	_check((img["image"] as Image).get_size() == Vector2i(W, H), "pré-render %s" % (img["image"] as Image).get_size())
	var water: Color = (img["image"] as Image).get_pixelv(built["water_cell"])
	var grass: Color = (img["image"] as Image).get_pixelv(Vector2i(20, 200))
	_check(water.b > water.g and water.b > water.r, "água azulada no pré-render (%s)" % water)
	_check(grass.g >= grass.r and grass.g >= grass.b, "floresta esverdeada no pré-render (%s)" % grass)
	var mm: Node = _hud().minimap
	mm.reload()
	_check(mm.texture != null and mm.texture.get_size() == Vector2(W, H), "minimapa usa o pré-render do mapa grande")
	# Spawners: perto acordam, longe ficam dormentes.
	await _wait(60)
	var spawners := get_nodes_in_group("enemy_spawner")
	_check(spawners.size() >= 300, "≥ 300 spawners (%d)" % spawners.size())
	var alive0 := _alive()
	_note("logo após entrar: %d mobs vivos de %d spawners" % [alive0, spawners.size()])
	_check(alive0 > 0 and alive0 <= MAX_ALIVE, "mobs vivos limitados no início (%d)" % alive0)
	var dormant0 := 0
	for sp in spawners:
		if sp.dormant:
			dormant0 += 1
	_check(dormant0 > spawners.size() / 2, "maioria dos spawners dormente (%d)" % dormant0)
	await _walk(p, built["path"])
	await _check_after_walk(p, spawners)
	await _check_fog(p)
	await _check_world_map_synthetic()
	await _baseline_no_dormancy(p)

## Referência: o mesmo mapa com a dormência desligada (todos os spawners
## com mob ao mesmo tempo), 300 frames parado.
func _baseline_no_dormancy(p: Node2D) -> void:
	var SP: Script = load("res://scripts/world/enemy_spawner.gd")
	SP.set("dormancy_enabled", false)
	for sp in get_nodes_in_group("enemy_spawner"):
		sp.update_activity()
	await _wait(5)
	var stats: Node = p.get_node("Stats")
	_frame_us.clear()
	_measuring = true
	for i in 300:
		stats.hp = stats.max_hp
		await process_frame
	_measuring = false
	var sum := 0
	var mx := 0
	for v in _frame_us:
		sum += v
		mx = maxi(mx, v)
	_note("referência SEM dormência: %d mobs vivos, frame médio %.2f ms, máximo %.2f ms (300 frames parado)" % [_alive(), float(sum) / maxf(1, _frame_us.size()) / 1000.0, mx / 1000.0])
	SP.set("dormancy_enabled", true)

## Grid: caminho rápido (_fast_walk) = laço antigo (_tile_walkable).
func _check_grid_fast_path(map: Node) -> void:
	var grid: Node = _g("Grid")
	var ground: TileMapLayer = map.get_ground()
	var layers: Array[TileMapLayer] = []
	for n in map.find_children("*", "TileMapLayer", true, false):
		layers.append(n as TileMapLayer)
	var used := ground.get_used_rect()
	var origin: Vector2i = grid.world_to_cell(ground.to_global(Vector2(used.position * 32)) + Vector2(16, 16))
	var rect := Rect2i(origin, used.size)
	var fast := PackedByteArray()
	fast.resize(rect.size.x * rect.size.y)
	var t0 := Time.get_ticks_usec()
	var ok: bool = grid._fast_walk(ground, layers, rect, fast)
	var t_fast := Time.get_ticks_usec() - t0
	_check(ok, "%s: Grid usa o caminho rápido" % map.get("map_id"))
	t0 = Time.get_ticks_usec()
	var diff := 0
	for y in rect.size.y:
		for x in rect.size.x:
			var cell := rect.position + Vector2i(x, y)
			var slow: int = 1 if grid._tile_walkable(ground, layers, grid.cell_to_world(cell)) else 0
			if slow != fast[y * rect.size.x + x]:
				diff += 1
	var t_slow := Time.get_ticks_usec() - t0
	_check(diff == 0, "%s: andabilidade rápida = antiga (%d células diferentes)" % [map.get("map_id"), diff])
	_note("Grid %s (%d×%d): andabilidade rápida %.0f ms × antiga %.0f ms" % [map.get("map_id"), rect.size.x, rect.size.y, t_fast / 1000.0, t_slow / 1000.0])

func _alive() -> int:
	return get_nodes_in_group("enemy").size()

func _walk(p: Node2D, path: Array) -> void:
	print("=== caminhada de ponta a ponta")
	var stats: Node = p.get_node("Stats")
	var max_alive := 0
	var max_active := 0
	var samples := 0
	var sum_alive := 0
	var stuck := 0
	var last_cell: Vector2i = _g("Grid").cell_of(p)
	var seg := 0
	_frame_us.clear()
	_measuring = true
	var t0 := Time.get_ticks_msec()
	var f := 0
	var tps := 0
	while f < WALK_FRAME_LIMIT and seg < path.size():
		var goal: Vector2i = path[seg]
		var cell: Vector2i = _g("Grid").cell_of(p)
		if _g("Grid").cell_distance(cell, goal) <= 1:
			seg += 1
			continue
		var d := Vector2(goal - cell)
		_set_dir(_g("Grid").dir8(d))
		await process_frame
		f += 1
		stats.hp = stats.max_hp
		if paused:
			_unpause()
		var now_cell: Vector2i = _g("Grid").cell_of(p)
		if now_cell == last_cell:
			stuck += 1
			if stuck > 90:
				# Bloqueado por mob/árvore: pula alguns tiles pra frente.
				var dir := Vector2(goal - now_cell).normalized()
				_tp(p, _g("Grid").cell_to_world(now_cell + Vector2i(roundi(dir.x * 3), roundi(dir.y * 3))))
				tps += 1
				stuck = 0
		else:
			stuck = 0
			last_cell = now_cell
		if f % 20 == 0:
			var a := _alive()
			max_alive = maxi(max_alive, a)
			sum_alive += a
			samples += 1
			max_active = maxi(max_active, load("res://scripts/world/enemy_spawner.gd").count_active(self))
	_set_dir(Vector2i.ZERO)
	_measuring = false
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	var cell_end: Vector2i = _g("Grid").cell_of(p)
	_check(seg >= path.size(), "caminhada chegou ao fim (segmento %d/%d, célula %s, %d frames)" % [seg, path.size(), cell_end, f])
	var arr := _frame_us.duplicate()
	arr.sort()
	var sum := 0
	for v in arr:
		sum += v
	var avg := float(sum) / maxf(1.0, arr.size()) / 1000.0
	var p99 := float(arr[int(arr.size() * 0.99)]) / 1000.0 if arr.size() > 0 else 0.0
	var mx := float(arr[-1]) / 1000.0 if arr.size() > 0 else 0.0
	var over := 0
	for v in arr:
		if v > 33000:
			over += 1
	_note("caminhada: %d frames em %.1f s de relógio (%d saltos por bloqueio)" % [f, secs, tps])
	_note("frame: médio %.2f ms, p99 %.2f ms, máximo %.2f ms, %d frames > 33 ms" % [avg, p99, mx, over])
	_note("mobs vivos: máximo %d, médio %.1f; spawners com mob: máximo %d (de %d)" % [max_alive, float(sum_alive) / maxf(1, samples), max_active, get_nodes_in_group("enemy_spawner").size()])
	_check(max_alive <= MAX_ALIVE, "mobs vivos limitados durante a caminhada (máx %d)" % max_alive)
	_check(avg < 16.7, "frame médio < 16,7 ms (%.2f ms)" % avg)

func _set_dir(d: Vector2i) -> void:
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)
	if d.x > 0:
		Input.action_press("move_right")
	elif d.x < 0:
		Input.action_press("move_left")
	if d.y > 0:
		Input.action_press("move_down")
	elif d.y < 0:
		Input.action_press("move_up")

func _check_after_walk(p: Node2D, spawners: Array) -> void:
	await _wait(70)
	var pc: Vector2i = _g("Grid").cell_of(p)
	var far_with_mob := 0
	var recalled := 0
	var far: Node = null
	for sp in spawners:
		recalled += int(sp.recalled_count)
		var d: int = _g("Grid").cell_distance(_g("Grid").world_to_cell(sp.global_position), pc)
		if d > sp.active_radius + sp.despawn_margin + 2:
			if sp.get_current() != null:
				far_with_mob += 1
			elif far == null and sp.dormant:
				far = sp
	_note("depois da caminhada: %d mobs recolhidos por dormência; %d spawners longe ainda com mob" % [recalled, far_with_mob])
	_check(recalled > 0, "mobs longe foram recolhidos (%d)" % recalled)
	_check(far_with_mob <= 3, "quase nenhum spawner longe com mob (%d)" % far_with_mob)
	# Respawn pendente: timer vence dormente → nasce quando o player chega.
	_check(far != null, "achou um spawner dormente longe")
	if far:
		far._timer.stop()
		far._on_respawn_due()
		_check(far.get_current() == null, "respawn de spawner dormente fica pendente")
		var back: Vector2 = p.global_position
		_tp(p, far.global_position + Vector2(64, 0))
		far.update_activity()
		await _wait(2)
		var mob: Node = far.get_current()
		_check(mob != null and mob.is_inside_tree(), "player chegou: spawner acorda e cria o mob")
		# Respawn usa o level real (sorteado), não o base do mobs.json.
		if mob:
			far.last_level = 12
			var exp := clampf(90.0 + 11 * 9.0, 90.0, 180.0)
			if String(far.get_rank()) == "normal" and far.respawn_delay < 0.0:
				_check(is_equal_approx(far.get_respawn_delay(), exp), "respawn pelo level real 12: %.0f s (esperado %.0f)" % [far.get_respawn_delay(), exp])
		_tp(p, back)
		await _wait(2)

func _check_fog(p: Node2D) -> void:
	print("=== névoa")
	var fog: Node = _g("MapFog")
	var ratio: float = fog.revealed_ratio(MAP_ID)
	_note("névoa: %.1f%% do mapa sintético descoberto andando" % (ratio * 100.0))
	_check(ratio > 0.02, "andar descobre a névoa (%.3f)" % ratio)
	_check(fog.is_revealed(MAP_ID, Vector2i(6, 6)), "início do caminho descoberto")
	_check(not fog.is_revealed(MAP_ID, Vector2i(590, 10)), "canto nordeste ainda na névoa")
	var data: Dictionary = fog.serialize()
	var txt := JSON.stringify(data)
	_note("névoa no save: %d bytes de JSON (todos os mapas)" % txt.length())
	fog.reset()
	_check(fog.revealed_ratio(MAP_ID) == 0.0, "reset limpa a névoa")
	fog.deserialize(JSON.parse_string(txt))
	_check(is_equal_approx(fog.revealed_ratio(MAP_ID), ratio) and fog.is_revealed(MAP_ID, Vector2i(6, 6)), "névoa volta igual do save")
	fog.deserialize({})
	_check(fog.revealed_ratio(MAP_ID) == 0.0, "save sem névoa = nada visitado")
	fog.deserialize(JSON.parse_string(txt))

func _check_world_map_synthetic() -> void:
	print("=== mapa-múndi no mapa sintético")
	var wm := _world_map()
	# Layout no formato do Agente G (vários jeitos de dar a posição).
	wm._layout_cache = {
		"map": MAP_ID,
		"settlements": [
			{"name": "Vila do Início", "type": "village", "cell": [10, 12]},
			{"name": "Cidade do Meio", "type": "city", "rect": [215, 215, 20, 16]},
			{"name": "Porto Leste", "type": "port", "x": 560, "y": 440},
			{"name": "Acampamento", "type": "camp", "pos": [300, 290]},
			{"name": "Ruína Gelada", "type": "ruin", "cell": [580, 20]},
		],
		"dungeon_entrances": [{"name": "Em breve", "cell": [150, 160]}],
	}
	wm.open()
	await _wait(2)
	_check(wm.is_open() and paused, "mapa-múndi abre no mapa grande")
	_check(wm._places.size() == 6, "6 lugares lidos do layout (%d)" % wm._places.size())
	_check(wm._biomes.size() == 5, "5 biomas pelas regiões (%d)" % wm._biomes.size())
	_check(wm._tex != null and Vector2i(wm._tex.get_size()) == Vector2i(W, H), "mapa-múndi usa o pré-render")
	var t0 := Time.get_ticks_usec()
	for i in 30:
		wm._view.queue_redraw()
		await process_frame
	_note("mapa-múndi aberto: %.2f ms por frame (30 frames, inclui desenho)" % ((Time.get_ticks_usec() - t0) / 30000.0))
	await _shot("world_map_synthetic.png")
	# Controles: tecla +, analógico direito (v8: LB/RB trocam de aba no
	# menu de personagem), roda do mouse, d-pad/WASD (move_*).
	var z0: float = wm.zoom
	var key := InputEventKey.new()
	key.physical_keycode = KEY_EQUAL
	key.pressed = true
	_map_input(wm, key)
	_check(wm.zoom > z0, "tecla + aproxima")
	var z1: float = wm.zoom
	Input.action_press("aim_down")
	await _wait(10)
	Input.action_release("aim_down")
	_check(wm.zoom < z1, "analógico direito para baixo afasta")
	wm.zoom = z0
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = wm._view.size / 2.0
	wm._on_view_gui_input(wheel)
	_check(wm.zoom > z0, "roda do mouse aproxima")
	wm.zoom_by(3.0)
	var c0: Vector2 = wm.view_center
	Input.action_press("move_left")
	await _wait(10)
	Input.action_release("move_left")
	_check(wm.view_center.x < c0.x, "move_left (setas/d-pad) move a vista com o jogo pausado")
	wm.zoom = 1.0
	wm.zoom_by(4.0)
	wm.center_on_player()
	await _shot("world_map_synthetic_zoom.png")
	wm.close()
	await _wait(2)
	_check(not paused, "fecha e despausa")
	wm._layout_cache = null
	wm.open()
	await _wait(1)
	_check(wm._places.is_empty(), "sem world_layout.json: sem nomes, sem erro")
	wm.close()
	await _shot("minimap_synthetic.png")

# ---------------------------------------------------------------- regiões

func _check_regions_batch() -> void:
	var wr: Node = _g("WorldRegions")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var cells: Array[Vector2i] = []
	for i in REGION_QUERIES:
		cells.append(Vector2i(rng.randi_range(-20, W + 20), rng.randi_range(-20, H + 20)))
	var mismatch := 0
	for i in 20000:
		var a: Dictionary = wr.region_at(MAP_ID, cells[i])
		var b: Dictionary = wr.region_at_linear(MAP_ID, cells[i])
		if a.get("id", "") != b.get("id", ""):
			mismatch += 1
	_check(mismatch == 0, "region_at indexado = busca linear em 20 000 células (%d diferentes)" % mismatch)
	for m in ["town", "crypt", "cave"]:
		var bad := 0
		for i in 3000:
			var c := Vector2i(rng.randi_range(-60, 90), rng.randi_range(-50, 60))
			if wr.region_at(m, c).get("id", "") != wr.region_at_linear(m, c).get("id", ""):
				bad += 1
		_check(bad == 0, "%s: índice = linear (%d diferentes)" % [m, bad])
	var t0 := Time.get_ticks_usec()
	for c in cells:
		wr.region_at(MAP_ID, c)
	var idx_us := float(Time.get_ticks_usec() - t0)
	t0 = Time.get_ticks_usec()
	for i in 10000:
		wr.region_at_linear(MAP_ID, cells[i])
	var lin_us := float(Time.get_ticks_usec() - t0) * REGION_QUERIES / 10000.0
	_note("region_at em lote (%d consultas): indexado %.1f ms (%.2f µs/consulta); busca linear antiga ≈ %.0f ms (%.1f µs/consulta)" % [REGION_QUERIES, idx_us / 1000.0, idx_us / REGION_QUERIES, lin_us / 1000.0, lin_us / REGION_QUERIES])
	_check(idx_us / REGION_QUERIES < 20.0, "region_at < 20 µs por consulta")

func _synthetic_regions() -> Array:
	var out: Array = []
	out.append({"id": "syn_bg", "name": "Ermos", "map": MAP_ID, "biome": "forest", "level": [1, 5], "loot_tier": 1, "priority": 0})
	var bands := [
		["forest", [0, 0, 200, 450], [1, 20], 1],
		["plains", [200, 100, 250, 250], [10, 35], 2],
		["desert", [200, 350, 400, 100], [25, 50], 3],
		["snow", [200, 0, 300, 100], [40, 70], 4],
		["cataclysm", [500, 0, 100, 150], [70, 100], 5],
	]
	for b in bands:
		out.append({"id": "syn_" + b[0], "name": "Bioma " + b[0], "map": MAP_ID, "biome": b[0], "level": b[2], "loot_tier": b[3], "priority": 1, "rects": [b[1]]})
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in N_SUBREGIONS:
		var w := rng.randi_range(8, 40)
		var h := rng.randi_range(8, 40)
		var x := rng.randi_range(0, W - w)
		var y := rng.randi_range(0, H - h)
		var lo := rng.randi_range(1, 90)
		var rects := [[x, y, w, h]]
		if i % 5 == 0:
			rects.append([x + w, y, rng.randi_range(4, 12), rng.randi_range(4, 12)])
		out.append({"id": "syn_sub_%d" % i, "name": "Sub %d" % i, "map": MAP_ID, "biome": "plains", "level": [lo, lo + 5], "loot_tier": 2, "priority": rng.randi_range(5, 20), "rects": rects})
	for i in 20:
		out.append({"id": "syn_town_%d" % i, "name": "Vila %d" % i, "map": MAP_ID, "biome": "plains", "level": [1, 1], "loot_tier": 1, "priority": 100, "safe": true, "rects": [[rng.randi_range(0, W - 12), rng.randi_range(0, H - 12), 12, 12]]})
	return out

# ---------------------------------------------------------------- mapa sintético

## Monta o mapa (sem salvar): {map, spawners, path, water_cell}.
func _build_synthetic() -> Dictionary:
	var map := Node2D.new()
	map.set_script(load("res://scripts/world/game_map.gd"))
	map.name = "World"
	map.set("map_id", MAP_ID)
	map.set("display_name", "Mundo Sintético")
	var ts: TileSet = load("res://assets/tiles/world_tileset.tres")
	var names := _tile_names(ts)
	var tiles := Node2D.new()
	tiles.name = "Tiles"
	map.add_child(tiles)
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = ts
	ground.add_to_group("minimap_ground", true)
	tiles.add_child(ground)
	var objects := TileMapLayer.new()
	objects.name = "Objects"
	objects.tile_set = ts
	tiles.add_child(objects)
	var noise := FastNoiseLite.new()
	noise.seed = 1234
	noise.frequency = 0.02
	var lakes := FastNoiseLite.new()
	lakes.seed = 77
	lakes.frequency = 0.03
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	# Caminho: diagonal (6,6) → (440,440) e reta até (594,440).
	var path: Array = [Vector2i(440, 440), Vector2i(594, 440)]
	var road := {}
	for i in range(3, 444):
		for k in range(-2, 3):
			road[Vector2i(i + k, i)] = true
	for x in range(436, 598):
		for k in range(-2, 3):
			road[Vector2i(x, 440 + k)] = true
	var water_cell := Vector2i(-1, -1)
	for y in H:
		for x in W:
			var c := Vector2i(x, y)
			var n := noise.get_noise_2d(x, y) * 30.0
			var biome := "forest"
			if x + n > 500 and y + n < 150:
				biome = "cataclysm"
			elif y + n < 100 and x + n > 200:
				biome = "snow"
			elif y + n > 350 and x + n > 200:
				biome = "desert"
			elif x + n > 200:
				biome = "plains"
			var g := "grass_%d" % rng.randi_range(0, 2)
			var obj := ""
			match biome:
				"forest":
					if rng.randf() < 0.10:
						obj = "tree_%d" % rng.randi_range(0, 1)
				"plains":
					g = ["grass_flowers_yellow", "grass_0", "grass_flowers_red"][rng.randi_range(0, 2)]
					if rng.randf() < 0.03:
						obj = "bush_0"
				"desert":
					g = "dirt_%d" % rng.randi_range(0, 1)
				"snow":
					g = "limestone"
				"cataclysm":
					g = "crypt_floor_%d" % rng.randi_range(0, 1)
					if rng.randf() < 0.05:
						obj = "dead_tree"
			if lakes.get_noise_2d(x, y) > 0.45 and not road.has(c):
				g = "deep_water"
				obj = ""
				if water_cell.x < 0:
					water_cell = c
			if road.has(c):
				g = "paving_0"
				obj = ""
			ground.set_cell(c, 0, names.get(g, Vector2i.ZERO))
			if not obj.is_empty() and names.has(obj):
				objects.set_cell(c, 0, names[obj])
	# Spawners em células livres (fora da estrada).
	var spawner_scene: PackedScene = load("res://scenes/world/enemy_spawner.tscn")
	var mob_ids: Array = []
	for id in ["rat", "wolf", "spider", "goblin", "skeleton", "orc", "troll", "bat", "goblin_archer"]:
		if not _g("MobDB").get_mob(id).is_empty():
			mob_ids.append(id)
	var n_sp := 0
	var tries := 0
	while n_sp < N_SPAWNERS and tries < 100000:
		tries += 1
		var c := Vector2i(rng.randi_range(2, W - 3), rng.randi_range(2, H - 3))
		if road.has(c) or objects.get_cell_source_id(c) != -1 or ground.get_cell_atlas_coords(c) == names.get("deep_water"):
			continue
		var sp: Node2D = spawner_scene.instantiate()
		sp.name = "Spawner%d" % n_sp
		sp.set("mob_id", mob_ids[n_sp % mob_ids.size()])
		sp.position = Vector2(c * 32) + Vector2(16, 16)
		map.add_child(sp)
		n_sp += 1
	var spawn := Marker2D.new()
	spawn.name = "PlayerSpawn"
	spawn.position = Vector2(6 * 32 + 16, 6 * 32 + 16)
	spawn.add_to_group("spawn_point", true)
	map.add_child(spawn)
	return {"map": map, "spawners": n_sp, "path": path, "water_cell": water_cell}

func _tile_names(ts: TileSet) -> Dictionary:
	var out := {}
	var src := ts.get_source(0) as TileSetAtlasSource
	for i in src.get_tiles_count():
		var coords := src.get_tile_id(i)
		var td := src.get_tile_data(coords, 0)
		var n := String(td.get_custom_data("name"))
		if not n.is_empty():
			out[n] = coords
	return out
