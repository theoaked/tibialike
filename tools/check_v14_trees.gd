extends SceneTree
## Checagem da v14 (agente T) — árvores de talentos maiores:
##  - dados: 16 árvores com 20–26 nós numa grade col 0..4 × row 0..18,
##    `gates` (camadas) crescentes, ativas antigas presentes (mesmos ids e
##    magias, tools/src_v14/perks_v13.json) com max_rank 5 e `rank_scaling`,
##    passivas com 3–5 ranks e mais fracas por rank que na v13, 2–3 passivas
##    entre duas ativas na cadeia de requisitos;
##  - regras: 2 pontos por nível (earned_points e level-up), tree_points,
##    portões bloqueiam e liberam (buy_block_reason/gate_block_reason);
##  - rank das ativas: rank_power, scale_spell e o efeito MEDIDO no jogo
##    (dano do projétil da Seta de Fogo, cura do Círculo de Cura, recarga);
##  - save antigo (v4) devolve os pontos, zera os ranks, saneia a barra e
##    avisa o jogador.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_v14_trees.gd -- --save-path=<tmp>/

const SRC_V13 := "res://tools/src_v14/perks_v13.json"
var PROJ: Script
## Chaves de efeito válidas além das do PerkSystem.EFFECT_LABELS (as do Soco
## são criadas pelo agente G em paralelo).
const EXTRA_KEYS := ["punch_damage_pct", "punch_speed_pct"]
const FLAG_KEYS := ["self_resurrect", "portal_return", "untargetable"]

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _toasts: Array[String] = []

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 100000:
		printerr("check_v14_trees: tempo esgotado")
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

func _player() -> Node:
	return get_first_node_in_group("player")

func _stats() -> Node:
	return _player().get_node("Stats")

func _caster() -> Node:
	return _player().get_node("SpellCaster")

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_v14_trees: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	PROJ = load("res://scripts/combat/projectile.gd")
	_check_data()
	_check_scale_pure()
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("class_chosen") and c.has_method("_on_chosen"):
			c._on_chosen("mage")
	await _wait(3)
	paused = false
	_g("EventBus").toast_requested.connect(func(t: String): _toasts.append(t))
	await _check_points()
	_check_gates()
	await _check_rank_effects()
	await _check_migration()
	await _check_ui()
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_v14_trees: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- 1. dados ----------------------------------------------------------------------

func _check_data() -> void:
	print("=== dados")
	var ps := _g("PerkSystem")
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SRC_V13))
	_check(old.size() == 16, "snapshot v13 com 16 árvores (%d)" % old.size())
	var trees: Array = ps.all_tree_ids()
	_check(trees.size() == 16, "16 árvores carregadas (%d)" % trees.size())
	var valid_keys: Array = ps.EFFECT_LABELS.keys() + EXTRA_KEYS + FLAG_KEYS
	var total := 0
	for t in old.keys():
		var tid := String(t)
		var nodes: Dictionary = ps.get_nodes(tid)
		total += nodes.size()
		_check(nodes.size() >= 20 and nodes.size() <= 26, "%s: %d nós (20–26)" % [tid, nodes.size()])
		var bad: Array[String] = []
		# Portões.
		var gates: Array = ps.get_tree_def(tid).get("gates", [])
		var prev_row := -1
		var prev_pts := -1
		for g in gates:
			if int(g["row"]) <= prev_row or int(g["points"]) <= prev_pts or String(g.get("name", "")).is_empty():
				bad.append("portão fora de ordem/sem nome %s" % g)
			prev_row = int(g["row"])
			prev_pts = int(g["points"])
		if gates.size() < 4 or int(gates[0]["row"]) != 0 or int(gates[0]["points"]) != 0:
			bad.append("portões insuficientes (%d)" % gates.size())
		# Nós antigos preservados.
		var old_nodes: Dictionary = old[t]["nodes"]
		for oid in old_nodes:
			var on: Dictionary = old_nodes[oid]
			if not nodes.has(oid):
				bad.append("nó antigo %s sumiu" % oid)
				continue
			var nn: Dictionary = nodes[oid]
			if String(on["type"]) != String(nn["type"]):
				bad.append("%s mudou de tipo" % oid)
			if String(on["type"]) == "active" and String(on["spell"]) != String(nn.get("spell", "")):
				bad.append("%s mudou de magia" % oid)
			if String(on["type"]) == "passive":
				for k in (on.get("effects", {}) as Dictionary):
					if FLAG_KEYS.has(k):
						continue
					var ov := float(on["effects"][k])
					var nv := float((nn.get("effects", {}) as Dictionary).get(k, 0.0))
					# Mais fraca por rank (o HP negativo do Pacto de Sangue também "encolhe").
					if absf(nv) > absf(ov) * 0.75 + 0.0001:
						bad.append("%s.%s não enfraqueceu (%s → %s)" % [oid, k, ov, nv])
		var cells := {}
		for pid in nodes:
			var n: Dictionary = nodes[pid]
			var c := Vector2i(int(n.get("col", -1)), int(n.get("row", -1)))
			if c.x < 0 or c.x > 4 or c.y < 0 or c.y > 18:
				bad.append("%s fora da grade %s" % [pid, c])
			if cells.has(c):
				bad.append("%s na mesma célula de %s" % [pid, cells[c]])
			cells[c] = pid
			for r in n.get("requires", []):
				if not nodes.has(r):
					bad.append("%s requer %s de fora" % [pid, r])
			if c.y > 0 and (n.get("requires", []) as Array).is_empty():
				bad.append("%s solto (sem requires)" % pid)
			if String(n["type"]) == "active":
				var sc: Dictionary = n.get("rank_scaling", {})
				if int(n.get("max_rank", 1)) != 5 or sc.is_empty() or int(n.get("cost", 1)) < 2:
					bad.append("%s ativa sem rank 5/rank_scaling/custo" % pid)
				if not _g("SpellDB").has_spell(String(n.get("spell", ""))):
					bad.append("%s magia inexistente" % pid)
			else:
				var eff: Dictionary = n.get("effects", {})
				var only_flags := eff.keys().all(func(k): return FLAG_KEYS.has(k))
				if not only_flags and (int(n.get("max_rank", 1)) < 3 or int(n.get("max_rank", 1)) > 5):
					bad.append("%s passiva com %d ranks" % [pid, int(n.get("max_rank", 1))])
				for k in eff:
					if not valid_keys.has(k):
						bad.append("%s efeito desconhecido %s" % [pid, k])
			if String(n.get("description", "")).length() < 15:
				bad.append("%s sem descrição" % pid)
		# Espaçamento: da ativa até a ativa anterior na cadeia, 2–3 passivas.
		var actives := 0
		for pid in nodes:
			var n: Dictionary = nodes[pid]
			if String(n["type"]) != "active":
				continue
			actives += 1
			var cur: String = String((n.get("requires", [""]) as Array)[0]) if not (n.get("requires", []) as Array).is_empty() else ""
			var count := 0
			while not cur.is_empty() and String(nodes[cur]["type"]) != "active":
				count += 1
				var rq: Array = nodes[cur].get("requires", [])
				cur = String(rq[0]) if not rq.is_empty() else ""
			if not cur.is_empty() and (count < 2 or count > 3):
				bad.append("%s: %d passivas desde a ativa anterior" % [pid, count])
		_check(actives >= 3, "%s: %d ativas" % [tid, actives])
		_check(bad.is_empty(), "%s: estrutura válida %s" % [tid, bad])
	print("  (%d nós no total)" % total)

## scale_spell puro: dano, cura, buff (com teto), duração e recarga.
func _check_scale_pure() -> void:
	print("=== scale_spell")
	var ps := _g("PerkSystem")
	var sp := {"damage": 20.0, "cooldown": 10.0, "duration": 8.0, "chance": 0.5, "radius": 64.0,
		"heal": {"amount": 30.0, "pct": 0.8}, "self_buff": {"defense": 4.0, "damage_reduction_pct": 0.6, "move_speed_pct": -0.2},
		"vfx": {"duration": 1.0}, "form": {"mods": {"untargetable": 1.0}}}
	var out: Dictionary = ps.scale_spell(sp, {"power": 1.5, "duration": 1.25, "cooldown": 0.8})
	_check(is_equal_approx(float(out["damage"]), 30.0), "dano × poder")
	_check(is_equal_approx(float(out["heal"]["amount"]), 45.0) and is_equal_approx(float(out["heal"]["pct"]), 1.0), "cura × poder (fração com teto 1.0)")
	_check(is_equal_approx(float(out["self_buff"]["defense"]), 6.0) and is_equal_approx(float(out["self_buff"]["damage_reduction_pct"]), 0.75), "buff × poder com teto")
	_check(is_equal_approx(float(out["self_buff"]["move_speed_pct"]), -0.2), "penalidade de buff não piora")
	_check(is_equal_approx(float(out["duration"]), 10.0) and is_equal_approx(float(out["cooldown"]), 8.0), "duração e recarga")
	_check(is_equal_approx(float(out["chance"]), 0.5) and is_equal_approx(float(out["radius"]), 64.0), "chance/raio não mudam")
	_check(is_equal_approx(float(out["vfx"]["duration"]), 1.0) and is_equal_approx(float(out["form"]["mods"]["untargetable"]), 1.0), "visual e flags não mudam")
	_check(is_equal_approx(float(sp["damage"]), 20.0), "magia original intacta")

# --- 2. pontos e portões ------------------------------------------------------------

func _check_points() -> void:
	print("=== pontos")
	var ps := _g("PerkSystem")
	_check(ps.POINTS_PER_LEVEL == 2, "2 pontos por nível")
	_check(ps.earned_points(1) == 0 and ps.earned_points(10) == 18 and ps.earned_points(30) == 58, "earned_points 1/10/30 = 0/18/58")
	var st := _stats()
	var p0: int = ps.points
	st.add_xp(st.xp_to_next_level())
	await _wait(2)
	_check(st.level == 2 and ps.points == p0 + 2, "subir de nível dá +2 pontos (%d → %d)" % [p0, ps.points])

func _check_gates() -> void:
	print("=== portões")
	var ps := _g("PerkSystem")
	var st := _stats()
	st.level = 40
	ps.reset_state()
	ps.points = 200
	var tid := "warrior"
	var gates: Array = ps.get_gates(tid)
	var g1: Dictionary = gates[1]
	_check(ps.layer_name(tid, 0) == String(gates[0]["name"]) and ps.layer_name(tid, int(g1["row"])) == String(g1["name"]), "layer_name por linha")
	# Caminho mínimo até o 1º nó da 2ª camada.
	var target := ""
	for pid in ps.get_nodes(tid):
		if int(ps.get_perk(pid).get("row", 0)) == int(g1["row"]) and int(ps.get_perk(pid).get("col", 0)) == 2:
			target = String(pid)
	_check(not target.is_empty(), "nó na linha do 2º portão (%s)" % target)
	var chain: Array[String] = []
	var cur := target
	while true:
		var rq: Array = ps.get_perk(cur).get("requires", [])
		if rq.is_empty():
			break
		cur = String(rq[0])
		chain.push_front(cur)
	for pid in chain:
		ps.buy(pid)
	var spent: int = ps.tree_points(tid)
	_check(spent < int(g1["points"]), "caminho mínimo gasta %d < %d" % [spent, int(g1["points"])])
	var reason: String = ps.buy_block_reason(target)
	_check(reason.contains("pontos gastos") and not ps.gate_block_reason(target).is_empty() and not ps.is_unlocked(target), "portão bloqueia (%s)" % reason)
	_check(not ps.buy(target), "compra recusada pelo portão")
	# Mais ranks na raiz até passar o portão.
	var root_id: String = chain[0]
	while ps.tree_points(tid) < int(g1["points"]) and ps.get_rank(root_id) < ps.max_rank(root_id):
		ps.buy(root_id)
	_check(ps.tree_points(tid) >= int(g1["points"]), "gastou %d na árvore" % ps.tree_points(tid))
	_check(ps.gate_block_reason(target).is_empty() and ps.can_buy(target), "portão liberado")
	_check(ps.buy(target), "compra o nó da camada %s" % String(g1["name"]))
	# Pontos de outra árvore não abrem o portão desta.
	ps.reset_tree()
	ps.points = 200
	for pid in ["m_fire_affinity", "m_fire_affinity", "m_fire_affinity", "m_fire_affinity", "m_fire_bolt", "m_fire_bolt", "m_fire_bolt"]:
		ps.buy(pid)
	for pid in chain:
		ps.buy(pid)
	_check(ps.tree_points("mage") >= 10 and not ps.gate_block_reason(target).is_empty(), "pontos em outra árvore não contam no portão")
	ps.reset_tree()

# --- 3. rank das ativas ----------------------------------------------------------------

func _check_rank_effects() -> void:
	print("=== rank das ativas")
	var ps := _g("PerkSystem")
	var st := _stats()
	var caster := _caster()
	ps.reset_state()
	_check(is_equal_approx(ps.rank_power("fire_bolt"), 1.0), "sem talento: rank_power 1.0")
	ps.ranks["m_fire_bolt"] = 1
	_check(is_equal_approx(ps.rank_power("fire_bolt"), 1.0) and ps.spell_rank("fire_bolt") == 1, "rank 1: rank_power 1.0")
	ps.ranks["m_fire_bolt"] = 5
	var sc: Dictionary = ps.rank_scaling("m_fire_bolt")
	var want := 1.0 + float(sc.get("power_pct", 0.0)) * 4
	_check(is_equal_approx(ps.rank_power("fire_bolt"), want) and want > 1.3, "rank 5: rank_power %.2f" % ps.rank_power("fire_bolt"))
	var base_sp: Dictionary = _g("SpellDB").get_spell("warrior_execution")
	ps.ranks["warrior_execution"] = 3
	var r3: Dictionary = caster.ranked_spell("warrior_execution")
	_check(float(r3["damage"]) > float(base_sp["damage"]) and float(r3["cooldown"]) < float(base_sp["cooldown"]), "Execução rank 3: dano %.1f > %s, recarga %.2f < %s" % [float(r3["damage"]), base_sp["damage"], float(r3["cooldown"]), base_sp["cooldown"]])
	ps.ranks.erase("warrior_execution")
	# Ativas de monge com base no Soco (punch_base): o poder vai em `rank_power`.
	st.add_timed_modifier({"crit_chance": -10.0}, 9999.0)
	ps.ranks["monk_flurry"] = 5
	var fl: Dictionary = caster.ranked_spell("monk_flurry")
	_check(float(fl.get("rank_power", 1.0)) > 1.2, "Rajada rank 5 leva rank_power %.2f" % float(fl.get("rank_power", 1.0)))
	var au: Script = load("res://scripts/abilities/ability_util.gd")
	var d_r1: int = au.damage(_player(), _g("SpellDB").get_spell("monk_flurry"), st, 1.0)
	var d_r5: int = au.damage(_player(), fl, st, 1.0)
	_check(d_r5 > d_r1 or not bool(fl.get("punch_base", false)), "Rajada: dano pelo Soco sobe com o rank (%d → %d)" % [d_r1, d_r5])
	ps.ranks.erase("monk_flurry")
	# Medido no jogo: projétil da Seta de Fogo, sem crítico.
	st.add_timed_modifier({"crit_chance": -10.0}, 9999.0)
	var d1 := await _bolt_damage(1)
	var d5 := await _bolt_damage(5)
	_check(d1 > 0 and d5 > d1, "Seta de Fogo: dano rank 1 = %d, rank 5 = %d" % [d1, d5])
	# O bônus do equipamento (poder mágico) entra sem escala: razão um pouco abaixo de `want`.
	var ratio := float(d5) / maxf(1.0, float(d1))
	_check(ratio > 1.0 + (want - 1.0) * 0.6 and ratio < want + 0.05, "dano medido escala até ~%.2f× (%.2f×)" % [want, ratio])
	# Recarga no slot.
	var cd1 := await _bolt_cooldown(1)
	var cd5 := await _bolt_cooldown(5)
	_check(cd5 < cd1 - 0.05, "recarga do slot cai com o rank (%.2f → %.2f)" % [cd1, cd5])
	# Cura medida: Círculo de Cura.
	var h1 := await _heal_amount(1)
	var h5 := await _heal_amount(5)
	_check(h1 > 0 and h5 > h1, "Círculo de Cura: cura rank 1 = %d, rank 5 = %d" % [h1, h5])
	ps.reset_state()

func _bolt_damage(rank: int) -> int:
	var ps := _g("PerkSystem")
	var caster := _caster()
	var st := _stats()
	ps.ranks["m_fire_bolt"] = rank
	caster.set_loadout(["fire_bolt", "", "", "", ""] as Array[String])
	st.mana = st.max_mana
	var before := {}
	for n in current_scene.get_children():
		before[n] = true
	caster.cast(0)
	var dmg := 0
	for n in current_scene.get_children():
		if not before.has(n) and n.get_script() == PROJ:
			dmg = int(n.get("damage"))
			n.queue_free()
	await _wait(1)
	return dmg

func _bolt_cooldown(rank: int) -> float:
	var ps := _g("PerkSystem")
	var caster := _caster()
	ps.ranks["m_fire_bolt"] = rank
	caster.set_loadout(["fire_bolt", "", "", "", ""] as Array[String])
	_stats().mana = _stats().max_mana
	caster.cast(0)
	var cd: float = caster.get_cooldown(0)
	for n in current_scene.get_children():
		if n.get_script() == PROJ:
			n.queue_free()
	await _wait(1)
	return cd

func _heal_amount(rank: int) -> int:
	var ps := _g("PerkSystem")
	var caster := _caster()
	var st := _stats()
	ps.ranks["he_healing_circle"] = rank
	caster.set_loadout(["healing_circle", "", "", "", ""] as Array[String])
	st.mana = st.max_mana
	st.hp = 5
	caster.cast(0)
	await _wait(1)
	return int(st.hp) - 5

# --- 4. save antigo -------------------------------------------------------------------

func _check_migration() -> void:
	print("=== save antigo")
	var ps := _g("PerkSystem")
	var ss := _g("SaveSystem")
	_check(int(ss.SAVE_VERSION) >= 5, "SAVE_VERSION subiu (%d)" % int(ss.SAVE_VERSION))
	ps.reset_state()
	var st := _stats()
	st.level = 8
	_check(ss.save_game(), "save novo")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ss.save_path))
	data["version"] = 4
	data["player"]["stats"]["level"] = 8
	data["player"]["perks"] = {"ranks": {"m_fire_affinity": 3, "m_fire_bolt": 1, "m_ice_lance": 1}, "points": 2}
	data["player"]["spells"]["loadout"] = ["magic_bolt", "fire_bolt", "ice_lance", "", ""]
	var f := FileAccess.open(ss.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	var m: Dictionary = ss.migrate(data)
	_check(int(m["version"]) == int(ss.SAVE_VERSION) and (m["player"]["perks"]["ranks"] as Dictionary).is_empty() and int(m["player"]["perks"]["points"]) == 14, "migrate: ranks zerados e 14 pontos (nível 8)")
	_toasts.clear()
	_check(ss.load_game(), "save v4 carrega")
	await _wait(3)
	_check(ps.ranks.is_empty() and ps.points == ps.earned_points(8), "pontos devolvidos: %d (= %d)" % [ps.points, ps.earned_points(8)])
	var caster := _caster()
	_check(not caster.loadout.has("fire_bolt") and not caster.loadout.has("ice_lance"), "magias de talento saíram da barra %s" % [caster.loadout])
	var known: Array = ps.known_spells()
	var base_ok := true
	for sid in _g("PlayerClassDB").base_known_spells():
		if not known.has(sid):
			base_ok = false
	_check(base_ok, "magias básicas continuam conhecidas")
	if _g("SpellDB").has_spell("punch"):
		_check(caster.primary_options().has("punch"), "Soco continua disponível")
	_check(ss.last_load_notices.has(ss.TALENTS_RESET_NOTICE), "aviso registrado no load")
	_check(_toasts.any(func(t): return t.contains("árvores de talentos foram refeitas")), "aviso mostrado ao jogador")
	# Save novo não avisa de novo.
	_check(ss.save_game(), "salva no formato novo")
	_toasts.clear()
	_check(ss.load_game(), "recarrega")
	await _wait(3)
	_check(ss.last_load_notices.is_empty() and not _toasts.any(func(t): return t.contains("refeitas")), "save novo não repete o aviso")

# --- 5. UI mínima ----------------------------------------------------------------------

func _check_ui() -> void:
	print("=== menu de talentos")
	var ps := _g("PerkSystem")
	var pt: Node = null
	for n in get_nodes_in_group("character_menu_tab"):
		if n.has_method("select_branch") and n.has_method("buy_selected"):
			pt = n
	_check(pt != null, "menu de talentos existe")
	if pt == null:
		return
	ps.reset_state()
	_stats().level = 20
	ps.points = 30
	pt.open()
	await _wait(3)
	pt.select_branch("warrior")
	await _wait(2)
	_check(pt.node_button("warrior_weapon_mastery") != null and pt.node_button("warrior_warlord") != null, "nós da árvore grande desenhados")
	pt._select("warrior_weapon_mastery")
	_check(pt.buy_selected() and ps.get_rank("warrior_weapon_mastery") == 1, "compra pelo menu")
	var gated := ""
	for pid in ps.get_nodes("warrior"):
		if int(ps.get_perk(pid).get("row", 0)) >= 8:
			gated = String(pid)
			break
	var txt: String = pt._describe(gated, false)
	_check(txt.contains("Camada"), "detalhe mostra a camada/portão (%s)" % gated)
	pt.close()
	await _wait(2)
	ps.reset_state()
