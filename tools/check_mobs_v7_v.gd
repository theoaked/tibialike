extends SceneTree
## Checagem headless das variantes de mobs por código (v7 parte 3, Agente V;
## sheets geradas por tools/build_variants_v7.py). Para cada variante:
##  - dados: mobs.json (level base, nome, loot com material novo + ouro),
##    appearance.json (native, sheet própria), items.json (material com
##    ícone 32×32);
##  - arte: sheet do mesmo tamanho/layout da base, mesma silhueta (alfa) e
##    cores diferentes (diferença média por pixel opaco);
##  - jogo (main.tscn, Cripta): nasce por um EnemySpawner (mob_id +
##    fixed_level), Visual native com a sheet da variante, anda (walk) até o
##    player, ataca (slash + dano no player), placa de nome com o level,
##    morre → cadáver com textura 1:1 → loot com o material e ouro.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_mobs_v7_v.gd -- --save-path=<tmp>/
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

const VARIANTS := {
	"snow_wolf": "wolf", "jackal": "wolf", "plains_wolf": "wolf", "hellhound": "wolf",
	"frost_skeleton": "skeleton", "sand_skeleton": "skeleton", "ash_skeleton": "skeleton",
	"ice_troll": "troll", "ash_troll": "cave_troll",
	"sand_spider": "spider", "frost_spider": "spider", "ember_bat": "bat",
	"lava_slime": "slime", "ice_slime": "slime",
	"desert_orc": "orc", "plains_goblin": "goblin",
}
## Variantes com alfa parcial de propósito (miolo translúcido).
const TRANSLUCENT := ["ice_slime"]
const BIOME_LEVELS := [10, 22, 37, 55, 85]

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 200000:
		printerr("check_mobs_v7_v: tempo esgotado")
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

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_mobs_v7_v: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	_check_data()
	_check_art()
	await _check_game()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_mobs_v7_v: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# ---------------------------------------------------------------------------

func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _check_data() -> void:
	var mobs := _json("res://data/mobs.json")
	var items := _json("res://data/items.json")
	var app: Dictionary = _json("res://data/appearance.json")["mobs"]
	var mats := {}
	for id: String in VARIANTS:
		var base: String = VARIANTS[id]
		_check(mobs.has(id), "%s em mobs.json" % id)
		if not mobs.has(id):
			continue
		var m: Dictionary = mobs[id]
		var b: Dictionary = mobs[base]
		_check(not String(m.get("name", "")).is_empty() and m["name"] != b["name"], "%s: nome próprio (%s)" % [id, m.get("name")])
		_check(int(m.get("level", 0)) in BIOME_LEVELS, "%s: level base no meio da faixa de um bioma (%s)" % [id, m.get("level")])
		_check(int(m["max_hp"]) > int(b["max_hp"]) and int(m["attack_damage"]) > int(b["attack_damage"]),
			"%s: stats acima do base (%s HP / %s dano)" % [id, m["max_hp"], m["attack_damage"]])
		_check(String(m.get("rank", "")) == String(b.get("rank", "")), "%s: rank do base" % id)
		var loot: Array = m.get("loot", [])
		var ids := []
		for l: Dictionary in loot:
			ids.append(String(l["item_id"]))
		_check(loot.size() == 2 and ids.has("gold_coin"), "%s: loot = material + ouro %s" % [id, ids])
		var mat := ""
		for x: String in ids:
			if x != "gold_coin":
				mat = x
		_check(items.has(mat), "%s: material %s em items.json" % [id, mat])
		_check(not mats.has(mat), "%s: material %s exclusivo" % [id, mat])
		mats[mat] = true
		for l: Dictionary in loot:
			if String(l["item_id"]) == mat:
				_check(float(l.get("chance", 1.0)) >= 0.5, "%s: material cai com chance ≥ 50%%" % id)
		if items.has(mat):
			var it: Dictionary = items[mat]
			_check(it.get("stack", false) == true and int(it.get("value", 0)) > 0 and not String(it.get("name", "")).is_empty(),
				"%s: material empilhável com valor e nome" % mat)
			var tex: Texture2D = load("res://assets/sprites/items/%s.png" % mat)
			_check(tex != null and tex.get_size() == Vector2(32, 32), "%s: ícone 32×32" % mat)
		_check(app.has(id) and app[id].get("native", false) == true and app[id].get("layers", []) == ["pl_mob_" + id],
			"%s: appearance native com pl_mob_%s" % [id, id])

func _image(path: String) -> Image:
	var t: Texture2D = load(path)
	if t == null:
		return null
	var img := t.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img

func _check_art() -> void:
	for id: String in VARIANTS:
		var base: String = VARIANTS[id]
		var vm := _json("res://assets/chars/pl_mob_%s.json" % id)
		var bm := _json("res://assets/chars/pl_mob_%s.json" % base)
		_check(vm["layers"][0]["anims"] == bm["layers"][0]["anims"] and is_equal_approx(float(vm["foot"]), float(bm["foot"])),
			"%s: layout/pé da sheet = %s" % [id, base])
		_check(String(vm["layers"][0]["texture"]) == "res://assets/chars/pl_mob_%s.png" % id, "%s: manifesto aponta a sheet própria" % id)
		var vi := _image("res://assets/chars/pl_mob_%s.png" % id)
		var bi := _image("res://assets/chars/pl_mob_%s.png" % base)
		_check(vi != null and bi != null and vi.get_size() == bi.get_size(), "%s: sheet do tamanho da base" % id)
		if vi == null or bi == null or vi.get_size() != bi.get_size():
			continue
		var vd := vi.get_data()
		var bd := bi.get_data()
		var opaque := 0
		var mask_diff := 0
		var partial := 0
		var diff := 0.0
		for i in range(0, vd.size(), 4):
			var va := vd[i + 3]
			var ba := bd[i + 3]
			if (va > 0) != (ba > 0):
				mask_diff += 1
			if ba == 0:
				continue
			opaque += 1
			if va > 0 and va < 255:
				partial += 1
			diff += absf(vd[i] - bd[i]) + absf(vd[i + 1] - bd[i + 1]) + absf(vd[i + 2] - bd[i + 2])
		var mean := diff / maxf(1.0, opaque * 3.0)
		_check(mask_diff == 0, "%s: mesma silhueta da base (%d px diferentes)" % [id, mask_diff])
		_check(mean >= 8.0, "%s: cores diferem da base (média %.1f por canal)" % [id, mean])
		if id in TRANSLUCENT:
			_check(partial > opaque / 3, "%s: miolo translúcido (%d de %d)" % [id, partial, opaque])
		else:
			_check(partial == 0, "%s: alfa binário" % id)
		print("%s: diferença média %.1f, %d px opacos" % [id, mean, opaque])

# ---------------------------------------------------------------------------

func _unpause() -> void:
	var lu: Node = _main.get_node_or_null("PerkLevelUpPanel")
	if lu:
		lu._pending = false
		lu.close()
	paused = false

func _new_game() -> void:
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	paused = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("class_chosen"):
			c._on_chosen("knight")
	await _wait(3)

func _check_game() -> void:
	load("res://scripts/world/enemy_spawner.gd").set("dormancy_enabled", false)
	await _new_game()
	var wm: Node = _g("WorldManager")
	wm.load_map_now("crypt")
	await _wait(6)
	_unpause()
	_check(wm.current_map_id == "crypt", "entrou na Cripta")
	# Limpa a sala: sem spawners/mobs da cripta atrapalhando.
	for sp in get_nodes_in_group("enemy_spawner"):
		sp.queue_free()
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	await _wait(3)
	var p := _player()
	var pstats: Node = p.get_node("Stats")
	var hits := {}
	pstats.damaged.connect(func(_amt: int, src: Node) -> void:
		if is_instance_valid(src):
			hits[String(src.get("enemy_id"))] = true)
	var grid: Node = _g("Grid")
	var pc: Vector2i = grid.cell_of(p)
	var spot := Vector2i(-99999, 0)
	for off in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3), Vector2i(2, 2), Vector2i(-2, 2), Vector2i(2, -2), Vector2i(-2, -2)]:
		if grid.is_walkable(pc + off) and not grid.find_path(pc + off, pc, null, true).is_empty():
			spot = pc + off
			break
	_check(spot.x != -99999, "achou tile livre perto do player na Cripta")
	if spot.x == -99999:
		return
	var mobdb: Node = _g("MobDB")
	var E: Script = load("res://scripts/enemies/enemy.gd")
	var nameplates: Node = _main.get_node("HUD").nameplates
	var map: Node2D = wm.get_current_map()
	for id: String in VARIANTS:
		p.global_position = grid.cell_to_world(pc)
		p.grid_sync()
		pstats.hp = 100000000
		var lv := int(mobdb.get_mob(id).get("level", 1))
		var sp: Node2D = (load("res://scenes/world/enemy_spawner.tscn") as PackedScene).instantiate()
		sp.set("mob_id", id)
		sp.set("fixed_level", lv)
		sp.position = map.to_local(grid.cell_to_world(spot))
		map.add_child(sp)
		await _wait(3)
		var mob: Node2D = sp.get_current()
		_check(mob != null, "%s: EnemySpawner criou o mob" % id)
		if mob == null:
			sp.queue_free()
			continue
		_check(String(mob.enemy_id) == id and int(mob.level) == lv, "%s: id/level (%s nv %d)" % [id, mob.enemy_id, mob.level])
		var exp: Dictionary = E.stats_at_level(id, lv)
		_check(int(mob.get_node("Stats").max_hp) == int(exp["hp"]), "%s: HP %d (esperado %d)" % [id, mob.get_node("Stats").max_hp, exp["hp"]])
		var v: Node = mob.get_node("Visual")
		var parts := []
		for l: Dictionary in v._layers:
			parts.append(l["part"])
		_check(v.native and v._has_lpc and parts == ["pl_mob_" + id], "%s: Visual native com a sheet própria %s" % [id, parts])
		_check((v._rig as Node2D).scale == Vector2.ONE, "%s: escala 1:1" % id)
		var plate: Node = nameplates.attach(mob)
		_check(plate != null and int(plate.level) == lv, "%s: placa com nv %d (veio %s)" % [id, lv, plate.level if plate else "-"])
		# Anda até o player e ataca.
		var walked := false
		var frames_seen := {}
		var slashed := false
		hits.erase(id)
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 6000:
			await physics_frame
			await process_frame
			if not is_instance_valid(mob):
				break
			if v._moving and v._anim == "walk":
				walked = true
				frames_seen[v._frame] = true
			if v._action == "slash":
				slashed = true
			if slashed and hits.has(id) and walked:
				break
		_check(walked and frames_seen.size() >= 2, "%s: anda com walk animado (%d quadros)" % [id, frames_seen.size()])
		_check(slashed, "%s: ataque toca slash" % id)
		_check(hits.has(id), "%s: golpe acerta o player" % id)
		pstats.hp = 100000000
		if not is_instance_valid(mob):
			sp.queue_free()
			continue
		# Morre → cadáver 1:1 com loot.
		var pos: Vector2 = mob.global_position
		sp.set("respawn_delay", 9999.0)
		mob.get_node("Stats").take_damage(999999999, p)
		await _wait_s(2.6)
		_unpause()
		var corpse: Node2D = null
		for c: Node2D in get_nodes_in_group("corpse"):
			if c.mob_id == id and c.global_position.distance_to(pos) < 48.0:
				corpse = c
		_check(corpse != null, "%s: virou cadáver" % id)
		if corpse:
			var s: Sprite2D = corpse.get_node("Sprite")
			_check(s.visible and s.texture != null and s.scale == Vector2.ONE and is_zero_approx(s.rotation),
				"%s: cadáver com textura 1:1" % id)
			if s.texture:
				var used := s.texture.get_image().get_used_rect()
				_check(used.size.x > 4 and used.size.y > 4, "%s: cadáver visível (%s)" % [id, used])
			var ids := []
			for l: Dictionary in corpse.loot:
				ids.append(String(l["item_id"]))
			var mat := ""
			for l: Dictionary in mobdb.get_loot(id):
				if String(l["item_id"]) != "gold_coin":
					mat = String(l["item_id"])
			# Material com chance < 1 (morcego/slime): tolera faltar, ouro não.
			var mat_ok := ids.has(mat) or float(mobdb.get_loot(id)[0].get("chance", 1.0)) < 1.0
			_check(ids.has("gold_coin") and mat_ok, "%s: loot %s (material %s + ouro)" % [id, ids, mat])
			corpse.queue_free()
		sp.queue_free()
		await _wait(2)
		print("%s: nv %d ok" % [id, lv])
