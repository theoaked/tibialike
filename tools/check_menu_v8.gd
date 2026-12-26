extends SceneTree
## Checagem do menu de personagem com abas (v8, Agente M):
##  - cada atalho (I/Back, P/Start, M/R3) abre o menu na aba certa e,
##    apertado de novo, fecha; atalho de outra aba com o menu aberto troca;
##  - trocar de aba por Q/E e LB/RB (eventos simulados) e por clique; Esc/B
##    fecham; o menu pausa e despausa via UIPause; não abre por cima da loja;
##  - API: `CharacterMenu.open_at(id)`, `open_tab`, grupo `character_menu`,
##    compat dos painéis antigos (InventoryPanel.open/close/is_open,
##    PerkTree.open, WorldMap.open/toggle, EventBus.perk_tree_requested);
##  - inventário: lista, ordena, filtra, equipa, desequipa, usa poção, solta
##    (com confirmação; item de missão não sai), Enter/A = ação principal,
##    clique de mouse só seleciona, duplo clique usa; o boneco reflete o
##    equipamento;
##  - aba Skills mostra os valores reais do Stats; aba Missões lista a quest;
##  - loja e saque continuam funcionando (usam ItemButton/ItemDetails);
##  - Esc nos talentos em modo "escolher slot" só cancela o modo.
## Com janela (sem --headless) e `-- --shots=<pasta>` salva um print de cada
## aba em 1280×720.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_menu_v8.gd -- --save-path=<tmp>/
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _shots := ""
var UIPauseS: Script

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 100000:
		printerr("check_menu_v8: tempo esgotado")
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
		printerr("check_menu_v8: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	UIPauseS = load("res://scenes/ui/ui_pause.gd")
	await _new_game("knight")
	await _check_shortcuts()
	await _check_tab_switch()
	await _check_api()
	await _check_inventory()
	await _check_skills()
	await _check_talents_cancel()
	await _check_quests()
	await _check_shop_and_loot()
	await _screenshots()
	_g("SaveSystem").delete_save()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_menu_v8: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- util --------------------------------------------------------------------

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
	await _wait(4)
	_unpause()

func _unpause() -> void:
	var lu: Node = _main.get_node_or_null("PerkLevelUpPanel") if is_instance_valid(_main) else null
	if lu and lu.has_method("close"):
		if lu.get("_pending") != null:
			lu._pending = false
		lu.close()
	paused = false

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _menu() -> Node:
	return get_first_node_in_group("character_menu")

func _inv_panel() -> Node:
	return _main.get_node("InventoryPanel")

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

func _holds(n: Node) -> bool:
	return UIPauseS.holds(n)

# --- atalhos -----------------------------------------------------------------

func _check_shortcuts() -> void:
	print("=== atalhos")
	var m := _menu()
	_check(m != null, "menu no grupo character_menu")
	if m == null:
		return
	_check(m.get_parent() == _main.get_node("HUD"), "menu instanciado no HUD")
	await _wait(2)
	for id in ["inventory", "talents", "skills", "map", "quests"]:
		_check(m.has_tab(id), "aba %s registrada" % id)
	_check(InputMap.has_action("menu_tab_prev") and InputMap.has_action("menu_tab_next"), "ações menu_tab_prev/next existem")
	_check(not paused and not m.is_open(), "jogo rodando, menu fechado")
	var cases := [
		[KEY_I, JOY_BUTTON_BACK, "inventory", "I / Back"],
		[KEY_P, JOY_BUTTON_START, "talents", "P / Start"],
		[KEY_M, JOY_BUTTON_RIGHT_STICK, "map", "M / R3"],
	]
	for c in cases:
		await _key(c[0])
		_check(m.is_tab_open(c[2]), "%s (teclado) abre na aba %s (está em '%s')" % [c[3], c[2], m.current_tab()])
		_check(paused and _holds(m), "%s: jogo pausado pelo menu" % c[3])
		await _key(c[0])
		_check(not m.is_open() and not paused, "%s de novo fecha e despausa" % c[3])
		await _pad(c[1])
		_check(m.is_tab_open(c[2]), "%s (controle) abre na aba %s" % [c[3], c[2]])
		await _pad(c[1])
		_check(not m.is_open() and not paused, "%s (controle) de novo fecha" % c[3])
	# Atalho de outra aba com o menu aberto: troca (não fecha).
	await _key(KEY_I)
	await _key(KEY_P)
	_check(m.is_tab_open("talents"), "P com o inventário aberto troca para Talentos")
	await _key(KEY_M)
	_check(m.is_tab_open("map"), "M com o menu aberto troca para o Mapa")
	await _key(KEY_ESCAPE)
	_check(not m.is_open() and not paused, "Esc fecha e despausa")
	await _key(KEY_I)
	await _pad(JOY_BUTTON_B)
	_check(not m.is_open() and not paused, "B fecha e despausa")

func _check_tab_switch() -> void:
	print("=== trocar aba")
	var m := _menu()
	m.open_tab("inventory")
	await _wait(2)
	var order := ["inventory", "talents", "skills", "map", "quests"]
	for i in range(1, order.size()):
		await _key(KEY_E)
		_check(m.current_tab() == order[i], "E → %s (está em %s)" % [order[i], m.current_tab()])
	await _key(KEY_E)
	_check(m.current_tab() == "inventory", "E na última aba volta para a primeira")
	await _key(KEY_Q)
	_check(m.current_tab() == "quests", "Q na primeira vai para a última")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	_check(m.current_tab() == "inventory", "RB → próxima aba")
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	_check(m.current_tab() == "quests", "LB → aba anterior")
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	_check(m.current_tab() == "map", "LB de novo → Mapa")
	# Clique na aba.
	var btn: Button = m._buttons["skills"]
	btn.pressed.emit()
	await _wait(2)
	_check(m.current_tab() == "skills", "clique na aba Skills")
	_check(paused and _holds(m), "trocar de aba mantém a pausa")
	_check(m.get_page("skills").visible and not m.get_page("map").visible, "só a página da aba atual aparece")
	m.close()
	await _wait(2)
	_check(not paused, "fechar despausa")

func _check_api() -> void:
	print("=== API")
	var m := _menu()
	var cm: Script = load("res://scenes/ui/character_menu.gd")
	_check(cm.instance() == m, "CharacterMenu.instance()")
	_check(cm.open_at("skills") and m.is_tab_open("skills"), "CharacterMenu.open_at(\"skills\")")
	_check(cm.open_at("talents") and m.is_tab_open("talents"), "open_at troca de aba com o menu aberto")
	_check(not m.open_tab("nao_existe"), "aba inexistente: false")
	m.close()
	await _wait(2)
	# Painéis antigos (compat).
	var ip := _inv_panel()
	ip.open()
	await _wait(2)
	_check(m.is_tab_open("inventory") and ip.is_open(), "InventoryPanel.open() abre a aba")
	ip.close()
	await _wait(2)
	_check(not m.is_open() and not paused, "InventoryPanel.close() fecha o menu")
	var pt: Node = _main.get_node_or_null("PerkTreePanel")
	_check(pt != null, "PerkTreePanel existe")
	if pt:
		pt.open("")
		await _wait(2)
		_check(m.is_tab_open("talents") and pt.is_open(), "PerkTree.open() abre Talentos")
		pt.close()
		await _wait(2)
	_g("EventBus").perk_tree_requested.emit("")
	await _wait(2)
	_check(m.is_tab_open("talents"), "EventBus.perk_tree_requested abre Talentos")
	m.close()
	var wm: Node = _main.get_node("HUD/WorldMap")
	wm.toggle()
	await _wait(2)
	_check(m.is_tab_open("map") and wm.is_open(), "WorldMap.toggle() abre o Mapa")
	_check(wm._tex != null, "mapa preparado")
	wm.toggle()
	await _wait(2)
	_check(not m.is_open() and not paused, "WorldMap.toggle() de novo fecha")
	# Não abre por cima de outro modal.
	_g("EventBus").shop_requested.emit("general_store")
	await _wait(2)
	var sp: Node = _main.get_node("ShopPanel")
	_check(sp.visible, "loja aberta")
	await _key(KEY_I)
	_check(not m.is_open(), "I com a loja aberta não abre o menu")
	_check(not cm.open_at("inventory"), "open_at com a loja aberta: false")
	sp._close()
	await _wait(2)
	_check(not paused, "loja fechada, jogo rodando")

func _right_stick(y: float) -> void:
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_RIGHT_Y
	motion.axis_value = y
	Input.parse_input_event(motion)
	await _wait(4)

func _check_item_scroll(details: Node, panel: String) -> void:
	var focus := root.gui_get_focus_owner()
	var item: String = details.current_item()
	var body: RichTextLabel = details._text
	var bar := body.get_v_scroll_bar()
	body.text += "\nLinha de descrição adicional.".repeat(40)
	await _wait(4)
	_check(paused and bar.is_visible_in_tree(), panel + " tem descrição longa durante a pausa")
	await _right_stick(0.1)
	_check(bar.value == 0, panel + " ignora pequenas oscilações")
	await _right_stick(1.0)
	await _right_stick(0.0)
	var down := bar.value
	_check(down > 0, panel + " rola para baixo")
	await _wait(3)
	_check(bar.value == down, panel + " para ao soltar o analógico")
	await _right_stick(-1.0)
	await _right_stick(0.0)
	_check(bar.value < down, panel + " rola para cima")
	_check(root.gui_get_focus_owner() == focus and details.current_item() == item, panel + " mantém foco e item")
	bar.value = bar.max_value - bar.page - 1
	await _right_stick(1.0)
	await _right_stick(0.0)
	_check(is_equal_approx(bar.value, bar.max_value - bar.page), panel + " chega ao fim do texto")
	await _shot("rolagem_%s.png" % panel)
	details.show_item("iron_helmet")
	_check(bar.value == 0, panel + " reinicia a descrição de outro item")
	details.show_item(item)

# --- inventário --------------------------------------------------------------

func _row_for(ip: Node, item_id: String) -> Button:
	for b in ip._list.get_children():
		if b is Button and String(b.get("item_id")) == item_id:
			return b
	return null

func _check_inventory() -> void:
	print("=== inventário")
	var m := _menu()
	var p := _player()
	var inv: Node = p.get_node("Inventory")
	var eq: Node = p.get_node("Equipment")
	var stats: Node = p.get_node("Stats")
	for id in ["health_potion", "health_potion", "chain_mail", "wolf_pelt", "wolf_pelt", "sealed_letter", "iron_helmet", "legend_thornfang"]:
		inv.add_item(id, 1)
	var ip := _inv_panel()
	m.open_tab("inventory")
	await _wait(3)
	var entries: Array = ip.list_entries()
	_check(entries.size() >= 6, "lista com os itens (%d)" % entries.size())
	_check(_row_for(ip, "chain_mail") != null, "linha da Cota de Malha")
	var row := _row_for(ip, "health_potion")
	_check(row != null and row.find_children("*", "TextureRect", true, false).size() > 0, "linha tem ícone")
	var labels: Array = row.find_children("*", "Label", true, false) if row else []
	var count_ok := false
	var color_ok := false
	for l: Label in labels:
		if l.text == "x2":
			count_ok = true
		if l.text == String(_g("ItemDB").get_item("health_potion")["name"]):
			color_ok = l.get_theme_color("font_color") == Color(_g("ItemDB").tier_color("health_potion"))
	_check(count_ok, "linha mostra a quantidade (x2)")
	_check(color_ok, "nome na cor da raridade")
	var leg := _row_for(ip, "legend_thornfang")
	var leg_name_col := Color()
	if leg:
		for l: Label in leg.find_children("*", "Label", true, false):
			if l.text == String(_g("ItemDB").get_item("legend_thornfang")["name"]):
				leg_name_col = l.get_theme_color("font_color")
	_check(leg_name_col == Color(_g("ItemDB").tier_color("legend_thornfang")), "lendário com a cor de lendário")
	# Ordenar / filtrar.
	ip.set_sort("name")
	await _wait(2)
	var names: Array[String] = []
	for e: Dictionary in ip.list_entries():
		names.append(String(_g("ItemDB").get_item(e["item_id"]).get("name", "")))
	var sorted := names.duplicate()
	sorted.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) < 0)
	_check(names == sorted, "ordenar por nome")
	ip.set_sort("value")
	var vals: Array[int] = []
	for e: Dictionary in ip.list_entries():
		vals.append(int(_g("ItemDB").get_item(e["item_id"]).get("value", 0)))
	var vs := vals.duplicate()
	vs.sort()
	vs.reverse()
	_check(vals == vs, "ordenar por valor")
	var before: String = ip.sort_mode
	await _pad(JOY_BUTTON_Y)
	_check(ip.sort_mode != before, "Y troca a ordenação")
	ip.set_sort("type")
	ip.set_filter("equip")
	await _wait(2)
	var all_eq := true
	for e: Dictionary in ip.list_entries():
		all_eq = all_eq and _g("ItemDB").is_equipable(e["item_id"])
	_check(all_eq and ip.list_entries().size() >= 3, "filtro Equipáveis")
	ip.set_filter("use")
	var all_use := true
	var ids_use: Array = []
	for e: Dictionary in ip.list_entries():
		ids_use.append(e["item_id"])
		all_use = all_use and not (_g("ItemDB").get_item(e["item_id"]).get("use_effect", {}) as Dictionary).is_empty()
	_check(all_use and ids_use.has("health_potion"), "filtro Consumíveis (%s)" % [ids_use])
	ip.set_filter("quest")
	_check(ip.list_entries().size() == 1, "filtro Missão")
	ip.set_filter("all")
	await _wait(2)
	# Equipar pelo botão de ação.
	var old_armor: String = eq.get_item("armor")
	row = _row_for(ip, "chain_mail")
	row.grab_focus()
	await _wait(2)
	_check(ip.selected_item() == "chain_mail", "foco seleciona a linha")
	_check(ip.details.current_item() == "chain_mail", "detalhes mostram o selecionado")
	await _check_item_scroll(ip.details, "inventário")
	_check(ip._use_btn.text == "Equipar", "botão de ação = Equipar")
	ip.use_selected()
	await _wait(3)
	_check(eq.get_item("armor") == "chain_mail", "equipou a Cota de Malha")
	_check(ip.doll_equipment().get("armor", "") == "chain_mail", "boneco veste a armadura")
	var slot_btn: Button = ip._equip_buttons["armor"]
	_check(slot_btn.icon != null and String(slot_btn.get("item_id")) == "chain_mail", "slot Armadura com o ícone")
	if not old_armor.is_empty():
		_check(inv.count_item(old_armor) >= 1, "armadura antiga voltou à mochila")
	# Elmo por Enter (ação principal no foco).
	row = _row_for(ip, "iron_helmet")
	row.grab_focus()
	await _wait(2)
	await _key(KEY_ENTER)
	await _wait(2)
	_check(eq.get_item("helmet") == "iron_helmet", "Enter na linha equipa o elmo")
	_check(ip.doll_equipment().get("helmet", "") == "iron_helmet", "boneco com o elmo")
	# Desequipar pelo slot do boneco (A no slot).
	var helm_btn: Button = ip._equip_buttons["helmet"]
	helm_btn.grab_focus()
	await _wait(2)
	_check(ip._use_btn.text == "Desequipar", "slot do boneco: ação = Desequipar")
	await _pad(JOY_BUTTON_A)
	await _wait(2)
	_check(eq.get_item("helmet") == "" and inv.count_item("iron_helmet") == 1, "A no slot desequipa o elmo")
	_check(ip.doll_equipment().get("helmet", "") == "", "boneco sem elmo")
	# Usar poção (clique só seleciona; duplo clique usa).
	stats.take_damage(60)
	var hp0: int = stats.hp
	row = _row_for(ip, "health_potion")
	var center: Vector2 = row.get_global_rect().get_center()
	await _click(center, false)
	_check(ip.selected_item() == "health_potion", "clique seleciona a poção")
	_check(inv.count_item("health_potion") == 2 and stats.hp == hp0, "clique simples não usa")
	await _click(center, true)
	_check(inv.count_item("health_potion") == 1, "duplo clique usa a poção")
	_check(stats.hp > hp0, "poção curou (%d → %d)" % [hp0, stats.hp])
	# Soltar com confirmação.
	row = _row_for(ip, "wolf_pelt")
	row.grab_focus()
	await _wait(2)
	await _pad(JOY_BUTTON_X)
	_check(inv.count_item("wolf_pelt") == 2, "X 1ª vez só pede confirmação")
	_check(ip._drop_btn.text.begins_with("Confirmar"), "botão Soltar pede confirmação")
	await _pad(JOY_BUTTON_X)
	await _wait(2)
	_check(inv.count_item("wolf_pelt") == 0, "X 2ª vez solta a pilha")
	var found := false
	for n in _g("WorldManager").get_current_map().get_children():
		if n.get("item_id") == "wolf_pelt" and int(n.get("count")) == 2:
			found = true
			var pc: Vector2i = _g("Grid").world_to_cell(n.global_position)
			_check(pc != _g("Grid").world_to_cell(_player().global_position), "item solto num tile vizinho")
	_check(found, "pilha solta no chão do mapa (x2)")
	row = _row_for(ip, "sealed_letter")
	row.grab_focus()
	await _wait(2)
	_check(ip._drop_btn.disabled, "item de missão: Soltar desabilitado")
	ip.drop_selected(true)
	await _wait(2)
	_check(inv.count_item("sealed_letter") == 1, "item de missão não sai")
	m.close()
	await _wait(2)
	_check(not paused, "fechar o inventário despausa")

func _click(pos: Vector2, double: bool) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = pos
		ev.global_position = pos
		ev.pressed = pressed
		ev.double_click = double and pressed
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(ev, true)
		await process_frame
	await _wait(3)

# --- skills ------------------------------------------------------------------

func _check_skills() -> void:
	print("=== skills")
	# v9 (Agente U): a aba virou a DISTRIBUIÇÃO das 10 skills (o teste
	# completo — gastar ponto, arquétipo, teclado/gamepad — está em
	# tools/check_ui_v9.gd). Aqui só a integração com o menu.
	var m := _menu()
	m.open_tab("skills")
	await _wait(3)
	var tab: Node = m.get_provider("skills")
	_check(tab != null and m.is_tab_open("skills"), "aba Skills abre")
	_check(tab._rows.size() == 10, "aba Skills lista as 10 skills (%d)" % tab._rows.size())
	var stats: Node = _player().get_node("Stats")
	var pts = stats.get("skill_points")
	_check((tab._points_label as Label).text == "Pontos de skill: %d" % (int(pts) if pts != null else 0), "pontos de skill no topo")
	_check(root.gui_get_focus_owner() != null and tab.is_ancestor_of(root.gui_get_focus_owner()), "foco dentro da aba Skills")
	m.close()
	await _wait(2)

func _check_talents_cancel() -> void:
	print("=== talentos: Esc no modo de slot")
	var m := _menu()
	var pt: Node = _main.get_node("PerkTreePanel")
	var known: Array = _g("PerkSystem").known_spells()
	var sid := String(known[0]) if not known.is_empty() else "magic_bolt"
	pt.open(sid)
	await _wait(2)
	_check(m.is_tab_open("talents") and pt._place_spell == sid, "abre Talentos em modo escolher slot")
	await _key(KEY_ESCAPE)
	_check(m.is_tab_open("talents") and pt._place_spell == "", "Esc cancela só o modo (menu segue aberto)")
	await _key(KEY_ESCAPE)
	_check(not m.is_open(), "Esc de novo fecha")
	await _wait(2)

func _check_quests() -> void:
	print("=== missões")
	var m := _menu()
	_g("QuestLog").start_quest("rat_problem")
	m.open_tab("quests")
	await _wait(3)
	var tab: Node = m.get_provider("quests")
	_check(tab.quest_ids().has("rat_problem"), "missão ativa na lista")
	_check(tab._title.text == String(_g("QuestDB").get_quest("rat_problem")["name"]), "detalhes da missão")
	m.close()
	await _wait(2)

# --- loja e saque ------------------------------------------------------------

func _check_shop_and_loot() -> void:
	print("=== loja e saque")
	var inv: Node = _player().get_node("Inventory")
	inv.add_item("bone", 3)
	inv.gold += 500
	var sp: Node = _main.get_node("ShopPanel")
	_g("EventBus").shop_requested.emit("general_store")
	await _wait(3)
	_check(sp.visible and paused, "loja abre e pausa")
	var btns: Array = sp.find_children("*", "ItemButton", true, false)
	_check(btns.size() > 0, "loja com ItemButtons (%d)" % btns.size())
	var bones: int = inv.count_item("bone")
	var gold0: int = inv.gold
	var sold := false
	for b in btns:
		if String(b.get("item_id")) == "bone" and String(b.text).begins_with("Vender"):
			b.grab_focus()
			await _wait(2)
			_check(sp.details.current_item() == "bone", "detalhes da loja seguem o foco")
			await _check_item_scroll(sp.details, "loja")
			b.pressed.emit()
			sold = true
			break
	await _wait(3)
	_check(sold and inv.count_item("bone") == bones - 1 and inv.gold > gold0, "vender 1 osso")
	var bought := false
	for b in sp.find_children("*", "ItemButton", true, false):
		if String(b.text).begins_with("Comprar") and not b.disabled:
			var id := String(b.get("item_id"))
			var c0: int = inv.count_item(id)
			b.pressed.emit()
			await _wait(3)
			bought = inv.count_item(id) == c0 + 1
			break
	_check(bought, "comprar 1 item")
	sp._close()
	await _wait(2)
	_check(not paused, "loja fecha e despausa")
	# Saque.
	var c: Node2D = (load("res://scenes/combat/corpse.tscn") as PackedScene).instantiate()
	c.mob_id = "orc"
	c.loot = [{"item_id": "health_potion", "count": 2}, {"item_id": "orc_tusk", "count": 1}]
	var map: Node2D = _g("WorldManager").get_current_map()
	c.position = map.to_local(_player().global_position + Vector2(32, 0))
	map.add_child(c)
	await _wait(2)
	var lp: Node = _main.get_node_or_null("LootPanel")
	_check(lp != null, "LootPanel existe")
	var other := c.duplicate() as Node2D
	other.loot = [{"item_id": "health_potion", "count": 1}, {"item_id": "orc_tusk", "count": 1}]
	map.add_child(other)
	var nearby := c.duplicate() as Node2D
	nearby.position += Vector2(32, 0)
	nearby.loot = [{"item_id": "health_potion", "count": 1}]
	map.add_child(nearby)
	if lp:
		var pots: int = inv.count_item("health_potion")
		lp.open(c)
		await _wait(3)
		_check(lp.visible and paused, "saque abre e pausa")
		await _check_item_scroll(lp.details, "saque")
		_check(lp.find_children("*", "ItemButton", true, false).size() >= 2, "saque com ItemButtons")
		await _key(KEY_I)
		_check(not _menu().is_open(), "I com o saque aberto não abre o menu")
		_check(lp.list.get_child_count() == 4, "saque reúne apenas corpos do mesmo tile")
		lp.list.get_child(2).get_child(-1).pressed.emit()
		await _wait(2)
		_check(other.loot.size() == 1 and c.loot.size() == 2, "pegar individual usa o corpo correto")
		lp._on_take_all()
		await _wait(3)
		_check(inv.count_item("health_potion") == pots + 3 and inv.count_item("orc_tusk") >= 2, "pegar tudo dos dois corpos")
		_check(c.is_empty() and other.is_empty() and not nearby.is_empty(), "saque preserva o tile vizinho")
		lp.close()
		await _wait(2)
		_check(not paused, "saque fecha e despausa")
	# Inventário depois de loja/saque continua certo.
	_menu().open_tab("inventory")
	await _wait(3)
	_check(_row_for(_inv_panel(), "orc_tusk") != null, "inventário mostra o item saqueado")
	_menu().close()
	await _wait(2)

# --- screenshots ---------------------------------------------------------------

func _shot(file: String) -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	await _wait(6)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(_shots.path_join(file))
	print("screenshot: ", _shots.path_join(file), " ", img.get_size())

func _screenshots() -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	print("=== screenshots")
	var p := _player()
	var inv: Node = p.get_node("Inventory")
	var eq: Node = p.get_node("Equipment")
	for id in ["iron_shield", "iron_helmet", "mana_potion", "small_health_potion", "spider_silk", "elven_bow", "plate_armor", "legend_dawn_aegis"]:
		inv.add_item(id, 2 if id.ends_with("potion") else 1)
	for i in inv.slots.size():
		var s: Dictionary = inv.slots[i]
		if not s.is_empty() and String(s["item_id"]) in ["iron_shield", "iron_helmet"]:
			eq.equip_from_inventory(i)
	p.get_node("Stats").add_xp(450)
	await _wait(3)
	_unpause()
	var m := _menu()
	var ip := _inv_panel()
	for tab in ["inventory", "talents", "skills", "map", "quests"]:
		m.open_tab(tab)
		if tab == "inventory":
			await _wait(3)
			var r := _row_for(ip, "chain_mail") if _row_for(ip, "chain_mail") else _row_for(ip, "health_potion")
			if r:
				r.grab_focus()
		await _shot("menu_%s.png" % tab)
	m.close()
	await _wait(3)
