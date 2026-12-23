extends SceneTree
## Checagem da interface da v9 (Agente U): árvore livre com 16 ramos, aba
## Skills (distribuição + arquétipo) e selo do HUD com pontos de skill.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_ui_v9.gd -- --save-path=<tmp>/
##
## Opcional (sem --headless): `--shots=<pasta>` salva screenshots das abas.
##
## Dados SINTÉTICOS (só neste teste, nada em data/):
##  - 16 árvores fictícias (ids das 16 classes), 6–7 nós cada, com `skill`,
##    `requires` em sequência e um nó ativo; injetadas no PerkSystem;
##  - se o Stats do player ainda não tem a API de skills do Agente S
##    (get_skill/skill_mult/skill_points/spend_skill_point/skills_changed),
##    ele ganha um script de teste que estende o stats.gd com essas funções;
##  - se o PerkSystem ainda trava compras por classe ("Talento de outra
##    classe."), ganha um script de teste que trata todas as árvores como
##    disponíveis (o que o Agente S faz de verdade);
##  - perfis de arquétipo sintéticos na aba Skills.
## Depois, se houver dados REAIS (16 ramos em data/perks/*.json,
## data/archetypes.json), roda as checagens principais neles também.
##
## Confere: lista os 16 ramos (nome, cor/ícone, pontos gastos), filtro por
## skill e busca, comprar nó respeita requires e pontos (clique, botão e A),
## ativo comprado vai pra barra, aba Skills gasta ponto e atualiza, arquétipo
## exibido com o "por quê", teclado e gamepad (eventos simulados), selo do
## HUD com pontos de skill, e nada cortado em 1280×720.
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _shots := ""
var _real_trees: Dictionary = {}
var _synthetic_stats := false
var _synthetic_perks := false

const IDS := ["warrior", "knight", "paladin", "barbarian", "monk", "archer", "thief", "assassin",
	"mage", "battlemage", "sorcerer", "necromancer", "warlock", "druid", "shaman", "healer"]
## Skill principal de cada ramo sintético (e uma secundária no último nó).
const MAIN_SKILL := {
	"warrior": "blades", "knight": "defense", "paladin": "holy", "barbarian": "heavy",
	"monk": "unarmed", "archer": "archery", "thief": "stealth", "assassin": "stealth",
	"mage": "elemental", "battlemage": "elemental", "sorcerer": "elemental",
	"necromancer": "shadow", "warlock": "shadow", "druid": "nature", "shaman": "nature",
	"healer": "holy",
}

const STATS_SHIM := """extends "res://scripts/combat/stats.gd"
signal skills_changed
const SKILL_CAP := 100
var skill_points: int = 0
var _test_skills: Dictionary = {}
func get_skill(id: String) -> int:
	return int(_test_skills.get(id, 0))
func skill_mult(id: String) -> float:
	return 1.0 + 0.02 * get_skill(id)
func spend_skill_point(id: String) -> bool:
	if skill_points <= 0 or get_skill(id) >= SKILL_CAP:
		return false
	skill_points -= 1
	_test_skills[id] = get_skill(id) + 1
	skills_changed.emit()
	return true
"""

const PERKS_SHIM := """extends "res://scripts/globals/perk_system.gd"
func buy_block_reason(perk_id: String) -> String:
	var def := get_perk(perk_id)
	if def.is_empty():
		return "Talento desconhecido."
	if get_rank(perk_id) >= max_rank(perk_id):
		return "Já no máximo."
	if _player_level() < int(def.get("min_level", 0)):
		return "Requer level %d." % int(def.get("min_level", 0))
	var missing: Array[String] = []
	for req in def.get("requires", []):
		if get_rank(String(req)) < 1:
			missing.append(String(get_perk(String(req)).get("name", req)))
	if not missing.is_empty():
		return "Requer: %s." % ", ".join(missing)
	if points < perk_cost(perk_id):
		return "Pontos insuficientes."
	return ""
"""

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 60000:
		printerr("check_ui_v9: tempo esgotado")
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

func _shot(file: String) -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	await _wait(4)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(_shots.path_join(file))
	print("screenshot: ", _shots.path_join(file))

func _key(code: Key, ctrl := false) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.ctrl_pressed = ctrl
		ev.pressed = pressed
		root.push_input(ev)
	await _wait(2)

func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.device = 0
		ev.pressed = pressed
		root.push_input(ev)
	await _wait(2)

func _focus() -> Control:
	return root.gui_get_focus_owner()

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_ui_v9: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	await _new_game()
	_real_trees = (_g("PerkSystem")._trees as Dictionary).duplicate(true)
	_install_synthetic()
	await _check_branches()
	await _check_filter_search()
	await _check_buy()
	await _check_keyboard_gamepad()
	await _check_skills_tab()
	await _check_hud_seal()
	await _check_fit()
	await _screens("")
	await _check_real_data()
	_g("SaveSystem").delete_save()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_ui_v9: %d ok, %d falha(s) (stats sintético: %s, perks sintético: %s)" % [_oks, _fails.size(), _synthetic_stats, _synthetic_perks])
	quit(0 if _fails.is_empty() else 1)

# --- preparação --------------------------------------------------------------

func _new_game() -> void:
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	paused = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	# Stats sem a API do S: troca pelo script de teste ANTES de entrar na
	# árvore (ninguém conectou nada ainda).
	var st: Node = _main.get_node("Player/Stats")
	if not st.has_method("get_skill"):
		var s := GDScript.new()
		s.source_code = STATS_SHIM
		s.reload()
		st.set_script(s)
		_synthetic_stats = true
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("class_chosen"):
			c._on_chosen("knight")
	await _wait(4)
	paused = false
	await _wait(2)

func _stats() -> Node:
	return get_first_node_in_group("player").get_node("Stats")

func _menu() -> Node:
	return get_first_node_in_group("character_menu")

func _pt() -> Node:
	return _main.get_node("PerkTreePanel")

func _skills_tab() -> Node:
	return _menu().get_provider("skills")

## 16 árvores fictícias: nó 1 → 2 → 3 (passivos, o 2 com rank 2), 3 → 4
## ativo (magia existente), 1 → 5, 5 → 6 e um 7º sem requisito com outra
## skill. Nomes únicos ("<Ramo> I"...), um só com "Faísca Rúnica".
func _synthetic_trees() -> Dictionary:
	var trees := {}
	var spells := ["fire_bolt", "ice_lance", "whirlwind", "arrow_rain", "great_heal", "ground_slam"]
	for i in IDS.size():
		var id: String = IDS[i]
		var sk: String = MAIN_SKILL[id]
		var other: String = "defense" if sk != "defense" else "blades"
		var p := "t_%s_" % id
		var nm: String = load("res://scenes/ui/skill_ui.gd").CLASS_NAMES[id]
		var nodes := {}
		nodes[p + "1"] = {"name": "%s I" % nm, "description": "Teste.", "type": "passive", "effects": {"max_hp": 5}, "skill": sk, "col": 1, "row": 0}
		nodes[p + "2"] = {"name": "%s II" % nm, "description": "Teste.", "type": "passive", "effects": {"defense": 1}, "max_rank": 2, "skill": sk, "requires": [p + "1"], "col": 1, "row": 1}
		nodes[p + "3"] = {"name": "%s III" % nm, "description": "Teste.", "type": "passive", "effects": {"crit_chance": 0.01}, "skill": sk, "requires": [p + "2"], "col": 1, "row": 2}
		nodes[p + "4"] = {"name": "%s Ativa" % nm, "description": "Teste ativo.", "type": "active", "spell": spells[i % spells.size()], "skill": sk, "requires": [p + "3"], "col": 1, "row": 3}
		nodes[p + "5"] = {"name": "%s Ramo" % nm, "description": "Teste.", "type": "passive", "effects": {"max_mana": 5}, "skill": sk, "requires": [p + "1"], "col": 0, "row": 1}
		nodes[p + "6"] = {"name": "%s Ápice" % nm, "description": "Teste.", "type": "passive", "effects": {"max_mana": 5}, "skill": sk, "requires": [p + "5"], "col": 0, "row": 4}
		nodes[p + "7"] = {"name": ("Faísca Rúnica" if id == "sorcerer" else "%s Extra" % nm), "description": "Teste.", "type": "passive", "effects": {"hp_regen": 0.5}, "skill": other, "col": 2, "row": 0}
		trees[id] = {"nodes": nodes}
	return trees

func _install_synthetic() -> void:
	var ps := _g("PerkSystem")
	ps._trees = _synthetic_trees()
	ps.ranks.clear()
	ps.points = 0
	# PerkSystem ainda travando por classe: script de teste (árvore livre).
	if ps.buy_block_reason("t_mage_1") == "Talento de outra classe.":
		var keep_trees: Dictionary = ps._trees
		var s := GDScript.new()
		s.source_code = PERKS_SHIM
		s.reload()
		ps.set_script(s)
		ps._trees = keep_trees
		ps.ranks = {}
		ps.points = 0
		_synthetic_perks = true
	ps.points_changed.emit(0)
	ps.perks_changed.emit()

# --- ramos -------------------------------------------------------------------

func _check_branches() -> void:
	print("=== ramos")
	var m := _menu()
	_check(m.open_tab("talents"), "menu abre na aba Talentos (sem classe obrigatória)")
	await _wait(4)
	var pt := _pt()
	var branches: Array = pt.all_branches()
	_check(branches.size() == 16, "16 ramos na lista (%d)" % branches.size())
	_check(branches == IDS, "ordem: físicos e depois mágicos")
	_check(pt.visible_branches().size() == 16, "16 ramos visíveis sem filtro")
	var b: Button = pt.branch_button("battlemage")
	_check(b != null and b.text.begins_with("Mago de Batalha"), "nome pt-BR do ramo (%s)" % (b.text if b else "?"))
	_check(b != null and b.icon != null, "ícone da skill no ramo")
	_check(b != null and (b.get_node("Strip") as ColorRect).color == load("res://scenes/ui/skill_ui.gd").color("elemental"), "faixa com a cor da skill (Elemental)")
	_check(b != null and (b.get_node("Spent") as Label).text == "", "sem pontos gastos no ramo: número vazio")
	pt.select_branch("necromancer")
	await _wait(2)
	_check(pt.current_branch() == "necromancer", "selecionar ramo")
	_check(pt.node_button("t_necromancer_1") != null and pt._node_buttons.size() == 7, "grafo mostra os 7 nós do ramo")
	_check(pt._lines.size() == 5, "linhas de requisito (%d)" % pt._lines.size())
	var tip: String = pt.node_button("t_necromancer_4").tooltip_text
	_check(tip.contains("rank 0/1") and tip.contains("custo 1 pt"), "tooltip com rank e custo")
	_check(tip.contains("Escala com Magia Sombria"), "tooltip com a escala pela skill")
	_check(tip.contains("Teste ativo."), "tooltip com a descrição")
	_check(pt._points_label.text == "Pontos livres: 0", "pontos livres visíveis (%s)" % pt._points_label.text)

func _check_filter_search() -> void:
	print("=== filtro e busca")
	var pt := _pt()
	pt.set_filter_skill("elemental")
	await _wait(2)
	var vis: Array = pt.visible_branches()
	_check(vis == ["mage", "battlemage", "sorcerer"], "filtro Elemental: só ramos elementais (%s)" % [vis])
	_check(vis.has(pt.current_branch()), "ramo atual passa a ser um visível (%s)" % pt.current_branch())
	pt.set_filter_skill("defense")
	await _wait(2)
	vis = pt.visible_branches()
	_check(vis.size() == 16, "filtro Defesa: todos têm um nó de Defesa (%d)" % vis.size())
	pt.select_branch("warrior")
	await _wait(2)
	_check(pt.node_button("t_warrior_7").get_node("Match").visible and pt.node_button("t_warrior_1").modulate.a < 0.5, "nó que bate destacado, o resto apagado")
	pt.set_filter_skill("")
	pt.set_search("faísca")
	await _wait(2)
	vis = pt.visible_branches()
	_check(vis == ["sorcerer"], "busca \"faísca\" acha só o Feiticeiro (%s)" % [vis])
	_check(pt.current_branch() == "sorcerer" and pt.node_button("t_sorcerer_7").get_node("Match").visible, "busca leva ao ramo e destaca o nó")
	pt.set_search("zzzz")
	await _wait(2)
	_check(pt.visible_branches().is_empty(), "busca sem resultado esconde todos os ramos")
	pt.set_search("ativa")
	await _wait(2)
	_check(pt.visible_branches().size() == 16, "busca \"ativa\" bate um nó por ramo")
	pt.set_search("")
	await _wait(2)
	_check(pt.visible_branches().size() == 16, "limpar a busca mostra tudo")
	# Busca digitando: / foca a busca, teclas vão pro campo.
	pt.select_branch("warrior")
	(pt.node_button("t_warrior_1") as Button).grab_focus()
	await _wait(2)
	await _key(KEY_SLASH)
	_check(_focus() == pt._search_edit, "/ foca a busca")
	await _key(KEY_ESCAPE)
	_check(_menu().is_tab_open("talents") and _focus() != pt._search_edit, "Esc sai da busca sem fechar o menu")

func _check_buy() -> void:
	print("=== comprar")
	var pt := _pt()
	var ps := _g("PerkSystem")
	pt.select_branch("archer")
	await _wait(2)
	ps.points = 0
	ps.points_changed.emit(0)
	await _wait(1)
	var n1: Button = pt.node_button("t_archer_1")
	n1.pressed.emit()
	await _wait(1)
	_check(ps.get_rank("t_archer_1") == 0, "sem pontos não compra")
	ps.points = 3
	ps.points_changed.emit(3)
	await _wait(1)
	_check(pt._points_label.text == "Pontos livres: 3", "pontos livres atualizam")
	pt.node_button("t_archer_2").pressed.emit()
	await _wait(1)
	_check(ps.get_rank("t_archer_2") == 0 and ps.points == 3, "requisito faltando não compra")
	# v14 U: o nó desenha o próprio estado (node_state / TalentNode.state).
	_check(pt.node_state("t_archer_2") == "locked" and pt.node_button("t_archer_2").state == "locked", "nó bloqueado em cinza")
	_check(pt.node_state("t_archer_1") == "available" and pt.node_button("t_archer_1").state == "available", "nó comprável em verde")
	n1.pressed.emit()
	await _wait(1)
	_check(ps.get_rank("t_archer_1") == 1 and ps.points == 2, "clique compra o nó (rank 1, 2 pontos)")
	_check(pt.node_state("t_archer_1") == "maxed" and pt.node_button("t_archer_1").state == "maxed", "nó no máximo em dourado")
	_check(pt._lines.any(func(l): return String(l.get_meta("from")) == "t_archer_1" and l.default_color.a > 0.9), "linha do requisito comprado acende")
	pt._select("t_archer_2")
	await _wait(1)
	_check(not pt._buy_button.disabled and pt._buy_button.text.begins_with("Comprar"), "botão Comprar liberado")
	pt._buy_button.pressed.emit()
	await _wait(1)
	_check(ps.get_rank("t_archer_2") == 1 and ps.points == 1, "botão Comprar compra")
	_check((pt.node_button("t_archer_2").get_node("Rank") as Label).text == "1/2", "nó mostra rank 1/2")
	# Árvore livre: outro ramo, sem classe.
	pt.select_branch("healer")
	await _wait(2)
	pt.node_button("t_healer_1").pressed.emit()
	await _wait(1)
	_check(ps.get_rank("t_healer_1") == 1 and ps.points == 0, "compra em outro ramo (árvore livre)")
	_check(pt.branch_button("archer").get_node("Spent").text == "2" and pt.branch_button("healer").get_node("Spent").text == "1", "pontos gastos por ramo na lista")
	# Ativo: ensina a magia e entra na barra.
	ps.points = 5
	ps.points_changed.emit(5)
	pt.select_branch("archer")
	await _wait(2)
	for id in ["t_archer_2", "t_archer_3", "t_archer_4"]:
		pt.node_button(id).pressed.emit()
		await _wait(1)
	var caster: Node = get_first_node_in_group("player").get_node("SpellCaster")
	var sid: String = String(ps.get_perk("t_archer_4")["spell"])
	_check(ps.get_rank("t_archer_4") == 1 and caster.knows_spell(sid), "ativo comprado vai pra barra (%s)" % sid)
	pt._select("t_archer_4")
	await _wait(1)
	_check(pt._place_button.visible, "botão de colocar na barra no ativo comprado")
	pt._place_button.pressed.emit()
	await _wait(2)
	_check(pt._place_spell == sid, "colocar na barra entra no modo escolher slot")
	(pt._slots_row.get_child(4) as Button).pressed.emit()
	await _wait(2)
	_check(caster.get_spell_id(4) == sid and pt._place_spell == "", "magia colocada no slot 5")
	_check(pt._primary_button.tooltip_text.begins_with("Ataque:"), "botão Ataque continua lá")
	pt._primary_button.pressed.emit()
	await _wait(2)
	var picker: Node = get_first_node_in_group("attack_picker")
	_check(picker != null and picker.is_open(), "Ataque abre o seletor de ataque padrão")
	if picker:
		picker.close()
	await _wait(2)
	ps.points = 0
	ps.points_changed.emit(0)
	await _wait(1)

func _check_keyboard_gamepad() -> void:
	print("=== teclado e gamepad")
	var pt := _pt()
	var ps := _g("PerkSystem")
	var m := _menu()
	_check(m.is_tab_open("talents"), "aba Talentos aberta")
	pt.select_branch("warrior")
	await _wait(1)
	(pt.branch_button("warrior") as Button).grab_focus()
	await _wait(2)
	await _key(KEY_DOWN)
	var f := _focus()
	_check(f is Button and String(f.name).begins_with("Branch_") and f != pt.branch_button("warrior"), "↓ anda na lista de ramos (%s)" % (f.name if f else "nada"))
	_check(f != null and pt.current_branch() == String(f.name).trim_prefix("Branch_"), "focar o ramo mostra o grafo dele (%s)" % pt.current_branch())
	await _pad(JOY_BUTTON_DPAD_UP)
	_check(_focus() == pt.branch_button("warrior") and pt.current_branch() == "warrior", "d-pad ↑ volta (gamepad)")
	await _key(KEY_ENTER)
	f = _focus()
	_check(f is Button and String(f.name).begins_with("Node_t_warrior"), "Enter no ramo entra no grafo (%s)" % (f.name if f else "nada"))
	ps.points = 1
	ps.points_changed.emit(1)
	await _wait(1)
	(pt.node_button("t_warrior_1") as Button).grab_focus()
	await _wait(1)
	await _pad(JOY_BUTTON_A)
	_check(ps.get_rank("t_warrior_1") == 1 and ps.points == 0, "A compra o nó focado")
	_check(_focus() == pt.node_button("t_warrior_1"), "foco continua no nó comprado")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	f = _focus()
	_check(f is Button and String(f.name).begins_with("Node_t_warrior") and f != pt.node_button("t_warrior_1"), "d-pad ↓ anda no grafo (%s)" % (f.name if f else "nada"))
	_check(pt._selected == String(f.name).trim_prefix("Node_") if f else false, "foco mostra os detalhes do nó")
	await _pad(JOY_BUTTON_Y)
	_check(pt._filter_skill == "blades", "Y troca o filtro de skill (%s)" % pt._filter_skill)
	await _key(KEY_F)
	_check(pt._filter_skill == "heavy", "F também troca (%s)" % pt._filter_skill)
	pt.set_filter_skill("")
	await _wait(1)
	# Esc no modo de slot só cancela; LB/RB trocam de aba.
	pt._enter_place_mode("heal_self")
	await _wait(2)
	await _pad(JOY_BUTTON_B)
	_check(m.is_tab_open("talents") and pt._place_spell == "", "B cancela o modo de slot")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	_check(m.is_tab_open("skills"), "RB vai para Skills")
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	_check(m.is_tab_open("talents"), "LB volta para Talentos")

# --- aba Skills --------------------------------------------------------------

func _check_skills_tab() -> void:
	print("=== aba Skills")
	var m := _menu()
	var st := _stats()
	st.skill_points = 4
	if st.has_signal("skills_changed"):
		st.emit_signal("skills_changed")
	m.open_tab("skills")
	await _wait(3)
	var tab := _skills_tab()
	_check(tab._rows.size() == 10, "10 skills listadas")
	_check(not tab._api_warning.visible, "API de skills encontrada")
	_check(tab._points_label.text == "Pontos de skill: 4", "pontos livres no topo (%s)" % tab._points_label.text)
	var r: Dictionary = tab._rows["blades"]
	var lv0: int = st.get_skill("blades")
	_check((r["level"] as Label).text == "%d / 100" % lv0, "nível e teto (%s)" % (r["level"] as Label).text)
	_check((r["affects"] as Label).text.contains("espadas"), "o que a skill afeta")
	_check((r["mult"] as Label).text == load("res://scenes/ui/skill_ui.gd").fmt_mult(st.skill_mult("blades")), "multiplicador atual")
	_check(_focus() != null and tab.is_ancestor_of(_focus()), "foco entra na aba")
	(r["plus"] as Button).pressed.emit()
	await _wait(2)
	_check(st.get_skill("blades") == lv0 + 1 and st.skill_points == 3, "+ gasta 1 ponto em Lâminas")
	_check((r["level"] as Label).text == "%d / 100" % (lv0 + 1) and tab._points_label.text == "Pontos de skill: 3", "linha e topo atualizam")
	_check((r["mult"] as Label).text == load("res://scenes/ui/skill_ui.gd").fmt_mult(st.skill_mult("blades")), "multiplicador atualiza")
	# Teclado/gamepad: foco no + de Lâminas, ↓ = Armas Pesadas, A gasta.
	(r["plus"] as Button).grab_focus()
	await _wait(1)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(_focus() == tab._rows["heavy"]["plus"], "d-pad ↓ vai pro + de Armas Pesadas")
	_check(tab._detail_title.text == "Armas Pesadas", "foco mostra os detalhes da skill")
	var h0: int = st.get_skill("heavy")
	await _pad(JOY_BUTTON_A)
	_check(st.get_skill("heavy") == h0 + 1, "A gasta ponto em Armas Pesadas")
	await _key(KEY_UP)
	await _key(KEY_ENTER)
	_check(st.get_skill("blades") == lv0 + 2 and st.skill_points == 1, "↑ + Enter gasta em Lâminas")
	(tab._rows["defense"]["plus"] as Button).pressed.emit()
	await _wait(2)
	_check(st.skill_points == 0, "pontos acabam")
	var d0: int = st.get_skill("defense")
	(tab._rows["defense"]["plus"] as Button).pressed.emit()
	await _wait(2)
	_check(st.get_skill("defense") == d0 and st.skill_points == 0, "sem pontos o + não gasta")
	# Arquétipo (perfis sintéticos).
	tab.archetypes_override = load("res://scenes/ui/skill_ui.gd").normalize_archetypes({
		"knight": {"name": "Cavaleiro", "description": "Lâmina e escudo.", "profile": {"blades": 3, "defense": 3, "heavy": 1}},
		"mage": {"name": "Mago", "description": "Magia elemental.", "profile": {"elemental": 4, "holy": 1}},
		"barbarian": {"name": "Bárbaro", "description": "Força bruta.", "profile": {"heavy": 4, "defense": 1}},
	})
	tab.refresh()
	await _wait(2)
	var a: Dictionary = tab.archetype_info()
	_check(String(a.get("id", "")) == "knight", "arquétipo pela distribuição = Cavaleiro (%s)" % a.get("id", ""))
	_check(tab._arch_name.text == "Cavaleiro", "nome do arquétipo na aba (%s)" % tab._arch_name.text)
	var body: String = tab._arch_body.get_parsed_text()
	# Com a API real do S (Stats.get_archetype), a descrição vem de data/archetypes.json.
	_check((body.contains("Lâmina e escudo.") or st.has_method("get_archetype")) and body.contains("Por quê:") and body.contains("Lâminas"), "descrição + por quê (top skills)")
	_check(body.contains("Também lembra:"), "mostra os parecidos")
	await _shot("skills_tab.png")

# --- HUD -----------------------------------------------------------------------

func _check_hud_seal() -> void:
	print("=== selo do HUD")
	var m := _menu()
	m.close()
	await _wait(2)
	paused = false
	var hud: Node = _main.get_node("HUD")
	var ps := _g("PerkSystem")
	var st := _stats()
	ps.points = 0
	ps.points_changed.emit(0)
	st.skill_points = 0
	st.emit_signal("skills_changed")
	await _wait(2)
	_check(not hud.talent_seal.visible, "sem pontos: sem selo")
	st.skill_points = 2
	st.emit_signal("skills_changed")
	await _wait(2)
	var badge: Node = hud.talent_seal.get_node_or_null("SkillCount")
	_check(hud.talent_seal.visible and badge != null and badge.visible and badge.get_node("Text").text == "2", "só pontos de skill: selo com a bolinha \"2\"")
	_check(hud.talent_hint.text == "Skills", "dica diz Skills")
	hud.talent_seal.pressed.emit()
	await _wait(3)
	_check(m.is_tab_open("skills"), "selo abre a aba Skills quando só há pontos de skill")
	m.close()
	await _wait(2)
	paused = false
	ps.points = 3
	ps.points_changed.emit(3)
	await _wait(2)
	_check(hud.talent_count.text == "3" and badge.visible and hud.talent_hint.text == "Pontos (P)", "talentos + skills: dois números")
	_check(String(hud.talent_seal.tooltip_text).contains("3 ponto(s) de talento") and String(hud.talent_seal.tooltip_text).contains("2 ponto(s) de skill"), "tooltip com os dois")
	hud.talent_seal.pressed.emit()
	await _wait(3)
	_check(m.is_tab_open("talents"), "com talentos pendentes o selo abre Talentos")
	m.close()
	await _wait(2)
	paused = false

# --- nada cortado em 1280×720 -----------------------------------------------------

## Controles visíveis fora da tela (ignora o que está dentro de
## ScrollContainer — ali rolar é o esperado — e o que é cortado de
## propósito com reticências).
func _offscreen(n: Node, view: Rect2, out: Array) -> void:
	for c in n.get_children():
		if not (c is Control) or not (c as Control).is_visible_in_tree():
			continue
		var r := (c as Control).get_global_rect()
		if not view.grow(1.0).encloses(r):
			out.append("%s %s" % [c.name, r])
		# v14 U: dentro de um quadro que corta (clip_contents, ex.: a árvore
		# com pan) sair da área é esperado, como num ScrollContainer.
		if not (c is ScrollContainer) and not (c as Control).clip_contents:
			_offscreen(c, view, out)

func _check_fit() -> void:
	print("=== 1280×720")
	var m := _menu()
	var view := Rect2(Vector2.ZERO, Vector2(1280, 720))
	_check(root.get_visible_rect().size == view.size, "tela lógica 1280×720 (%s)" % root.get_visible_rect().size)
	for tab in ["talents", "skills"]:
		m.open_tab(tab)
		await _wait(4)
		var panel: Control = m._root.get_node("MarginContainer/Panel") if m._root.has_node("MarginContainer/Panel") else null
		if panel == null:
			for c in m._root.find_children("Panel", "PanelContainer", true, false):
				panel = c
				break
		_check(panel != null and panel.get_combined_minimum_size().x <= 1252 and panel.get_combined_minimum_size().y <= 692, "%s: tamanho mínimo cabe (%s)" % [tab, panel.get_combined_minimum_size() if panel else "?"])
		var out: Array = []
		_offscreen(m.get_page(tab), view, out)
		_check(out.is_empty(), "%s: nada fora da tela %s" % [tab, out.slice(0, 4)])
		if tab == "talents":
			var pt := _pt()
			# v14 U: o quadro é um canvas com pan; ele cabe na tela e cada nó
			# focado fica inteiro na área visível (o quadro acompanha o foco).
			var cv: Control = pt._canvas
			_check(cv.clip_contents and view.encloses(cv.get_global_rect()) and cv.size.x >= 300 and cv.size.y >= 200, "quadro da árvore cabe na tela (%s)" % cv.get_global_rect())
			var hidden: Array = []
			for pid in pt._sorted_nodes(pt.current_branch()):
				(pt.node_button(pid) as Button).grab_focus()
				await _wait(1)
				if not pt.node_visible_in_canvas(pid):
					hidden.append(pid)
			_check(hidden.is_empty(), "nó focado sempre visível no quadro %s" % [hidden.slice(0, 3)])
			var bs: ScrollContainer = pt._branch_scroll
			_check(pt._branch_grid.get_combined_minimum_size().y <= bs.size.y + 1, "lista dos 16 ramos cabe sem rolar (%s em %s)" % [pt._branch_grid.get_combined_minimum_size().y, bs.size.y])
	m.close()
	await _wait(2)
	paused = false

func _screens(suffix: String) -> void:
	if _shots.is_empty():
		return
	var m := _menu()
	var pt := _pt()
	var st := _stats()
	_g("PerkSystem").points = 2
	_g("PerkSystem").points_changed.emit(2)
	st.skill_points = 3
	st.emit_signal("skills_changed")
	m.open_tab("talents")
	await _wait(3)
	pt.select_branch("archer")
	await _wait(2)
	if pt.node_button("t_archer_3"):
		(pt.node_button("t_archer_3") as Button).grab_focus()
	await _shot("talents%s.png" % suffix)
	pt.set_filter_skill("elemental")
	pt.set_search("")
	await _shot("talents_filter%s.png" % suffix)
	pt.set_filter_skill("")
	m.open_tab("skills")
	await _wait(3)
	await _shot("skills%s.png" % suffix)
	m.close()
	await _wait(2)
	paused = false
	await _shot("hud_seal%s.png" % suffix)

# --- dados reais (se já existirem) -------------------------------------------

func _check_real_data() -> void:
	var real_ids := 0
	for id in IDS:
		if _real_trees.has(id) and not (_real_trees[id].get("nodes", {}) as Dictionary).is_empty():
			real_ids += 1
	var arch_exists := FileAccess.file_exists("res://data/archetypes.json")
	if real_ids < 16 and not arch_exists:
		print("=== dados reais: ainda não existem (%d/16 ramos, archetypes.json: %s) — só sintéticos" % [real_ids, arch_exists])
		return
	print("=== dados reais (%d/16 ramos, archetypes.json: %s)" % [real_ids, arch_exists])
	var ps := _g("PerkSystem")
	ps._trees = _real_trees
	ps.ranks.clear()
	ps.points = 0
	ps.points_changed.emit(0)
	ps.perks_changed.emit()
	var m := _menu()
	var pt := _pt()
	if real_ids >= 16:
		m.open_tab("talents")
		await _wait(4)
		_check(pt.all_branches().slice(0, 16) == IDS, "reais: 16 ramos na lista")
		var bad: Array = []
		for id in IDS:
			for pid in ps.get_nodes(id):
				var sk := String(ps.get_nodes(id)[pid].get("skill", ""))
				if not sk.is_empty() and not load("res://scenes/ui/skill_ui.gd").is_skill(sk):
					bad.append("%s.%s=%s" % [id, pid, sk])
		_check(bad.is_empty(), "reais: todo `skill` de nó é uma das 10 skills %s" % [bad.slice(0, 5)])
		var big: Array = []
		for id in IDS:
			pt.select_branch(id)
			await _wait(2)
			# v14: árvores de ~18 linhas descem com o pan; na largura (5
			# colunas) cabem no zoom normal.
			if pt._world_size.x * pt.zoom_level() > pt._canvas.size.x + 1:
				big.append(id)
		_check(big.is_empty(), "reais: todo ramo cabe na largura sem pan (v14: a altura usa pan) %s" % [big])
		# Compra um nó raiz de cada um de 2 ramos diferentes.
		ps.points = 10
		ps.points_changed.emit(10)
		var bought := 0
		for id in ["warrior", "mage"]:
			pt.select_branch(id)
			await _wait(2)
			for pid in pt._sorted_nodes(id):
				if ps.can_buy(pid):
					pt.node_button(pid).pressed.emit()
					await _wait(1)
					if ps.get_rank(pid) > 0:
						bought += 1
					break
		_check(bought == 2, "reais: compra em 2 ramos diferentes (%d)" % bought)
		pt.set_search(String(ps.get_perk(pt._sorted_nodes("druid")[0]).get("name", "")))
		await _wait(2)
		_check(pt.visible_branches().has("druid"), "reais: busca pelo nome acha o ramo")
		pt.set_search("")
		await _screens("_real")
	if arch_exists:
		var tab := _skills_tab()
		tab.archetypes_override = {}
		m.open_tab("skills")
		await _wait(3)
		var data: Dictionary = load("res://scenes/ui/skill_ui.gd").load_archetypes()
		_check(data.size() >= 16, "reais: archetypes.json com perfis (%d)" % data.size())
		_check(not tab.archetype_info().is_empty() and tab._arch_name.text != "Aventureiro", "reais: arquétipo exibido (%s)" % tab._arch_name.text)
		m.close()
		await _wait(2)
		paused = false
