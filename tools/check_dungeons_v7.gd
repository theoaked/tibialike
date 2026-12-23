extends SceneTree
## Checagem headless das 11 dungeons por bioma (v7 parte 4, Agente D):
##  - dados: mapa registrado em WorldManager.MAPS com cena; chefe em
##    mobs.json (rank boss, bloco boss, nome, sheet native); população do
##    bioma (mobs existentes, nenhum chefe, pelo menos um do biome_mobs do
##    bioma); faixa de level acima da de fora (região do overworld na
##    entrada); regiões dg_<id> / _deep / _boss com loot_biome e tier;
##    baú dg_<id>_reward com itens para as 3 classes; cataclismo = melhor
##    baú e tier 5;
##  - jogo, para cada dungeon: a entrada Dungeon_<id> do overworld leva ao
##    PlayerSpawn; BFS na grade real do spawn até o chefe, o baú e as
##    saídas; spawners em tile andável, alcançáveis, com mob da população e
##    level na faixa da região; chefe nasce (level do chefe, BossBehavior,
##    placa de chefe), a barra de chefe aparece com o nome, ele morre,
##    registra a vitória e o corpo tem o loot fixo + ouro do tier; o baú
##    abre; a saída volta ao overworld em FromDungeon_<id>;
##  - save/load dentro de uma dungeon (mapa, posição e baú aberto).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_dungeons_v7.gd -- --save-path=<tmp>/
##   ... -- --save-path=<tmp>/ --only=raizes,tumba   (só algumas)
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

const LAYOUT_PATH := "res://data/world_layout.json"

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _layout: Dictionary
var _only: Array = []

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 400000:
		printerr("check_dungeons_v7: tempo esgotado")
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

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _v2(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_dungeons_v7: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = Array(a.substr(7).split(","))
	_layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	_check_data()
	await _new_game("knight")
	for d: Dictionary in _layout["dungeons"]:
		if not _only.is_empty() and not (String(d["id"]) in _only):
			continue
		await _check_dungeon(d)
	await _check_save_load()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_dungeons_v7: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# ------------------------------------------------------------------ dados

func _check_data() -> void:
	print("=== dados")
	var wm: Node = _g("WorldManager")
	var wr: Node = _g("WorldRegions")
	var mobdb: Node = _g("MobDB")
	var app: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/appearance.json"))
	var chests: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/chests.json"))
	var regions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/regions.json"))
	var by_id := {}
	for r: Dictionary in regions["regions"]:
		by_id[String(r["id"])] = r
	_check(_layout["dungeons"].size() == 11, "11 dungeons no world_layout (%d)" % _layout["dungeons"].size())
	var best_gold := {}
	for d: Dictionary in _layout["dungeons"]:
		var id := String(d["id"])
		var mid := String(d["map_id"])
		var biome := String(d["biome"])
		_check(wm.MAPS.has(mid) and ResourceLoader.exists(String(wm.MAPS.get(mid, ""))), "%s: mapa %s registrado com cena" % [id, mid])
		# chefe
		var boss_id := String(d["boss"])
		var b: Dictionary = mobdb.get_mob(boss_id)
		_check(String(b.get("rank", "")) == "boss" and not b.get("boss", {}).is_empty(), "%s: chefe %s com rank boss e bloco boss" % [id, boss_id])
		_check(String(b.get("name", "")).length() > 3 and int(b.get("level", 0)) == int(d["boss_level"]), "%s: chefe com nome e level %d" % [id, d["boss_level"]])
		var summon: Dictionary = b.get("boss", {}).get("summon", {})
		_check(summon.is_empty() or not mobdb.get_mob(String(summon.get("mob_id", ""))).is_empty(), "%s: lacaio do chefe existe" % id)
		var entry: Dictionary = app["mobs"].get(boss_id, {})
		_check(entry.get("native", false) and ResourceLoader.exists("res://assets/chars/pl_mob_%s.png" % boss_id), "%s: chefe com sheet native" % id)
		# população
		var biome_set := {}
		for k: String in _layout["biome_mobs"]:
			if k.begins_with(biome + "_"):
				for e: Dictionary in _layout["biome_mobs"][k]:
					biome_set[String(e["mob_id"])] = true
		var from_biome := 0
		for e: Dictionary in d["mobs"]:
			var m: Dictionary = mobdb.get_mob(String(e["mob_id"]))
			_check(not m.is_empty() and m.get("boss", {}).is_empty(), "%s: mob %s existe e não é chefe" % [id, e["mob_id"]])
			if biome_set.has(String(e["mob_id"])):
				from_biome += 1
		_check(from_biome > 0, "%s: população tem mob do bioma %s" % [id, biome])
		# level acima da área de fora
		var outside: Dictionary = wr.region_at("overworld", _v2(d["cell"]))
		var olr: Vector2i = wr.level_range(outside)
		var lv: Array = d["level"]
		_check(int(lv[0]) > olr.x and int(d["boss_level"]) >= olr.y, "%s: level %s / chefe %d acima de fora %s" % [id, lv, d["boss_level"], olr])
		_check(int(d["deep_level"][1]) >= int(lv[1]) and int(d["boss_level"]) >= int(d["deep_level"][1]), "%s: faixas sobem até o chefe" % id)
		# regiões
		for suf: String in ["", "_deep", "_boss"]:
			var r: Dictionary = by_id.get("dg_%s%s" % [id, suf], {})
			_check(not r.is_empty() and String(r.get("map", "")) == mid and String(r.get("biome", "")) == "dungeon"
				and String(r.get("loot_biome", "")) == biome, "%s: região dg_%s%s (mapa, dungeon, loot_biome %s)" % [id, id, suf, biome])
		var rb: Dictionary = by_id.get("dg_%s_boss" % id, {})
		_check(int(rb.get("loot_tier", 0)) == int(d["boss_tier"]) and int(by_id.get("dg_" + id, {}).get("loot_tier", 0)) == int(d["tier"]), "%s: tiers %d/%d" % [id, d["tier"], d["boss_tier"]])
		if biome == "cataclysm":
			_check(int(d["tier"]) == 5 and int(d["boss_tier"]) == 5, "%s: cataclismo no tier 5" % id)
		# baú
		var ch: Dictionary = chests.get("dg_%s_reward" % id, {})
		_check(not ch.is_empty() and int(ch.get("gold", 0)) > 0, "%s: baú dg_%s_reward" % [id, id])
		for cls in ["knight", "mage", "paladin"]:
			_check(not ch.get("by_class", {}).get(cls, []).is_empty(), "%s: baú tem item para %s" % [id, cls])
		best_gold[id] = [biome, int(ch.get("gold", 0))]
	var cat_min := 1 << 30
	var other_max := 0
	for id: String in best_gold:
		if best_gold[id][0] == "cataclysm":
			cat_min = mini(cat_min, best_gold[id][1])
		else:
			other_max = maxi(other_max, best_gold[id][1])
	_check(cat_min > other_max, "baús do cataclismo são os melhores (%d > %d)" % [cat_min, other_max])

# ------------------------------------------------------------------ jogo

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
	paused = false

func _unpause() -> void:
	paused = false

func _tank() -> void:
	# v9: o Stats recalcula max_hp pelas skills; o godmode do modo de teste
	# garante que o player não morre para os mobs nv 90+ durante a checagem.
	load("res://scripts/globals/debug_mode.gd").godmode = true
	var st: Node = _player().get_node("Stats")
	st.max_hp = 50000000
	st.hp = st.max_hp

func _wait_map(map_id: String) -> bool:
	var wm: Node = _g("WorldManager")
	for i in 600:
		await process_frame
		if not wm.is_changing() and wm.current_map_id == map_id:
			await _wait(3)
			_unpause()
			return true
	return false

func _bfs(grid: Node, start: Vector2i) -> Dictionary:
	var seen := {start: true}
	var q: Array[Vector2i] = [start]
	var head := 0
	var rect: Rect2i = grid.get_rect()
	while head < q.size():
		var c: Vector2i = q[head]
		head += 1
		for dv: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var n := c + dv
			if rect.has_point(n) and not seen.has(n) and grid.is_walkable(n):
				seen[n] = true
				q.append(n)
	return seen

func _reach_near(reach: Dictionary, c: Vector2i) -> bool:
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			if reach.has(c + Vector2i(dx, dy)):
				return true
	return false

func _check_dungeon(d: Dictionary) -> void:
	var id := String(d["id"])
	var mid := String(d["map_id"])
	print("=== ", id)
	var wm: Node = _g("WorldManager")
	var grid: Node = _g("Grid")
	var wr: Node = _g("WorldRegions")
	_unpause()
	wm.load_map_now("overworld")
	await _wait(5)
	_unpause()
	_tank()
	var ow: Node = wm.get_current_map()
	var entrance: Node2D = ow.get_node_or_null("Dungeon_%s" % id) as Node2D
	_check(entrance != null and entrance.is_open(), "%s: entrada aberta no overworld" % id)
	if entrance == null:
		return
	var p := _player()
	p.global_position = entrance.global_position
	if p.has_method("grid_sync"):
		p.grid_sync()
	entrance.activate()
	_check(await _wait_map(mid), "%s: a entrada leva a %s" % [id, mid])
	if wm.current_map_id != mid:
		return
	var map: Node = wm.get_current_map()
	_check(bool(map.get("is_dungeon")), "%s: mapa marcado como dungeon" % id)
	var sp: Node2D = map.get_spawn_point("PlayerSpawn")
	_check(sp != null and p.global_position.distance_to(sp.global_position) < 2.0, "%s: player no PlayerSpawn" % id)
	_tank()
	# --- BFS: spawn -> chefe, baú, saídas
	var reach := _bfs(grid, grid.world_to_cell(p.global_position))
	var boss_sp: Node2D = map.get_node_or_null("BossSpawn") as Node2D
	var chest: Node2D = map.get_node_or_null("RewardChest") as Node2D
	_check(boss_sp != null and reach.has(grid.world_to_cell(boss_sp.global_position)), "%s: BFS do spawn até o chefe" % id)
	_check(chest != null and _reach_near(reach, grid.world_to_cell(chest.global_position)), "%s: baú alcançável" % id)
	for n in ["ExitToOverworld", "ExitBossRoom"]:
		var ex: Node2D = map.get_node_or_null(n) as Node2D
		_check(ex != null and reach.has(grid.world_to_cell(ex.global_position)) and String(ex.target_map) == "overworld"
			and String(ex.target_spawn) == "FromDungeon_%s" % id, "%s: %s alcançável e volta para FromDungeon_%s" % [id, n, id])
	# --- spawners
	var pool := {}
	for e: Dictionary in d["mobs"]:
		pool[String(e["mob_id"])] = true
	var n_sp := 0
	var bad_walk := 0
	var bad_pool := 0
	var bad_level := 0
	var alive := 0
	for s: Node2D in get_nodes_in_group("enemy_spawner"):
		if not map.is_ancestor_of(s) or s == boss_sp:
			continue
		n_sp += 1
		var c: Vector2i = grid.world_to_cell(s.global_position)
		if not grid.is_walkable(c) or not reach.has(c):
			bad_walk += 1
		if not pool.has(String(s.mob_id)):
			bad_pool += 1
		var mob: Node = s.get_current()
		if mob != null:
			alive += 1
			var lr: Vector2i = wr.level_range(wr.region_at(mid, c))
			if int(mob.level) < lr.x or int(mob.level) > lr.y:
				bad_level += 1
	_check(n_sp >= 12, "%s: %d spawners" % [id, n_sp])
	_check(bad_walk == 0, "%s: spawners em tile andável e alcançável (%d fora)" % [id, bad_walk])
	_check(bad_pool == 0, "%s: spawners com mob da população (%d fora)" % [id, bad_pool])
	_check(alive > 0 and bad_level == 0, "%s: mobs vivos (%d) com level na faixa da região (%d fora)" % [id, alive, bad_level])
	# --- chefe
	var boss: Node2D = boss_sp.get_current() if boss_sp else null
	_check(boss != null and String(boss.enemy_id) == String(d["boss"]), "%s: chefe %s nasce" % [id, d["boss"]])
	if boss:
		_check(int(boss.level) == int(d["boss_level"]) and boss.has_node("BossBehavior"), "%s: chefe nv %d com BossBehavior (nv %d)" % [id, d["boss_level"], boss.level])
		p.global_position = boss.global_position + Vector2(96, 0)
		if p.has_method("grid_sync"):
			p.grid_sync()
		_tank()
		await _wait(6)
		var hud: Node = _main.get_node("HUD")
		hud._process(0.016)
		var plate: Node = hud.nameplates.get_plate(boss)
		_check(plate != null and plate.is_boss(), "%s: placa de chefe" % id)
		var bname := String(_g("MobDB").get_mob(String(d["boss"])).get("name", ""))
		_check(hud.boss_bar.visible and String(hud.boss_name_label.text).begins_with(bname), "%s: barra de chefe com o nome (%s)" % [id, hud.boss_name_label.text])
		var kills_before: int = wm.boss_kills(String(d["boss"]))
		var pos := boss.global_position
		boss.get_node("Stats").take_damage(2000000000, p)
		await _wait_s(2.6)
		_unpause()
		_tank()
		_check(wm.boss_kills(String(d["boss"])) == kills_before + 1, "%s: vitória registrada" % id)
		var corpse: Node = null
		for c: Node2D in get_nodes_in_group("corpse"):
			if String(c.mob_id) == String(d["boss"]) and c.global_position.distance_to(pos) < 48.0:
				corpse = c
		_check(corpse != null, "%s: corpo do chefe" % id)
		if corpse:
			var fixed_gold := 0
			for l: Dictionary in _g("MobDB").get_mob(String(d["boss"])).get("loot", []):
				if String(l["item_id"]) == "gold_coin":
					fixed_gold += int(l["count"])
			var tiers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/loot_tiers.json"))
			var tcfg: Dictionary = tiers["tiers"][str(int(d["boss_tier"]))]
			var min_extra := int(floor(float(tcfg["gold"][0]) * float(tiers["rank"]["boss"]["gold"])))
			var gold := 0
			var ids := []
			for l: Dictionary in corpse.loot:
				ids.append(String(l["item_id"]))
				if String(l["item_id"]) == "gold_coin":
					gold += int(l["count"])
			_check(gold >= fixed_gold + min_extra and gold > fixed_gold, "%s: ouro do chefe %d ≥ fixo %d + tier %d" % [id, gold, fixed_gold, min_extra])
			var mat := String(_g("MobDB").get_mob(String(d["boss"]))["loot"][0]["item_id"])
			_check(ids.has(mat), "%s: loot fixo do chefe (%s em %s)" % [id, mat, ids])
		# lacaios somem do caminho
		for e in get_nodes_in_group("enemy"):
			e.queue_free()
		await _wait(2)
	# --- baú
	if chest:
		var items: Array = chest.open()
		_check(not items.is_empty() and wm.is_chest_opened("dg_%s_reward" % id), "%s: baú abre (%d itens)" % [id, items.size()])
		_check(chest.open().is_empty(), "%s: baú abre uma vez só" % id)
	# --- volta
	var exit: Node = map.get_node_or_null("ExitToOverworld")
	if exit:
		p.global_position = (exit as Node2D).global_position
		exit.activate()
		_check(await _wait_map("overworld"), "%s: saída volta ao overworld" % id)
		var back: Node2D = wm.get_current_map().get_node_or_null("FromDungeon_%s" % id) as Node2D
		_check(back != null and _player().global_position.distance_to(back.global_position) < 2.0
			and _player().global_position.distance_to(entrance_pos(d)) < 48.0, "%s: volta ao lado da entrada (%s)" % [id, _player().global_position])

func entrance_pos(d: Dictionary) -> Vector2:
	var c := _v2(d["cell"])
	return Vector2(c * 32) + Vector2(16, 16)

func _check_save_load() -> void:
	print("=== save/load dentro de uma dungeon")
	var wm: Node = _g("WorldManager")
	var ss: Node = _g("SaveSystem")
	var grid: Node = _g("Grid")
	wm.load_map_now("dg_tumba")
	await _wait(5)
	_unpause()
	_tank()
	var map: Node = wm.get_current_map()
	var sp: Node2D = map.get_spawn_point("PlayerSpawn")
	var target: Vector2 = sp.global_position + Vector2(32, 0)
	_check(grid.is_walkable(grid.world_to_cell(target)), "save: célula de teste andável")
	_player().global_position = target
	if _player().has_method("grid_sync"):
		_player().grid_sync()
	await _wait(2)
	_check(ss.save_game(), "save: salva dentro da Tumba")
	wm.load_map_now("overworld")
	await _wait(4)
	_check(ss.load_game(), "save: carrega")
	await _wait(6)
	_unpause()
	_check(wm.current_map_id == "dg_tumba", "save: volta para a Tumba (%s)" % wm.current_map_id)
	_check(_player().global_position.distance_to(target) < 2.0, "save: mesma posição (%s vs %s)" % [_player().global_position, target])
	if _only.is_empty() or "tumba" in _only:
		_check(wm.is_chest_opened("dg_tumba_reward"), "save: baú aberto continua aberto")
	var boss_sp: Node = wm.get_current_map().get_node_or_null("BossSpawn")
	_check(boss_sp != null and boss_sp.get_current() != null, "save: chefe renasce ao recarregar o mapa")
