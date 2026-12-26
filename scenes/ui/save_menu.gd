extends CanvasLayer
## O mesmo seletor atende à abertura do jogo e ao menu de pausa.

const TITLE_FONT := preload("res://assets/ui/fonts/Jacquard24-Regular.ttf")
const BODY_FONT := preload("res://assets/ui/fonts/Jersey10-Regular.ttf")
const GOLD := Color("ffda87")
const IVORY := Color("fff0cb")
const MUTED := Color("b9c6c9")
const TITLE_SCENE := "res://scenes/ui/start_menu.tscn"

@export var startup := false
var _panel := VBoxContainer.new()
var _back: Callable
var _busy := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 90
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color("07101dca")
	add_child(shade)
	if startup:
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var valley := TextureRect.new()
		valley.texture = load("res://assets/ui/textures/title_valley.png")
		valley.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		valley.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		valley.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(valley)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	if startup:
		center.anchor_right = 0.42
	add_child(center)
	_panel.add_theme_constant_override("separation", 12)
	center.add_child(_panel)
	if startup:
		_title()
	else:
		hide()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if not _busy and _back.is_valid():
			GameAudio.ui("back")
			_back.call()

func _page(back: Callable) -> void:
	_back = back
	for child in _panel.get_children():
		_panel.remove_child(child)
		child.queue_free()
	_panel.custom_minimum_size.x = 330

func _label(value: String, size: int, color: Color, title := false, parent: Control = null) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", TITLE_FONT if title else BODY_FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color("060c16"))
	label.add_theme_constant_override("shadow_offset_y", 4 if title else 2)
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("outline_size", 4 if title else 2)
	label.add_theme_color_override("font_outline_color", Color("06101e"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent else _panel).add_child(label)
	return label

func _ornament() -> void:
	var rule := Control.new()
	rule.custom_minimum_size.y = 18
	_panel.add_child(rule)
	rule.draw.connect(func():
		var mid := Vector2(floorf(rule.size.x / 2), 9)
		for side in [-1, 1]:
			rule.draw_line(mid + Vector2(19 * side, 0), mid + Vector2(140 * side, 0), Color("ab8152"), 1)
			rule.draw_rect(Rect2(mid + Vector2(13 * side - 1, -1), Vector2(3, 3)), GOLD)
		var diamond := PackedVector2Array([mid + Vector2(0,-8), mid + Vector2(7,0), mid + Vector2(0,8), mid + Vector2(-7,0)])
		rule.draw_colored_polygon(diamond, GOLD)
		rule.draw_rect(Rect2(mid - Vector2(2,2), Vector2(4,4)), Color("973a25"))
	)

func _heading(value: String) -> void:
	_label(value, 60, GOLD, true)
	_ornament()

func _button(caption: String, action: Callable, disabled := false, parent: Control = null) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size.y = 54
	b.disabled = disabled
	b.add_theme_font_override("font", BODY_FONT)
	b.add_theme_font_size_override("font_size", 32)
	b.add_theme_color_override("font_color", IVORY)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_focus_color", GOLD)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("091727ed") if state == "normal" else Color("23374b")
		if state == "disabled":
			style.bg_color = Color("071220ed")
		var highlight: bool = state in ["hover", "pressed", "focus"]
		style.border_color = GOLD if highlight else Color("796348")
		style.set_border_width_all(2 if highlight else 1)
		style.set_corner_radius_all(3)
		style.draw_center = state != "focus"
		b.add_theme_stylebox_override(state, style)
	b.pressed.connect(action)
	(parent if parent else _panel).add_child(b)
	return b

func _title() -> void:
	GameAudio.set_ambience("forest")
	_page(Callable())
	var logo := _label("Reinos\nPartidos", 108, GOLD, true)
	logo.add_theme_constant_override("line_spacing", -33)
	_ornament()
	var new_game := _button("Novo jogo", _launch.bind(0))
	var load_game := _button("Carregar", open_slots.bind(false))
	_button("Áudio", _audio_options)
	_button("Sair", GameAudio.quit_game)
	var found := false
	for slot in range(1, SaveSystem.SLOT_COUNT + 1):
		if SaveSystem.has_save(slot):
			found = true
	load_game.disabled = not found
	UIFocus.grab_deferred(load_game if found else new_game)

func open_pause() -> void:
	GameAudio.ui("page")
	show()
	UIPause.acquire(self)
	_page(_resume)
	_heading("Jogo pausado")
	UIFocus.grab_deferred(_button("Continuar", _resume))
	_button("Salvar jogo", open_slots.bind(true))
	_button("Carregar", open_slots.bind(false))
	_button("Opções", _options)
	_button("Menu inicial", _confirm.bind("Voltar ao início?", "O progresso não salvo será perdido.", "Voltar ao início", _return_to_title, open_pause))

func _row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_panel.add_child(row)
	var label := _label(title, 28, IVORY, false, row)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row

func _option_button(row: HBoxContainer, text: String, action: Callable, width: int) -> Button:
	var b := _button(text, action, false, row)
	b.custom_minimum_size = Vector2(width, 46)
	b.add_theme_font_size_override("font_size", 26)
	return b

func _options() -> void:
	_page(open_pause)
	_panel.custom_minimum_size.x = 544
	_heading("Opções")
	var cross := _option_button(_row("Mostrar mira"), "", _toggle_crosshair, 210)
	cross.name = "Crosshair"
	UIFocus.grab_deferred(cross)
	var row := _row("Multiplicador de XP")
	_option_button(row, "−", _change_xp.bind(-1), 50).name = "LessXP"
	var rate := _label("", 32, GOLD, false, row)
	rate.name = "Rate"
	rate.custom_minimum_size.x = 94
	_option_button(row, "+", _change_xp.bind(1), 50).name = "MoreXP"
	_label("", 22, MUTED).name = "Example"
	_button("Áudio", _audio_options)
	if DebugMode.enabled():
		_ornament()
		_option_button(_row("Godmode  (F12)"), "", _toggle_godmode, 210).name = "Godmode"
		_label("Imortalidade, mana e vigor infinitos e abate em um golpe.", 22, MUTED)
		_button("Recursos de teste", _resources)
	_button("Voltar", open_pause)
	_update_options()

func _audio_options() -> void:
	var back := _title if startup else _options
	_page(back)
	_panel.custom_minimum_size.x = 445
	_heading("Áudio")
	var names := {"master": "Geral", "effects": "Efeitos", "interface": "Menus", "ambience": "Ambiente"}
	for key in names:
		var row := _row(names[key])
		var less := _option_button(row, "−", _change_volume.bind(key, -5), 50)
		less.name = "Less_" + key
		if key == "master":
			UIFocus.grab_deferred(less)
		var value := _label("%d%%" % GameOptions.volumes[key], 30, GOLD, false, row)
		value.custom_minimum_size.x = 82
		value.name = "Value_" + key
		_option_button(row, "+", _change_volume.bind(key, 5), 50).name = "More_" + key
	_label("", 22, MUTED).name = "AudioStatus"
	_button("Voltar", back)

func _change_volume(key: String, step: int) -> void:
	GameOptions.volumes[key] = clampi(GameOptions.volumes[key] + step, 0, 100)
	_panel.find_child("Value_" + key, true, false).text = "%d%%" % GameOptions.volumes[key]
	var saved := GameOptions.save_preferences()
	_panel.get_node("AudioStatus").text = "" if saved else "Não foi possível salvar as preferências."
	if key == "effects":
		GameAudio.play_fx("swing", -4)

func _update_options() -> void:
	_panel.find_child("Crosshair", true, false).text = "Sim" if GameOptions.show_crosshair else "Não"
	_panel.find_child("Rate", true, false).text = GameOptions.rate_label()
	_panel.get_node("Example").text = "A cada 100 XP de combate e missões, você recebe %d XP." % roundi(100 * GameOptions.xp_multiplier)
	var god := _panel.find_child("Godmode", true, false)
	if god:
		god.text = "Ligado" if DebugMode.godmode else "Desligado"
		god.modulate = Color("98ffbc") if DebugMode.godmode else Color.WHITE

func _toggle_crosshair() -> void:
	GameOptions.show_crosshair = not GameOptions.show_crosshair
	_save_options()

func _change_xp(step: int) -> void:
	var index := GameOptions.XP_RATES.find(GameOptions.xp_multiplier)
	GameOptions.xp_multiplier = GameOptions.XP_RATES[clampi(index + step, 0, GameOptions.XP_RATES.size() - 1)]
	_save_options()

func _save_options() -> void:
	_update_options()
	if not GameOptions.save_preferences():
		_panel.get_node("Example").text = "Não foi possível gravar as preferências em disco."

func _toggle_godmode() -> void:
	DebugMode.toggle_godmode()
	_update_options()

func _resources() -> void:
	_page(_options)
	_panel.custom_minimum_size.x = 680
	_heading("Recursos de teste")
	_label("Escolha quanto adicionar. Os valores entram no próximo save.", 23, MUTED)
	for category in ["Ouro", "Skills", "Talentos", "Níveis"]:
		var row := _row(category)
		row.get_child(0).name = category
		var amounts := [1, 5, 10, 50]
		if category == "Ouro":
			amounts = [100, 1000, 10000, 100000]
		elif category == "Níveis":
			amounts = [1, 5, 10, 25]
		for amount in amounts:
			var b := _option_button(row, "+%d" % amount, _grant.bind(category, amount), 104)
			b.name = category + str(amount)
	_ornament()
	_button("Adicionar itens lendários", _grant.bind("Lendários", 0))
	_label("", 24, GOLD).name = "Result"
	_button("Voltar", _options)
	_update_totals()
	UIFocus.focus_first(_panel)

func _update_totals() -> void:
	var player := get_tree().get_first_node_in_group("player")
	_panel.find_child("Ouro", true, false).text = "Ouro   %d" % player.inventory.gold
	_panel.find_child("Skills", true, false).text = "Skills livres   %d" % player.stats.skill_points
	_panel.find_child("Talentos", true, false).text = "Talentos livres   %d" % PerkSystem.points
	_panel.find_child("Níveis", true, false).text = "Nível   %d" % player.stats.level

func _grant(category: String, amount: int) -> void:
	var main := get_tree().current_scene
	var player := get_tree().get_first_node_in_group("player")
	match category:
		"Ouro": main.debug_grant(player, amount, 0)
		"Skills": main.debug_grant(player, 0, 0, amount)
		"Talentos": main.debug_grant(player, 0, amount)
		"Níveis": main.debug_add_levels(player, amount)
		"Lendários": amount = main.debug_grant_legendaries(player)
	_panel.get_node("Result").text = "%s  +%d" % [category, amount]
	_update_totals()

func _resume() -> void:
	hide()
	UIPause.release(self)

func _return_to_title() -> void:
	get_tree().change_scene_to_file(TITLE_SCENE)

func open_slots(saving: bool) -> void:
	if not startup:
		show()
		UIPause.acquire(self)
	_page(_title if startup else open_pause)
	_panel.custom_minimum_size.x = 456
	_heading("Salvar jogo" if saving else "Carregar jogo")
	var focus: Button
	for slot in range(1, SaveSystem.SLOT_COUNT + 1):
		var exists := SaveSystem.has_save(slot)
		var data := SaveSystem.read_slot(slot) if exists else {}
		var valid := not data.is_empty()
		var b := _button("", _select.bind(slot, saving), not saving and not valid)
		b.name = "Slot%d" % slot
		b.custom_minimum_size.y = 94
		var number := _label("%02d" % slot, 42, GOLD if valid else MUTED, true, b)
		number.position = Vector2(4, 19)
		number.size = Vector2(70, 52)
		var summary := "Arquivo inválido" if exists else "Espaço vazio"
		var details := "Disponível para salvar" if saving else "Sem partida disponível"
		if valid:
			var hero := PlayerClassDB.archetype_name(String(data.get("class", "")))
			var level := int(data.player.stats.get("level", 1))
			summary = "%s  ·  Nível %d" % [hero if not hero.is_empty() else "Aventureiro", level]
			if not startup and slot == SaveSystem.active_slot:
				summary += "  ·  Atual"
			var place := String(data.get("map_name", data.get("world", {}).get("map_id", "Reinos Partidos")))
			details = place + "   /   " + _date(data, slot)
		_slot_text(b, summary, 27, 14, IVORY if valid or saving else MUTED)
		_slot_text(b, details, 21, 51, MUTED)
		if not b.disabled and (not focus or (not startup and slot == SaveSystem.active_slot)):
			focus = b
	var back := _button("Voltar", _back)
	UIFocus.grab_deferred(focus if focus else back)

func _slot_text(b: Button, value: String, size: int, y: int, color: Color) -> void:
	var line := _label(value, size, color, false, b)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.position = Vector2(76, y)
	line.size = Vector2(368, 30)

func _date(data: Dictionary, slot: int) -> String:
	var stamp := String(data.get("saved_at", ""))
	if stamp.length() < 16:
		var unix := FileAccess.get_modified_time(SaveSystem.slot_path(slot))
		stamp = Time.get_datetime_string_from_unix_time(unix + int(Time.get_time_zone_from_system().bias) * 60, true)
	return "%s/%s/%s  %s" % [stamp.substr(8,2), stamp.substr(5,2), stamp.left(4), stamp.substr(11,5)]

func _select(slot: int, saving: bool) -> void:
	if saving:
		if SaveSystem.has_save(slot):
			_confirm("Sobrescrever?", "A partida do espaço %02d será substituída." % slot,
				"Salvar por cima", _save.bind(slot), open_slots.bind(true))
		else:
			_save(slot)
	elif startup:
		_launch(slot)
	else:
		_confirm("Carregar %02d?" % slot, "O progresso não salvo será perdido.",
			"Carregar partida", _launch.bind(slot), open_slots.bind(false))

func _confirm(title: String, warning: String, accept: String, action: Callable, cancel: Callable) -> void:
	_page(cancel)
	_heading(title)
	_label(warning, 24, IVORY)
	_button(accept, action)
	UIFocus.grab_deferred(_button("Cancelar", cancel))

func _save(slot: int) -> void:
	if SaveSystem.save_game(slot):
		_resume()
		EventBus.game_saved.emit()
	else:
		open_slots(true)
		_label("Falha ao gravar. Verifique a pasta de saves.", 22, GOLD)

func _launch(slot: int) -> void:
	if _busy:
		return
	var data := SaveSystem.read_slot(slot) if slot > 0 else {}
	if slot > 0 and data.is_empty():
		open_slots(false)
		_label("Não foi possível ler a partida.", 22, GOLD)
		return
	_busy = true
	_page(Callable())
	_label("Carregando…", 38, GOLD)
	await get_tree().process_frame
	await get_tree().process_frame
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.start_slot = slot
	game.initial_save = data
	get_tree().change_scene_to_node(game)
