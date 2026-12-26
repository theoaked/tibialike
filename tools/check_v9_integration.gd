extends SceneTree
## Checagem de integração da v9 (QA): o personagem sem classe de ponta a
## ponta, como um jogador faria — com mobs de verdade (IA ligada).
##  - textos: rótulos pt-BR de todos os modificadores dos passivos
##    (PerkSystem.describe_effects sem chave crua), sem "classe" como trava
##    nos textos de itens/magias/talentos;
##  - 5 personagens bem diferentes (bárbaro, necromante, druida, assassino,
##    curandeiro): criação por pontos (arquétipo certo), F11 do modo de teste
##    (sobe nível), pontos de skill gastos pela aba Skills, nós comprados em
##    2+ ramos, barra montada, e combate no overworld e numa dungeon contra
##    mobs com IA: toda habilidade da barra lança; as de dano ferem; aliados
##    aparecem, seguem o player, atacam os mobs e nunca ferem o player;
##    aliados somem na troca de mapa;
##  - Mimetismo vira o mob mirado e reverte; invisibilidade tira o aggro;
##    provocação puxa o mob; ressurreição evita a morte; portal leva a tile
##    andável e com saída (todas as cidades/vilarejos/porto) e funciona de
##    dentro da dungeon;
##  - mira travada num alvo que é liberado sem morrer (crosshair) não gera erro;
##  - save v3 (knight com perks em 2 árvores, nível 30) → carrega, pontos
##    devolvidos, joga normalmente (compra, lança, F11);
##  - nenhum erro de script/engine durante tudo (Logger próprio).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_v9_integration.gd -- --save-path=<tmp>/
##   (janela, com prints: sem --headless e  -- --save-path=<tmp>/ --shots=<pasta>)
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

## Captura erros/avisos do engine e dos scripts (Godot 4.5+).
class ErrLog extends Logger:
	var errors: Array[String] = []
	var mutex := Mutex.new()
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		mutex.lock()
		errors.append("%s:%d %s: %s %s" % [file.get_file(), line, function, code, rationale])
		mutex.unlock()
	func _log_message(_message: String, _error: bool) -> void:
		pass

const BUILDS := [
	{"id": "barbarian", "name": "bárbaro", "main": "heavy", "branches": ["barbarian", "warrior"]},
	{"id": "necromancer", "name": "necromante", "main": "shadow", "branches": ["necromancer", "warlock"]},
	{"id": "druid", "name": "druida", "main": "nature", "branches": ["druid", "shaman"]},
	{"id": "assassin", "name": "assassino", "main": "blades", "alt": "stealth", "branches": ["assassin", "thief"]},
	{"id": "healer", "name": "curandeiro", "main": "holy", "branches": ["healer", "paladin"]},
]
const TARGET_LEVEL := 21
const SPOT := Vector2(12 * 32 + 16, 42 * 32 + 16)
const DUNGEON := "dg_raizes"

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _shots := ""
var _log: ErrLog
var _hurt_by_ally := 0

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 600000:
		printerr("check_v9_integration: tempo esgotado")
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
		printerr("check_v9_integration: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	_log = ErrLog.new()
	OS.add_logger(_log)
	_check_texts()
	for b: Dictionary in BUILDS:
		await _play_build(b)
	await _check_special()
	await _check_crosshair_freed()
	await _check_migration()
	_debug_mode().godmode = false
	_g("SaveSystem").delete_save()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	_log.mutex.lock()
	var errs := _log.errors.duplicate()
	_log.mutex.unlock()
	for e in errs:
		printerr("  erro capturado: ", e)
	_check(errs.is_empty(), "nenhum erro de script/engine durante os fluxos (%d)" % errs.size())
	_check(_hurt_by_ally == 0, "aliados nunca feriram o player (%d golpes)" % _hurt_by_ally)
	OS.remove_logger(_log)
	print("check_v9_integration: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- util ------------------------------------------------------------------------

func _debug_mode() -> GDScript:
	return load("res://scripts/globals/debug_mode.gd")

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _stats() -> Node:
	return _player().get_node("Stats")

func _caster() -> Node:
	return _player().get_node("SpellCaster")

func _map() -> Node2D:
	return _g("WorldManager").get_current_map()

func _tp(pos: Vector2) -> void:
	var p := _player()
	var gm = p.get("_mover")
	if gm:
		gm.teleport(pos)
	else:
		p.global_position = pos
	var cam := p.get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.reset_smoothing()

func _full() -> void:
	var s := _stats()
	s.hp = s.max_hp
	s.mana = s.max_mana
	s.stamina = s.max_stamina

func _unpause() -> void:
	# Comprar ativo com a barra cheia abre a árvore pedindo o slot: fecha.
	var pt: Node = _main.get_node_or_null("PerkTreePanel") if is_instance_valid(_main) else null
	if pt and pt.has_method("close"):
		pt.close()
	var menu := get_first_node_in_group("character_menu")
	if menu and menu.get("visible") and menu.has_method("close"):
		menu.close()
	for n in ["PerkLevelUpPanel", "PerkLevelUp"]:
		var lu: Node = _main.get_node_or_null(n) if is_instance_valid(_main) else null
		if lu and lu.has_method("close"):
			if "_pending" in lu:
				lu._pending = false
			lu.close()
	paused = false

func _shot(name: String) -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	await _wait(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_shots.path_join(name + ".png"))
	print("  screenshot: ", name)

func _open_main() -> Node:
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	_debug_mode().godmode = false
	paused = false
	if is_instance_valid(_main):
		_main.queue_free()
		await _wait(3)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("character_created"):
			return c
	return null

func _press_key(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(2)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await _wait(2)

func _clear_area() -> void:
	var p := _player()
	_player().call("release_target_lock")
	for e in get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.global_position.distance_to(p.global_position) < 1200:
			e.queue_free()
	for a in get_nodes_in_group("ally"):
		a.queue_free()
	var t := p.get_node_or_null("Transmutation")
	if t:
		t.end()
	await _wait(4)

func _go_overworld_spot() -> void:
	if _g("WorldManager").current_map_id != "overworld":
		_g("WorldManager").load_map_now("overworld")
		await _wait(8)
	_unpause()
	_tp(SPOT)
	await _wait(3)
	await _clear_area()

## Mob com IA de verdade no nível `lv`, a `offset` px do player.
func _mob(mob_id: String, offset: Vector2, lv: int) -> Node2D:
	var e: Node2D = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
	e.set("enemy_id", mob_id)
	if "level" in e:
		e.set("level", lv)
	var cell: Vector2i = _g("Grid").nearest_free(_g("Grid").world_to_cell(_player().global_position + offset), e, 6)
	e.position = _map().to_local(_g("Grid").cell_to_world(cell))
	_map().add_child(e)
	await _wait(2)
	return e

func _alive(e: Variant) -> bool:
	return is_instance_valid(e) and (e as Node).is_inside_tree() and not bool((e as Node).get_node("Stats").is_dead)

func _allies() -> Array:
	var out: Array = []
	for a in get_nodes_in_group("ally"):
		if is_instance_valid(a) and not a.is_queued_for_deletion():
			out.append(a)
	return out

func _on_player_damaged(_amount: int, source: Node) -> void:
	if source != null and is_instance_valid(source) and source.is_in_group("ally"):
		_hurt_by_ally += 1

# --- 1. textos -------------------------------------------------------------------

func _check_texts() -> void:
	print("=== textos")
	var perks := _g("PerkSystem")
	var raw: Array[String] = []
	var n := 0
	for tree in perks.all_tree_ids():
		for pid in perks.get_nodes(tree):
			var eff: Dictionary = perks.get_perk(pid).get("effects", {})
			if eff.is_empty():
				continue
			n += 1
			var txt: String = perks.describe_effects(eff)
			for k in eff:
				# v14: as chaves do Soco (punch_*) ganham rótulo do agente G em paralelo.
				if String(k).begins_with("punch_") and not perks.EFFECT_LABELS.has(k):
					continue
				if txt.contains(String(k)) or not (perks.EFFECT_LABELS.has(k) or perks.FLAG_LABELS.has(k)):
					raw.append("%s:%s" % [pid, k])
	_check(n > 50 and raw.is_empty(), "describe_effects com rótulo pt-BR para todo modificador (%d passivos; crus: %s)" % [n, raw])
	_check(perks.describe_effects({"stealth_duration": 2, "summon_power": 0.1}) == "+2 s de invisibilidade, +10% força das invocações",
		"exemplo de rótulo: %s" % perks.describe_effects({"stealth_duration": 2, "summon_power": 0.1}))
	# "classe" como trava (o personagem não tem classe).
	var bad: Array[String] = []
	var rx := RegEx.create_from_string("(?i)\\bclasses?\\b")
	for path in ["res://data/items.json", "res://data/spells.json", "res://data/spells/physical.json", "res://data/spells/arcane.json",
			"res://data/perks/physical.json", "res://data/perks/arcane.json"]:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		_collect_class_texts(d, rx, path.get_file(), bad)
	_check(bad.is_empty(), "nenhum texto de item/magia/talento fala em classe (%s)" % [bad])

func _collect_class_texts(v: Variant, rx: RegEx, where: String, out: Array[String]) -> void:
	if v is Dictionary:
		for k in v:
			if String(k).begins_with("_"):
				continue
			if (k == "name" or k == "description") and v[k] is String and rx.search(v[k]) != null:
				out.append("%s: %s" % [where, v[k]])
			else:
				_collect_class_texts(v[k], rx, where, out)
	elif v is Array:
		for x in v:
			_collect_class_texts(x, rx, where, out)

# --- 2. builds -------------------------------------------------------------------

func _play_build(b: Dictionary) -> void:
	var bid := String(b["id"])
	var bname := String(b["name"])
	print("=== personagem: ", bname)
	var db := _g("PlayerClassDB")
	var profile: Dictionary = db.archetype_profile(bid)
	var panel := await _open_main()
	_check(panel != null, "%s: tela de criação abre" % bname)
	if panel == null:
		return
	panel.set_distribution(profile)
	await _wait(2)
	_check(panel.current_archetype() == bid and panel.can_confirm(), "%s: perfil reconhecido como %s na criação" % [bname, db.archetype_name(bid)])
	await _shot("%s_01_criacao" % bid)
	panel.confirm()
	await _wait(6)
	_unpause()
	var st := _stats()
	if not st.damaged.is_connected(_on_player_damaged):
		st.damaged.connect(_on_player_damaged)
	_check(_g("GameState").player_class == bid, "%s: arquétipo do personagem = %s" % [bname, _g("GameState").player_class])
	# F11 do modo de teste até o nível alvo.
	var perk_pts0: int = _g("PerkSystem").points
	var tries := 0
	while st.level < TARGET_LEVEL and tries < 10:
		await _press_key(KEY_F11)
		_unpause()
		tries += 1
	_check(st.level >= TARGET_LEVEL, "%s: F11 sobe o nível (%d)" % [bname, st.level])
	_check(st.skill_points == st.level - 1, "%s: 1 ponto de skill por nível (%d)" % [bname, st.skill_points])
	_check(_g("PerkSystem").points - perk_pts0 == _g("PerkSystem").earned_points(st.level), "%s: 2 pontos de árvore por nível (v14)" % bname)
	# Aba Skills: todos os pontos na skill principal.
	var tab: Node = load("res://scenes/ui/skills_tab.gd").new()
	root.add_child(tab)
	await _wait(2)
	# Skill principal (com `alt`, alterna entre as duas — o Assassino é
	# Lâminas + Furtividade; tudo em Furtividade o deixaria Ladrão).
	var main_skill := String(b["main"])
	var alt := String(b.get("alt", main_skill))
	var before: int = st.get_skill(main_skill) + (st.get_skill(alt) if alt != main_skill else 0)
	var spent := 0
	while st.skill_points > 0 and spent < 200:
		tab.spend(main_skill if spent % 2 == 0 else alt)
		spent += 1
	var after: int = st.get_skill(main_skill) + (st.get_skill(alt) if alt != main_skill else 0)
	_check(after == before + st.level - 1 and st.skill_points == 0, "%s: pontos gastos em %s pela aba Skills (%d → %d)" % [bname, main_skill if alt == main_skill else main_skill + "/" + alt, before, after])
	_check(String(st.get_archetype().get("id", "")) == bid, "%s: continua %s depois dos pontos (%s)" % [bname, db.archetype_name(bid), st.get_archetype().get("id", "")])
	tab.queue_free()
	# Árvore: compra os ramos da build em sequência; ativos na barra.
	var perks := _g("PerkSystem")
	var actives: Array[String] = []
	var bought_in := {}
	# Alterna entre os ramos para distribuir os pontos, priorizando nós novos.
	var gate_errors: Array[String] = []
	var crossed_gates := {}
	var progress := true
	while progress:
		progress = false
		for tree: String in b["branches"]:
			var pick := ""
			var invested: int = perks.tree_points(tree)
			for pid in perks.get_nodes(tree):
				var node: Dictionary = perks.get_perk(pid)
				if node.type == "active" and perks.get_rank(pid) == 0:
					var gate: Dictionary = perks.gate_for_row(tree, int(node.row))
					var missing := maxi(0, int(gate.points) - invested)
					if perks.gate_points_missing(pid) != missing or (missing > 0 and perks.can_buy(pid)):
						gate_errors.append("%s com %d pontos gastos" % [pid, invested])
					# As técnicas sem pré-requisito ficam disponíveis assim que
					# o nível, a camada e o saldo de pontos permitem a compra.
					if int(gate.points) > 0 and missing == 0 and node.get("requires", []).is_empty() \
							and st.level >= int(node.get("min_level", 0)) and perks.points >= perks.perk_cost(pid):
						if not perks.can_buy(pid):
							gate_errors.append("%s bloqueada: %s" % [pid, perks.buy_block_reason(pid)])
						crossed_gates[tree] = true
				if perks.can_buy(pid) and (pick.is_empty() or (perks.get_rank(pid) == 0 and perks.get_rank(pick) > 0)):
					pick = String(pid)
			for pid in ([pick] if not pick.is_empty() else []):
				if perks.can_buy(pid):
					perks.buy(pid)
					bought_in[tree] = int(bought_in.get(tree, 0)) + 1
					var sp := String(perks.get_perk(pid).get("spell", ""))
					if not sp.is_empty() and not actives.has(sp):
						actives.append(sp)
					progress = true
					break
	await _wait(2)
	_unpause()
	_check(bought_in.size() >= 2, "%s: nós comprados em %d ramos (%s)" % [bname, bought_in.size(), bought_in])
	_check(crossed_gates.size() == b["branches"].size() and gate_errors.is_empty(),
		"%s: ativas liberadas por camada em cada ramo (%s)" % [bname, gate_errors])
	var loadout: Array[String] = []
	for sp in actives:
		if loadout.size() < 5:
			loadout.append(sp)
	_caster().set_loadout(loadout)
	_g("EventBus").loadout_changed.emit()
	_check(loadout.size() >= 3, "%s: barra com %d habilidades da árvore (%s)" % [bname, loadout.size(), loadout])
	await _shot_menus(bid, String(b["branches"][1]))
	# Combate no overworld.
	await _go_overworld_spot()
	await _shot("%s_02_overworld" % bid)
	await _fight(bname, bid, loadout, "overworld")
	# Dungeon: aliados somem na troca de mapa e tudo funciona lá dentro.
	var had_allies := _allies().size()
	_g("WorldManager").load_map_now(DUNGEON)
	await _wait(10)
	_unpause()
	_check(_g("WorldManager").current_map_id == DUNGEON, "%s: entrou na dungeon %s" % [bname, DUNGEON])
	if had_allies > 0:
		_check(_allies().is_empty(), "%s: aliados somem ao trocar de mapa (%d antes)" % [bname, had_allies])
	await _clear_area()
	_caster().set_loadout(loadout)  # zera as recargas da luta anterior
	await _fight(bname, bid, loadout, "dungeon")
	await _clear_area()

## Luta contra 2 mobs com IA: lança cada habilidade da barra (mira travada).
func _fight(bname: String, bid: String, loadout: Array[String], where: String) -> void:
	var p := _player()
	var st := _stats()
	var lv: int = st.level
	var mobs: Array = []
	mobs.append(await _mob("troll", Vector2(96, 0), lv))
	mobs.append(await _mob("wolf", Vector2(96, 64), lv))
	var hp0 := 0
	for m in mobs:
		hp0 += int(m.get_node("Stats").max_hp)
	var cast_ok := 0
	var failed: Array[String] = []
	var summoned := false
	var shot_done := false
	for i in loadout.size():
		var alive: Array = mobs.filter(func(m): return _alive(m))
		if alive.is_empty():
			mobs.append(await _mob("troll", Vector2(96, 0), lv))
			alive = mobs.filter(func(m): return _alive(m))
		p.call("_set_lock_target", alive[0])
		_full()
		var picker := root.get_node_or_null("PortalPicker")
		if picker:
			picker.call("_cancel")
		var ok: bool = _caster().cast(i)
		if ok:
			cast_ok += 1
		else:
			failed.append(loadout[i])
		await _wait_s(0.7)
		picker = root.get_node_or_null("PortalPicker")
		if picker:
			# Portal na barra: o seletor abriu — cancela (o portal tem fluxo próprio).
			picker.call("_cancel")
			await _wait(3)
			paused = false
		if not _allies().is_empty():
			summoned = true
		if not shot_done and i >= 1:
			shot_done = true
			await _shot("%s_03_%s_combate" % [bid, where])
	_check(cast_ok == loadout.size(), "%s/%s: todas as habilidades da barra lançam (%d/%d; falharam: %s)" % [bname, where, cast_ok, loadout.size(), failed])
	# Deixa a luta correr com o básico e os aliados.
	for k in 8:
		var alive: Array = mobs.filter(func(m): return _alive(m))
		if alive.is_empty():
			break
		p.call("_set_lock_target", alive[0])
		_full()
		p.call("_primary_attack")
		await _wait_s(0.7)
	var hp1 := 0
	for m in mobs:
		if _alive(m):
			hp1 += int(m.get_node("Stats").hp)
	_check(hp1 < hp0, "%s/%s: mobs com IA levaram dano (%d → %d)" % [bname, where, hp0, hp1])
	if summoned:
		var allies := _allies()
		_check(not allies.is_empty(), "%s/%s: aliados invocados em campo (%d)" % [bname, where, allies.size()])
		# O player anda; os aliados (não estáticos) acompanham.
		await _clear_enemies_only()
		var walkers: Array = allies.filter(func(a): return is_instance_valid(a) and not bool(a.get("is_static")))
		var dest: Vector2i = _g("Grid").nearest_free(_g("Grid").world_to_cell(p.global_position) + Vector2i(-6, 0), p, 6)
		_tp(_g("Grid").cell_to_world(dest))
		await _wait_s(3.5)
		var far := 0
		for a in walkers:
			if is_instance_valid(a) and a.global_position.distance_to(p.global_position) > 5 * 32:
				far += 1
		if not walkers.is_empty():
			_check(far == 0, "%s/%s: aliados seguem o player (%d de %d longe)" % [bname, where, far, walkers.size()])
	await _clear_enemies_only()

func _clear_enemies_only() -> void:
	_player().call("release_target_lock")
	for e in get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.global_position.distance_to(_player().global_position) < 1200:
			e.queue_free()
	await _wait(3)

## Prints (só com janela) da árvore aberta num passivo do 2º ramo e da aba Skills.
func _shot_menus(bid: String, tree: String) -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	var m := get_first_node_in_group("character_menu")
	var pt: Node = _main.get_node_or_null("PerkTreePanel")
	if m == null or pt == null:
		return
	m.open_tab("talents")
	await _wait(3)
	pt.select_branch(tree)
	await _wait(2)
	var perks := _g("PerkSystem")
	var pick := ""
	for pid in perks.get_nodes(tree):
		if not (perks.get_perk(pid).get("effects", {}) as Dictionary).is_empty():
			pick = pid
	if not pick.is_empty():
		pt._select(pick)
		var btn: Button = pt.node_button(pick)
		if btn:
			btn.grab_focus()
	await _shot("%s_04_arvore_%s" % [bid, tree])
	m.open_tab("skills")
	await _wait(3)
	await _shot("%s_05_skills" % bid)
	m.close()
	await _wait(2)
	paused = false

# --- 3. fluxos especiais --------------------------------------------------------

func _check_special() -> void:
	print("=== fluxos especiais")
	var panel := await _open_main()
	if panel:
		var mix := {"elemental": 3, "shadow": 2, "holy": 2, "stealth": 1, "defense": 2}
		panel.set_distribution(mix)
		panel.confirm()
	await _wait(6)
	_unpause()
	var st := _stats()
	_main.call("debug_add_levels", _player(), 24)
	_unpause()
	var perks := _g("PerkSystem")
	var branches := ["sorcerer", "thief", "knight", "healer"]
	perks.points = 0
	for tree in branches:
		for pid in perks.get_nodes(tree):
			perks.points += perks.perk_cost(pid) * perks.max_rank(pid)
	for tree in branches:
		var progress := true
		while progress:
			progress = false
			for pid in perks.get_nodes(tree):
				if perks.can_buy(pid):
					perks.buy(pid)
					progress = true
					break
	_check(perks.points == 0, "todos os ranks dos quatro ramos compráveis no nível 25")
	await _wait(2)
	_unpause()
	var caster := _caster()
	var p := _player()
	await _go_overworld_spot()
	# Mimetismo: vira o mob mirado (Espectro de Gelo) e reverte.
	var wraith := await _mob("frost_wraith", Vector2(128, 0), 20)
	wraith.set_physics_process(false)
	p.call("_set_lock_target", wraith)
	_full()
	var vis: Node = p.get_node("Visual")
	var def0: int = st.get_total_defense()
	_check(caster._cast_spell("mimic") >= 0.0, "Mimetismo lança com o alvo travado")
	await _wait(4)
	_check(vis.is_morphed() and vis.morph_mob() == "frost_wraith", "Mimetismo: virou o Espectro de Gelo (%s)" % vis.morph_mob())
	await _shot("especial_mimetismo")
	var t := p.get_node_or_null("Transmutation")
	if t:
		t.time_left = 0.05
	await _wait_s(0.5)
	_check(not vis.is_morphed(), "Mimetismo: forma acaba sozinha e o visual volta")
	await _wait_s(0.3)
	_check(st.get_total_defense() == def0, "Mimetismo: atributos voltam (%d)" % st.get_total_defense())
	await _clear_area()
	# Invisibilidade: mob com IA perde o aggro.
	var troll := await _mob("troll", Vector2(160, 0), 20)
	await _wait_s(1.5)
	_full()
	_check(caster._cast_spell("thief_vanish") >= 0.0, "Sumir lança")
	var cell0: Vector2i = _g("Grid").cell_of(troll)
	var d0 := troll.global_position.distance_to(p.global_position)
	await _wait_s(2.0)
	var d1 := troll.global_position.distance_to(p.global_position)
	_check(p.has_meta(&"v9_invisible") and d1 >= d0 - 40.0, "invisível: o troll para de vir (%.0f → %.0f px)" % [d0, d1])
	await _shot("especial_invisivel")
	# Provocação quebra a invisibilidade e puxa o mob.
	_full()
	_check(caster._cast_spell("knight_taunt") >= 0.0, "Provocar lança")
	await _wait_s(2.5)
	_check(troll.has_meta(&"v9_taunted") or troll.global_position.distance_to(p.global_position) < d1 - 31.0,
		"provocado: o troll vem atrás do player (%.0f px)" % troll.global_position.distance_to(p.global_position))
	await _clear_area()
	# Ressurreição própria (Curandeiro).
	_check(st.get_mod("self_resurrect") > 0.0, "Ressurreição comprada (self_resurrect)")
	_full()
	st.take_damage(st.max_hp * 5, null)
	await _wait(2)
	_check(not st.is_dead and st.hp > 0, "ressurreição: golpe fatal deixa o player vivo (%d HP)" % st.hp)
	# Portal: toda cidade/vilarejo/porto leva a um tile andável e com saída.
	var portal: Script = load("res://scripts/abilities/portal.gd")
	var fog := _g("MapFog")
	var dests: Array = portal.destinations()
	for d in dests:
		fog.reveal("overworld", d["cell"], 3)
	dests = portal.destinations()
	var bad: Array[String] = []
	var n := 0
	for d in dests:
		if not bool(d["visited"]):
			bad.append("%s não visitado" % d["id"])
			continue
		portal.place_player(p, d["cell"])
		await _wait(4)
		var c: Vector2i = _g("Grid").cell_of(p)
		var reach := _reach(c, 40)
		n += 1
		if not _g("Grid").is_walkable(c) or reach < 40 or _g("Grid").cell_distance(c, d["cell"]) > 16:
			bad.append("%s %s→%s (alcance %d)" % [d["id"], d["cell"], c, reach])
	_check(n >= 10 and bad.is_empty(), "portal: %d destinos com chegada andável e saída (%s)" % [n, bad])
	# Do jogo: da dungeon, pelo seletor.
	_g("WorldManager").load_map_now(DUNGEON)
	await _wait(10)
	_unpause()
	_full()
	_check(caster._cast_spell("town_portal") >= 0.0, "Portal lança dentro da dungeon")
	await _wait(3)
	var picker := root.get_node_or_null("PortalPicker")
	_check(picker != null and picker.buttons.size() == dests.size(), "seletor lista os %d lugares visitados" % dests.size())
	await _shot("especial_portal_seletor")
	if picker:
		picker.buttons[0].pressed.emit()
	await _wait_s(1.6)
	await _wait(10)
	_unpause()
	var c2: Vector2i = _g("Grid").cell_of(p)
	_check(_g("WorldManager").current_map_id == "overworld" and _g("Grid").is_walkable(c2), "portal da dungeon chega no overworld em tile andável %s" % [c2])
	await _shot("especial_portal_chegada")
	await _clear_area()

## Células alcançáveis a partir de `c` (BFS 4 vizinhos), até `limit`.
func _reach(c: Vector2i, limit: int) -> int:
	var grid := _g("Grid")
	var seen := {c: true}
	var q: Array[Vector2i] = [c]
	while not q.is_empty() and seen.size() < limit:
		var cur: Vector2i = q.pop_front()
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: Vector2i = cur + dv
			if not seen.has(nx) and grid.is_walkable(nx):
				seen[nx] = true
				q.append(nx)
	return seen.size()

# --- 4. crosshair com alvo liberado ---------------------------------------------

func _check_crosshair_freed() -> void:
	print("=== mira travada num alvo liberado")
	await _go_overworld_spot()
	var e := await _mob("rat", Vector2(64, 0), 5)
	e.set_physics_process(false)
	var p := _player()
	p.call("_set_lock_target", e)
	await _wait(3)
	_check(p.call("get_locked_target") == e, "mira travada no rato")
	_log.mutex.lock()
	var n0 := _log.errors.size()
	_log.mutex.unlock()
	e.queue_free()
	await _wait(10)
	p.call("get_aim_direction")
	p.call("is_aiming_with_mouse")
	await _wait(5)
	_log.mutex.lock()
	var new_errs := _log.errors.slice(n0)
	_log.mutex.unlock()
	_check(new_errs.is_empty(), "alvo liberado sem morrer não gera erro (%s)" % [new_errs])
	_check(p.call("get_locked_target") == null, "mira solta sozinha")

# --- 5. migração de save v3 ------------------------------------------------------

func _check_migration() -> void:
	print("=== save v3 (knight nível 30, perks em 2 árvores) → v4")
	var v3 := {
		"version": 3,
		"class": "knight",
		"appearance": {"skin": "clara", "hair": "preto", "outfit": "azul"},
		"player": {
			"position": [SPOT.x, SPOT.y],
			"stats": {"hp": 120, "mana": 20, "stamina": 60, "xp": 50, "level": 30,
				"melee_skill": 40, "magic_skill": 3, "ranged_skill": 8, "melee_uses": 900},
			"inventory": {"slots": [{"index": 0, "item_id": "small_health_potion", "count": 5}], "gold": 777},
			"equipment": {"slots": {"weapon": "iron_sword", "armor": "chain_mail", "helmet": "leather_cap", "shield": "wooden_shield"}},
			"spells": {"loadout": ["heal_self", "whirlwind", "battle_cry", "ground_slam", ""], "primary": "melee_strike"},
			"perks": {"ranks": {"k_weapon_training": 3, "k_whirlwind": 1, "k_battle_cry": 1, "m_fire_affinity": 2}, "points": 2},
		},
		"quests": {}, "flags": {}, "world": {"map_id": "overworld"},
	}
	var panel := await _open_main()
	if panel:
		panel.queue_free()
	await _wait(2)
	paused = false
	var path: String = _g("SaveSystem").save_path
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(v3, "\t"))
	f.close()
	_check(_g("SaveSystem").load_game(), "save v3 carrega")
	await _wait(6)
	_unpause()
	var st := _stats()
	var perks := _g("PerkSystem")
	var caster := _caster()
	_check(st.level == 30 and st.skill_points == 29, "nível 30 e 29 pontos de skill livres (%d)" % st.skill_points)
	_check(perks.points == perks.earned_points(30) and perks.ranks.is_empty(), "todos os pontos de árvore devolvidos (%d; v14: 2 por nível)" % perks.points)
	_check(not caster.loadout.has("whirlwind") and not caster.loadout.has("ground_slam") and caster.loadout.has("heal_self"),
		"magias dos talentos antigos saem da barra (%s)" % [caster.loadout])
	var eq: Node = _player().get_node("Equipment")
	_check(eq.get_item("weapon") == "iron_sword" and eq.get_item("shield") == "wooden_shield", "equipamento mantido")
	_check(_g("GameState").player_class == "knight", "arquétipo = Cavaleiro")
	# Joga normalmente depois da migração.
	var tab: Node = load("res://scenes/ui/skills_tab.gd").new()
	root.add_child(tab)
	await _wait(2)
	for i in 10:
		tab.spend("blades")
	tab.queue_free()
	_check(st.get_skill("blades") == 13, "pontos de skill da migração podem ser gastos (Lâminas %d)" % st.get_skill("blades"))
	_check(perks.buy("warrior_weapon_mastery") and perks.buy("warrior_charge"), "compra nós na árvore livre depois da migração")
	await _wait(2)
	_unpause()
	await _go_overworld_spot()
	var e := await _mob("troll", Vector2(64, 0), 30)
	_player().call("_set_lock_target", e)
	_full()
	var slot: int = caster.loadout.find("warrior_charge")
	if slot < 0:
		var lo: Array[String] = caster.loadout.duplicate()
		lo[4] = "warrior_charge"
		caster.set_loadout(lo)
		slot = 4
	var hp0: int = e.get_node("Stats").hp
	_check(caster.cast(slot), "Investida lança no personagem migrado")
	await _wait_s(1.0)
	_check(not _alive(e) or int(e.get_node("Stats").hp) < hp0, "Investida fere o troll")
	await _shot("migracao_v3")
	var lv0: int = st.level
	await _press_key(KEY_F11)
	_unpause()
	_check(st.level > lv0, "F11 funciona no personagem migrado (%d → %d)" % [lv0, st.level])
	_check(_g("SaveSystem").save_game(), "salva no formato novo")
	await _clear_area()
