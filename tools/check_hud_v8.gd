extends SceneTree
## Checagem do HUD da v8 (Agente H): orbes/linhas estilo Diablo, level-up sem
## janela modal (mensagem + selo de pontos) e minimapa grande sem cobrir o
## resto do HUD.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_hud_v8.gd -- --save-path=<tmp>/
##
## Opcional (sem --headless): `--shots=<pasta>` salva screenshots do HUD
## (normal, level-up com pontos pendentes, mapa grande, 1920×1080).
##
## Confere:
##  - orbe de vida/mana, arco de vigor e linha de XP seguem os sinais do
##    Stats (dano, gasto de mana/vigor, XP);
##  - level-up: mensagem "Nível N", selo com o número certo de pontos, nada
##    pausa o jogo nem abre janela; o selo some ao gastar os pontos; clicar
##    no selo abre os talentos (CharacterMenu se existir, senão PerkTree);
##  - nada do HUD se sobrepõe (orbes, selo, ouro, barra de magias, XP,
##    tracker, minimapa) e o minimapa grande não cobre nada, em 1280×720 e
##    1920×1080.
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _shots := ""

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 20000:
		printerr("check_hud_v8: tempo esgotado")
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
	await _wait(3)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(_shots.path_join(file))
	print("screenshot: ", _shots.path_join(file))

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_hud_v8: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	await _new_game("knight")
	await _check_bars()
	await _check_level_up()
	await _check_layout(Vector2i(1280, 720), "")
	await _check_layout(Vector2i(1920, 1080), "_1080")
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_hud_v8: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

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
	await _wait(2)

func _hud() -> Node:
	return _main.get_node("HUD")

func _stats() -> Node:
	return get_first_node_in_group("player").get_node("Stats")

# ---------------------------------------------------------------- barras

func _check_bars() -> void:
	print("=== barras")
	var hud := _hud()
	var st := _stats()
	_check(not hud.has_node("Root/StatsPanel"), "painel de fundo antigo (StatsPanel) removido")
	st.take_damage(30)
	await _wait(1)
	_check(int(hud.hp_orb.value) == st.hp and int(hud.hp_orb.max_value) == st.max_hp, "orbe de vida = HP (%d/%d vs %s/%s)" % [st.hp, st.max_hp, hud.hp_orb.value, hud.hp_orb.max_value])
	_check(hud.hp_orb.ratio() < 1.0, "orbe de vida baixa com dano")
	_check(String(hud.hp_orb.tooltip_text).contains("Vida %d / %d" % [st.hp, st.max_hp]), "tooltip da vida mostra os números")
	var m0: float = st.mana
	st.spend_mana(minf(10.0, st.mana))
	await _wait(1)
	_check(absf(hud.mana_orb.value - st.mana) < 1.0 and is_equal_approx(hud.mana_orb.max_value, st.max_mana), "orbe de mana = mana (%.1f/%.1f)" % [st.mana, st.max_mana])
	_check(hud.mana_orb.value < m0, "orbe de mana baixa ao gastar")
	st.spend_stamina(40.0)
	await _wait(1)
	_check(absf(hud.hp_orb.arc_value - st.stamina) < 1.0 and is_equal_approx(hud.hp_orb.arc_max, st.max_stamina), "arco de vigor = stamina (%.1f/%.1f)" % [st.stamina, st.max_stamina])
	_check(hud.hp_orb.arc_ratio() < 1.0, "arco de vigor baixa ao gastar")
	st.add_xp(30)
	await _wait(1)
	_check(int(hud.xp_line.value) == st.xp and int(hud.xp_line.max_value) == st.level * 100, "linha de XP = XP (%d / %d)" % [st.xp, st.level * 100])
	_check(hud.level_label.text == str(st.level), "selo de nível mostra o nível")
	_check(String(hud.xp_line.tooltip_text).begins_with("Nível %d" % st.level), "tooltip do XP mostra nível e XP")
	var inv: Node = get_first_node_in_group("player").get_node("Inventory")
	inv.spend_gold(7)
	await _wait(1)
	_check(hud.gold_label.text == str(inv.gold), "ouro no HUD (%s)" % hud.gold_label.text)
	st.take_damage(60)
	await _shot("hud_damaged.png")
	st.heal(9999)
	st.gain_mana(9999)
	st.gain_stamina(9999)
	await _shot("hud.png")

# ---------------------------------------------------------------- level-up

func _check_level_up() -> void:
	print("=== level-up")
	var hud := _hud()
	var st := _stats()
	var ps := _g("PerkSystem")
	# O modo de teste (data/debug.json) pode dar pontos extras: zera.
	ps.points = 0
	ps.points_changed.emit(0)
	await _wait(1)
	_check(not hud.talent_seal.visible, "sem pontos = sem selo")
	var lv0: int = st.level
	st.add_xp(st.level * 100 - st.xp)  # exatamente 1 nível
	await _wait(3)
	_check(st.level == lv0 + 1, "subiu 1 nível")
	_check(ps.points == ps.POINTS_PER_LEVEL, "PerkSystem deu %d pontos por nível (%d)" % [ps.POINTS_PER_LEVEL, ps.points])
	_check(hud.level_banner.modulate.a > 0.0, "mensagem de level-up aparece")
	_check(hud.level_banner_title.text == "Nível %d" % st.level, "mensagem diz \"Nível %d\" (%s)" % [st.level, hud.level_banner_title.text])
	_check(hud.talent_seal.visible and hud.talent_count.text == str(ps.POINTS_PER_LEVEL), "selo mostra os pontos do nível (%s)" % hud.talent_count.text)
	_check(not paused, "level-up não pausa o jogo")
	_check(_ui_pause_holders() == 0, "nenhum painel segurando a pausa")
	_check(_visible_modal() == "", "nenhuma janela modal aberta (%s)" % _visible_modal())
	_check(root.gui_get_focus_owner() == null, "level-up não rouba o foco")
	# 2 níveis de uma vez: o selo soma.
	st.add_xp(st.level * 100 - st.xp)
	await _wait(1)
	st.add_xp(st.level * 100 - st.xp)
	await _wait(3)
	_check(ps.points == 3 * ps.POINTS_PER_LEVEL and hud.talent_count.text == str(3 * ps.POINTS_PER_LEVEL), "selo acumula pontos (%s, PerkSystem %d)" % [hud.talent_count.text, ps.points])
	_check(not paused and _visible_modal() == "", "vários level-ups seguidos sem janela")
	await _wait(10)
	await _shot("levelup.png")
	# Clicar no selo abre os talentos (CharacterMenu ou PerkTree).
	var menu: Node = hud.find_character_menu()
	hud.talent_seal.pressed.emit()
	await _wait(3)
	if menu != null:
		print("  CharacterMenu encontrado: ", menu.get_path())
		_check(paused or _ui_pause_holders() > 0, "selo abre o CharacterMenu")
	else:
		var tree: Node = _main.get_node_or_null("PerkTreePanel")
		_check(tree != null and tree.is_open(), "selo abre a árvore de talentos (sem CharacterMenu)")
		await _shot("levelup_tree.png")
		if tree:
			tree.close()
	await _wait(2)
	paused = false
	# Gastar: o número cai e o selo some no fim.
	var spent := 0
	for i in 10:
		var opts: Array = ps.available_perks()
		if ps.points <= 0 or opts.is_empty():
			break
		var before: int = ps.points
		if ps.buy(String(opts[0])):
			spent += 1
			await _wait(1)
			_check((hud.talent_count.text == str(ps.points) or (ps.points == 0 and hud.talent_count.text.is_empty())) and ps.points < before, "selo atualiza ao gastar (%s)" % hud.talent_count.text)
	_check(spent > 0, "conseguiu gastar pontos")
	if ps.points > 0:  # sem talentos compráveis sobrando: zera pelo sinal
		ps.points = 0
		ps.points_changed.emit(0)
	# v9: zera também os pontos de skill (o selo pode contar os dois).
	var pst: Node = get_first_node_in_group("player").get_node("Stats")
	if int(pst.skill_points) > 0:
		pst.skill_points = 0
		pst.skills_changed.emit()
	await _wait(2)
	_check(not hud.talent_seal.visible, "selo some com 0 pontos")
	paused = false
	# Deixa 2 pontos pendentes pro layout/screenshots.
	ps.points = 2
	ps.points_changed.emit(2)
	await _wait(1)

func _ui_pause_holders() -> int:
	var up = load("res://scenes/ui/ui_pause.gd")
	up._prune()
	return up._holders.size()

## Algum CanvasLayer de painel (fora o HUD) visível? Devolve o nome.
func _visible_modal() -> String:
	var lu: Node = _main.get_node_or_null("PerkLevelUpPanel")
	if lu and lu is CanvasLayer and (lu as CanvasLayer).visible:
		return "PerkLevelUpPanel"
	for n in ["PerkTreePanel", "LootPanel"]:
		var p: Node = _main.get_node_or_null(n)
		if p and p.has_method("is_open") and p.is_open():
			return n
	return ""

# ---------------------------------------------------------------- layout

func _check_layout(res: Vector2i, suffix: String) -> void:
	print("=== layout %dx%d" % [res.x, res.y])
	var hud := _hud()
	var old_scale := root.content_scale_size
	# Tamanho lógico da tela = res (o HUD é ancorado; o stretch não esconde
	# erro de âncora). Com janela, a janela também muda (screenshot real).
	root.content_scale_size = res
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(res)
	await _wait(4)
	var view: Rect2 = hud.root_ctl.get_global_rect()
	_check(view.size.is_equal_approx(Vector2(res)), "HUD ocupa %s (%s)" % [Vector2(res), view.size])
	# Com o selo visível e o tracker aparecendo (pior caso).
	hud.talent_seal.visible = true
	hud.quest_tracker.visible = true
	await _wait(2)
	var items := {
		"orbe de vida": hud.hp_orb.get_global_rect(),
		"orbe de mana": hud.mana_orb.get_global_rect(),
		"selo de talentos": hud.talent_seal.get_global_rect().merge(hud.talent_hint.get_global_rect()),
		"ouro": hud.gold_box.get_global_rect(),
		"barra de magias": hud.spell_bar.get_global_rect(),
		"linha de XP": hud.xp_line.get_global_rect(),
		"tracker de quests": hud.quest_tracker.get_global_rect(),
		"minimapa": hud.minimap.get_global_rect(),
	}
	var names := items.keys()
	for i in names.size():
		var a: Rect2 = items[names[i]]
		_check(view.encloses(a), "%s dentro da tela (%s)" % [names[i], a])
		for j in range(i + 1, names.size()):
			var b: Rect2 = items[names[j]]
			_check(not a.intersects(b), "%s não sobrepõe %s (%s x %s)" % [names[i], names[j], a, b])
	# Selo de nível fica em cima do orbe de vida de propósito; só não pode
	# encostar no resto.
	var badge: Rect2 = hud.level_badge.get_global_rect()
	for n in names:
		if n != "orbe de vida":
			_check(not badge.intersects(items[n]), "selo de nível não sobrepõe %s" % n)
	# Mapa grande.
	var mm: Node = hud.minimap
	if not _shots.is_empty():
		# Só pro screenshot: tira a névoa em volta do player (save temporário).
		var cell := Vector2i((get_first_node_in_group("player").global_position / 32.0).floor())
		_g("MapFog").reveal(String(_g("WorldManager").current_map_id), cell, 60)
	hud.relayout_big_map()
	mm.set_mode(1)  # Minimap.Mode.BIG
	await _wait(3)
	var big: Rect2 = mm.get_global_rect()
	print("  mapa grande: ", big)
	_check(view.encloses(big), "mapa grande dentro da tela")
	_check(big.size.x >= 600.0 and big.size.y >= 400.0, "mapa grande é grande (%s)" % big.size)
	for r in hud.reserved_rects():
		_check(not big.intersects(r), "mapa grande não cobre o HUD (%s x %s)" % [big, r])
	hud.quest_tracker.visible = false
	await _shot("bigmap%s.png" % suffix)
	mm.set_mode(0)
	hud.quest_tracker.visible = not _g("QuestLog").get_active_ids().is_empty()
	await _wait(2)
	if not suffix.is_empty():
		await _shot("hud%s.png" % suffix)
	root.content_scale_size = old_scale
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(Vector2i(1280, 720))
	await _wait(3)
