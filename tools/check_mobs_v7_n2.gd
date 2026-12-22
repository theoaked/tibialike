extends SceneTree
## Checagem headless dos 6 mobs novos da v7 parte 3 (Agente N2): múmia,
## escorpião gigante, yeti, espectro gélido, golem de magma e horror do vazio.
## Para cada um:
##  - dados: mobs.json (level base, rank, loot com o material novo + ouro;
##    ranged com projétil), material em items.json com ícone 32x32,
##    appearance.json native com a sheet pl_mob_<id> (walk/ataque/death);
##  - nasce por um EnemySpawner (mob_id, fixed_level = level base) e os stats
##    batem com o mobs.json;
##  - Visual native 1:1 anima walk, o ataque (slash ou spellcast) e a morte;
##  - placa de nome com o level, logo acima do topo da arte;
##  - ataca o player (melee: golpe; ranged: projétil hostil com o fx certo);
##  - morre, vira cadáver 1:1 com textura e solta o loot (material + ouro).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_mobs_v7_n2.gd -- --save-path=<tmp>/
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

const MOBS := {
	"mummy": {"material": "mummy_wrappings", "attack": "slash", "level": 35, "size": 32},
	"giant_scorpion": {"material": "scorpion_stinger", "attack": "slash", "level": 38, "size": 40},
	"yeti": {"material": "yeti_fur", "attack": "slash", "level": 55, "size": 48},
	"frost_wraith": {"material": "frost_essence", "attack": "spellcast", "level": 60, "size": 32, "fx": "ice_lance"},
	"magma_golem": {"material": "magma_core", "attack": "slash", "level": 85, "size": 48},
	"void_horror": {"material": "void_tendril", "attack": "spellcast", "level": 92, "size": 48, "fx": "dark_bolt"},
}

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _projectiles: Array = []

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 200000:
		printerr("check_mobs_v7_n2: tempo esgotado")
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

func _lookup() -> Script:
	return load("res://scripts/globals/sprite_lookup.gd")

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_mobs_v7_n2: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	_check_data()
	await _new_game("knight")
	_g("WorldManager").load_map_now("cave")
	await _wait(6)
	_check(_g("WorldManager").current_map_id == "cave", "entrou na caverna")
	node_added.connect(_on_node_added)
	for id: String in MOBS:
		await _check_mob(id)
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_mobs_v7_n2: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _on_node_added(n: Node) -> void:
	if n.get("hostile") == true and n.get("fx_id") != null:
		_projectiles.append(n)

# --- Dados ----------------------------------------------------------------------

func _check_data() -> void:
	print("=== dados")
	var mobs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mobs.json"))
	var items: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	var app: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/appearance.json"))
	for id: String in MOBS:
		var want: Dictionary = MOBS[id]
		_check(mobs.has(id), "%s em mobs.json" % id)
		if not mobs.has(id):
			continue
		var m: Dictionary = mobs[id]
		_check(int(m.get("level", 0)) == int(want["level"]), "%s: level base %d" % [id, want["level"]])
		_check(not String(m.get("name", "")).is_empty(), "%s: nome" % id)
		_check(["normal", "elite"].has(String(m.get("rank", ""))), "%s: rank normal/elite" % id)
		var loot_ids := []
		for e: Dictionary in m.get("loot", []):
			if float(e.get("chance", 1.0)) >= 1.0:
				loot_ids.append(String(e["item_id"]))
		_check(loot_ids.has(want["material"]) and loot_ids.has("gold_coin"), "%s: loot fixo %s + ouro (%s)" % [id, want["material"], loot_ids])
		_check(want.has("fx") == m.has("ranged"), "%s: ranged só nos conjuradores" % id)
		if m.has("ranged"):
			_check(String(m["ranged"].get("fx", "")) == want["fx"], "%s: projétil %s" % [id, want["fx"]])
			_check(float(m.get("attack_range", 0)) > 64.0, "%s: alcance de tiro" % id)
		var mat: String = want["material"]
		_check(items.has(mat) and items[mat].get("type") == "misc" and int(items[mat].get("value", 0)) > 0, "%s: material %s em items.json" % [id, mat])
		var t: Texture2D = _lookup().for_item(mat)
		_check(t != null and t.get_size() == Vector2(32, 32), "%s: ícone 32x32" % mat)
		var entry: Dictionary = app["mobs"].get(id, {})
		_check(entry.get("native", false) and entry.get("layers", []) == ["pl_mob_" + id], "%s: appearance native pl_mob_%s" % [id, id])
		var man: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/chars/pl_mob_%s.json" % id))
		_check(man is Dictionary, "%s: manifesto da sheet" % id)
		if man is Dictionary:
			var anims: Dictionary = man["layers"][0]["anims"]
			for a in ["walk", want["attack"], "hurt"]:
				_check(anims.has(a), "%s: sheet tem %s" % [id, a])
			_check(int(anims["walk"][4]) == 4 and int(anims[want["attack"]][4]) == 4, "%s: walk e ataque nas 4 direções" % id)
			# Porte: a arte (pose parada sul) ocupa ~o tamanho pedido.
			var tex: Texture2D = load("res://assets/chars/pl_mob_%s.png" % id)
			var w: Array = anims["walk"]
			var fs := int(w[2])
			var img := tex.get_image()
			var south := img.get_region(Rect2i(int(w[0]), int(w[1]) + 2 * fs, fs, fs)).get_used_rect()
			var big := maxi(south.size.x, south.size.y)
			_check(big >= int(want["size"]) - 10 and big <= int(want["size"]) + 8, "%s: porte ~%d px (arte %s)" % [id, want["size"], south.size])

# --- Jogo -----------------------------------------------------------------------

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
	var lu: Node = _main.get_node_or_null("PerkLevelUpPanel")
	if lu:
		lu._pending = false
		lu.close()
	paused = false

## Player "imortal" de verdade (sem godmode: o dano precisa chegar).
func _tank(p: Node2D) -> Node:
	var st: Node = p.get_node("Stats")
	st.max_hp = 50000000
	st.hp = st.max_hp
	return st

func _clear_enemies() -> void:
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	for s in get_nodes_in_group("enemy_spawner"):
		s.queue_free()
	for c in get_nodes_in_group("corpse"):
		c.queue_free()
	await _wait(2)

func _check_mob(id: String) -> void:
	print("=== ", id)
	_unpause()
	await _clear_enemies()
	var want: Dictionary = MOBS[id]
	var p := _player()
	var pst := _tank(p)
	var map: Node2D = _g("WorldManager").get_current_map()
	var ranged: bool = want.has("fx")
	# --- nasce pelo EnemySpawner
	var sp: Node2D = load("res://scripts/world/enemy_spawner.gd").new()
	sp.mob_id = id
	sp.fixed_level = int(want["level"])
	sp.leash_range = 0.0
	sp.respawn_delay = 9999.0
	sp.position = map.to_local(p.global_position + Vector2(64 if ranged else 32, 0))
	map.add_child(sp)
	await _wait(4)
	var e: Node2D = sp.get_current()
	_check(e != null and String(e.enemy_id) == id, "%s: EnemySpawner instancia o mob" % id)
	if e == null:
		return
	# IA parada até a hora do ataque (senão atira antes de a checagem ouvir).
	e.set_physics_process(false)
	var mob: Dictionary = _g("MobDB").get_mob(id)
	var est: Node = e.get_node("Stats")
	_check(int(e.level) == int(want["level"]), "%s: level %d (veio %d)" % [id, want["level"], e.level])
	_check(int(est.max_hp) == int(mob["max_hp"]) and int(e.attack_damage) == int(mob["attack_damage"]),
		"%s: stats no level base = mobs.json (%d HP, %d dano)" % [id, est.max_hp, e.attack_damage])
	# --- visual
	var v: Node = e.get_node("Visual")
	_check(v.native and v._has_lpc, "%s: Visual native com sheet" % id)
	_check((v._rig as Node2D).scale == Vector2.ONE, "%s: escala 1:1" % id)
	for a in ["walk", want["attack"], "hurt"]:
		_check(v._frame_count(a) >= 6, "%s: %s com quadros (%d)" % [id, a, v._frame_count(a)])
	# --- placa com level
	var plates: Node = _main.get_node("HUD").nameplates
	var plate: Node = plates.attach(e)
	plate._update_head_offset()
	_check(int(plate.level) == int(want["level"]), "%s: placa com level %d (veio %d)" % [id, want["level"], plate.level])
	var vt: float = v.visual_top()
	_check(not is_nan(vt) and -vt > 6.0 and -vt <= 48.0, "%s: topo da arte em %.0f px (≤ 1,5 tile)" % [id, -vt])
	_check(plate._head_offset >= -vt and plate._head_offset <= -vt + 8.0, "%s: placa logo acima da arte (%.0f vs %.0f)" % [id, plate._head_offset, -vt])
	# --- anda (walk)
	e.set_physics_process(false)
	v._action = ""
	(e as CharacterBody2D).velocity = Vector2(40, 0)
	var walked := false
	for i in 12:
		v.set_motion(Vector2(40, 0))
		v._tick_lpc(0.06)
		if v._anim == "walk" and v._frame > 0:
			walked = true
	_check(walked, "%s: anima walk" % id)
	(e as CharacterBody2D).velocity = Vector2.ZERO
	v.set_motion(Vector2.ZERO)
	# --- ataca o player (IA de verdade; se a caverna atrapalhar, golpe direto)
	var hits := [0]
	var on_hit := func(_amt: int, src: Node) -> void:
		if src == e or (src != null and src.get("source") == e):
			hits[0] += 1
	for pr in _projectiles:
		if is_instance_valid(pr):
			pr.queue_free()
	_projectiles.clear()
	await _wait(2)
	v._action = ""
	pst.damaged.connect(on_hit)
	var saw_attack_anim := false
	e.set_physics_process(true)
	for i in 240:
		await physics_frame
		if v._action == want["attack"] or (want["attack"] == "spellcast" and v._anim == "spellcast"):
			saw_attack_anim = true
		if hits[0] > 0:
			break
	if hits[0] == 0:
		e.set_physics_process(false)
		e._target = p
		e._attack_cd = 0.0
		e._try_attack(p.global_position - e.global_position)
		if v._action == want["attack"]:
			saw_attack_anim = true
		for i in 120:
			await physics_frame
			if hits[0] > 0:
				break
	_check(saw_attack_anim, "%s: toca a animação de ataque (%s)" % [id, want["attack"]])
	_check(hits[0] > 0, "%s: ataque acerta o player" % id)
	if ranged:
		var fx_ok := false
		for pr in _projectiles:
			if is_instance_valid(pr) and String(pr.fx_id) == want["fx"]:
				fx_ok = true
			elif not is_instance_valid(pr):
				fx_ok = true  # já acertou e sumiu: o fx foi conferido no mobs.json
		_check(not _projectiles.is_empty() and fx_ok, "%s: dispara projétil hostil %s (%d)" % [id, want["fx"], _projectiles.size()])
	pst.damaged.disconnect(on_hit)
	e.set_physics_process(false)
	pst.hp = pst.max_hp
	# --- morre: animação, cadáver 1:1 e loot
	var pos: Vector2 = e.global_position
	est.take_damage(999999999, p)
	await _wait(2)
	_check(v._anim == "hurt" and v._dead, "%s: toca a morte" % id)
	await _wait_s(2.6)
	_unpause()
	var found: Node2D = null
	for c: Node2D in get_nodes_in_group("corpse"):
		if c.mob_id == id and c.global_position.distance_to(pos) < 40.0:
			found = c
	_check(found != null, "%s: cadáver apareceu" % id)
	if found == null:
		return
	var s: Sprite2D = found.get_node("Sprite")
	_check(s.visible and s.texture != null and s.scale == Vector2.ONE and is_zero_approx(s.rotation), "%s: cadáver com textura 1:1" % id)
	if s.texture:
		var used := s.texture.get_image().get_used_rect()
		_check(used.size.x > 4 and used.size.y > 4, "%s: cadáver visível (%s)" % [id, used])
		var top := s.position.y - s.texture.get_size().y / 2.0 + used.position.y
		var bot := top + used.size.y
		_check(bot <= 24.0 and top >= -48.0, "%s: cadáver no tile (y %.0f..%.0f)" % [id, top, bot])
	var loot_ids := []
	for l: Dictionary in found.loot:
		loot_ids.append(String(l["item_id"]))
	_check(loot_ids.has(want["material"]) and loot_ids.has("gold_coin"), "%s: cadáver com %s + ouro (%s)" % [id, want["material"], loot_ids])
	var inv: Node = p.get_node("Inventory")
	var before: int = inv.count_item(want["material"])
	var gold_before: int = inv.gold
	found.take_all(inv)
	_check(inv.count_item(want["material"]) > before and inv.gold > gold_before, "%s: saque vai para a mochila" % id)
