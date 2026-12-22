extends SceneTree
## Checagem headless da integração v7 parte 1 (QA): regiões/level/loot (A) ↔
## lendários (L) no jogo real.
##  - chefe da cripta e mobs comuns com chance de lendário forçada: lendário
##    de floresta cai no corpo, `mark_found`, não cai de novo, esgota o bioma;
##  - player nv baixo × nv alto (F11): chance de lendário maior matando acima
##    do seu level;
##  - corpo que some com lendário dentro devolve o lendário ao sorteio; save
##    feito com lendário ainda no corpo não o perde;
##  - pegar do corpo → save/load mantém registro e item;
##  - save antigo (v2 sem `legendaries`) carrega; mobs com level da região;
##  - aviso vermelho na Câmara do Guardião e no Santuário (nv 1) e não em nv alto;
##  - magia de área aplica efeitos de lendário (queimar/corrente);
##  - mob morto por queimadura dá XP/corpo uma única vez; roubo de vida com
##    HP cheio não cura; resistência com teto de 60%; corrente ignora mortos;
##  - vender lendário na loja: permitido, registro continua "found".
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_v7_integration.gd -- --save-path=<tmp>/
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

var IE: Script
var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _kills: Array = []
var _toasts: Array[String] = []

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 200000:
		printerr("check_v7_integration: tempo esgotado")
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

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_v7_integration: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	IE = load("res://scripts/combat/item_effects.gd")
	_g("EventBus").enemy_killed.connect(func(e, xp): _kills.append([e, xp]))
	_g("EventBus").toast_requested.connect(func(t): _toasts.append(String(t)))
	await _new_game("knight")
	await _check_drops()
	await _check_level_bonus()
	await _check_corpse_release()
	await _check_pickup_save()
	await _check_old_save()
	await _check_danger()
	await _check_effects()
	await _check_shop_sell()
	_g("SaveSystem").delete_save()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_v7_integration: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- util ------------------------------------------------------------------------

func _new_game(cls: String) -> void:
	if is_instance_valid(_main):
		_main.queue_free()
		await _wait(3)
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	_g("LegendaryRegistry").reset()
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
	var lu: Node = _main.get_node_or_null("PerkLevelUpPanel") if is_instance_valid(_main) else null
	if lu:
		lu._pending = false
		lu.close()
	paused = false

func _tp(p: Node2D, pos: Vector2) -> void:
	var gm = p.get("_mover")
	if gm:
		gm.teleport(pos)
	else:
		p.global_position = pos

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _map() -> Node2D:
	return _g("WorldManager").get_current_map()

func _load_map(id: String) -> void:
	_g("WorldManager").load_map_now(id)
	await _wait(8)
	_unpause()

## Força a chance de lendário (todas as tiers) e devolve o original.
func _force_legendary(on: bool, saved: Dictionary = {}) -> Dictionary:
	var wr: Node = _g("WorldRegions")
	var tiers: Dictionary = wr.loot_tiers.get("tiers", {})
	var old := {}
	for k in tiers:
		old[k] = tiers[k].get("legendary_chance", 0.0)
		tiers[k]["legendary_chance"] = 1.0 if on else float(saved.get(k, old[k]))
	return old

## Mata `mob` e espera o corpo; devolve o Corpse (ou null).
func _kill(mob: Node2D) -> Node:
	var pos := mob.global_position
	var mid := String(mob.enemy_id)
	var st: Node = mob.get_node("Stats")
	st.take_damage(st.max_hp * 10 + 99999, _player())
	await _wait_s(2.6)
	var best: Node = null
	for c in get_nodes_in_group("corpse"):
		if c.mob_id == mid and c.global_position.distance_to(pos) < 48.0:
			best = c
	return best

func _legendaries_in(corpse: Node) -> Array:
	var out := []
	if corpse == null:
		return out
	for l: Dictionary in corpse.loot:
		if _g("ItemDB").is_legendary(String(l["item_id"])):
			out.append(String(l["item_id"]))
	return out

func _mobs(filter_rank: String = "") -> Array:
	var out := []
	for e in get_nodes_in_group("enemy"):
		if filter_rank.is_empty() or String(e.rank) == filter_rank:
			out.append(e)
	return out

# --- 1. drops reais ------------------------------------------------------------------

func _check_drops() -> void:
	print("=== drops de lendário (cripta)")
	var reg: Node = _g("LegendaryRegistry")
	var wr: Node = _g("WorldRegions")
	reg.reset()
	await _load_map("crypt")
	var forest: Array = _g("ItemDB").legendaries("forest")
	_check(forest.size() == 3, "3 lendários de floresta")
	var saved := _force_legendary(true)
	# chefe da cripta
	var boss: Node2D = null
	for e in _mobs("boss"):
		boss = e
	_check(boss != null, "cripta tem chefe")
	var got := []
	if boss:
		var r: Dictionary = wr.region_of_node(boss)
		_check(String(r.get("id", "")) == "crypt_boss", "chefe na Câmara do Guardião (%s)" % r.get("id", "-"))
		var lr: Vector2i = wr.level_range(r)
		_check(int(boss.level) >= lr.x and int(boss.level) <= lr.y, "chefe nv %d na faixa %s" % [boss.level, lr])
		var corpse := await _kill(boss)
		_check(corpse != null, "chefe virou corpo")
		var legs := _legendaries_in(corpse)
		_check(legs.size() == 1 and forest.has(legs[0]), "lendário de floresta no corpo do chefe %s" % [legs])
		if legs.size() == 1:
			_check(reg.is_found(legs[0]), "mark_found chamado (%s)" % legs[0])
			got.append(legs[0])
	# mobs comuns até esgotar a floresta
	var tries := 0
	while got.size() < 3 and tries < 6:
		tries += 1
		var mobs := _mobs("normal")
		if mobs.is_empty():
			break
		var corpse := await _kill(mobs[0])
		var legs := _legendaries_in(corpse)
		_check(legs.size() == 1, "mob comum com chance forçada dropou 1 lendário %s" % [legs])
		for l in legs:
			_check(not got.has(l), "lendário %s não cai de novo" % l)
			got.append(l)
	_check(got.size() == 3 and reg.available("forest").is_empty(), "floresta esgotada (%s)" % [got])
	var mobs := _mobs("normal")
	if not mobs.is_empty():
		var corpse := await _kill(mobs[0])
		_check(corpse != null and _legendaries_in(corpse).is_empty(), "bioma esgotado: nada mais cai")
	_force_legendary(false, saved)
	# guarda o 1º corpo com lendário para o teste de pegar/salvar
	_unpause()

# --- 2. bônus por level ------------------------------------------------------------

func _check_level_bonus() -> void:
	print("=== chance por level do player")
	var wr: Node = _g("WorldRegions")
	var low: float = wr.legendary_chance(3, "boss", 13, 1)
	var even: float = wr.legendary_chance(3, "boss", 13, 13)
	var high: float = wr.legendary_chance(3, "boss", 13, 40)
	_check(low > even and is_equal_approx(even, high), "chance nv1 %.4f > nv13 %.4f = nv40 %.4f" % [low, even, high])
	# F11 no jogo real
	var p := _player()
	var st: Node = p.get_node("Stats")
	var before := int(st.level)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F11
	ev.pressed = true
	_main._unhandled_input(ev)
	await _wait(2)
	_unpause()
	_check(int(st.level) > before, "F11 subiu de %d para %d" % [before, st.level])

# --- 3. corpo que some devolve o lendário -------------------------------------------

func _make_corpse(items: Array) -> Node:
	var c: Node2D = (load("res://scenes/combat/corpse.tscn") as PackedScene).instantiate()
	c.mob_id = "skeleton"
	var loot := []
	for id in items:
		loot.append({"item_id": id, "count": 1})
	c.loot = loot
	c.position = _map().to_local(_player().global_position + Vector2(32, 0))
	_map().add_child(c)
	return c

func _check_corpse_release() -> void:
	print("=== corpo com lendário")
	var reg: Node = _g("LegendaryRegistry")
	reg.reset()
	reg.mark_found("legend_sunscorch")
	var c := _make_corpse(["legend_sunscorch", "bone"])
	await _wait(2)
	_check(c._time_left > 200.0, "corpo com lendário dura mais (%.0f s)" % c._time_left)
	_check(not reg.serialize().has("legend_sunscorch"), "save não grava lendário que ainda está no corpo")
	_check(reg.is_found("legend_sunscorch"), "enquanto está no corpo não cai de novo")
	c.queue_free()
	await _wait(2)
	_check(not reg.is_found("legend_sunscorch"), "corpo sumiu com o lendário: volta ao sorteio")
	# já com o player: corpo sumindo não libera
	reg.mark_found("legend_frostbite")
	var inv: Node = _player().get_node("Inventory")
	inv.add_item("legend_frostbite", 1)
	var c2 := _make_corpse(["legend_frostbite"])
	await _wait(1)
	c2.queue_free()
	await _wait(2)
	_check(reg.is_found("legend_frostbite"), "player tem o item: corpo sumindo não libera")
	inv.remove_item("legend_frostbite", 1)

# --- 4. pegar do corpo + save/load --------------------------------------------------

func _check_pickup_save() -> void:
	print("=== pegar do corpo + save/load")
	var reg: Node = _g("LegendaryRegistry")
	reg.reset()
	var saved := _force_legendary(true)
	var mobs := _mobs("normal")
	_check(not mobs.is_empty(), "ainda há mobs na cripta")
	if mobs.is_empty():
		_force_legendary(false, saved)
		return
	var corpse := await _kill(mobs[0])
	_force_legendary(false, saved)
	var legs := _legendaries_in(corpse)
	_check(legs.size() == 1, "caiu lendário para pegar %s" % [legs])
	if legs.is_empty():
		return
	var id: String = legs[0]
	var inv: Node = _player().get_node("Inventory")
	var idx := -1
	for i in corpse.loot.size():
		if corpse.loot[i]["item_id"] == id:
			idx = i
	_check(corpse.take(idx, inv) == 1 and inv.has_item(id), "lendário pego do corpo")
	_check(_g("SaveSystem").save_game(), "salva")
	reg.reset()
	inv.remove_item(id, 1)
	_check(_g("SaveSystem").load_game(), "carrega")
	await _wait(8)
	_unpause()
	inv = _player().get_node("Inventory")
	_check(reg.is_found(id) and inv.has_item(id), "registro e item sobrevivem ao save/load (%s)" % id)
	_check(not reg.available("forest").has(id), "%s fora do sorteio após load" % id)

# --- 5. save antigo ----------------------------------------------------------------

func _check_old_save() -> void:
	print("=== save antigo (v2)")
	var ss: Node = _g("SaveSystem")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ss.save_path))
	data.erase("legendaries")
	data["version"] = 2
	data["world"]["map_id"] = "cave"
	var f := FileAccess.open(ss.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	_check(ss.load_game(), "save v2 sem `legendaries` carrega")
	await _wait(8)
	_unpause()
	_check(_g("LegendaryRegistry").found_ids().is_empty(), "save antigo = nenhum lendário")
	var wr: Node = _g("WorldRegions")
	var ok := 0
	for sp: Node in get_nodes_in_group("enemy_spawner"):
		var mob: Node = sp.get_current()
		if mob == null:
			continue
		var lr: Vector2i = wr.level_range(wr.region_of_node(sp))
		if int(mob.level) >= lr.x and int(mob.level) <= lr.y:
			ok += 1
		else:
			_check(false, "caverna: %s nv %d fora de %s" % [mob.enemy_id, mob.level, lr])
	_check(ok > 0, "caverna após load: %d mobs com level da região" % ok)

# --- 6. aviso de região perigosa -----------------------------------------------------

func _check_danger() -> void:
	print("=== aviso de perigo")
	var wr: Node = _g("WorldRegions")
	var p := _player()
	var st: Node = p.get_node("Stats")
	for pair in [["crypt", "crypt_boss", "Câmara do Guardião"], ["cave", "cave_boss", "Santuário do Necromante"]]:
		await _load_map(pair[0])
		st.level = 1
		wr._last_warn.clear()
		wr._current_id = ""
		var r: Dictionary = wr.get_region(pair[1])
		var rc: Array = r["rects"][0]
		_tp(p, Vector2((rc[0] + rc[2] / 2) * 32 + 16, (rc[1] + rc[3] / 2) * 32 + 16))
		await _wait_s(0.5)
		var txt: String = wr.warning_text()
		_check(txt.contains(pair[2]) and wr._label.modulate.a > 0.5, "aviso nv1 em %s: '%s'" % [pair[1], txt])
		_check(wr._label.get_theme_color("font_color").r > 0.9 and wr._label.get_theme_color("font_color").g < 0.4, "aviso vermelho")
		# nv alto: sem aviso
		st.level = 40
		wr._last_warn.clear()
		wr._current_id = ""
		wr._label.text = ""
		await _wait_s(0.5)
		_check(wr.warning_text().is_empty(), "nv 40 em %s: sem aviso" % pair[1])
		_tp(p, Vector2(32 * 2 + 16, 32 * 2 + 16))
		await _wait_s(0.3)
	st.level = 1

# --- 7. efeitos ------------------------------------------------------------------------

func _dummy(offset: Vector2, hp: int = 100000) -> Node2D:
	var p := _player()
	var e: Node2D = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
	e.set("enemy_id", "rat")
	e.position = _map().to_local(p.global_position + offset)
	_map().add_child(e)
	await _wait(2)
	e.set_physics_process(false)
	var s: Node = e.get_node("Stats")
	s.max_hp = hp
	s.hp = hp
	s.defense = 0
	return e

func _check_effects() -> void:
	print("=== efeitos")
	# v7 parte 2: a cidade fica no overworld; célula (12, 42) = estrada que sai
	# do corredor sul do bloco da cidade (fora das muralhas, longe dos spawns).
	await _load_map("overworld")
	var p := _player()
	_tp(p, Vector2(12 * 32 + 16, 32 * 42 + 16))
	await _wait(2)
	for e in _mobs():
		if e.global_position.distance_to(p.global_position) < 400:
			e.queue_free()
	await _wait(2)
	var eq: Node = p.get_node("Equipment")
	var pst: Node = p.get_node("Stats")
	IE.force_procs = true
	# magia de área com sunscorch (queimar) e stormcaller (corrente)
	eq.clear()
	eq.equip_direct("legend_sunscorch")
	await _wait(1)
	var a1 := await _dummy(Vector2(64, 0))
	var a2 := await _dummy(Vector2(0, 64))
	var caster: Node = p.get_node("SpellCaster")
	caster._apply_area_damage({"damage": 20, "skill_track": "melee"}, p, pst, p.global_position, 120.0)
	await _wait(1)
	_check(a1.has_node("ItemBurn") and a2.has_node("ItemBurn"), "área + sunscorch: queima os 2 alvos")
	_check(a1.get_node("Stats").hp < 100000 and a2.get_node("Stats").hp < 100000, "área causou dano")
	eq.clear()
	eq.equip_direct("legend_stormcaller")
	await _wait(1)
	var a3 := await _dummy(Vector2(-64, 0))
	var far := await _dummy(Vector2(-64 - 64, 0))
	var hp_far: int = far.get_node("Stats").hp
	caster._apply_area_damage({"damage": 20, "skill_track": "magic"}, p, pst, a3.global_position, 20.0)
	await _wait(1)
	_check(far.get_node("Stats").hp < hp_far, "área + stormcaller: corrente saltou para vizinho fora da área")
	# corrente ignora mob morto
	var dead := await _dummy(Vector2(-64, 64), 10)
	dead.get_node("Stats").take_damage(999, p)
	await _wait(1)
	var before_dead: int = dead.get_node("Stats").hp
	IE.deal_hit(p, a3, 10)
	_check(dead.get_node("Stats").hp == before_dead, "corrente não acerta mob morto")
	await _wait_s(2.5)
	# mob morrendo de queimadura: XP e corpo uma vez só
	eq.clear()
	eq.equip_direct("legend_sunscorch")
	await _wait(1)
	var victim := await _dummy(Vector2(96, 96), 60)
	var vpos := victim.global_position
	_kills.clear()
	IE.deal_hit(p, victim, 1)
	var vb: Node = victim.get_node_or_null("ItemBurn")
	_check(vb != null, "queimadura aplicada na vítima")
	var lvl_before: int = pst.level
	var xp0: int = pst.xp
	await _wait_s(1.0)
	for i in 30:
		if is_instance_valid(vb) and is_instance_valid(victim) and not victim.get_node("Stats").is_dead:
			vb.tick(victim.get_node("Stats"))
	await _wait_s(2.6)
	_unpause()
	var n_kills := 0
	for k in _kills:
		if k[0] == victim:
			n_kills += 1
	_check(n_kills == 1, "morte por queimadura: enemy_killed 1x (veio %d)" % n_kills)
	_check(pst.xp != xp0 or pst.level != lvl_before, "morte por queimadura deu XP")
	var corpses := 0
	for c in get_nodes_in_group("corpse"):
		if c.global_position.distance_to(vpos) < 40.0:
			corpses += 1
	_check(corpses == 1, "um único corpo (veio %d)" % corpses)
	# roubo de vida com HP cheio
	eq.clear()
	eq.equip_direct("legend_starfall")
	await _wait(1)
	pst.hp = pst.max_hp
	var healed := [0]
	var cb := func(a): healed[0] += a
	pst.healed.connect(cb)
	var t := await _dummy(Vector2(-96, -96))
	IE.deal_hit(p, t, 50)
	_check(healed[0] == 0 and pst.hp == pst.max_hp, "roubo de vida com HP cheio não cura")
	pst.hp = pst.max_hp - 50
	IE.deal_hit(p, t, 50)
	_check(healed[0] > 0, "roubo de vida com HP faltando cura (%d)" % healed[0])
	pst.healed.disconnect(cb)
	# resistência: teto 60%
	pst.set_equip_modifiers({"damage_reduction_pct": 0.95})
	pst.defense = 0
	var m: int = pst.mitigate(100)
	_check(m >= 40 - int(pst.get_total_defense() / 2) - 1, "resistência com teto 60%% (100 -> %d)" % m)
	eq.clear()
	eq.equip_direct("legend_crater_heart")
	eq.equip_direct("legend_winter_warden")
	eq.equip_direct("legend_dawn_aegis")
	await _wait(1)
	var red: float = pst.get_mod("damage_reduction_pct")
	_check(is_equal_approx(red, 0.24), "resistência somada de 3 lendários = %.2f" % red)
	IE.force_procs = false
	eq.clear()
	await _wait(1)
	_check(pst.get_equip_modifiers().is_empty(), "sem lendário = sem passivo")
	for n in [a1, a2, a3, far, t, dead]:
		if is_instance_valid(n):
			n.queue_free()
	await _wait(2)

# --- 8. loja -----------------------------------------------------------------------

func _check_shop_sell() -> void:
	print("=== loja")
	var reg: Node = _g("LegendaryRegistry")
	var itemdb: Node = _g("ItemDB")
	var inv: Node = _player().get_node("Inventory")
	inv.add_item("legend_thornfang", 1)
	_g("EventBus").item_picked_up.emit("legend_thornfang", 1)
	_check(reg.is_found("legend_thornfang"), "lendário pego = found")
	var price: int = itemdb.sell_price("legend_thornfang", 0.5)
	_check(price > 0, "lendário tem preço de venda (%d g)" % price)
	inv.remove_item("legend_thornfang", 1)  # o que a loja faz ao vender
	_check(reg.is_found("legend_thornfang") and not reg.available("forest").has("legend_thornfang"), "vendido continua found (não volta a cair)")
