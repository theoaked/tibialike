extends SceneTree
## Checagem headless da rodada v7 / parte 1 (Agente A): regiões com faixa de
## level, mob com level próprio e stats escalados, loot por tier, bônus por
## diferença de level, lendários (contrato A↔L, com registro simulado se o
## do Agente L ainda não existir), aviso de região perigosa, F11 e o jogo
## normal (spawners dos 3 mapas, placas com o level real, corpo com loot).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_regions_v7.gd -- --save-path=<tmp>/
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

const LEVELS := [1, 10, 30, 60, 100]
## Valores esperados da tabela (fórmula do enemy.gd) — mob: {level: [hp, dano, xp]}.
const TABLE := {
	"rat": {1: [30, 4, 25], 10: [46, 6, 38], 30: [115, 15, 96], 60: [310, 41, 258], 100: [737, 98, 614]},
	"troll": {1: [181, 13, 160], 10: [276, 20, 243], 30: [697, 50, 613], 60: [1873, 135, 1648], 100: [4456, 321, 3921]},
	"necromancer": {1: [538, 8, 769], 10: [820, 12, 1171], 30: [2069, 30, 2955], 60: [5558, 79, 7940], 100: [13226, 189, 18894]},
}

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _toasts: Array[String] = []
## enemy.gd carregado em runtime (sem preload/class_name: no --script os
## autoloads só existem depois do início).
var _E: Script

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 100000:
		printerr("check_regions_v7: tempo esgotado")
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

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_regions_v7: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	_E = load("res://scripts/enemies/enemy.gd")
	_g("EventBus").toast_requested.connect(func(m: String) -> void: _toasts.append(m))
	_check_region_at()
	_check_scaling()
	_check_loot_tiers()
	_check_legendaries()
	_check_danger()
	_check_no_level_requirement()
	await _check_game()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_regions_v7: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# ---------------------------------------------------------------- A1 regiões

func _check_region_at() -> void:
	var wr: Node = _g("WorldRegions")
	var cases := [
		["overworld", Vector2i(0, 0), "town_walls"],
		["overworld", Vector2i(-1, -1), "town_walls"],
		["overworld", Vector2i(0, 24), "town_rat_clearing"],
		["overworld", Vector2i(-30, 23), "town_swamp"],
		["overworld", Vector2i(-37, 1), "town_west_thicket"],
		["overworld", Vector2i(0, -24), "town_north_woods"],
		["overworld", Vector2i(26, 23), "town_southeast"],
		["overworld", Vector2i(27, -24), "town_goblin_camp"],
		["overworld", Vector2i(-33, -24), "town_graveyard"],
		["overworld", Vector2i(36, 0), "town_troll_den"],
		["overworld", Vector2i(45, 38), "town_outskirts"],
		["crypt", Vector2i(7, 19), "crypt"],
		["crypt", Vector2i(40, 10), "crypt_depths"],
		["crypt", Vector2i(53, 30), "crypt_boss"],
		["cave", Vector2i(21, 7), "cave"],
		["cave", Vector2i(43, 25), "cave_center"],
		["cave", Vector2i(61, 6), "cave_northeast"],
		["cave", Vector2i(61, 41), "cave_southeast"],
		["cave", Vector2i(72, 25), "cave_boss"],
	]
	for c in cases:
		var r: Dictionary = wr.region_at(c[0], c[1])
		_check(String(r.get("id", "")) == c[2], "region_at(%s, %s) = %s (esperado %s)" % [c[0], c[1], r.get("id", "-"), c[2]])
	_check(wr.region_at("mapa_inexistente", Vector2i.ZERO).is_empty(), "mapa desconhecido sem região")
	var walls: Dictionary = wr.get_region("town_walls")
	_check(wr.is_safe(walls), "muralhas = zona segura")
	_check(wr.level_range(wr.get_region("crypt_boss")) == Vector2i(12, 14), "faixa da câmara do guardião 12–14")
	_check(wr.biome(wr.get_region("cave")) == "dungeon" and wr.loot_biome(wr.get_region("cave")) == "forest", "caverna: bioma dungeon, lendários da floresta")
	_check(wr.tier(wr.get_region("cave_boss")) == 4 and wr.tier(wr.get_region("town_rat_clearing")) == 1, "tiers por região")
	# Faixas gerais pedidas: floresta 1–8, cripta 5–14, caverna 12–22.
	# v7 parte 2: as regiões da cidade antiga (`town_*`) estão no overworld;
	# a faixa 1–8 vale para elas (o resto do overworld vai até 100).
	var span := {"town": Vector2i(99, 0), "crypt": Vector2i(99, 0), "cave": Vector2i(99, 0)}
	for r: Dictionary in wr.regions:
		var m := String(r["map"])
		if m == "overworld" and String(r["id"]).begins_with("town_"):
			m = "town"
		if not span.has(m) or wr.is_safe(r):
			continue
		var lr: Vector2i = wr.level_range(r)
		span[m] = Vector2i(mini(span[m].x, lr.x), maxi(span[m].y, lr.y))
	_check(span["town"] == Vector2i(1, 8), "floresta nv %s (esperado 1–8)" % span["town"])
	_check(span["crypt"] == Vector2i(5, 14), "cripta nv %s (esperado 5–14)" % span["crypt"])
	_check(span["cave"] == Vector2i(12, 22), "caverna nv %s (esperado 12–22)" % span["cave"])
	# roll_level fica na faixa.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var r2: Dictionary = wr.get_region("crypt_depths")
	var ok := true
	for i in 200:
		var lv: int = wr.roll_level(r2, rng)
		ok = ok and lv >= 7 and lv <= 9
	_check(ok, "roll_level dentro da faixa 7–9")

# ---------------------------------------------------------------- A2 escala

func _check_scaling() -> void:
	var prev := 0.0
	var mono := true
	for lv in range(1, 101):
		var f: float = _E.level_factor(lv)
		mono = mono and f > prev
		prev = f
	_check(mono, "f(L) estritamente crescente 1..100")
	_check(is_equal_approx(_E.level_factor(1), 1.0), "f(1) = 1")
	_check(is_equal_approx(_E.level_ratio(7, 7), 1.0), "mob no level base = stats do mobs.json")
	print("--- tabela (HP / dano / XP) ---")
	for mob_id: String in TABLE:
		var line := "%-12s" % mob_id
		for lv: int in LEVELS:
			var s: Dictionary = _E.stats_at_level(mob_id, lv)
			var exp: Array = TABLE[mob_id][lv]
			line += " | nv%d %d/%d/%d" % [lv, s["hp"], s["damage"], s["xp"]]
			_check(int(s["hp"]) == exp[0] and int(s["damage"]) == exp[1] and int(s["xp"]) == exp[2],
				"%s nv %d = %d/%d/%d (esperado %s)" % [mob_id, lv, s["hp"], s["damage"], s["xp"], exp])
		print(line)
	# Player de referência (cavaleiro/mago, HP pela classe).
	var classes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))
	var k10 := _class_hp(classes, "knight", 10)
	var m10 := _class_hp(classes, "mage", 10)
	var k60 := _class_hp(classes, "knight", 60)
	print("player: cavaleiro nv10 %d HP, nv60 %d HP | mago nv10 %d HP, nv60 %d HP" % [k10, k60, m10, _class_hp(classes, "mage", 60)])
	# Defesa de um cavaleiro nv 10 bem equipado (placas+elmo+escudo de ferro ~ 20 → -10 por golpe).
	var troll60: int = _E.stats_at_level("troll", 60)["damage"]
	var hits := ceili(float(k10) / float(maxi(1, troll60 - 10)))
	_check(hits <= 4, "troll nv 60 mata cavaleiro nv 10 em %d golpes (≤ 4)" % hits)
	# QA v9: Magia Elemental dá 2 de vida por ponto (era 1) — o mago nv 10
	# passou de ~120 para 132 HP; o rato nv 60 ainda o mata em 4 golpes.
	_check(_E.stats_at_level("rat", 60)["damage"] * 4 >= m10, "rato nv 60 mata mago nv 10 em ≤ 4 golpes (%d × 4 vs %d HP)" % [_E.stats_at_level("rat", 60)["damage"], m10])
	_check(_E.speed_mult(60, 8) <= 1.15 and _E.speed_mult(100, 1) <= 1.15, "velocidade quase fixa (≤ +15%)")
	# Instância real: spawner pré-seta level; stats batem com a fórmula.
	var e: Node = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
	e.set("enemy_id", "troll")
	e.set("level", 30)
	root.add_child(e)
	var st: Node = e.get_node("Stats")
	var exp30: Dictionary = _E.stats_at_level("troll", 30)
	_check(int(st.max_hp) == exp30["hp"] and int(e.attack_damage) == exp30["damage"] and int(e.xp_reward) == exp30["xp"],
		"instância troll nv 30: %d HP / %d dano / %d XP" % [st.max_hp, e.attack_damage, e.xp_reward])
	_check(int(st.level) == 30, "Stats.level do mob = 30")
	e.free()
	# Sem level e fora de mapa: level base, stats iguais ao JSON.
	var e2: Node = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
	e2.set("enemy_id", "rat")
	root.add_child(e2)
	_check(int(e2.level) == 1 and int(e2.get_node("Stats").max_hp) == 30 and int(e2.attack_damage) == 4, "rato sem região = nv 1, 30 HP, 4 dano")
	e2.free()

## v9: sem classe — HP de um personagem com o perfil do arquétipo `cls` na
## criação e os pontos de nível (lv − 1) na skill mais alta do perfil, pela
## mesma conta do jogo (Stats + base `adventurer`).
func _class_hp(classes: Dictionary, cls: String, lv: int) -> int:
	var base: Dictionary = classes["adventurer"]
	var st: Node = load("res://scripts/combat/stats.gd").new()
	st.apply_class_stats(base["stats"], base["stats_per_level"])
	var prof: Dictionary = _g("PlayerClassDB").archetype_profile(cls)
	var top: String = _g("PlayerClassDB").top_skills(prof, 1)[0]
	prof[top] = int(prof[top]) + lv - 1
	st.level = lv
	st.set_skills(prof)
	var hp: int = st.max_hp
	st.free()
	return hp

# ---------------------------------------------------------------- A3 loot

func _value(loot: Array) -> int:
	var total := 0
	for e: Dictionary in loot:
		total += int(_g("ItemDB").get_item(String(e["item_id"])).get("value", 0)) * int(e["count"])
	return total

func _avg_value(t: int, rank: String, mob_lv: int, player_lv: int, n: int, seed_v: int) -> float:
	var wr: Node = _g("WorldRegions")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var sum := 0
	for i in n:
		sum += _value(wr.roll_tier_loot(t, rank, mob_lv, player_lv, rng))
	return float(sum) / float(n)

func _check_loot_tiers() -> void:
	var wr: Node = _g("WorldRegions")
	var avgs: Array[float] = []
	for t in range(1, 6):
		avgs.append(_avg_value(t, "normal", 10, 10, 2000, 1234))
	print("valor médio do loot extra por tier (normal, mesmo level): ", avgs)
	var mono := true
	for i in range(1, 5):
		mono = mono and avgs[i] > avgs[i - 1]
	_check(mono, "valor médio cresce com o tier %s" % [avgs])
	_check(avgs[4] > avgs[0] * 10.0, "tier 5 (%.1f) muito melhor que tier 1 (%.1f)" % [avgs[4], avgs[0]])
	# Bônus por level.
	_check(is_equal_approx(wr.level_bonus_mult(10, 10), 1.0) and is_equal_approx(wr.level_bonus_mult(5, 10), 1.0), "sem bônus no mesmo level ou abaixo")
	_check(is_equal_approx(wr.level_bonus_mult(20, 10), 1.5), "+10 levels = ×1,5")
	_check(is_equal_approx(wr.level_bonus_mult(100, 1), 2.5), "bônus com teto (×2,5)")
	var same := _avg_value(3, "normal", 15, 15, 2000, 99)
	var above := _avg_value(3, "normal", 25, 15, 2000, 99)
	_check(above > same * 1.3, "mob +10 levels rende mais (%.1f vs %.1f)" % [above, same])
	var elite := _avg_value(2, "elite", 8, 8, 2000, 5)
	var normal := _avg_value(2, "normal", 8, 8, 2000, 5)
	_check(elite > normal, "elite rende mais que normal (%.1f vs %.1f)" % [elite, normal])
	# Raros sobem de peso com o bônus: conta raros no tier 4.
	_check(_rare_count(4, 30, 30) < _rare_count(4, 60, 30), "mais raros quando o mob está acima")
	_check(wr.roll_tier_loot(9, "normal", 1, 1).size() >= 0, "tier fora da faixa não quebra")

func _rare_count(t: int, mob_lv: int, player_lv: int) -> int:
	var wr: Node = _g("WorldRegions")
	var rare := {}
	for e: Dictionary in wr.loot_tiers["tiers"][str(t)]["items"]:
		if e.get("rare", false):
			rare[e["item_id"]] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var n := 0
	for i in 3000:
		for e: Dictionary in wr.roll_tier_loot(t, "normal", mob_lv, player_lv, rng):
			if rare.has(e["item_id"]):
				n += 1
	return n

# ---------------------------------------------------------------- lendários (contrato A↔L)

func _check_legendaries() -> void:
	var wr: Node = _g("WorldRegions")
	var forest: Dictionary = wr.get_region("cave_boss")
	_check(wr.legendary_chance(5, "boss", 20, 10) > wr.legendary_chance(1, "normal", 5, 5), "chance de lendário: tier 5 chefe ≫ tier 1 normal")
	_check(wr.legendary_chance(3, "normal", 30, 10) > wr.legendary_chance(3, "normal", 10, 10), "chance de lendário sobe com o level do mob")
	var real_l := _g("ItemDB").has_method("legendaries") or root.get_node_or_null("/root/LegendaryRegistry") != null
	var mock: Node = null
	if not real_l:
		# Agente L ainda não mesclado: registro simulado com itens existentes.
		var src := GDScript.new()
		src.source_code = """extends Node
var found := {}
func legendaries(biome: String) -> Array:
	return ["iron_sword", "chain_mail"] if biome == "forest" else []
func is_found(id: String) -> bool:
	return found.has(id)
func mark_found(id: String) -> void:
	found[id] = true
"""
		src.reload()
		mock = Node.new()
		mock.set_script(src)
		mock.name = "LegendaryRegistry"
		root.add_child(mock)
		print("lendários: usando registro simulado (Agente L ainda não mesclado)")
	else:
		print("lendários: usando o registro real do Agente L")
	var pool: Array = wr.legendary_pool("forest")
	_check(pool.size() > 0 or real_l, "há lendários da floresta no sorteio (%d)" % pool.size())
	_check(wr.legendary_pool("bioma_inexistente").is_empty(), "bioma sem lendário = lista vazia")
	if not pool.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		var got := ""
		for i in 2000:
			got = wr.roll_legendary(forest, "boss", 40, 10, rng)
			if not got.is_empty():
				break
		_check(pool.has(got), "lendário sorteado da lista do bioma (%s)" % got)
		if not got.is_empty():
			wr.mark_legendary_found(got)
			_check(not wr.legendary_pool("forest").has(got), "lendário obtido sai do sorteio (único por save)")
	if mock:
		mock.free()
	_check(wr.legendary_pool("forest").is_empty() or real_l, "sem Agente L: nenhum lendário e nada quebra")

# ---------------------------------------------------------------- A4 aviso

func _check_danger() -> void:
	var wr: Node = _g("WorldRegions")
	var boss_room: Dictionary = wr.get_region("crypt_boss")
	var got := []
	var cb := func(r: Dictionary, lv: int) -> void: got.append([r["id"], lv])
	wr.danger_warning.connect(cb)
	_check(wr.check_danger(boss_room, 3), "nv 3 na câmara nv 12–14: avisa")
	_check(String(wr.warning_text()).contains("Câmara do Guardião") and String(wr.warning_text()).contains("12–14"), "texto do aviso: %s" % wr.warning_text())
	_check(not wr.check_danger(boss_room, 3), "mesma região não repete o aviso logo em seguida")
	_check(not wr.check_danger(wr.get_region("cave"), 10), "nv 10 na caverna nv 12–13: sem aviso (diferença < 4)")
	_check(not wr.check_danger(wr.get_region("town_walls"), 1), "zona segura nunca avisa")
	_check(wr.check_danger(wr.get_region("cave_boss"), 10), "nv 10 no santuário nv 20–22: avisa")
	_check(got.size() == 2, "sinal danger_warning emitido 2x (%d)" % got.size())
	wr.danger_warning.disconnect(cb)

func _check_no_level_requirement() -> void:
	var db: Node = _g("ItemDB")
	var bad := []
	for id in db.all_ids():
		var eq: Dictionary = db.get_equip(id)
		for k in ["level", "required_level", "min_level", "level_required"]:
			if eq.has(k) or db.get_item(id).has(k):
				bad.append(id)
	_check(bad.is_empty(), "nenhum item exige level %s" % [bad])

# ---------------------------------------------------------------- jogo (spawners, placas, F11)

func _new_game(cls: String) -> void:
	if is_instance_valid(_main):
		_main.queue_free()
		await _wait(3)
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
	var wr: Node = _g("WorldRegions")
	var wm: Node = _g("WorldManager")
	var nameplates: Node = _main.get_node("HUD").nameplates if _main.has_node("HUD") else null
	for map_id in ["overworld", "crypt", "cave"]:
		if map_id != "overworld":
			wm.load_map_now(map_id)
			await _wait(6)
		var spawners := get_nodes_in_group("enemy_spawner")
		_check(spawners.size() > 0, "%s: tem spawners" % map_id)
		var n_ok := 0
		for sp: Node2D in spawners:
			var mob: Node = sp.get_current()
			# Overworld (v7 parte 2): spawners longe do player podem estar
			# dormentes (Agente P) — só confere a região deles.
			if mob == null and map_id == "overworld":
				var rd: Dictionary = wr.region_of_node(sp)
				_check(not rd.is_empty() and not wr.is_safe(rd), "%s: spawner %s numa região de caça (%s)" % [map_id, sp.name, rd.get("id", "-")])
				continue
			if mob == null:
				_check(false, "%s: spawner %s sem mob" % [map_id, sp.name])
				continue
			var r: Dictionary = wr.region_of_node(sp)
			_check(not r.is_empty() and not wr.is_safe(r), "%s: spawner %s numa região de caça (%s)" % [map_id, sp.name, r.get("id", "-")])
			var lr: Vector2i = wr.level_range(r)
			var lv := int(mob.level)
			_check(lv >= lr.x and lv <= lr.y and lv == sp.last_level, "%s: %s nv %d na faixa %s" % [map_id, mob.enemy_id, lv, lr])
			var exp: Dictionary = _E.stats_at_level(String(mob.enemy_id), lv)
			_check(int(mob.get_node("Stats").max_hp) == exp["hp"], "%s: %s nv %d com %d HP (esperado %d)" % [map_id, mob.enemy_id, lv, mob.get_node("Stats").max_hp, exp["hp"]])
			if nameplates:
				var plate: Node = nameplates.attach(mob)
				_check(int(plate.level) == lv, "%s: placa de %s mostra nv %d (mob nv %d)" % [map_id, mob.enemy_id, plate.level, lv])
			n_ok += 1
		print("%s: %d spawners conferidos" % [map_id, n_ok])
	# Corpo de um mob da caverna leva o loot fixo + extra do tier.
	var target: Node = null
	for e in get_nodes_in_group("enemy"):
		if String(e.enemy_id) == "orc":
			target = e
			break
	_check(target != null, "caverna tem orc")
	if target:
		var pos: Vector2 = target.global_position
		var st: Node = target.get_node("Stats")
		st.take_damage(st.max_hp + 999, _player())
		await _wait_s(2.5)
		var corpse: Node = null
		for c in get_nodes_in_group("corpse"):
			if c.mob_id == "orc" and c.global_position.distance_to(pos) < 40.0:
				corpse = c
		if corpse == null:
			for c in _main.find_children("*", "Corpse", true, false):
				if c.mob_id == "orc":
					corpse = c
		_check(corpse != null, "orc virou corpo")
		if corpse:
			var ids := []
			for l: Dictionary in corpse.loot:
				ids.append(l["item_id"])
			_check(ids.has("orc_tusk") and ids.has("gold_coin"), "corpo do orc tem o loot fixo %s" % [ids])
	# F11.
	_unpause()
	var dbg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/debug.json"))
	var n := int(dbg.get("f11_levels", 0))
	_check(n > 0, "debug.json tem f11_levels (%d)" % n)
	var p := _player()
	var stats: Node = p.get_node("Stats")
	var before := int(stats.level)
	var pts_before := int(_g("PerkSystem").points)
	var hp_before := int(stats.max_hp)
	_toasts.clear()
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F11
	ev.pressed = true
	_main._unhandled_input(ev)
	await _wait(2)
	_check(int(stats.level) == before + n, "F11: nv %d → %d (esperado %d)" % [before, stats.level, before + n])
	_check(int(stats.max_hp) > hp_before, "F11: HP máximo subiu")
	_check(int(_g("PerkSystem").points) >= pts_before + n, "F11: ganhou %d pontos de talento" % n)
	var said := false
	for t in _toasts:
		if t.contains("nível %d" % stats.level):
			said = true
	_check(said, "F11: toast diz o novo nível %s" % [_toasts])
	_unpause()

func _wait_s(t: float) -> void:
	await create_timer(t, true).timeout
