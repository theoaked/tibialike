extends CanvasLayer
## Modal de level-up. Ao subir de nível (EventBus.player_leveled_up) abre,
## pausando o jogo, e mostra os talentos que dá pra comprar AGORA (ativos
## em azul, passivos em verde). Comprar gasta o ponto na hora; "Ver árvore"
## abre a PerkTree; "Depois" guarda os pontos (a árvore abre com P/Start).
##
## Se outro painel estiver pausando o jogo (ex: diálogo de entrega de quest
## que deu XP), espera ele fechar antes de abrir.

## Cor do texto das opções (botões de madeira do tema): azul-claro =
## magia ativa, verde-claro = passivo.
const COLOR_ACTIVE := Color(0.75, 0.88, 1.0)
const COLOR_PASSIVE := Color(0.8, 1.0, 0.72)

var _pending: bool = false
var _level: int = 0

var _title: Label
var _subtitle: Label
var _list: VBoxContainer
var _tree_button: Button
var _later_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 9
	_build()
	hide()
	EventBus.player_leveled_up.connect(_on_leveled_up)

func is_open() -> bool:
	return visible

func _on_leveled_up(level: int) -> void:
	_level = maxi(_level, level)
	_pending = true
	if visible:
		_rebuild()

func _process(_delta: float) -> void:
	if _pending and not visible and not UIPause.is_blocked(self):
		_pending = false
		if PerkSystem.points > 0 and not GameState.player_class.is_empty():
			open()

func open() -> void:
	show()
	UIPause.acquire(self)
	_rebuild()
	UIFocus.focus_first(_list)
	if UIFocus.find_first(_list) == null:
		UIFocus.grab_deferred(_later_button)

func close() -> void:
	if not visible:
		return
	hide()
	get_viewport().gui_release_focus()
	UIPause.release(self)

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)
	var margin := MarginContainer.new()
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	margin.add_child(v)
	_title = Label.new()
	_title.theme_type_variation = &"TitleLabel"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_title)
	_subtitle = Label.new()
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_subtitle)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(488, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	v.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	v.add_child(buttons)
	_tree_button = Button.new()
	_tree_button.text = "Ver árvore (P)"
	_tree_button.pressed.connect(_on_tree_pressed)
	buttons.add_child(_tree_button)
	_later_button = Button.new()
	_later_button.text = "Depois"
	_later_button.pressed.connect(close)
	buttons.add_child(_later_button)

func _rebuild() -> void:
	_title.text = "Level %d!" % _level if _level > 0 else "Level up!"
	_subtitle.text = "Você tem %d ponto(s) de talento. Escolha onde gastar:" % PerkSystem.points
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var options := PerkSystem.available_perks()
	if options.is_empty():
		var l := Label.new()
		l.text = "Nenhum talento disponível agora — guarde o ponto para depois." if PerkSystem.points > 0 else "Sem pontos para gastar."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.theme_type_variation = &"MutedLabel"
		_list.add_child(l)
		return
	for perk_id in options:
		_list.add_child(_build_option(perk_id))

func _build_option(perk_id: String) -> Control:
	var def := PerkSystem.get_perk(perk_id)
	var is_active := String(def.get("type", "")) == "active"
	var b := Button.new()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(470, 0)
	var detail := ""
	if is_active:
		var sid := String(def.get("spell", ""))
		detail = "Nova magia: %s" % String(SpellDB.get_spell(sid).get("name", sid)) if SpellDB.has_spell(sid) else ""
	else:
		detail = PerkSystem.describe_effects(def.get("effects", {}))
	var rank := PerkSystem.get_rank(perk_id)
	b.text = "[%s] %s  (%d/%d)\n%s" % ["ATIVA" if is_active else "PASSIVA", def.get("name", perk_id), rank, PerkSystem.max_rank(perk_id), detail]
	var col := COLOR_ACTIVE if is_active else COLOR_PASSIVE
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(c, col)
	b.tooltip_text = String(def.get("description", ""))
	b.pressed.connect(_on_option_pressed.bind(perk_id))
	return b

func _on_option_pressed(perk_id: String) -> void:
	var idx := UIFocus.focused_index(_list)
	# Se o perk ativo não couber na barra, PerkSystem.spell_needs_slot faz a
	# PerkTree abrir em modo de escolha de slot assim que este modal fechar.
	var needs_slot := [false]
	var cb := func(_s): needs_slot[0] = true
	PerkSystem.spell_needs_slot.connect(cb)
	var ok := PerkSystem.buy(perk_id)
	PerkSystem.spell_needs_slot.disconnect(cb)
	if not ok:
		return
	if needs_slot[0] or PerkSystem.points <= 0:
		close()
		return
	_rebuild()
	UIFocus.focus_index(_list, idx)

func _on_tree_pressed() -> void:
	close()
	EventBus.perk_tree_requested.emit("")

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_perks"):
		_on_tree_pressed()
		get_viewport().set_input_as_handled()
