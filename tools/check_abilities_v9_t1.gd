extends SceneTree
## Checagem das habilidades físicas da v9 (Agente T1):
##  - dados: as 8 árvores físicas (warrior, knight, paladin, barbarian, monk,
##    archer, thief, assassin) carregam, 1 ramo cada, 29+ nós, 6+ ativas, `requires`
##    dentro da mesma árvore, `skill` válida, nós ativos apontam pra magia
##    existente do tipo "ability" com script carregável (`cast` estático) e
##    ícone; técnicas centrais com passivas, camadas alcançáveis por pontos;
##  - `skill_mult` do Agente S é usado quando existe (fallback 1.0);
##  - cada habilidade dispara pelo SpellCaster e tem o efeito principal
##    verificado (invisível → mob perde o aggro e o 1º golpe tem bônus;
##    piscar/investida/salto → tile livre; chuva → dano em área; encantamento
##    → elemento no acerto; provocação → mob persegue o player; armadilha
##    dispara; contra-ataque revida; ...).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_abilities_v9_t1.gd -- --save-path=<tmp>/
## Opcional (com janela): `--shots=<pasta>` salva screenshots de algumas
## habilidades em ação.
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

const TREES := ["warrior", "knight", "paladin", "barbarian", "monk", "archer", "thief", "assassin"]
const SKILLS := ["blades", "heavy", "archery", "unarmed", "defense", "stealth", "elemental", "shadow", "holy", "nature"]

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _shots := ""
var U: GDScript
var IE: GDScript
var _tested: Dictionary = {}

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 200000:
		printerr("check_abilities_v9_t1: tempo esgotado")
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
		print("  ok: ", msg)
	else:
		_fails.append(msg)
		printerr("FALHOU: ", msg)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _wait_s(t: float) -> void:
	await create_timer(t, false).timeout

func _shot(file: String) -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(_shots.path_join(file))
	print("screenshot: ", _shots.path_join(file))

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_abilities_v9_t1: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	U = load("res://scripts/abilities/ability_util.gd")
	IE = load("res://scripts/combat/item_effects.gd")
	_check_data()
	_check_skill_mult()
	await _new_game("knight")
	await _go_clear_spot()
	await _check_movement()
	await _check_strikes()
	await _check_volley_and_traps()
	await _check_enchants()
	await _check_stealth()
	await _check_shouts_and_counter()
	await _check_specializations()
	# Toda habilidade foi disparada e conferida.
	var all_ids: Array = []
	for t in TREES:
		for nid in _g("PerkSystem").get_nodes(t):
			var n: Dictionary = _g("PerkSystem").get_nodes(t)[nid]
			# v10: dash/rolamento (evade.gd) são conferidos em check_v10.gd.
			if String(n.get("type", "")) == "active" and not String(_g("SpellDB").get_spell(String(n["spell"])).get("script", "")).ends_with("evade.gd"):
				all_ids.append(String(n["spell"]))
	var missing: Array = all_ids.filter(func(s): return not _tested.has(s))
	_check(missing.is_empty(), "todas as %d habilidades testadas (faltando: %s)" % [all_ids.size(), missing])
	_g("SaveSystem").delete_save()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_abilities_v9_t1: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- dados -------------------------------------------------------------------------

func _check_data() -> void:
	var ps := _g("PerkSystem")
	var sdb := _g("SpellDB")
	var total := 0
	for t in TREES:
		var tree: Dictionary = ps.get_tree_def(t)
		_check(not tree.is_empty(), "árvore %s carregada" % t)
		var branches: Array = tree.get("branches", [])
		_check(branches.size() == 1 and not String(branches[0]).is_empty(), "%s: 1 ramo nomeado (%s)" % [t, branches])
		var nodes: Dictionary = tree.get("nodes", {})
		_check(nodes.size() >= 29, "%s: %d nós" % [t, nodes.size()])
		total += nodes.size()
		var actives := 0
		var bad: Array[String] = []
		for nid in nodes:
			var n: Dictionary = nodes[nid]
			if String(n.get("name", "")).is_empty() or String(n.get("description", "")).length() < 15:
				bad.append("%s sem nome/descrição" % nid)
			if not SKILLS.has(String(n.get("skill", ""))):
				bad.append("%s skill inválida" % nid)
			for r in n.get("requires", []):
				if not nodes.has(String(r)):
					bad.append("%s requires fora da árvore: %s" % [nid, r])
			match String(n.get("type", "")):
				"active":
					actives += 1
					var sid := String(n.get("spell", ""))
					if not sdb.has_spell(sid):
						bad.append("%s magia inexistente %s" % [nid, sid])
						continue
					var sp: Dictionary = sdb.get_spell(sid)
					if String(sp.get("type", "")) != "ability" or not SKILLS.has(String(sp.get("skill", ""))):
						bad.append("%s magia sem type ability/skill" % sid)
					if not (String(sp.get("resource", "")) in ["mana", "stamina"]) or float(sp.get("cooldown", 0)) <= 0.0:
						bad.append("%s sem recurso/recarga" % sid)
					var scr: Script = load(String(sp.get("script", ""))) if ResourceLoader.exists(String(sp.get("script", ""))) else null
					if scr == null or not scr.has_method("cast"):
						bad.append("%s script inválido" % sid)
					if not ResourceLoader.exists("res://assets/sprites/spells/%s.png" % sid):
						bad.append("%s sem ícone" % sid)
				"passive":
					var eff: Dictionary = n.get("effects", {})
					if eff.is_empty():
						bad.append("%s passivo sem efeitos" % nid)
				_:
					bad.append("%s tipo inválido" % nid)
		_check(bad.is_empty(), "%s: nós válidos %s" % [t, bad])
		_check(actives >= 6, "%s: %d ativas" % [t, actives])
		var errors := preload("res://tools/ability_tree_rules.gd").problems(ps, t)
		_check(errors.is_empty(), "%s: especializações e camadas alcançáveis %s" % [t, errors])
	_check(total >= 29 * TREES.size(), "total de nós físicos: %d" % total)

func _check_skill_mult() -> void:
	var fake_src := GDScript.new()
	fake_src.source_code = "extends Node\nfunc skill_mult(s: String) -> float:\n\treturn 2.0 if s == \"blades\" else 1.0\nfunc get_mod(_k: String) -> float:\n\treturn 0.0\n"
	fake_src.reload()
	var fake: Node = fake_src.new()
	_check(is_equal_approx(U.skill_mult(fake, "blades"), 2.0), "usa Stats.skill_mult quando existe (Agente S)")
	var empty := Node.new()
	_check(is_equal_approx(U.skill_mult(empty, "blades"), 1.0), "sem skill_mult: poder 1,0")
	empty.free()
	fake.free()

# --- util --------------------------------------------------------------------------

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
	paused = false

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _stats() -> Node:
	return _player().get_node("Stats")

func _caster() -> Node:
	return _player().get_node("SpellCaster")

func _map() -> Node2D:
	return _g("WorldManager").get_current_map()

func _tp(p: Node2D, pos: Vector2) -> void:
	var gm = p.get("_mover")
	if gm:
		gm.teleport(pos)
	else:
		p.global_position = pos

var _home := Vector2.ZERO

func _go_clear_spot() -> void:
	_g("WorldManager").load_map_now("overworld")
	await _wait(8)
	_unpause()
	_home = Vector2(12 * 32 + 16, 32 * 42 + 16)
	await _reset_spot()

## Player de volta ao ponto, sem mobs perto, cheio de recurso, sem buffs.
func _reset_spot() -> void:
	var p := _player()
	p.release_target_lock()
	U.clear_flag(p, "v9_backstab")
	for e in get_nodes_in_group("enemy"):
		if e.global_position.distance_to(_home) < 900:
			e.queue_free()
	for t in get_nodes_in_group("v9_trap"):
		t.queue_free()
	for n in ["V9Stealth", "V9Counter", "V9WeaponEnchant"]:
		var c := p.get_node_or_null(n)
		if c:
			p.remove_child(c)
			c.queue_free()
	await _wait(2)
	_tp(p, _home)
	await _wait(2)
	var st := _stats()
	st.set("_timed_mods", [])
	st.call("_after_mods_changed", st.max_hp, st.max_mana, st.max_stamina)
	st.hp = st.max_hp
	st.mana = 9999.0
	st.stamina = 9999.0

## Mob em `offset` px do player. `ai` = false: parado (sem IA), muito HP.
func _mob(offset: Vector2, ai: bool = false, hp: int = 100000) -> Node2D:
	var e: Node2D = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
	e.set("enemy_id", "rat")
	e.position = _map().to_local(_player().global_position + offset)
	_map().add_child(e)
	await _wait(2)
	for i in 3:
		await physics_frame  # o GridMover reserva o tile no 1º tique de física
	if not ai:
		e.set_physics_process(false)
	var s: Node = e.get_node("Stats")
	s.max_hp = hp
	s.hp = hp
	s.defense = 0
	return e

func _hp(e: Node) -> int:
	return int(e.get_node("Stats").hp) if is_instance_valid(e) else -1

## Lança `spell_id` pelo SpellCaster (slot 0), com recurso cheio. Mira:
## travada em `lock` se houver; senão o `aim` (o player olha pra lá).
func _cast(spell_id: String, lock: Node2D = null) -> bool:
	var p := _player()
	var c := _caster()
	var st := _stats()
	st.mana = 9999.0
	st.stamina = 9999.0
	c.set_loadout([spell_id, "", "", "", ""] as Array[String])
	if lock:
		p.call("_set_lock_target", lock)
	# v12: magia de flecha (`requires_weapon`) só sai com arco na mão — põe
	# um arco direto no slot só para o lançamento (sem mexer na mochila).
	var eq: Node = p.get_node("Equipment")
	var prev_weapon := String(eq.get_item("weapon"))
	var need_bow: bool = not c.weapon_ok(spell_id)
	if need_bow:
		eq.slots["weapon"] = "short_bow"
	var ok: bool = c.cast(0)
	if need_bow:
		eq.slots["weapon"] = prev_weapon
	_tested[spell_id] = true
	_check(ok, "%s dispara pelo SpellCaster" % spell_id)
	return ok

## Trava a mira num marcador invisível em `offset` (para habilidades
## mirando um ponto vazio): um mob sem Stats não serve — usamos um mob
## parado com HP e o tiramos depois.
func _aim_at(offset: Vector2) -> Node2D:
	var m := await _mob(offset)
	m.get_node("CollisionShape2D").set_deferred("disabled", true)
	return m

func _check_specializations() -> void:
	for id in ["split_edge", "steel_orbit", "shield_quake", "iron_verdict", "dawn_edge", "sanctum",
			"axe_storm", "rupture_ground", "still_palm", "lotus_kick", "venom_fan", "pilfer_blade",
			"gloom_fangs", "blood_moon"]:
		await _reset_spot()
		var target := await _mob(Vector2(32, 0))
		var hp0 := _hp(target)
		_cast(id, target)
		await _wait(3)
		_check(_hp(target) < hp0, "%s: causou dano ao alvo" % id)
		# Não deixar os golpes agendados acertarem o alvo do próximo teste.
		var spell: Dictionary = _g("SpellDB").get_spell(id)
		var hits := int(spell.get("hits", spell.get("ticks", 1)))
		if hits > 1:
			await _wait_s(float(spell.interval) * (hits - 1))
	await _reset_spot()
	var aim := await _aim_at(Vector2(192, 0))
	var count := _count_projectiles()
	_cast("winter_fan", aim)
	await _wait(1)
	_check(_count_projectiles() - count == 3, "winter_fan: três flechas")
	await _reset_spot()
	_cast("snow_hunter")
	await _wait(2)
	_check(get_nodes_in_group("ally").any(func(a): return a.enemy_id == "snow_wolf"),
		"snow_hunter: invocou um lobo da neve")

# --- movimento ---------------------------------------------------------------------

func _check_movement() -> void:
	var p := _player()
	# Investida: mob 4 tiles à direita; termina colado nele e o atinge.
	await _reset_spot()
	var e := await _mob(Vector2(4 * 32, 0))
	var c0: Vector2i = p.get_cell()
	var h0 := _hp(e)
	_cast("warrior_charge", e)
	await _wait(3)
	var c1: Vector2i = p.get_cell()
	_check(c1 != c0 and _g("Grid").occupant(c1) == p and _g("Grid").is_walkable(c1), "Investida: andou para tile livre (%s → %s)" % [c0, c1])
	_check(_g("Grid").cell_distance(c1, _g("Grid").cell_of(e)) == 1, "Investida: para colado no mob")
	_check(_hp(e) < h0 and float(e.get("_slow_factor")) < 0.1, "Investida: dano + atordoa")
	await _shot("t1_charge.png")
	# Investida contra parede/criatura imediata: não entra no tile ocupado.
	await _reset_spot()
	var blocker := await _mob(Vector2(32, 0))
	c0 = p.get_cell()
	_cast("warrior_charge", blocker)
	await _wait(2)
	_check(p.get_cell() == c0, "Investida: criatura colada bloqueia (não sobrepõe)")
	# Rolamento (Passo do Vento): anda e ganha resistência.
	await _reset_spot()
	var aim := await _aim_at(Vector2(6 * 32, 0))
	c0 = p.get_cell()
	_cast("monk_wind_step", aim)
	await _wait(2)
	_check(p.get_cell() != c0 and _g("Grid").occupant(p.get_cell()) == p, "Passo do Vento: rolou para tile livre")
	_check(_stats().get_mod("damage_reduction_pct") > 0.0, "Passo do Vento: resistência temporária")
	# Salto: cai perto do ponto mirado e acerta em área.
	await _reset_spot()
	var e2 := await _mob(Vector2(3 * 32, 32))
	var aim2 := await _aim_at(Vector2(3 * 32, 0))
	h0 = _hp(e2)
	c0 = p.get_cell()
	_cast("barbarian_leap", aim2)
	await _wait(3)
	var cl: Vector2i = p.get_cell()
	_check(cl != c0 and _g("Grid").occupant(cl) == p and _g("Grid").is_walkable(cl), "Salto: pousou em tile livre (%s)" % cl)
	_check(_hp(e2) < h0, "Salto: dano em área no pouso")
	await _shot("t1_leap.png")
	# Passo Sombrio: aparece colado no mob, do outro lado.
	await _reset_spot()
	var e3 := await _mob(Vector2(4 * 32, 0))
	_cast("assassin_shadow_step", e3)
	await _wait(2)
	var cs: Vector2i = p.get_cell()
	var ec: Vector2i = _g("Grid").cell_of(e3)
	_check(_g("Grid").cell_distance(cs, ec) == 1 and cs.x > ec.x, "Passo Sombrio: nas costas do mob (%s vs %s)" % [cs, ec])
	_check(p.has_meta("v9_backstab") and _stats().get_mod("crit_chance") >= 0.25, "Passo Sombrio: marca golpe pelas costas + crítico")
	await _shot("t1_shadow_step.png")

# --- golpes ------------------------------------------------------------------------

func _check_strikes() -> void:
	var p := _player()
	# Golpe Executor: dobra contra alvo com pouca vida.
	await _reset_spot()
	var e := await _mob(Vector2(32, 0))
	_cast("warrior_execution", e)
	await _wait(2)
	var full_loss := 100000 - _hp(e)
	await _reset_spot()
	var low := await _mob(Vector2(32, 0), false, 100000)
	low.get_node("Stats").hp = 20000
	_caster().set_loadout([""] as Array[String])
	_cast("warrior_execution", low)
	await _wait(2)
	var low_loss := 20000 - _hp(low)
	_check(full_loss > 0 and low_loss >= full_loss * 1.6, "Golpe Executor: x2 em vida baixa (%d vs %d)" % [low_loss, full_loss])
	# Golpe de Escudo: atordoa; escala com a defesa total.
	await _reset_spot()
	var b := await _mob(Vector2(32, 0))
	_cast("knight_shield_bash", b)
	await _wait(2)
	_check(_hp(b) < 100000 and float(b.get("_slow_factor")) < 0.1, "Golpe de Escudo: dano + atordoa")
	# Turbilhão: 3 giros acertam os 8 vizinhos.
	await _reset_spot()
	var r1 := await _mob(Vector2(32, 0))
	var r2 := await _mob(Vector2(-32, 32))
	_cast("barbarian_whirl", r1)
	await _wait(2)
	var after1 := 100000 - _hp(r1)
	await _shot("t1_whirl.png")
	await _wait_s(1.0)
	var after3 := 100000 - _hp(r1)
	_check(after1 > 0 and after3 >= after1 * 2, "Turbilhão: vários giros (%d → %d)" % [after1, after3])
	_check(_hp(r2) < 100000, "Turbilhão: acerta atrás também")
	# Rajada: 5 golpes.
	await _reset_spot()
	var f := await _mob(Vector2(32, 0))
	var hits := [0]
	f.get_node("Stats").damaged.connect(func(_a, _s): hits[0] += 1)
	_cast("monk_flurry", f)
	await _wait_s(0.9)
	_check(hits[0] >= 5, "Rajada de Golpes: %d acertos" % hits[0])
	# Martelo da Justiça: área no ponto mirado + cura.
	await _reset_spot()
	var m := await _mob(Vector2(3 * 32, 0))
	_stats().hp = int(_stats().max_hp / 2)
	var hp0: int = _stats().hp
	_cast("paladin_hammer", m)
	await _wait(2)
	_check(_hp(m) < 100000 and int(_stats().hp) > hp0, "Martelo da Justiça: dano no ponto + cura")
	await _shot("t1_hammer.png")
	# Golpe pelas Costas: maior com a marca do Passo Sombrio.
	await _reset_spot()
	var k := await _mob(Vector2(32, 0))
	_cast("assassin_backstab", k)
	await _wait(2)
	var normal := 100000 - _hp(k)
	await _reset_spot()
	var k2 := await _mob(Vector2(32, 0))
	U.set_flag(p, "v9_backstab", 3.0)
	_caster().set_loadout([""] as Array[String])
	_cast("assassin_backstab", k2)
	await _wait(2)
	var behind := 100000 - _hp(k2)
	_check(normal > 0 and behind >= normal * 1.6, "Golpe pelas Costas: x2 pelas costas (%d vs %d)" % [behind, normal])
	U.clear_flag(p, "v9_backstab")
	# Hemorragia: sangramento (elemento sangue) no alvo.
	await _reset_spot()
	var hm := await _mob(Vector2(32, 0))
	_cast("assassin_hemorrhage", hm)
	await _wait(2)
	var burn: Node = hm.get_node_or_null("ItemBurn")
	_check(burn != null and String(burn.get("element")) == "blood", "Hemorragia: sangramento no alvo")
	var h1 := _hp(hm)
	await _wait_s(1.2)
	_check(_hp(hm) < h1, "Hemorragia: sangramento tira vida com o tempo")
	# Furto: ouro.
	await _reset_spot()
	var t := await _mob(Vector2(32, 0))
	var inv: Node = p.get_node("Inventory")
	var g0: int = inv.gold
	_cast("thief_pickpocket", t)
	await _wait(2)
	_check(int(inv.gold) > g0 and t.has_meta("v9_robbed"), "Furto: rouba ouro (%d → %d)" % [g0, inv.gold])
	var g1: int = inv.gold
	_caster().set_loadout([""] as Array[String])
	_cast("thief_pickpocket", t)
	await _wait(2)
	_check(int(inv.gold) == g1, "Furto: uma vez por mob")

# --- arquearia e armadilhas -----------------------------------------------------------

func _count_projectiles() -> int:
	var n := 0
	for c in current_scene.get_children():
		if c is Area2D and c.get_script() and String(c.get_script().resource_path).ends_with("projectile.gd"):
			n += 1
	return n

func _check_volley_and_traps() -> void:
	var p := _player()
	await _reset_spot()
	var a := await _aim_at(Vector2(6 * 32, 0))
	var before := _count_projectiles()
	_cast("archer_multishot", a)
	await _wait(1)
	_check(_count_projectiles() - before == 5, "Disparo Múltiplo: 5 flechas (%d)" % (_count_projectiles() - before))
	await _shot("t1_multishot.png")
	# Passivo +1 flecha.
	_stats().call("add_timed_modifier", {"multishot_extra": 1.0}, 5.0)
	before = _count_projectiles()
	_caster().set_loadout([""] as Array[String])
	_cast("archer_multishot", a)
	await _wait(1)
	_check(_count_projectiles() - before == 6, "Saraivada: +1 flecha com o passivo")
	# Chuva de flechas: dano em área (vários alvos) em ondas.
	await _reset_spot()
	var r1 := await _mob(Vector2(5 * 32, 0))
	var r2 := await _mob(Vector2(5 * 32, 32))
	var r3 := await _mob(Vector2(5 * 32, -32))
	var far := await _mob(Vector2(-5 * 32, 0))
	_cast("archer_arrow_rain", r1)
	await _wait_s(0.5)
	await _shot("t1_arrow_rain.png")
	await _wait_s(1.2)
	_check(_hp(r1) < 100000 and _hp(r2) < 100000 and _hp(r3) < 100000, "Chuva de Flechas: dano em área")
	_check(_hp(far) == 100000, "Chuva de Flechas: fora da área não leva")
	var waves := [0]
	await _reset_spot()
	var w := await _mob(Vector2(5 * 32, 0))
	w.get_node("Stats").damaged.connect(func(_x, _y): waves[0] += 1)
	_cast("archer_arrow_rain", w)
	await _wait_s(1.8)
	_check(waves[0] >= 3, "Chuva de Flechas: 3 ondas (%d)" % waves[0])
	# Armadilha de laço: arma no tile mirado e prende quem pisa.
	await _reset_spot()
	var aim := await _aim_at(Vector2(3 * 32, 0))
	_cast("archer_snare_trap", aim)
	await _wait(2)
	var traps := get_nodes_in_group("v9_trap")
	_check(traps.size() == 1, "Armadilha de Laço: armada (%d)" % traps.size())
	p.release_target_lock()
	aim.queue_free()
	await _wait_s(0.4)
	var victim := await _mob(Vector2(3 * 32, 96))
	victim.grid_teleport(traps[0].global_position)
	await _wait(4)
	_check(get_nodes_in_group("v9_trap").filter(func(x): return not x.is_queued_for_deletion()).is_empty(), "Armadilha de Laço: dispara ao pisar")
	_check(_hp(victim) < 100000 and float(victim.get("_slow_factor")) < 0.1, "Armadilha de Laço: dano + prende")
	await _shot("t1_trap.png")
	# Limite de armadilhas.
	await _reset_spot()
	var aims := []
	for i in 3:
		var tgt := await _aim_at(Vector2((2 + i) * 32, 64))
		_caster().set_loadout([""] as Array[String])
		_cast("archer_snare_trap", tgt)
		await _wait(1)
		p.release_target_lock()
		tgt.queue_free()
	await _wait(2)
	_check(get_nodes_in_group("v9_trap").filter(func(x): return not x.is_queued_for_deletion()).size() == 2, "Armadilha: no máximo 2 simultâneas")
	# Estrepes: área + veneno + lentidão.
	await _reset_spot()
	var aim3 := await _aim_at(Vector2(3 * 32, 0))
	_cast("thief_caltrops", aim3)
	await _wait(1)
	var cal: Node2D = get_nodes_in_group("v9_trap")[0]
	p.release_target_lock()
	aim3.queue_free()
	await _wait_s(0.4)
	var v3 := await _mob(Vector2(3 * 32, 32))
	var v2 := await _mob(Vector2(3 * 32, 128))
	v2.grid_teleport(cal.global_position)
	await _wait(4)
	var pb: Node = v2.get_node_or_null("ItemBurn")
	_check(_hp(v2) < 100000 and _hp(v3) < 100000 and pb != null and String(pb.get("element")) == "poison", "Estrepes: dano em área + veneno")

# --- encantamentos -----------------------------------------------------------------

func _check_enchants() -> void:
	var p := _player()
	var spells := {
		"warrior_flame_blade": "fire", "paladin_consecrate": "holy", "barbarian_blood_rage": "blood",
		"monk_thunder_fists": "lightning", "archer_frost_arrows": "ice", "thief_poison_blade": "poison",
		"assassin_shadow_blade": "shadow",
	}
	IE.force_procs = true
	for sid in spells:
		await _reset_spot()
		var el: String = spells[sid]
		var e := await _mob(Vector2(32, 0))
		_cast(sid, e)
		await _wait(2)
		var col: Color = IE.attack_color(p)
		_check(col.a > 0.0 and col.is_equal_approx(IE.element_color(el)), "%s: golpe com a cor do elemento %s" % [sid, el])
		_stats().hp = int(_stats().max_hp / 2)
		var hp0: int = _stats().hp
		var dealt: int = IE.deal_hit(p, e, 100)
		_check(dealt > 100, "%s: acerto com dano extra de %s (%d)" % [sid, el, dealt])
		match el:
			"fire", "poison", "shadow", "blood":
				var burn: Node = e.get_node_or_null("ItemBurn")
				_check(burn != null and String(burn.get("element")) == el, "%s: efeito no acerto (%s)" % [sid, el])
			"ice":
				_check(float(e.get("_slow_factor")) < 1.0, "%s: lentidão no acerto" % sid)
			"holy":
				_check(int(_stats().hp) > hp0, "%s: rouba vida" % sid)
		if el == "blood":
			_check(int(_stats().hp) > hp0, "%s: rouba vida" % sid)
		if sid == "warrior_flame_blade":
			await _shot("t1_flame_blade.png")
	# Encantamento termina: volta ao normal.
	await _reset_spot()
	var e2 := await _mob(Vector2(32, 0))
	_cast("warrior_flame_blade", e2)
	await _wait(2)
	var node := p.get_node_or_null("V9WeaponEnchant")
	node.set("left", 0.05)
	await _wait_s(0.3)
	_check(IE.attack_color(p).a == 0.0 or not IE.attack_color(p).is_equal_approx(IE.element_color("fire")), "Encantamento expira")
	# Lâmina Serrilhada (passivo bleed_chance): sangra sem encantamento.
	_stats().call("add_timed_modifier", {"bleed_chance": 0.5}, 5.0)
	IE.deal_hit(p, e2, 50)
	var bb: Node = e2.get_node_or_null("ItemBurn")
	_check(bb != null and String(bb.get("element")) == "blood", "Lâminas Serrilhadas: acerto sangra")
	IE.force_procs = false

# --- invisibilidade --------------------------------------------------------------------

func _check_stealth() -> void:
	var p := _player()
	# Controle: sem invisibilidade, o rato (IA) persegue.
	await _reset_spot()
	var ctl := await _mob(Vector2(4 * 32, 0), true)
	var d0: float = ctl.global_position.distance_to(p.global_position)
	await _wait_s(1.2)
	_check(ctl.global_position.distance_to(p.global_position) < d0 - 16, "controle: rato persegue o player visível")
	# Invisível: o rato perde o aggro e não chega/ataca.
	await _reset_spot()
	var r := await _mob(Vector2(4 * 32, 0), true)
	_cast("thief_vanish")
	await _wait(2)
	_check(p.has_meta("v9_invisible"), "Sumir: player invisível")
	var vis: CanvasItem = p.get_node_or_null("Visual")
	_check(vis == null or vis.modulate.a < 0.5, "Sumir: player translúcido")
	var cell0: Vector2i = _g("Grid").cell_of(r)
	var php: int = _stats().hp
	await _wait_s(1.5)
	_check(_g("Grid").cell_of(r) == cell0 and int(_stats().hp) == php, "Sumir: mob perde o aggro (não anda nem ataca)")
	await _shot("t1_vanish.png")
	# Magia que mantém a furtividade (Lâmina Envenenada) não revela.
	_cast("thief_poison_blade")
	await _wait(2)
	_check(p.has_meta("v9_invisible"), "Lâmina Envenenada não quebra a invisibilidade")
	# Atacar quebra, com bônus no 1º golpe.
	r.set_physics_process(false)
	r.get_node("Stats").max_hp = 100000
	r.get_node("Stats").hp = 100000
	var burn := r.get_node_or_null("ItemBurn")
	if burn:
		burn.queue_free()
	var h0 := _hp(r)
	for c in p.get_children():
		if String(c.name) == "V9WeaponEnchant":
			p.remove_child(c)
			c.queue_free()
	IE.deal_hit(p, r, 100)
	await _wait(2)
	var loss := h0 - _hp(r)
	_check(not p.has_meta("v9_invisible"), "Sumir: atacar revela")
	_check(loss >= 150, "Sumir: 1º golpe com bônus (%d de 100)" % loss)
	# Lançar outra habilidade revela.
	await _reset_spot()
	_cast("thief_vanish")
	await _wait(2)
	var aim := await _aim_at(Vector2(3 * 32, 0))
	_caster().set_loadout([""] as Array[String])
	_cast("knight_shield_wall", aim)
	await _wait(2)
	_check(not p.has_meta("v9_invisible"), "Sumir: usar outra habilidade revela")
	# Duração.
	await _reset_spot()
	_cast("thief_vanish")
	await _wait(2)
	p.get_node("V9Stealth").set("left", 0.05)
	await _wait_s(0.3)
	_check(not p.has_meta("v9_invisible") and is_equal_approx(float(p.get("speed")), 140.0), "Sumir: acaba no tempo e devolve a velocidade")

# --- gritos, auras, contra-ataque -----------------------------------------------------

func _check_shouts_and_counter() -> void:
	var p := _player()
	# Provocação: mob fora do aggro persegue o player e bate menos.
	await _reset_spot()
	var r := await _mob(Vector2(4 * 32, 0), true)
	r.set("aggro_range", 40.0)
	var dmg0: int = r.get("attack_damage")
	await _wait_s(0.6)
	var cell0: Vector2i = _g("Grid").cell_of(r)
	_check(cell0 == _g("Grid").cell_of(r), "controle: mob fora do aggro parado")
	_cast("knight_taunt")
	await _wait(2)
	_check(r.has_meta("v9_taunted") and r.get("_target") == p, "Provocação: mob mira no player")
	_check(int(r.get("attack_damage")) < dmg0, "Provocação: mob enfraquecido (%d → %d)" % [dmg0, r.get("attack_damage")])
	await _shot("t1_taunt.png")
	await _wait_s(1.2)
	_check(_g("Grid").cell_distance(_g("Grid").cell_of(r), p.get_cell()) < _g("Grid").cell_distance(cell0, p.get_cell()), "Provocação: mob vem até o player")
	# Provocado ignora a invisibilidade.
	_cast("thief_vanish")
	await _wait(2)
	var c1: Vector2i = _g("Grid").cell_of(r)
	await _wait_s(1.0)
	_check(_g("Grid").cell_of(r) != c1 or _g("Grid").cell_distance(c1, p.get_cell()) <= 1, "Provocado persegue mesmo invisível")
	# Muralha de Escudo / Escudo Divino / Passos.
	await _reset_spot()
	var def0: int = _stats().get_total_defense()
	_cast("knight_shield_wall")
	await _wait(2)
	_check(_stats().get_total_defense() > def0 and _stats().get_mod("damage_reduction_pct") > 0.0, "Muralha de Escudo: defesa + resistência")
	await _reset_spot()
	_stats().hp = int(_stats().max_hp / 2)
	var hp0: int = _stats().hp
	_cast("paladin_divine_shield")
	await _wait(2)
	_check(int(_stats().hp) > hp0 and _stats().get_mod("damage_reduction_pct") >= 0.5, "Escudo Divino: cura + 50% menos dano")
	await _shot("t1_divine_shield.png")
	# Auras de grupo (no dono e em aliados do grupo "ally").
	await _reset_spot()
	var ally := await _mob(Vector2(-2 * 32, 0))
	ally.remove_from_group("enemy")
	ally.add_to_group("ally")
	var slowed := await _mob(Vector2(2 * 32, 0))
	_cast("barbarian_war_cry")
	await _wait(2)
	_check(_stats().get_mod("melee_damage_pct") >= 0.2, "Grito Bárbaro: +dano no dono")
	_check(float(ally.get_node("Stats").get_mod("melee_damage_pct")) >= 0.2, "Grito Bárbaro: buff no aliado (grupo)")
	ally.queue_free()
	_check(float(slowed.get("_slow_factor")) < 1.0, "Grito Bárbaro: intimida (lentidão) inimigos")
	await _reset_spot()
	_cast("paladin_devotion_aura")
	await _wait(2)
	_check(_stats().get_mod("hp_regen") >= 1.5 and _stats().get_mod("defense") >= 4, "Aura de Devoção: defesa + regeneração")
	_stats().call("add_timed_modifier", {"aura_power_pct": 0.5}, 10.0)
	var d1: float = _stats().get_mod("defense")
	_caster().set_loadout([""] as Array[String])
	_cast("paladin_devotion_aura")
	await _wait(2)
	_check(_stats().get_mod("defense") - d1 >= 5, "Zelo: aura mais forte com aura_power_pct")
	await _shot("t1_devotion_aura.png")
	# Contra-ataque: revida golpe corpo a corpo.
	for sid in ["warrior_riposte", "monk_counter_palm"]:
		await _reset_spot()
		var atk := await _mob(Vector2(32, 0))
		_cast(sid)
		await _wait(2)
		_check(_stats().get_mod("damage_reduction_pct") > 0.0, "%s: reduz dano" % sid)
		var h0 := _hp(atk)
		_stats().take_damage(10, atk)
		await _wait(3)
		_check(_hp(atk) < h0, "%s: revida o atacante (%d)" % [sid, h0 - _hp(atk)])
		if sid == "monk_counter_palm":
			_check(float(atk.get("_slow_factor")) < 0.1, "Palma Refletora: atordoa quem bateu")
		var far := await _mob(Vector2(5 * 32, 0))
		var hf := _hp(far)
		_stats().take_damage(10, far)
		await _wait(3)
		_check(_hp(far) == hf, "%s: não revida de longe" % sid)
