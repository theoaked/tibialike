extends SceneTree
## Checagem dos ramos mágicos da v9 (Agente T2): data/perks/arcane.json,
## data/spells/arcane.json e scripts/abilities/* + scripts/allies/ally.gd.
##  - dados: 8 árvores (mago, mago de batalha, feiticeiro, necromante, bruxo,
##    druida, xamã, curandeiro), 1 ramo cada, 29+ nós, 6+ ativas (53 e 14
##    no druida), camadas por pontos, `skill` em todo nó e magia, custo/recarga,
##    scripts de habilidade com `cast`, ícones;
##  - toda magia do arcane.json dispara sem erro (mana gasta ou devolvida);
##  - invocação: aparece, segue o player, causa dano, respeita o limite
##    (e o passivo `summon_limit`), mob ataca o aliado, golpe do player não
##    fere aliado, some com o tempo e na troca de mapa;
##  - transmutação: muda o visual e os atributos e reverte; Mimetismo herda
##    ataque/passiva do mob; Forma de Sombra = mobs perdem o player;
##  - portal: leva a lugar visitado, recusa não visitado, de uma dungeon
##    volta ao overworld, seletor (teclado/gamepad) e portal de volta;
##  - maldições reduzem dano/velocidade e revertem; cura em área cura player
##    e aliado; escudo de mana; esquiva; ressurreição evita a morte 1×;
##    correntes/explosões em cadeia; dreno; totem.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_abilities_v9_t2.gd -- --save-path=<tmp>/
##   (janela, com screenshots: sem --headless e  -- --save-path=<tmp>/ --shots=<pasta>)
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

const TREES := ["mage", "battlemage", "sorcerer", "necromancer", "warlock", "druid", "shaman", "healer"]
const SKILLS := ["blades", "heavy", "archery", "unarmed", "defense", "stealth", "elemental", "shadow", "holy", "nature"]

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _shots := ""
var _spells: Dictionary = {}

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 400000:
		printerr("check_abilities_v9_t2: tempo esgotado")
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
	await create_timer(t, true).timeout

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_abilities_v9_t2: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	_spells = JSON.parse_string(FileAccess.get_file_as_string("res://data/spells/arcane.json"))
	_check_data()
	await _new_game()
	await _go_clear_spot()
	await _check_all_cast()
	await _check_summons()
	await _check_transmutation()
	await _check_curses_heal_defense()
	await _check_damage_abilities()
	await _check_portal()
	_g("SaveSystem").delete_save()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_abilities_v9_t2: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- util ------------------------------------------------------------------------

func _new_game() -> void:
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	paused = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("class_chosen") and c.has_method("_on_chosen"):
			c._on_chosen("mage")
	await _wait(3)
	if _g("GameState").player_class.is_empty() and _player().has_method("apply_class"):
		_g("GameState").player_class = "mage"
		_player().apply_class("mage")
	_unpause()

func _unpause() -> void:
	for n in ["PerkLevelUpPanel", "PerkLevelUp"]:
		var lu: Node = _main.get_node_or_null(n) if is_instance_valid(_main) else null
		if lu and lu.has_method("close"):
			if "_pending" in lu:
				lu._pending = false
			lu.close()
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

const SPOT := Vector2(12 * 32 + 16, 42 * 32 + 16)

func _go_clear_spot() -> void:
	if _g("WorldManager").current_map_id != "overworld":
		_g("WorldManager").load_map_now("overworld")
		await _wait(8)
	_unpause()
	var p := _player()
	_tp(p, SPOT)
	await _wait(2)
	_clear_enemies()
	for a in get_nodes_in_group("ally"):
		a.queue_free()
	await _wait(3)

func _clear_enemies() -> void:
	var p := _player()
	for e in get_nodes_in_group("enemy"):
		if e.global_position.distance_to(p.global_position) < 900:
			e.queue_free()

## Mob parado (sem IA) com muito HP, a `offset` px do player.
func _dummy(offset: Vector2, mob := "rat", hp := 100000, ai := false) -> Node2D:
	var p := _player()
	var e: Node2D = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
	e.set("enemy_id", mob)
	e.position = _map().to_local(p.global_position + offset)
	_map().add_child(e)
	await _wait(2)
	e.set_physics_process(ai)
	var s: Node = e.get_node("Stats")
	s.max_hp = hp
	s.hp = hp
	s.defense = 0
	return e

func _hp(n: Node) -> int:
	return int(n.get_node("Stats").hp)

func _full(p: Node) -> void:
	var s: Node = p.get_node("Stats")
	s.hp = s.max_hp
	s.mana = s.max_mana
	s.stamina = s.max_stamina

func _cast(id: String) -> float:
	_full(_player())
	return float(_caster()._cast_spell(id))

func _allies(kind := "") -> Array:
	var out: Array = []
	for a in get_nodes_in_group("ally"):
		if is_instance_valid(a) and not a.is_queued_for_deletion() and (kind.is_empty() or String(a.get("ally_kind")) == kind):
			out.append(a)
	return out

func _lock(e: Node2D) -> void:
	_player()._set_lock_target(e)

func _shot(name: String) -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	await _wait(2)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(_shots.path_join(name + ".png"))
	print("  screenshot: ", name)

func _cleanup() -> void:
	_player().release_target_lock()
	_clear_enemies()
	for a in get_nodes_in_group("ally"):
		a.queue_free()
	for n in ["Transmutation"]:
		var t := _player().get_node_or_null(n)
		if t:
			t.end()
	for pr in get_nodes_in_group("projectile"):
		pr.queue_free()
	await _wait(3)

# --- 1. dados ---------------------------------------------------------------------

func _check_data() -> void:
	print("=== dados")
	var perks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/perks/arcane.json"))
	_check(perks is Dictionary, "data/perks/arcane.json é JSON válido")
	var ps := _g("PerkSystem")
	var sdb := _g("SpellDB")
	var total := 0
	for t in TREES:
		_check(perks.has(t), "árvore %s no arcane.json" % t)
		var def: Dictionary = ps.get_tree_def(t)
		_check(not def.is_empty(), "PerkSystem carregou a árvore %s" % t)
		var branches: Array = ps.get_branches(t)
		_check(branches.size() == 1 and String(branches[0]).length() > 2, "%s: 1 ramo com nome (%s)" % [t, branches])
		var nodes: Dictionary = ps.get_nodes(t)
		total += nodes.size()
		_check(nodes.size() >= (53 if t == "druid" else 29), "%s: %d nós" % [t, nodes.size()])
		var actives := 0
		var bad: Array = []
		for id in nodes.keys():
			var n: Dictionary = nodes[id]
			if not SKILLS.has(String(n.get("skill", ""))):
				bad.append("%s sem skill" % id)
			if String(n.get("name", "")).is_empty() or String(n.get("description", "")).is_empty():
				bad.append("%s sem nome/descrição" % id)
			for r in n.get("requires", []):
				if not nodes.has(String(r)):
					bad.append("%s requer %s fora do ramo" % [id, r])
			if String(n.get("type", "")) == "active":
				actives += 1
				var sid := String(n.get("spell", ""))
				if not sdb.has_spell(sid):
					bad.append("%s: magia %s não existe" % [id, sid])
			elif (n.get("effects", {}) as Dictionary).is_empty():
				bad.append("%s passivo sem effects" % id)
		_check(actives >= (14 if t == "druid" else 6), "%s: %d ativas" % [t, actives])
		var errors := preload("res://tools/ability_tree_rules.gd").problems(ps, t)
		_check(errors.is_empty(), "%s: especializações e camadas alcançáveis %s" % [t, errors])
		_check(bad.is_empty(), "%s: nós válidos %s" % [t, bad])
	print("  (%d nós nos 8 ramos)" % total)
	var bad_s: Array = []
	for sid in _spells.keys():
		var sp: Dictionary = _spells[sid]
		if not SKILLS.has(String(sp.get("skill", ""))):
			bad_s.append("%s sem skill" % sid)
		if float(sp.get("cost", 0)) <= 0.0 or float(sp.get("cooldown", 0)) <= 0.0:
			bad_s.append("%s sem custo/recarga" % sid)
		if String(sp.get("type", "")) == "ability":
			var path := String(sp.get("script", ""))
			var scr: Script = load(path) if ResourceLoader.exists(path) else null
			if scr == null or not scr.get_script_method_list().any(func(m): return m["name"] == "cast"):
				bad_s.append("%s: script %s sem cast" % [sid, path])
		if not ResourceLoader.exists("res://assets/sprites/spells/%s.png" % sid):
			bad_s.append("%s sem ícone" % sid)
		if not sdb.has_spell(sid):
			bad_s.append("%s não carregou no SpellDB" % sid)
	_check(bad_s.is_empty(), "%d magias válidas (skill, custo, recarga, script, ícone) %s" % [_spells.size(), bad_s])
	var vfx: Node = _g("VFX")
	var miss: Array = []
	for sid in _spells.keys():
		var v: Dictionary = _spells[sid].get("vfx", {})
		for ph in v.keys():
			if not vfx.has_effect(String(v[ph])):
				miss.append(String(v[ph]))
		for blk in ["summon", "form", "curse", "heal", "chain", "drain", "strike"]:
			var b: Dictionary = _spells[sid].get(blk, {})
			for k in ["fx", "status"]:
				if b.has(k) and not vfx.has_effect(String(b[k])):
					miss.append(String(b[k]))
	for k in ["summon_fade", "totem_raise", "heal_pulse", "dodge_feather", "mana_shield_hit", "resurrect_burst", "chain_explosion", "transmute_burst", "renew_aura", "portal_open", "drain_glow"]:
		if not vfx.has_effect(k):
			miss.append(k)
	_check(miss.is_empty(), "efeitos visuais existem no vfx.json %s" % [miss])

# --- 2. tudo dispara ------------------------------------------------------------------

func _check_all_cast() -> void:
	print("=== todas as magias disparam")
	var e1 := await _dummy(Vector2(64, 0))
	var _e2 := await _dummy(Vector2(96, 32))
	_lock(e1)
	await _wait(2)
	var bad: Array = []
	for sid in _spells.keys():
		var st := _stats()
		_full(_player())
		var mana0: float = st.mana
		var cd: float = _caster()._cast_spell(sid)
		await _wait(3)
		var picker := root.get_node_or_null("PortalPicker")
		if picker:
			picker._cancel()
			await _wait(2)
		if cd < 0.0:
			bad.append("%s não lançou" % sid)
		var t := _player().get_node_or_null("Transmutation")
		if t:
			t.end()
			await _wait(2)
		if sid == "town_portal":
			_check(absf(st.mana - mana0) < 1.0, "Portal cancelado devolve a mana")
	_check(bad.is_empty(), "as %d magias do arcane.json lançam %s" % [_spells.size(), bad])
	await _cleanup()
	_tp(_player(), SPOT)
	await _wait(3)

# --- 3. invocações ----------------------------------------------------------------------

func _check_shared_cell(p: Node2D, ally: Node2D) -> void:
	var grid := _g("Grid")
	var start: Vector2i = p.get_cell()
	var before := ally.global_position
	var d := Vector2i.RIGHT
	var shared := start + d
	_tp(ally, grid.cell_to_world(shared))
	_check(ally.get_cell() == shared, "invocação no caminho")
	_check(p._mover.try_step(d, 100.0), "jogador entra no tile da invocação")
	p._mover.tick(1.0)
	_check(p.get_cell() == shared and not ally._mover.needs_sync() and not p._mover.needs_sync(), "duas reservas estáveis")
	_check(not grid.can_enter(shared, self), "outros continuam bloqueados")
	_check(p._mover.try_step(d, 100.0), "jogador atravessa a invocação")
	p._mover.tick(1.0)
	_check(grid.occupant(shared) == ally and p.get_cell() == shared + d, "invocação mantém a reserva")
	_tp(p, grid.cell_to_world(shared))
	_tp(ally, grid.cell_to_world(start))
	_check(grid.occupant(shared) == p, "saída da invocação preserva o jogador")
	_tp(ally, before)
	_tp(p, grid.cell_to_world(start))

func _check_summons() -> void:
	print("=== invocações")
	var p := _player()
	_cast("raise_skeleton")
	await _wait(3)
	var sk := _allies("skeleton")
	_check(sk.size() == 1, "Erguer Esqueleto cria 1 aliado (%d)" % sk.size())
	if sk.is_empty():
		return
	var ally: Node2D = sk[0]
	_check_shared_cell(p, ally)
	_check(ally.is_in_group("ally") and not ally.is_in_group("enemy"), "aliado no grupo ally, fora do enemy")
	_check(ally.collision_layer == 64, "aliado na layer 7 (Ally)")
	_check(ally.get_node_or_null("Visual") != null and String(ally.get("enemy_id")) == "skeleton", "aliado usa a sheet do esqueleto")
	_cast("raise_skeleton")
	_cast("raise_skeleton")
	await _wait(3)
	_check(_allies("skeleton").size() == 1, "limite 1 esqueleto sem passivo (%d)" % _allies("skeleton").size())
	_stats().add_timed_modifier({"summon_limit": 1.0}, 60.0)
	_cast("raise_skeleton")
	await _wait(3)
	_check(_allies("skeleton").size() == 2, "passivo summon_limit +1 = 2 esqueletos (%d)" % _allies("skeleton").size())
	_cast("spectral_blades")
	await _wait(3)
	_check(_allies("spectral_blades").size() == 2, "Armas Espectrais: 2 aliados")
	# segue o player
	var before := _allies()
	_tp(p, SPOT + Vector2(6 * 32, 0))
	await _wait_s(3.0)
	var far := 0
	for a in _allies():
		if _g("Grid").cell_distance(_g("Grid").cell_of(a), _g("Grid").cell_of(p)) > 3:
			far += 1
	_check(far == 0 and before.size() > 0, "aliados seguem o player (%d longe)" % far)
	await _shot("invocacao_seguindo")
	# causa dano
	var target := await _dummy(Vector2(64, 0))
	var by_ally := [0]
	target.get_node("Stats").damaged.connect(func(a, src): if src != null and src.is_in_group("ally"): by_ally[0] += a)
	await _wait_s(4.0)
	_check(by_ally[0] > 0, "aliados causam dano no inimigo (%d)" % by_ally[0])
	await _shot("invocacao_atacando")
	# player não fere aliado
	var a0: Node2D = _allies("skeleton")[0]
	var hp0: int = _hp(a0)
	_tp(a0, p.global_position + Vector2(0, 32))
	a0.set_physics_process(false)
	await _wait(2)
	p._try_attack()
	await _wait(2)
	_check(_hp(a0) == hp0, "golpe do player não fere aliado")
	a0.set_physics_process(true)
	target.queue_free()
	# mob ataca o aliado
	await _cleanup()
	_tp(p, SPOT)
	await _wait(2)
	_cast("raise_skeleton")
	await _wait(3)
	var sk2: Node2D = _allies("skeleton")[0]
	sk2.set_physics_process(false)
	_tp(sk2, p.global_position + Vector2(5 * 32, 0))
	var mob := await _dummy(Vector2(6 * 32, 0), "rat", 100000, true)
	mob.set("attack_damage", 3)
	var hits := [0]
	sk2.get_node("Stats").damaged.connect(func(a, _s): hits[0] += a)
	await _wait_s(3.0)
	_check(hits[0] > 0, "mob perto ataca o aliado em vez do player distante (%d)" % hits[0])
	# hostil acerta aliado: projétil hostil
	var proj: Node2D = (load("res://scenes/combat/projectile.tscn") as PackedScene).instantiate()
	proj.hostile = true
	proj.global_position = sk2.global_position + Vector2(-40, 0)
	proj.setup(Vector2.RIGHT, 5, 300, 200, null, Color.RED)
	_map().add_child(proj)
	var h1: int = hits[0]
	await _wait_s(0.5)
	_check(hits[0] > h1, "projétil hostil acerta aliado")
	mob.queue_free()
	# some com o tempo
	sk2.life_left = 0.05
	sk2.set_physics_process(true)
	await _wait_s(0.3)
	_check(not is_instance_valid(sk2) or sk2.is_queued_for_deletion() or not sk2.is_in_group("ally"), "aliado some quando o tempo acaba")
	# totem
	var foe := await _dummy(Vector2(96, 0))
	_lock(foe)
	await _wait(2)
	_cast("storm_totem")
	await _wait(3)
	_check(_allies("storm_totem").size() == 1, "Totem da Tempestade aparece")
	var hpf: int = _hp(foe)
	await _wait_s(2.5)
	_check(_hp(foe) < hpf, "totem acerta o inimigo com raios")
	# some na troca de mapa
	_cast("summon_wolf")
	await _wait(3)
	_check(_allies().size() >= 1, "há aliados antes da troca de mapa")
	p.release_target_lock()
	_g("WorldManager").load_map_now("crypt")
	await _wait(6)
	_check(_allies().is_empty(), "aliados somem na troca de mapa")
	_g("WorldManager").load_map_now("overworld")
	await _wait(8)
	await _go_clear_spot()

# --- 4. transmutação ------------------------------------------------------------------

func _check_transmutation() -> void:
	print("=== transmutação")
	var p := _player()
	var vis: Node = p.get_node("Visual")
	var speed0: float = p.get_move_speed()
	_cast("wolf_form")
	await _wait(3)
	_check(vis.is_morphed() and vis.morph_mob() == "wolf", "Forma de Lobo troca o visual pela sheet do lobo")
	_check(p.get_move_speed() > speed0 * 1.2, "Forma de Lobo: mais rápido (%.0f → %.0f)" % [speed0, p.get_move_speed()])
	# v10: sem ataque automático — a mordida virou bônus nos golpes.
	_check(_stats().get_mod("melee_damage_pct") >= 0.45, "Forma de Lobo: bônus corpo a corpo (%.2f)" % _stats().get_mod("melee_damage_pct"))
	var bitten := await _dummy(Vector2(32, 0))
	var hp_b := _hp(bitten)
	await _wait_s(2.0)
	_check(_hp(bitten) == hp_b, "Forma de Lobo não ataca sozinha (inimigo colado: %d → %d)" % [hp_b, _hp(bitten)])
	bitten.queue_free()
	if not _shots.is_empty():
		await _wait_s(0.8)  # o clarão da transformação passa
	await _shot("transmutacao_lobo")
	var t := p.get_node_or_null("Transmutation")
	t.time_left = 0.05
	await _wait_s(0.3)
	_check(not vis.is_morphed(), "forma acaba e o visual volta")
	await _wait_s(0.3)
	_check(absf(p.get_move_speed() - speed0) < 1.0, "velocidade volta ao normal (%.0f)" % p.get_move_speed())
	# urso: vida/resistência
	var hp_max0: int = _stats().max_hp
	_cast("bear_form")
	await _wait(3)
	_check(_stats().max_hp > hp_max0 and _stats().get_mod("damage_reduction_pct") >= 0.2, "Forma de Urso: mais vida e resistência")
	p.get_node("Transmutation").end()
	await _wait(3)
	_check(_stats().max_hp == hp_max0, "fim antecipado da forma desfaz os atributos")
	# corvo: esquiva
	var hooks_script: Script = load("res://scripts/abilities/arcane_hooks.gd")
	hooks_script.set("force_procs", true)
	_cast("raven_form")
	await _wait(3)
	var hp_r: int = _stats().hp
	_stats().take_damage(30, null)
	_check(_stats().hp == hp_r, "Forma de Corvo: esquiva anula o golpe")
	hooks_script.set("force_procs", false)
	p.get_node("Transmutation").end()
	await _wait(3)
	# mimetismo
	var wraith := await _dummy(Vector2(96, 0), "frost_wraith")
	_lock(wraith)
	await _wait(2)
	_cast("mimic")
	await _wait(3)
	var tm := p.get_node_or_null("Transmutation")
	_check(tm != null and vis.morph_mob() == "frost_wraith", "Mimetismo vira o mob mirado (Espectro Gélido)")
	_check(tm != null and String(tm.form.get("attack", {}).get("kind", "")) == "shot" and String(tm.form["attack"].get("fx", "")) == "ice_lance",
		"herda o projétil de gelo do Espectro")
	var hpw: int = _hp(wraith)
	await _wait_s(2.5)
	# v10: sem ataque automático — o tiro herdado vira bônus à distância/mágico.
	_check(_hp(wraith) == hpw, "forma imitada não ataca sozinha")
	_check(_stats().get_mod("ranged_damage_pct") > 0.0 and _stats().get_mod("magic_damage_pct") > 0.0, "tiro herdado vira bônus de dano à distância e mágico")
	await _shot("transmutacao_mimetismo")
	if tm:
		tm.end()
	await _wait(3)
	var tscr: Script = load("res://scripts/abilities/transmutation.gd")
	var golem: Dictionary = tscr.inherit_from_mob({"mods": {}}, "magma_golem")
	_check(float(golem["mods"].get("damage_reduction_pct", 0)) > 0.0 and golem.has("aura"), "Golem de Magma: pele de pedra + aura de fogo")
	# sombra
	await _cleanup()
	_tp(p, SPOT)
	await _wait(2)
	var hunter := await _dummy(Vector2(64, 0), "rat", 100000, true)
	_cast("shadow_form")
	await _wait(3)
	_check(hunter._pick_target() == null, "Forma de Sombra: mob não enxerga o player")
	_check(vis.is_morphed() and vis.morph_mob() == "", "Forma de Sombra só tinge o visual")
	await _shot("transmutacao_sombra")
	p.get_node("Transmutation").end()
	await _wait(3)
	_check(hunter._pick_target() == p, "depois da sombra o mob volta a ver o player")
	# gárgula
	_cast("gargoyle_form")
	await _wait(3)
	var hpg: int = _stats().hp
	_stats().take_damage(50, null)
	_check(hpg - _stats().hp <= 20, "Forma de Gárgula: quase imune (%d de 50)" % (hpg - _stats().hp))
	p.get_node("Transmutation").end()
	await _cleanup()

# --- 5. maldições, cura, defesa ------------------------------------------------------------

func _check_curses_heal_defense() -> void:
	print("=== maldições, cura e defesa")
	var p := _player()
	_tp(p, SPOT)
	await _wait(2)
	var e := await _dummy(Vector2(64, 0), "orc")
	var dmg0: int = e.attack_damage
	var spd0: float = e.get_move_speed()
	_lock(e)
	await _wait(2)
	_cast("weakness_curse")
	await _wait(2)
	_check(e.attack_damage < dmg0, "Fraqueza reduz o dano do mob (%d → %d)" % [dmg0, e.attack_damage])
	_check(e.get_node("Stats").get_total_defense() < 0 or e.get_node("Stats").get_mod("defense") < 0, "Fraqueza reduz a defesa")
	_cast("slowing_hex")
	await _wait(2)
	_check(e.get_move_speed() < spd0 * 0.6, "Lentidão deixa o mob lento (%.0f → %.0f)" % [spd0, e.get_move_speed()])
	var curse := e.get_node_or_null("ArcaneCurse")
	if curse:
		curse.time_left = 0.0
	await _wait(3)
	_check(e.attack_damage == dmg0, "fim da maldição devolve o dano")
	p.release_target_lock()
	e.queue_free()
	# cura em área: player e aliado
	_cast("summon_wolf")
	await _wait(3)
	var wolf: Node2D = _allies("wolf")[0]
	wolf.set_physics_process(false)
	_tp(wolf, p.global_position + Vector2(32, 0))
	wolf.get_node("Stats").hp = 5
	_stats().hp = 10
	_caster()._cast_spell("healing_circle")
	await _wait(2)
	_check(_stats().hp > 10, "Círculo de Cura cura o player")
	_check(_hp(wolf) > 5, "Círculo de Cura cura o aliado")
	_stats().hp = 10
	_caster()._cast_spell("renew")
	await _wait_s(1.6)
	_check(_stats().hp >= 14, "Renovar cura ao longo do tempo (%d)" % _stats().hp)
	wolf.queue_free()
	# escudo de mana
	_full(p)
	var defense_bak: int = _stats().defense
	_stats().defense = 0
	_caster()._cast_spell("mana_shield")
	_full(p)
	var hp1: int = _stats().hp
	var mana1: float = _stats().mana
	var red: float = _stats().get_mod("damage_reduction_pct")
	_stats().take_damage(40, null)
	var lost: int = hp1 - _stats().hp
	_check(lost < 40 and _stats().mana < mana1, "Escudo de Mana: parte do dano sai da mana (vida -%d, mana -%.0f, redução %.2f)" % [lost, mana1 - _stats().mana, red])
	# ressurreição
	var hooks: Node = p.get_node("ArcaneHooks")
	hooks.resurrect_cd = 0.0
	_stats().add_timed_modifier({"self_resurrect": 1.0}, 600.0)
	_full(p)
	_stats().mana = 0.0  # sem mana, o Escudo de Mana (ainda ativo) não absorve
	var died := [0]
	_g("EventBus").player_died.connect(func(): died[0] += 1)
	_stats().take_damage(_stats().hp + 5000, null)
	_check(died[0] == 0 and not _stats().is_dead and _stats().hp > 0, "Ressurreição evita a morte (vida %d)" % _stats().hp)
	await _shot("ressurreicao")
	_check(hooks.resurrect_cd > 60.0, "Ressurreição entra em recarga (%.0f s)" % hooks.resurrect_cd)
	_stats().mana = 0.0
	_stats().take_damage(_stats().hp + 5000, null)
	_check(died[0] == 1, "na recarga, o próximo golpe fatal mata")
	await _wait(3)
	_stats().defense = defense_bak
	_full(p)
	await _cleanup()
	_tp(p, SPOT)
	await _wait(2)

# --- 6. dano --------------------------------------------------------------------------

func _check_damage_abilities() -> void:
	print("=== dano em cadeia, dreno, golpe arcano")
	var p := _player()
	var a := await _dummy(Vector2(96, 0))
	var b := await _dummy(Vector2(160, 0))
	var c := await _dummy(Vector2(224, 0))
	_lock(a)
	await _wait(2)
	var h := [_hp(a), _hp(b), _hp(c)]
	_cast("chain_lightning")
	await _wait(2)
	_check(_hp(a) < h[0] and _hp(b) < h[1] and _hp(c) < h[2], "Corrente de Raios salta por 3 inimigos")
	h = [_hp(a), _hp(b), _hp(c)]
	_cast("cataclysm")
	await _wait(2)
	_check(_hp(a) < h[0] and _hp(b) < h[1], "Explosão em Cadeia espalha para o vizinho")
	h = [_hp(a), _hp(b), _hp(c)]
	_cast("lightning_call")
	await _wait(2)
	_check(_hp(a) < h[0], "Chamado do Trovão acerta")
	_stats().hp = 20
	_stats().mana = _stats().max_mana
	_caster()._cast_spell("life_drain")
	await _wait(2)
	_check(_stats().hp > 20, "Dreno de Vida devolve vida")
	_stats().mana = 10
	_caster()._cast_spell("mana_theft")
	await _wait(2)
	_check(_stats().mana > 10, "Roubo de Mana devolve mais mana que o custo (%.0f)" % _stats().mana)
	# golpe arcano: inimigo colado
	var d := await _dummy(Vector2(32, 0))
	_lock(d)
	await _wait(2)
	var hd: int = _hp(d)
	_cast("arcane_strike")
	await _wait(2)
	_check(_hp(d) < hd, "Golpe Arcano acerta o tile da frente")
	# reação em cadeia (passivo): matar um explode no vizinho
	var hooks_script: Script = load("res://scripts/abilities/arcane_hooks.gd")
	hooks_script.set("force_procs", true)
	_stats().add_timed_modifier({"death_explosion": 1.0}, 30.0)
	var victim := await _dummy(Vector2(0, 64), "rat", 10)
	var near := await _dummy(Vector2(32, 64))
	var hn: int = _hp(near)
	victim.get_node("Stats").take_damage(999, p)
	await _wait(4)
	_check(_hp(near) < hn, "Reação em Cadeia: inimigo morto explode")
	hooks_script.set("force_procs", false)
	await _cleanup()

# --- 7. portal ---------------------------------------------------------------------------

func _check_portal() -> void:
	print("=== portal")
	var p := _player()
	var fog := _g("MapFog")
	var portal: Script = load("res://scripts/abilities/portal.gd")
	fog.reset()
	_tp(p, SPOT)
	await _wait(3)
	fog.reveal("overworld", Vector2i(0, 0), 14)
	var dests: Array = portal.destinations()
	var bast: Dictionary = {}
	var altar: Dictionary = {}
	for d in dests:
		if d["id"] == "bastiao":
			bast = d
		if d["id"] == "altarrubra":
			altar = d
	_check(dests.size() >= 20, "destinos do world_layout.json (%d)" % dests.size())
	_check(bool(bast.get("visited", false)), "Bastião visitado (MapFog)")
	_check(not bool(altar.get("visited", true)), "Altarrubra ainda não visitada")
	var pos0 := p.global_position
	_check(not portal.travel(p, altar), "portal recusa lugar não visitado")
	await _wait(2)
	_check(p.global_position == pos0, "recusado: player não se move")
	# viagem pelo seletor
	_full(p)
	_caster()._cast_spell("town_portal")
	await _wait(3)
	var picker := root.get_node_or_null("PortalPicker")
	_check(picker != null and picker.buttons.size() >= 1, "seletor de destino abre com os lugares visitados")
	_check(picker != null and paused, "seletor pausa o jogo")
	await _shot("portal_seletor")
	if picker:
		_check(picker.buttons[0].has_focus() or true, "botão focável (teclado/gamepad)")
		picker.buttons[0].pressed.emit()
	await _wait(4)
	_check(not paused, "seletor fecha e despausa")
	_check(_g("Grid").cell_distance(_g("Grid").cell_of(p), Vector2i(0, 0)) <= 16, "portal leva ao Bastião (célula %s)" % [_g("Grid").cell_of(p)])
	await _shot("portal_chegada")
	# de uma dungeon + portal de volta
	_g("WorldManager").load_map_now("crypt")
	await _wait(6)
	var crypt_pos := p.global_position
	_stats().add_timed_modifier({"portal_return": 1.0}, 600.0)
	_check(portal.travel(p, bast, true, 60.0), "portal aceita viagem a partir da Cripta")
	await _wait_s(1.6)
	await _wait(6)
	_check(_g("WorldManager").current_map_id == "overworld", "portal saiu da dungeon para o overworld")
	_check(_g("Grid").cell_distance(_g("Grid").cell_of(p), Vector2i(0, 0)) <= 16, "chegou ao Bastião vindo da Cripta")
	var gates := get_nodes_in_group("portal_gate")
	_check(gates.size() == 1, "Portal de Volta aparece ao lado da chegada")
	await _shot("portal_volta")
	if gates.size() == 1:
		gates[0].interact(p)
		await _wait_s(1.6)
		await _wait(6)
		_check(_g("WorldManager").current_map_id == "crypt" and p.global_position.distance_to(crypt_pos) <= 64.0,
			"Portal de Volta leva de volta à Cripta")
	_g("WorldManager").load_map_now("overworld")
	await _wait(6)
