extends SceneTree
## Checagem da v14 U — menu de talentos no estilo Diablo 4 (perk_tree.gd):
##  - abre na aba Talentos; 16 brasões; trocar de árvore redesenha o quadro
##    (uma linha por requisito, tipos ativa/passiva/suprema);
##  - focar um nó mostra os detalhes (rank atual e próximo, camada);
##  - comprar (clique/A) e o estado do nó (available → partial → maxed),
##    linhas acendem;
##  - portão: com menos pontos que a camada pede o nó fica travado e não
##    compra; ao gastar o que falta ele libera;
##  - pan (arrastar/analógico) move o quadro; o foco recentraliza e o nó
##    focado fica visível; zoom pela roda, +/- e L3;
##  - gamepad: D-pad anda pela grade, A compra, Y filtra, B cancela;
##  - colocar ativa na barra (botão e `spell_needs_slot`);
##  - cabe em 1280×720 (e 1920×1080 com janela: mesma tela lógica).
##
##   APPDATA=<tmp> godot --path . --script res://tools/check_v14_talents_ui.gd -- --save-path=<tmp>/ [--shots=<pasta>]
## (com --shots e sem --headless salva capturas em 1280×720 e 1920×1080)

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _shots := ""

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 100000:
		printerr("check_v14_talents_ui: tempo esgotado")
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

func _shot(file: String) -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	await _wait(8)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(_shots.path_join(file))
	print("screenshot: ", _shots.path_join(file), " ", img.get_size())

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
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

## Espera o quadro terminar de deslizar (até ~4 s de frames).
func _settle(pt: Node) -> void:
	for i in 240:
		if (pt._pan as Vector2).distance_to(pt._pan_target) < 0.6:
			return
		await process_frame

func _focus() -> Control:
	return root.gui_get_focus_owner()

func _ps() -> Node:
	return _g("PerkSystem")

func _menu() -> Node:
	return get_first_node_in_group("character_menu")

func _pt() -> Node:
	return _main.get_node("PerkTreePanel")

func _stats() -> Node:
	return get_first_node_in_group("player").get_node("Stats")

func _caster() -> Node:
	return get_first_node_in_group("player").get_node("SpellCaster")

func _set_points(n: int) -> void:
	_ps().points = n
	_ps().points_changed.emit(n)
	await _wait(1)

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_v14_talents_ui: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("class_chosen") and c.has_method("_on_chosen"):
			c._on_chosen("mage")
	await _wait(4)
	paused = false
	_stats().level = 20
	_ps().reset_state()
	await _check_open()
	await _check_details_buy()
	await _check_gate()
	await _check_pan_zoom()
	await _check_gamepad()
	await _check_place()
	await _check_fit()
	await _screens()
	_ps().reset_state()
	_g("GameAudio").stop_all()
	_g("SaveSystem").delete_save()
	_main.queue_free()
	for frame in 24:
		OS.delay_msec(6)
		await process_frame
	print("check_v14_talents_ui: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- abrir / trocar árvore ----------------------------------------------------

func _check_open() -> void:
	print("=== abrir e trocar de árvore")
	var m := _menu()
	var pt := _pt()
	_check(m.open_tab("talents") and pt.is_open(), "abre na aba Talentos")
	await _wait(4)
	_check(pt.all_branches().size() == 16 and pt.visible_branches().size() == 16, "16 brasões")
	pt.select_branch("mage")
	await _wait(2)
	var ps := _ps()
	_check(pt.current_branch() == "mage" and pt._node_buttons.size() == ps.get_nodes("mage").size(), "trocar de árvore desenha os %d nós" % ps.get_nodes("mage").size())
	var edges := 0
	var kinds := {}
	for pid in ps.get_nodes("mage"):
		edges += (ps.get_perk(pid).get("requires", []) as Array).size()
		kinds[pt.node_button(pid).kind] = true
	_check(pt._lines.size() == edges, "uma linha por requisito (%d)" % edges)
	_check(kinds.has("active") and kinds.has("passive") and kinds.has("keystone"), "nós ativa (hexágono), passiva e suprema (%s)" % [kinds.keys()])
	var act: Control = pt.node_button("m_fire_bolt")
	var pas: Control = pt.node_button("m_fire_affinity")
	_check(act.size.x > pas.size.x, "ativa é maior que passiva (%s > %s)" % [act.size, pas.size])
	_check(pt._canvas.clip_contents and pt._tree_area.get_parent() == pt._canvas, "árvore num quadro com recorte (pan)")
	_check(String(pt._layer_label.text).contains("faltam 6"), "topo do quadro mostra a próxima camada (%s)" % pt._layer_label.text)
	pt.select_branch("warrior")
	await _wait(2)
	_check(pt.current_branch() == "warrior" and pt.node_button("m_fire_bolt") == null, "outra árvore troca os nós")
	(pt.branch_button("mage") as Button).grab_focus()
	await _wait(2)
	_check(pt.current_branch() == "mage", "focar o brasão mostra a árvore")
	await _shot("t01_vazia.png")

# --- detalhes e compra --------------------------------------------------------

func _check_details_buy() -> void:
	print("=== detalhes e compra")
	var pt := _pt()
	var ps := _ps()
	await _set_points(0)
	var root_id := "m_fire_affinity"
	(pt.node_button(root_id) as Button).grab_focus()
	await _wait(2)
	_check(pt._selected == root_id, "focar o nó seleciona")
	_check(pt._detail_name.text == "Afinidade Elemental", "detalhes com o nome (%s)" % pt._detail_name.text)
	var body: String = pt._detail_body.get_parsed_text()
	_check(body.contains("Próximo (rank 1)") and body.contains("Por rank"), "passiva mostra o próximo rank")
	_check(pt.node_state(root_id) == "unlocked" and pt._buy_button.disabled, "sem pontos: liberado mas sem comprar")
	await _set_points(30)
	_check(pt.node_state(root_id) == "available" and pt.node_button(root_id).state == "available", "com pontos: disponível")
	(pt.node_button(root_id) as Button).pressed.emit()
	await _wait(2)
	_check(ps.get_rank(root_id) == 1 and pt.node_state(root_id) == "available", "clique compra 1 rank (1/5)")
	_check((pt.node_button(root_id).get_node("Rank") as Label).text == "1/5", "plaquinha mostra 1/5")
	body = pt._detail_body.get_parsed_text()
	_check(body.contains("Atual (rank 1)") and body.contains("Próximo (rank 2)"), "detalhe: atual e próximo")
	var line_lit := false
	for l in pt._lines:
		if String(l.get_meta("from")) == root_id:
			line_lit = l.default_color.a > 0.9 and (l.get_node("Glow") as CanvasItem).visible
	_check(line_lit, "linha do requisito comprado acende")
	# Ativa: rank 0 → próximo aprende a magia; rank 2 mostra poder/recarga.
	var act := "m_fire_bolt"
	pt._select(act)
	await _wait(1)
	body = pt._detail_body.get_parsed_text()
	_check(body.contains("aprende a magia") and body.contains("recarga"), "ativa rank 0: próximo aprende a magia")
	_check(pt.buy_selected() and ps.get_rank(act) == 1, "Comprar (botão/API) compra a ativa")
	_check(pt.buy_selected() and ps.get_rank(act) == 2, "rank 2 da ativa")
	body = pt._detail_body.get_parsed_text()
	var pow2 := int(round(float(ps.rank_mods_for(act, 2)["power"]) * 100.0))
	var pow3 := int(round(float(ps.rank_mods_for(act, 3)["power"]) * 100.0))
	_check(body.contains("Rank 2: poder %d%%" % pow2) and body.contains("Próximo (rank 3): poder %d%%" % pow3), "ativa: poder do rank atual e do próximo (%d%% → %d%%)" % [pow2, pow3])
	_check(pt.node_state(act) == "available" and ps.get_rank(act) < ps.max_rank(act), "ativa parcial segue disponível")
	await _set_points(0)
	_check(pt.node_state(act) == "partial", "sem pontos: ativa parcial")
	await _set_points(30)
	_check(pt._place_button.visible, "ativa comprada: botão de colocar na barra")
	await _shot("t02_parcial_ativa.png")

# --- portão ---------------------------------------------------------------------

func _check_gate() -> void:
	print("=== portão de camada")
	var pt := _pt()
	var ps := _ps()
	ps.reset_state()
	await _set_points(40)
	# Caminho até o Núcleo com 1 + 2 + 1 + 1 = 5 pontos.
	for pid in ["m_fire_affinity", "m_fire_bolt", "m_spark_study", "m_kindling"]:
		pt._select(pid)
		pt.buy_selected()
		await _wait(1)
	var gated := "m_ice_lance"
	_check(ps.tree_points("mage") == 5, "5 pontos gastos na árvore (%d)" % ps.tree_points("mage"))
	_check(pt.node_state(gated) == "locked" and ps.buy_block_reason(gated).contains("faltam 1"), "portão do Núcleo (6) trava o nó: %s" % ps.buy_block_reason(gated))
	_check(pt.layers_open("mage") == 1, "1 camada liberada")
	(pt.node_button(gated) as Button).grab_focus()
	await _wait(2)
	(pt.node_button(gated) as Button).pressed.emit()
	await _wait(2)
	_check(ps.get_rank(gated) == 0, "clique no nó travado não compra")
	var body: String = pt._detail_body.get_parsed_text()
	_check(body.contains("Camada Núcleo") and body.contains("5/6") and body.contains("faltam 1"), "detalhe mostra o portão e o motivo")
	_check(String(pt._layer_label.text).contains("faltam 1"), "topo: faltam 1 pt (%s)" % pt._layer_label.text)
	_check(pt.node_visible_in_canvas(gated), "nó do portão visível ao focar")
	await _shot("t03_portao_travado.png")
	pt._select("m_fire_affinity")
	pt.buy_selected()
	await _wait(2)
	_check(ps.tree_points("mage") == 6 and pt.node_state(gated) == "available", "gastar o que falta libera a camada")
	_check(pt.layers_open("mage") == 2, "2 camadas liberadas (pips do brasão)")
	(pt.node_button(gated) as Button).pressed.emit()
	await _wait(2)
	_check(ps.get_rank(gated) == 1, "nó da nova camada compra")

# --- pan / zoom -----------------------------------------------------------------

func _check_pan_zoom() -> void:
	print("=== pan e zoom")
	var pt := _pt()
	var root_id := "m_fire_affinity"
	(pt.node_button(root_id) as Button).grab_focus()
	await _wait(6)
	var p0: Vector2 = pt.pan_offset()
	pt.pan_by(Vector2(0, -900))
	await _wait(2)
	var p1: Vector2 = pt.pan_offset()
	_check(p1.y < p0.y - 300 and (pt._tree_area.position as Vector2).is_equal_approx(p1), "pan move o quadro (%s → %s)" % [p0, p1])
	_check(not pt.node_visible_in_canvas(root_id), "depois do pan a raiz sai da área")
	# Arrastar com o mouse (eventos do quadro).
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(30, 200)
	pt._on_canvas_input(press)
	var mm := InputEventMouseMotion.new()
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT
	mm.relative = Vector2(0, 120)
	mm.position = Vector2(30, 320)
	pt._on_canvas_input(mm)
	var rel := press.duplicate()
	rel.pressed = false
	pt._on_canvas_input(rel)
	_check(absf(pt.pan_offset().y - (p1.y + 120)) < 1.0, "arrastar com o mouse move o quadro")
	# Foco recentraliza.
	var last := ""
	for pid in pt._sorted_nodes("mage"):
		last = pid
	(pt.node_button(last) as Button).grab_focus()
	await _wait(2)
	_check(pt.node_visible_in_canvas(last), "focar o último nó (Supremo) recentraliza")
	await _settle(pt)
	_check(pt.node_visible_in_canvas(last, false), "o quadro chega lá (animação)")
	await _shot("t04_supremo_focado.png")
	(pt.node_button(root_id) as Button).grab_focus()
	await _settle(pt)
	_check(pt.node_visible_in_canvas(root_id, false), "voltar o foco pra raiz traz o quadro de volta")
	# Zoom.
	var z0: float = pt.zoom_level()
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = pt._canvas.size / 2.0
	pt._on_canvas_input(wheel)
	_check(pt.zoom_level() < z0 and is_equal_approx((pt._tree_area.scale as Vector2).x, pt.zoom_level()), "roda afasta (%.2f)" % pt.zoom_level())
	await _key(KEY_EQUAL)
	_check(absf(pt.zoom_level() - z0) < 0.01, "+ aproxima de volta (%.2f)" % pt.zoom_level())
	await _pad(JOY_BUTTON_LEFT_STICK)
	_check(absf(pt.zoom_level() - pt.ZOOM_OVERVIEW) < 0.01, "L3: visão geral (%.2f)" % pt.zoom_level())
	await _wait(30)
	await _shot("t05_visao_geral.png")
	await _pad(JOY_BUTTON_LEFT_STICK)
	_check(absf(pt.zoom_level() - 1.0) < 0.01, "L3 de novo: zoom normal")
	await _wait(20)

# --- gamepad ---------------------------------------------------------------------

func _check_gamepad() -> void:
	print("=== gamepad")
	var pt := _pt()
	var ps := _ps()
	var m := _menu()
	(pt.node_button("m_fire_affinity") as Button).grab_focus()
	await _wait(2)
	var seen: Array = []
	var hidden: Array = []
	for i in 25:
		await _pad(JOY_BUTTON_DPAD_DOWN)
		var f := _focus()
		if f == null or not String(f.name).begins_with("Node_"):
			break
		var pid := String(f.name).trim_prefix("Node_")
		if not seen.has(pid):
			seen.append(pid)
		if not pt.node_visible_in_canvas(pid):
			hidden.append(pid)
	_check(seen.size() == int(ps.get_gates("mage")[-1].row), "D-pad ↓ desce todas as linhas (%d nós)" % seen.size())
	_check(hidden.is_empty(), "cada nó focado fica visível %s" % [hidden.slice(0, 3)])
	var f := _focus()
	_check(f != null and f.get_parent() == pt._slots_row, "↓ da última linha vai pra barra (%s)" % (f.name if f else "nada"))
	# ← da coluna da esquerda volta pro brasão.
	(pt.node_button("m_apprentice") as Button).grab_focus()
	await _wait(2)
	await _pad(JOY_BUTTON_DPAD_LEFT)
	_check(_focus() == pt.branch_button("mage"), "← da coluna 0 volta pro brasão")
	(pt.node_button("m_spark_study") as Button).grab_focus()
	await _wait(2)
	await _pad(JOY_BUTTON_DPAD_LEFT)
	_check(_focus() == pt.node_button("m_fire_bolt"), "← anda da passiva para a ativa central")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check(_focus() == pt.node_button("m_spark_study"), "→ volta")
	await _pad(JOY_BUTTON_B)
	_check(m.is_tab_open("talents") and paused and _focus() == pt.branch_button("mage"), "B do nó volta à classe atual e mantém a pausa")
	await _pad(JOY_BUTTON_A)
	_check(_focus() != null and pt._node_buttons.values().has(_focus()), "A na classe volta à árvore")
	await _pad(JOY_BUTTON_B)
	await _pad(JOY_BUTTON_B)
	_check(not m.is_open() and not paused, "B na lista de classes fecha e despausa")
	m.open_tab("talents")
	await _wait(3)
	await _set_points(5)
	var pid := "m_apprentice"
	(pt.node_button(pid) as Button).grab_focus()
	await _wait(2)
	var r0: int = ps.get_rank(pid)
	await _pad(JOY_BUTTON_A)
	_check(ps.get_rank(pid) == r0 + 1 and _focus() == pt.node_button(pid), "A compra e o foco fica no nó")
	await _pad(JOY_BUTTON_Y)
	_check(pt._filter_skill != "", "Y troca o filtro (%s)" % pt._filter_skill)
	pt.set_filter_skill("")
	pt._enter_place_mode("fire_bolt")
	await _wait(2)
	await _pad(JOY_BUTTON_B)
	_check(m.is_tab_open("talents") and pt._place_spell == "", "B cancela o modo de slot sem fechar")
	# Busca.
	await _key(KEY_SLASH)
	_check(_focus() == pt._search_edit, "/ foca a busca")
	pt.set_search("gelo")
	await _wait(2)
	_check(pt.current_branch() == "mage" or pt.visible_branches().has(pt.current_branch()), "busca mantém uma árvore visível")
	pt.select_branch("mage")
	await _wait(2)
	_check((pt.node_button("m_ice_lance").get_node("Match") as CanvasItem).visible and pt.node_button("m_fire_affinity").modulate.a < 0.5, "busca destaca \"gelo\" e apaga o resto")
	_check(pt.node_visible_in_canvas("m_ice_lance"), "busca leva o quadro ao 1º resultado")
	await _wait(30)
	await _shot("t06_busca.png")
	await _key(KEY_ESCAPE)
	pt.set_search("")
	await _wait(2)
	_check(m.is_tab_open("talents"), "Esc na busca não fecha o menu")

# --- barra ------------------------------------------------------------------------

func _check_place() -> void:
	print("=== colocar na barra")
	var pt := _pt()
	var ps := _ps()
	var caster := _caster()
	_check(ps.get_rank("m_fire_bolt") > 0, "Seta de Fogo comprada")
	pt._select("m_fire_bolt")
	await _wait(1)
	_check(pt._place_button.visible, "botão Colocar na barra")
	pt._place_button.pressed.emit()
	await _wait(2)
	_check(pt._place_spell == "fire_bolt" and _focus() != null and _focus().get_parent() == pt._slots_row, "modo escolher slot com foco na barra")
	(pt._slots_row.get_child(3) as Button).pressed.emit()
	await _wait(2)
	_check(caster.get_spell_id(3) == "fire_bolt" and pt._place_spell == "", "magia no slot 4")
	var b4: Button = pt._slots_row.get_child(3)
	_check((b4.get_node("Face/Key") as Label).text == InputHints.hint("cast_4"), "slot mostra a tecla (%s)" % InputHints.hint("cast_4"))
	_check(b4.tooltip_text.contains("rank"), "tooltip do slot com o rank (%s)" % b4.tooltip_text)
	ps.spell_needs_slot.emit("fire_bolt")
	await _wait(2)
	_check(pt._place_spell == "fire_bolt", "spell_needs_slot abre o modo de slot")
	pt.tab_cancel()
	await _wait(1)
	_check(pt._primary_button.tooltip_text.begins_with("Ataque:"), "bloco Ataque continua")

# --- cabe na tela -----------------------------------------------------------------

func _offscreen(n: Node, view: Rect2, out: Array) -> void:
	for c in n.get_children():
		if not (c is Control) or not (c as Control).is_visible_in_tree():
			continue
		var r := (c as Control).get_global_rect()
		if not view.grow(1.0).encloses(r):
			out.append("%s %s" % [c.name, r])
		if not (c is ScrollContainer) and not (c as Control).clip_contents:
			_offscreen(c, view, out)

## Labels sem reticências cortando texto (nome do nó, brasão, topo).
func _cut_labels(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is Label and (c as Label).is_visible_in_tree():
			var l := c as Label
			if l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING and l.clip_text:
				var font := l.get_theme_font("font")
				var w := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x if font else 0.0
				if w > l.size.x + 2.0 and l.autowrap_mode == TextServer.AUTOWRAP_OFF:
					out.append("%s '%s'" % [l.name, l.text])
		_cut_labels(c, out)

func _check_fit() -> void:
	print("=== cabe na tela")
	var m := _menu()
	var pt := _pt()
	var view := Rect2(Vector2.ZERO, Vector2(1280, 720))
	_check(root.get_visible_rect().size == view.size, "tela lógica 1280×720 (%s)" % root.get_visible_rect().size)
	var out: Array = []
	_offscreen(m.get_page("talents"), view, out)
	_check(out.is_empty(), "nada fora da tela %s" % [out.slice(0, 4)])
	_check(pt._branch_grid.get_combined_minimum_size().y <= pt._branch_scroll.size.y + 1, "16 brasões sem rolar")
	_check(pt._world_size.x <= pt._canvas.size.x + 1, "5 colunas cabem na largura do quadro (%s em %s)" % [pt._world_size.x, pt._canvas.size.x])
	var cut: Array = []
	_cut_labels(pt._canvas, cut)
	_check(cut.is_empty(), "rótulos do quadro sem corte %s" % [cut.slice(0, 3)])
	# Nome de todo nó numa linha (fonte >= NAME_MIN_FONT), sem reticências e
	# sem invadir o nó da linha de baixo.
	var long: Array = []
	var overlap: Array = []
	for id in pt.all_branches():
		pt.select_branch(id)
		await _wait(1)
		for pid in pt._node_buttons:
			var nb: Control = pt.node_button(pid)
			var nl := nb.get_node("Name") as Label
			var font := nl.get_theme_font("font")
			var fs := nl.get_theme_font_size("font_size")
			if font.get_string_size(nl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > nl.size.x - 2.0:
				long.append("%s (%d px)" % [nl.text, fs])
			var nr := Rect2(nb.position + nl.position, nl.size)
			for qid in pt._node_buttons:
				var qb: Control = pt.node_button(qid)
				if qid != pid and Rect2(qb.position, qb.size).intersects(nr):
					overlap.append("%s/%s" % [pid, qid])
	_check(long.is_empty(), "nome de todo nó cabe numa linha %s" % [long.slice(0, 6)])
	_check(overlap.is_empty(), "nome não invade outro nó %s" % [overlap.slice(0, 4)])
	pt.select_branch("mage")
	await _wait(2)
	if DisplayServer.get_name() != "headless":
		var old := DisplayServer.window_get_size()
		DisplayServer.window_set_size(Vector2i(1920, 1080))
		await _wait(10)
		_check(root.get_visible_rect().size == view.size, "1920×1080: mesma tela lógica (%s)" % root.get_visible_rect().size)
		out.clear()
		_offscreen(m.get_page("talents"), view, out)
		_check(out.is_empty(), "1920×1080: nada fora da tela %s" % [out.slice(0, 4)])
		(pt.node_button("m_ice_lance") as Button).grab_focus()
		await _wait(30)
		await _shot("t07_1920_ativa.png")
		DisplayServer.window_set_size(old)
		await _wait(10)

func _screens() -> void:
	if _shots.is_empty():
		return
	var pt := _pt()
	var ps := _ps()
	ps.reset_state()
	await _set_points(60)
	# Árvore bem avançada para a captura: tronco até o Mestre.
	for pid in pt._sorted_nodes("mage"):
		if int(ps.get_perk(pid).get("row", 0)) > 13:
			break
		for k in 2:
			if ps.can_buy(pid) and ps.points > 14:
				pt._select(pid)
				pt.buy_selected()
	await _wait(2)
	(pt.node_button("m_fire_form") as Button).grab_focus()
	await _wait(30)
	await _shot("t08_avancada.png")
	pt.select_branch("warrior")
	await _wait(2)
	(pt.branch_button("warrior") as Button).grab_focus()
	await _wait(10)
	await _shot("t09_guerreiro.png")
	pt.tab_cancel()
	_stats().level = 25
	ps.reset_state()
	await _set_points(48)
	pt.select_branch("druid")
	for key in ["path_spider_form", "path_boar_form", "path_jackal_form", "path_treant_form", "path_hellhound_form"]:
		for i in 3:
			_check(ps.buy(key), "rota de transformação " + key)
	_check(ps.buy("path_wyrm_form"), "Wyrm pelo caminho das formas")
	_check(ps.buy("path_wyrm_form_tempo"), "recarga do Wyrm")
	pt.tab_cancel()
	(pt.node_button("path_wyrm_form") as Button).grab_focus()
	await _wait(36)
	await _shot("t10_wyrm.png")
