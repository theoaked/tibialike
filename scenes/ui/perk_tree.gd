extends CanvasLayer
## Tela da árvore de talentos (PerkSystem). Abre com `toggle_perks` (P /
## Start), com EventBus.perk_tree_requested ou sozinha quando um perk ativo
## é comprado com a barra cheia (PerkSystem.spell_needs_slot). Pausa o jogo.
##
## Layout: colunas = ramos (`branches`), nós posicionados por col/row do
## perks.json, linhas ligando `requires`. Cores: dourado = comprado (máx),
## amarelo-claro = comprado parcialmente, verde = dá pra comprar agora,
## branco = liberado mas sem pontos, cinza = bloqueado.
## Painel à direita: detalhes do nó focado + "Comprar".
## Rodapé: a barra de magias (5 slots) — clique num slot e depois em outro
## pra trocar de lugar; magias conhecidas fora da barra aparecem como
## botões "+ Nome" pra colocar num slot (substitui o que estiver lá).
##
## Gamepad: foco navega entre nós/botões (d-pad/analógico), A confirma,
## B cancela o modo de escolha de slot / fecha.
##
## v8: é a aba "talents" do menu de personagem (CharacterMenu). O
## conteúdo (`get_tab_content`) é movido para a página da aba; open/close/
## is_open passam pelo menu; Esc/B no modo de escolha de slot só cancela o
## modo (`tab_cancel`). Sem menu, abre sozinha como antes.
##
## Visual: tema medieval global (assets/ui/medieval_theme.tres); aqui só as
## cores de estado (modulate nos botões de madeira) e tintas escuras que
## contrastam com o pergaminho.

const TAB_ID := "talents"
const NODE_SIZE := Vector2(176, 48)
const COL_W := 212.0
const ROW_H := 74.0
const TREE_TOP := 30.0
## Margem à esquerda da 1ª coluna: espaço pras linhas que contornam nós
## pelo lado esquerdo (ver _link_points).
const TREE_LEFT := 20.0
const TREE_SIZE := Vector2(20.0 + 3 * 212.0, 30.0 + 5 * 74.0)
## Distância (px) da lateral do nó até cada "pista" vertical de uma
## ligação que contorna nós (o vão entre colunas tem COL_W - NODE_SIZE.x).
const LANE_OFFSETS := [9.0, 18.0, 27.0]

const COLOR_MAXED := Color(1.0, 0.82, 0.35)
const COLOR_PARTIAL := Color(1.0, 0.95, 0.7)
const COLOR_AVAILABLE := Color(0.55, 1.0, 0.55)
const COLOR_UNLOCKED := Color(1, 1, 1)
const COLOR_LOCKED := Color(0.45, 0.45, 0.5)
## Tintas (texto sobre pergaminho).
const INK_GREEN := Color("2e7d1f")
const INK_GOLD := Color("8a5a00")
const INK_MUTED := Color("6e5638")

var _class_id: String = ""
var _selected: String = ""
var _node_buttons: Dictionary = {}  # perk_id -> Button
var _lines: Array = []  # Line2D
# Modo "colocar magia na barra": spell_id esperando um slot.
var _place_spell: String = ""
# Modo "trocar slots": índice do primeiro slot escolhido (-1 = nenhum).
var _swap_from: int = -1
# Pedido de abrir em modo de colocação enquanto outro painel pausava o jogo.
var _pending_place: String = ""
var _pending_open: bool = false

var _title: Label
var _points_label: Label
var _tree_area: Control
var _detail_name: Label
var _detail_body: RichTextLabel
var _buy_button: Button
var _hint_label: Label
var _slots_row: HBoxContainer
var _extra_row: HBoxContainer
var _primary_button: Button
var _close_button: Button
var _root: Control
var _content: Control
var _menu: Node = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 8
	_build()
	hide()
	EventBus.perk_tree_requested.connect(_on_tree_requested)
	EventBus.loadout_changed.connect(_on_loadout_changed)
	PerkSystem.spell_needs_slot.connect(_on_spell_needs_slot)
	PerkSystem.perks_changed.connect(_on_perks_changed)
	PerkSystem.points_changed.connect(func(_p): _on_perks_changed())
	add_to_group("character_menu_tab")
	_register_with_menu.call_deferred()

func is_open() -> bool:
	if _menu:
		return _menu.is_tab_open(TAB_ID)
	return visible

# --- Aba do CharacterMenu ----------------------------------------------------

func _register_with_menu() -> void:
	var m := CharacterMenu.instance()
	if m and _menu == null:
		m.register_tab(TAB_ID, self)

func get_tab_content() -> Control:
	return _content

func attach_menu(menu: Node) -> void:
	_menu = menu
	_close_button.visible = false
	_content.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if visible:
		hide()
		UIPause.release(self)

func can_show_tab() -> bool:
	return not GameState.player_class.is_empty()

func tab_unavailable_reason() -> String:
	return "Escolha uma classe primeiro."

func on_tab_shown() -> void:
	_place_spell = ""
	_swap_from = -1
	_show_content()

func on_tab_hidden() -> void:
	_place_spell = ""
	_swap_from = -1

## Esc/B: sai do modo "escolher slot"/"trocar" (true) ou deixa o menu fechar.
func tab_cancel() -> bool:
	if not _place_spell.is_empty() or _swap_from >= 0:
		_place_spell = ""
		_swap_from = -1
		_refresh_loadout()
		UIFocus.focus_first(_tree_area)
		return true
	return false

## Outro painel modal (loja, saque...) pausando o jogo?
func _blocked() -> bool:
	if _menu:
		return not _menu.is_open() and UIPause.is_blocked(_menu)
	return UIPause.is_blocked(self) and not visible

# --- Abrir / fechar ----------------------------------------------------------

func open(place_spell_id: String = "") -> void:
	if GameState.player_class.is_empty():
		return
	if _blocked():
		# Outro painel modal aberto; abre quando ele fechar.
		_pending_open = true
		if not place_spell_id.is_empty():
			_pending_place = place_spell_id
		return
	_pending_open = false
	_pending_place = ""
	if _menu:
		if _menu.open_tab(TAB_ID) and not place_spell_id.is_empty():
			_enter_place_mode(place_spell_id)
		return
	_place_spell = place_spell_id
	_swap_from = -1
	show()
	UIPause.acquire(self)
	_show_content()

## Monta a árvore da classe (se mudou), redesenha e põe o foco.
func _show_content() -> void:
	if _class_id != GameState.player_class:
		_class_id = GameState.player_class
		_build_tree()
	_refresh()
	if not _place_spell.is_empty():
		UIFocus.focus_first(_slots_row)
	elif not _selected.is_empty() and _node_buttons.has(_selected):
		UIFocus.grab_deferred(_node_buttons[_selected] as Button)
	else:
		UIFocus.focus_first(_tree_area)

func close() -> void:
	if _menu:
		if _menu.is_tab_open(TAB_ID):
			_menu.close()
		return
	if not visible:
		return
	_place_spell = ""
	_swap_from = -1
	hide()
	get_viewport().gui_release_focus()
	UIPause.release(self)

func _process(_delta: float) -> void:
	if _pending_open and not is_open() and not _blocked():
		open(_pending_place)

func _on_tree_requested(place_spell_id: String) -> void:
	if is_open():
		if not place_spell_id.is_empty():
			_enter_place_mode(place_spell_id)
		return
	open(place_spell_id)

func _on_spell_needs_slot(spell_id: String) -> void:
	if is_open():
		_enter_place_mode(spell_id)
	else:
		open(spell_id)

func _on_perks_changed() -> void:
	if is_open():
		_refresh()

func _on_loadout_changed() -> void:
	if is_open():
		_refresh_loadout()

func _unhandled_input(event: InputEvent) -> void:
	if _menu:
		return  # atalhos e Esc ficam com o menu
	if event.is_action_pressed("toggle_perks"):
		if visible:
			close()
			get_viewport().set_input_as_handled()
		elif not UIPause.is_blocked(self):
			open()
			get_viewport().set_input_as_handled()
		return
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		if not tab_cancel():
			close()
		get_viewport().set_input_as_handled()

# --- Montagem ----------------------------------------------------------------

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	center.add_child(panel)
	_root = panel
	var margin := MarginContainer.new()
	margin.name = "TalentsTab"
	panel.add_child(margin)
	_content = margin
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	_title = Label.new()
	_title.theme_type_variation = &"TitleLabel"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	_points_label = Label.new()
	_points_label.theme_type_variation = &"HeaderLabel"
	_points_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_points_label.add_theme_color_override("font_color", INK_GREEN)
	header.add_child(_points_label)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	vbox.add_child(body)
	_tree_area = Control.new()
	_tree_area.custom_minimum_size = TREE_SIZE
	body.add_child(_tree_area)

	var details := PanelContainer.new()
	details.theme_type_variation = &"InsetPanel"
	details.custom_minimum_size = Vector2(280, 0)
	body.add_child(details)
	var dm := MarginContainer.new()
	details.add_child(dm)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	dm.add_child(dv)
	_detail_name = Label.new()
	_detail_name.theme_type_variation = &"HeaderLabel"
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(_detail_name)
	_detail_body = RichTextLabel.new()
	_detail_body.bbcode_enabled = true
	_detail_body.fit_content = true
	_detail_body.custom_minimum_size = Vector2(260, 220)
	_detail_body.focus_mode = Control.FOCUS_NONE
	dv.add_child(_detail_body)
	_buy_button = Button.new()
	_buy_button.text = "Comprar"
	_buy_button.pressed.connect(_on_buy_pressed)
	dv.add_child(_buy_button)

	_hint_label = Label.new()
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.custom_minimum_size = Vector2(TREE_SIZE.x + 296, 0)
	vbox.add_child(_hint_label)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	vbox.add_child(bar)
	# v8 (Agente K): ataque padrão (clique / RT) — abre o AttackPicker.
	_primary_button = Button.new()
	_primary_button.custom_minimum_size = Vector2(150, 34)
	_primary_button.clip_text = true
	_primary_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_primary_button.pressed.connect(func():
		var picker := get_tree().get_first_node_in_group("attack_picker")
		if picker:
			picker.open_picker())
	bar.add_child(_primary_button)
	var bar_label := Label.new()
	bar_label.text = "Barra:"
	bar.add_child(bar_label)
	_slots_row = HBoxContainer.new()
	_slots_row.add_theme_constant_override("separation", 6)
	bar.add_child(_slots_row)
	for i in SpellCaster.MAX_SLOTS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(128, 34)
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.pressed.connect(_on_slot_pressed.bind(i))
		_slots_row.add_child(b)

	var extra := HBoxContainer.new()
	extra.add_theme_constant_override("separation", 6)
	vbox.add_child(extra)
	var extra_label := Label.new()
	extra_label.text = "Fora da barra:"
	extra.add_child(extra_label)
	_extra_row = HBoxContainer.new()
	_extra_row.add_theme_constant_override("separation", 6)
	extra.add_child(_extra_row)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extra.add_child(spacer)
	_close_button = Button.new()
	_close_button.text = "Fechar (P / Esc)"
	_close_button.pressed.connect(close)
	extra.add_child(_close_button)

func _build_tree() -> void:
	for child in _tree_area.get_children():
		_tree_area.remove_child(child)
		child.queue_free()
	_node_buttons.clear()
	_lines.clear()
	_selected = ""
	var def_class := PlayerClassDB.get_class_def(_class_id)
	_title.text = "Talentos — %s" % String(def_class.get("name", _class_id))
	var branches := PerkSystem.get_branches(_class_id)
	for i in branches.size():
		var bl := Label.new()
		bl.text = String(branches[i])
		bl.theme_type_variation = &"HeaderLabel"
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.position = Vector2(TREE_LEFT + i * COL_W, 0)
		bl.size = Vector2(NODE_SIZE.x, 24)
		_tree_area.add_child(bl)
	var nodes := PerkSystem.get_nodes(_class_id)
	# Linhas primeiro (ficam atrás dos botões).
	var lanes_used: Array = []  # [{x, lo, hi}] pistas verticais ocupadas
	for perk_id in nodes.keys():
		var def: Dictionary = nodes[perk_id]
		for req in def.get("requires", []):
			if not nodes.has(req):
				continue
			var line := Line2D.new()
			line.width = 3.0
			line.joint_mode = Line2D.LINE_JOINT_ROUND
			for pt in _link_points(nodes, nodes[req], def, lanes_used):
				line.add_point(pt)
			line.set_meta("from", String(req))
			line.set_meta("to", String(perk_id))
			_tree_area.add_child(line)
			_lines.append(line)
	for perk_id in nodes.keys():
		var def: Dictionary = nodes[perk_id]
		var b := Button.new()
		b.custom_minimum_size = NODE_SIZE
		b.size = NODE_SIZE
		b.position = _node_pos(def)
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.pressed.connect(_on_node_pressed.bind(String(perk_id)))
		b.focus_entered.connect(_select.bind(String(perk_id)))
		b.mouse_entered.connect(_select.bind(String(perk_id)))
		_tree_area.add_child(b)
		_node_buttons[String(perk_id)] = b

func _node_pos(def: Dictionary) -> Vector2:
	return Vector2(TREE_LEFT + int(def.get("col", 0)) * COL_W, TREE_TOP + int(def.get("row", 0)) * ROW_H)

## Pontos da linha requisito -> nó. Se não há nó no caminho reto (mesma
## coluna, linhas vizinhas, ou colunas diferentes), vai da base do
## requisito ao topo do nó. Se pula linhas e há nó no meio da coluna
## (ex: Pontaria -> Olho de Águia passando por Tiro Triplo), contorna em
## cotovelo pela lateral: sai do lado do requisito, desce pelo vão entre
## colunas e entra pelo lado do nó. Ligações cujas linhas se sobrepõem
## usam pistas (x) diferentes (`lanes_used`).
func _link_points(nodes: Dictionary, from_def: Dictionary, to_def: Dictionary, lanes_used: Array) -> Array:
	var a := _node_pos(from_def)
	var b := _node_pos(to_def)
	var col := int(from_def.get("col", 0))
	var r0 := int(from_def.get("row", 0))
	var r1 := int(to_def.get("row", 0))
	var blocked := false
	if col == int(to_def.get("col", 0)) and absi(r1 - r0) > 1:
		for d in nodes.values():
			var r := int((d as Dictionary).get("row", 0))
			if int((d as Dictionary).get("col", 0)) == col and r > mini(r0, r1) and r < maxi(r0, r1):
				blocked = true
				break
	if not blocked:
		return [a + Vector2(NODE_SIZE.x / 2.0, NODE_SIZE.y), b + Vector2(NODE_SIZE.x / 2.0, 0)]
	var lo := mini(r0, r1)
	var hi := maxi(r0, r1)
	# Pistas = posições x absolutas no vão entre colunas (o vão é dividido
	# entre a coluna da esquerda e a da direita, então a pista é checada
	# por x, não por coluna). Preferência: mais perto do próprio nó,
	# alternando direita/esquerda; sem pista livre, usa a 1ª.
	var pick_x := a.x + NODE_SIZE.x + LANE_OFFSETS[0]
	var pick_side := 1
	var pick_lane := 0
	var found := false
	for lane in LANE_OFFSETS.size():
		for side in [1, -1]:
			var x_edge_c := a.x + NODE_SIZE.x if side > 0 else a.x
			var x_c: float = x_edge_c + float(LANE_OFFSETS[lane]) * side
			if x_c < 1.0 or x_c > TREE_SIZE.x - 1.0:
				continue
			var free := true
			for u: Dictionary in lanes_used:
				if absf(float(u["x"]) - x_c) < 4.0 and int(u["lo"]) <= hi and lo <= int(u["hi"]):
					free = false
					break
			if free:
				pick_x = x_c
				pick_side = side
				pick_lane = lane
				found = true
				break
		if found:
			break
	lanes_used.append({"x": pick_x, "lo": lo, "hi": hi})
	var x_edge := a.x + NODE_SIZE.x if pick_side > 0 else a.x
	var x_lane := pick_x
	# Pistas mais afastadas entram/saem um pouco fora do meio do nó.
	var dy := 6.0 * float(pick_lane)
	var y0 := a.y + NODE_SIZE.y / 2.0 + dy
	var y1 := b.y + NODE_SIZE.y / 2.0 - dy
	return [Vector2(x_edge, y0), Vector2(x_lane, y0), Vector2(x_lane, y1), Vector2(x_edge, y1)]

# --- Estado / redesenho ------------------------------------------------------

func _refresh() -> void:
	_points_label.text = "Pontos: %d" % PerkSystem.points
	for perk_id: String in _node_buttons.keys():
		var b: Button = _node_buttons[perk_id]
		var def := PerkSystem.get_perk(perk_id)
		var rank := PerkSystem.get_rank(perk_id)
		var mx := PerkSystem.max_rank(perk_id)
		var kind := "Ativa" if String(def.get("type", "")) == "active" else "Passiva"
		b.text = "%s\n%s · %d/%d" % [def.get("name", perk_id), kind, rank, mx]
		b.modulate = _state_color(perk_id)
		b.tooltip_text = _describe(perk_id, false)
	for line: Line2D in _lines:
		var owned := PerkSystem.get_rank(String(line.get_meta("from"))) > 0
		line.default_color = Color(INK_GOLD, 0.95) if owned else Color(0.42, 0.34, 0.24, 0.55)
	_refresh_details()
	_refresh_loadout()

func _state_color(perk_id: String) -> Color:
	var rank := PerkSystem.get_rank(perk_id)
	if rank >= PerkSystem.max_rank(perk_id):
		return COLOR_MAXED
	if PerkSystem.can_buy(perk_id):
		return COLOR_AVAILABLE
	if rank > 0:
		return COLOR_PARTIAL
	if PerkSystem.is_unlocked(perk_id):
		return COLOR_UNLOCKED
	return COLOR_LOCKED

func _select(perk_id: String) -> void:
	_selected = perk_id
	_refresh_details()

func _refresh_details() -> void:
	if _selected.is_empty():
		_detail_name.text = "Selecione um talento"
		_detail_body.text = "Cada level ganho dá 1 ponto.\n\n[color=#2e7d1f]Verde[/color]: dá pra comprar agora.\n[color=#8a5a00]Dourado[/color]: comprado.\n[color=#7a7068]Cinza[/color]: bloqueado."
		_buy_button.disabled = true
		_buy_button.text = "Comprar"
		return
	var def := PerkSystem.get_perk(_selected)
	_detail_name.text = String(def.get("name", _selected))
	_detail_body.text = _describe(_selected, true)
	var reason := PerkSystem.buy_block_reason(_selected)
	_buy_button.disabled = not reason.is_empty()
	_buy_button.text = "Comprar (%d pt)" % PerkSystem.perk_cost(_selected) if reason.is_empty() else reason

## Texto do nó (tooltip / painel de detalhes).
func _describe(perk_id: String, bbcode: bool) -> String:
	var def := PerkSystem.get_perk(perk_id)
	var lines: Array[String] = []
	var rank := PerkSystem.get_rank(perk_id)
	var mx := PerkSystem.max_rank(perk_id)
	var is_active := String(def.get("type", "")) == "active"
	lines.append(("Ativa" if is_active else "Passiva") + " — rank %d/%d — custo %d pt" % [rank, mx, PerkSystem.perk_cost(perk_id)])
	lines.append(String(def.get("description", "")))
	if is_active:
		var sid := String(def.get("spell", ""))
		var sp := SpellDB.get_spell(sid) if SpellDB.has_spell(sid) else {}
		lines.append("Magia: %s (%s %d, recarga %.1fs)" % [sp.get("name", sid), sp.get("resource", "?"), int(sp.get("cost", 0)), float(sp.get("cooldown", 0))])
	else:
		var effects: Dictionary = def.get("effects", {})
		lines.append("Por rank: " + PerkSystem.describe_effects(effects))
		if rank > 0:
			lines.append("Atual: " + PerkSystem.describe_effects(effects, rank))
	var reqs: Array[String] = []
	for r in def.get("requires", []):
		var ok := PerkSystem.get_rank(String(r)) > 0
		var nm := String(PerkSystem.get_perk(String(r)).get("name", r))
		reqs.append(nm if not bbcode else ("[color=%s]%s[/color]" % ["#2e7d1f" if ok else "#b0281a", nm]))
	if not reqs.is_empty():
		lines.append("Requer: " + ", ".join(reqs))
	var min_level := int(def.get("min_level", 0))
	if min_level > 1:
		lines.append("Level mínimo: %d" % min_level)
	return "\n".join(lines)

func _refresh_loadout() -> void:
	var caster := _caster()
	if caster == null:
		return
	var prim := caster.get_primary()
	_primary_button.text = "Ataque: %s" % String(SpellDB.get_spell(prim).get("name", prim))
	_primary_button.icon = SpriteLookup.for_spell(prim)
	_primary_button.expand_icon = true
	for i in _slots_row.get_child_count():
		var b: Button = _slots_row.get_child(i)
		var sid := caster.get_spell_id(i)
		var nm := "—" if sid.is_empty() else String(SpellDB.get_spell(sid).get("name", sid))
		b.text = "%d: %s" % [i + 1, nm]
		b.icon = SpriteLookup.for_spell(sid) if not sid.is_empty() else null
		b.expand_icon = true
		if not _place_spell.is_empty():
			b.modulate = COLOR_AVAILABLE
		elif i == _swap_from:
			b.modulate = COLOR_MAXED
		else:
			b.modulate = Color.WHITE
	for child in _extra_row.get_children():
		_extra_row.remove_child(child)
		child.queue_free()
	var off_bar: Array[String] = []
	for sid in PerkSystem.known_spells():
		if not caster.knows_spell(sid):
			off_bar.append(sid)
	if off_bar.is_empty():
		var l := Label.new()
		l.text = "—"
		l.theme_type_variation = &"MutedLabel"
		_extra_row.add_child(l)
	for sid in off_bar:
		var b := Button.new()
		b.text = "+ " + String(SpellDB.get_spell(sid).get("name", sid))
		if sid == _place_spell:
			b.modulate = COLOR_AVAILABLE
		b.pressed.connect(_enter_place_mode.bind(sid))
		_extra_row.add_child(b)
	if not _place_spell.is_empty():
		_hint_label.text = "Escolha o slot da barra para %s (substitui a magia que estiver lá). B/Esc cancela." % String(SpellDB.get_spell(_place_spell).get("name", _place_spell))
		_hint_label.add_theme_color_override("font_color", INK_GREEN)
	elif _swap_from >= 0:
		_hint_label.text = "Escolha outro slot para trocar com o slot %d." % (_swap_from + 1)
		_hint_label.add_theme_color_override("font_color", INK_GOLD)
	else:
		_hint_label.text = "Clique num slot e depois em outro para reorganizar a barra."
		_hint_label.add_theme_color_override("font_color", INK_MUTED)

func _enter_place_mode(spell_id: String) -> void:
	_place_spell = spell_id
	_swap_from = -1
	_refresh_loadout()
	UIFocus.focus_first(_slots_row)

# --- Ações -------------------------------------------------------------------

func _on_node_pressed(perk_id: String) -> void:
	_select(perk_id)
	if not _buy_button.disabled:
		_buy_button.grab_focus()

func _on_buy_pressed() -> void:
	if _selected.is_empty():
		return
	var focus_back := _selected
	if PerkSystem.buy(_selected):
		_refresh()
		# Sem modo de colocação, volta o foco pro nó comprado.
		if _place_spell.is_empty() and _node_buttons.has(focus_back):
			(_node_buttons[focus_back] as Button).grab_focus()

func _on_slot_pressed(slot: int) -> void:
	var caster := _caster()
	if caster == null:
		return
	if not _place_spell.is_empty():
		caster.set_slot(slot, _place_spell)
		var nm := String(SpellDB.get_spell(_place_spell).get("name", _place_spell))
		EventBus.toast_requested.emit("%s no slot %d." % [nm, slot + 1])
		_place_spell = ""
		_refresh_loadout()
		return
	if _swap_from < 0:
		_swap_from = slot
	elif _swap_from == slot:
		_swap_from = -1
	else:
		caster.swap_slots(_swap_from, slot)
		_swap_from = -1
	_refresh_loadout()

func _caster() -> SpellCaster:
	var player := get_tree().get_first_node_in_group("player")
	return player.get_node_or_null("SpellCaster") as SpellCaster if player else null
