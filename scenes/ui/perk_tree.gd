extends CanvasLayer
## Aba "Talentos" (v9): ÁRVORE LIVRE — todas as árvores do PerkSystem
## (uma por classe = 16 ramos) ficam disponíveis; o jogador molda o estilo
## gastando pontos em qualquer ramo (dentro do ramo vale `requires`).
##
## Layout (cabe em 1280×720 dentro do CharacterMenu):
##   topo:     título · busca por nome · filtro por skill · pontos livres · Resetar
##   esquerda: lista dos ramos em 2 colunas (faixa/ícone da cor da skill do
##             ramo, nome e pontos gastos no ramo)
##   meio:     nós do ramo selecionado (col/row do JSON ou automático pelos
##             `requires`) com linhas de requisito
##   direita:  detalhes do nó (descrição, rank, custo, escala pela skill,
##             requisitos) + Comprar / Colocar na barra
##   rodapé:   "Ataque" (abre o AttackPicker), barra de 5 slots e magias
##             conhecidas fora da barra
##
## Comprar: clique / A num nó (ou o botão Comprar). Nó ativo já comprado e
## fora da barra: clique / A entra no modo "escolher slot". Barra cheia ao
## comprar um ativo → PerkSystem.spell_needs_slot → modo "escolher slot".
## Busca: esconde ramos sem resultado e apaga os nós que não batem (Enter
## pula pro 1º resultado). Filtro por skill: ramos/nós daquela skill.
## Atalhos (aba aberta): `/` ou Ctrl+F = busca; Y (gamepad) / F = próxima
## skill no filtro. Esc/B: sai da busca ou do modo de slot; senão fecha.
##
## Cores de estado (modulate nos botões de madeira): dourado = máximo,
## verde = dá pra comprar, amarelo-claro = parcial, branco = liberado sem
## pontos, cinza = bloqueado.
##
## Dados lidos (defensivo, chaves ausentes têm padrão):
##   PerkSystem.all_class_ids() / get_tree_def(id) / get_nodes(id) / get_rank /
##   max_rank / perk_cost / can_buy / buy_block_reason / is_unlocked / buy /
##   points / reset_cost / reset_with_gold / known_spells / describe_effects
##   tree_def: {name?, skill?, nodes: {id: {name, description, type, spell,
##             effects, max_rank, cost, requires, min_level, col, row, skill}}}
##   Escala pela skill: SkillUI.level / SkillUI.mult (API do Stats do Agente S).
##
## v8: é a aba "talents" do menu de personagem (CharacterMenu). Sem menu,
## abre sozinha como antes (P / Start).

const TAB_ID := "talents"
const BRANCH_BTN_SIZE := Vector2(156, 40)
const NODE_W_MAX := 190.0
const NODE_H := 42.0
const COL_W_MAX := 220.0
## v14: 5 colunas (árvores maiores) cabem na largura; a altura rola.
const COL_W_MIN := 100.0
const ROW_H_MAX := 74.0
const ROW_H_MIN := 48.0
const TREE_TOP := 8.0
const TREE_LEFT := 20.0
const LANE_OFFSETS := [9.0, 18.0, 27.0]
const DETAILS_W := 270.0
const STANDALONE_SIZE := Vector2(1220, 640)

const COLOR_MAXED := Color(1.0, 0.82, 0.35)
const COLOR_PARTIAL := Color(1.0, 0.95, 0.7)
const COLOR_AVAILABLE := Color(0.55, 1.0, 0.55)
const COLOR_UNLOCKED := Color(1, 1, 1)
const COLOR_LOCKED := Color(0.45, 0.45, 0.5)
const DIM_ALPHA := 0.32
## Tintas (texto sobre pergaminho).
const INK_GREEN := Color("2e7d1f")
const INK_GOLD := Color("8a5a00")
const INK_MUTED := Color("6e5638")
const INK_RED := Color("b0281a")

var _branch: String = ""          # árvore (ramo) mostrada
var _selected: String = ""        # nó selecionado
var _branch_ids: Array[String] = []
var _branch_buttons: Dictionary = {}  # tree_id -> Button
var _node_buttons: Dictionary = {}    # perk_id -> Button
var _lines: Array = []                # Line2D
var _filter_skill: String = ""        # "" = todas
var _search: String = ""
var _reset_armed := false
var _graph_size := Vector2.ZERO
# Modo "colocar magia na barra": spell_id esperando um slot.
var _place_spell: String = ""
# Modo "trocar slots": índice do primeiro slot escolhido (-1 = nenhum).
var _swap_from: int = -1
# Pedido de abrir enquanto outro painel pausava o jogo.
var _pending_place: String = ""
var _pending_open: bool = false

var _root: Control
var _content: Control
var _title: Label
var _search_edit: LineEdit
var _filter_opt: OptionButton
var _points_label: Label
var _reset_button: Button
var _branch_grid: GridContainer
var _branch_scroll: ScrollContainer
var _branch_title: Label
var _branch_sub: Label
var _graph_scroll: ScrollContainer
var _tree_area: Control
var _detail_name: Label
var _detail_body: RichTextLabel
var _buy_button: Button
var _place_button: Button
var _hint_label: Label
var _slots_row: HBoxContainer
var _extra_row: HBoxContainer
var _primary_button: Button
var _close_button: Button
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
	_content.custom_minimum_size = Vector2.ZERO
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if visible:
		hide()
		UIPause.release(self)

## v9: sem classe — basta existir um player.
func can_show_tab() -> bool:
	return get_tree().get_first_node_in_group("player") != null

func tab_unavailable_reason() -> String:
	return "Crie o personagem primeiro."

func on_tab_shown() -> void:
	_place_spell = ""
	_swap_from = -1
	_show_content()

func on_tab_hidden() -> void:
	_place_spell = ""
	_swap_from = -1
	_reset_armed = false

## Esc/B: sai da busca, do modo "escolher slot"/"trocar" (true) ou deixa o
## menu fechar.
func tab_cancel() -> bool:
	if _search_edit.has_focus():
		_focus_graph_or_list()
		return true
	if not _place_spell.is_empty() or _swap_from >= 0:
		_place_spell = ""
		_swap_from = -1
		_refresh_loadout()
		_focus_graph_or_list()
		return true
	return false

## Teclas próprias da aba (o menu repassa o que ninguém usou).
func tab_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.physical_keycode == KEY_SLASH or (k.physical_keycode == KEY_F and k.ctrl_pressed):
			_search_edit.grab_focus()
			return true
		if k.physical_keycode == KEY_F:
			cycle_filter(1)
			return true
	if event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_Y:
		cycle_filter(1)
		return true
	return false

## Outro painel modal (loja, saque...) pausando o jogo?
func _blocked() -> bool:
	if _menu:
		return not _menu.is_open() and UIPause.is_blocked(_menu)
	return UIPause.is_blocked(self) and not visible

# --- Abrir / fechar ----------------------------------------------------------

func open(place_spell_id: String = "") -> void:
	if not can_show_tab():
		return
	if _blocked():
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

## Remonta a lista de ramos, redesenha e põe o foco.
func _show_content() -> void:
	_rebuild_branches()
	_refresh()
	if not _place_spell.is_empty():
		UIFocus.focus_first(_slots_row)
	elif not _selected.is_empty() and _node_buttons.has(_selected):
		UIFocus.grab_deferred(_node_buttons[_selected] as Button)
	else:
		_focus_graph_or_list()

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
	# Área do grafo mudou de tamanho (1ª vez na tela, janela redimensionada).
	if is_open() and _graph_scroll.is_visible_in_tree() and _graph_scroll.size.distance_to(_graph_size) > 2.0:
		_graph_size = _graph_scroll.size
		var fo := get_viewport().gui_get_focus_owner()
		var focused_perk := ""
		for pid in _node_buttons:
			if _node_buttons[pid] == fo:
				focused_perk = pid
		_rebuild_graph()
		_refresh()
		if _node_buttons.has(focused_perk):
			(_node_buttons[focused_perk] as Button).grab_focus()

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
		return
	if tab_input(event):
		get_viewport().set_input_as_handled()

# --- Dados dos ramos ---------------------------------------------------------

## Ids das árvores na ordem da lista (16 classes primeiro, depois o resto).
func all_branches() -> Array[String]:
	var ids: Array[String] = []
	var raw: Array = PerkSystem.all_class_ids()
	for id in SkillUI.BRANCH_ORDER:
		if raw.has(id):
			ids.append(id)
	var rest: Array[String] = []
	for id in raw:
		if not ids.has(String(id)) and not PerkSystem.get_nodes(String(id)).is_empty():
			rest.append(String(id))
	rest.sort()
	ids.append_array(rest)
	return ids

## Skill principal do ramo: "skill" da árvore ou a mais comum nos nós.
func branch_skill(tree_id: String) -> String:
	var def: Dictionary = PerkSystem.get_tree_def(tree_id)
	if SkillUI.is_skill(String(def.get("skill", ""))):
		return String(def["skill"])
	var count := {}
	for n in PerkSystem.get_nodes(tree_id).values():
		var s := String((n as Dictionary).get("skill", ""))
		if SkillUI.is_skill(s):
			count[s] = int(count.get(s, 0)) + 1
	var best := ""
	for s in count:
		if best.is_empty() or int(count[s]) > int(count[best]):
			best = s
	return best

## Skill de um nó (a dele ou a do ramo).
func node_skill(tree_id: String, perk_id: String) -> String:
	var s := String(PerkSystem.get_nodes(tree_id).get(perk_id, {}).get("skill", ""))
	return s if SkillUI.is_skill(s) else branch_skill(tree_id)

func branch_spent(tree_id: String) -> int:
	var total := 0
	for id in PerkSystem.get_nodes(tree_id):
		total += PerkSystem.get_rank(String(id)) * PerkSystem.perk_cost(String(id))
	return total

## O nó bate com a busca e o filtro atuais?
func node_matches(tree_id: String, perk_id: String) -> bool:
	if not _filter_skill.is_empty():
		var skills := [node_skill(tree_id, perk_id)]
		if not skills.has(_filter_skill):
			return false
	if not _search.is_empty():
		var def: Dictionary = PerkSystem.get_nodes(tree_id).get(perk_id, {})
		var hay := String(def.get("name", perk_id)).to_lower()
		if not hay.contains(_search.to_lower()):
			return false
	return true

## Ramos que aparecem com a busca/filtro atuais.
func visible_branches() -> Array[String]:
	var out: Array[String] = []
	for id in _branch_ids:
		if (_branch_buttons.get(id) as Button) and (_branch_buttons[id] as Button).visible:
			out.append(id)
	return out

func _branch_has_match(tree_id: String) -> bool:
	if _filter_skill.is_empty() and _search.is_empty():
		return true
	if _search.is_empty() and branch_skill(tree_id) == _filter_skill:
		return true
	for id in PerkSystem.get_nodes(tree_id):
		if node_matches(tree_id, String(id)):
			return true
	return false

# --- API usada por testes/outros ---------------------------------------------

func set_filter_skill(skill_id: String) -> void:
	_filter_skill = skill_id if SkillUI.is_skill(skill_id) else ""
	var idx := 0 if _filter_skill.is_empty() else SkillUI.SKILL_IDS.find(_filter_skill) + 1
	_filter_opt.select(idx)
	_apply_filters()

func set_search(text: String) -> void:
	if _search_edit.text != text:
		_search_edit.text = text
	_search = text.strip_edges()
	_apply_filters()

func cycle_filter(dir: int) -> void:
	var idx := posmod(_filter_opt.selected + dir, _filter_opt.item_count)
	set_filter_skill("" if idx == 0 else SkillUI.SKILL_IDS[idx - 1])

func select_branch(tree_id: String) -> void:
	if tree_id == _branch or not _branch_ids.has(tree_id):
		return
	_branch = tree_id
	_selected = ""
	_rebuild_graph()
	_refresh()

func current_branch() -> String:
	return _branch

## QA v9: escolhe o maior tamanho de fonte (de `base` até `min_size`) em que
## o texto do botão cabe em `avail` px; abaixo disso fica o "…" do clip.
## `base` < 0 = o tamanho do tema (lido uma vez). Mede a linha mais longa.
static func fit_font(b: Button, base: int, min_size: int, avail: float) -> void:
	if base < 0:
		if not b.has_meta(&"base_font_size"):
			b.set_meta(&"base_font_size", b.get_theme_font_size("font_size"))
		base = int(b.get_meta(&"base_font_size"))
	var font := b.get_theme_font("font")
	var size := base
	var widest := ""
	for line in b.text.split("\n"):
		if line.length() > widest.length():
			widest = line
	while size > min_size and font and font.get_string_size(widest, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > avail:
		size -= 1
	b.add_theme_font_size_override("font_size", size)

func node_button(perk_id: String) -> Button:
	return _node_buttons.get(perk_id)

func branch_button(tree_id: String) -> Button:
	return _branch_buttons.get(tree_id)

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
	margin.custom_minimum_size = STANDALONE_SIZE
	panel.add_child(margin)
	_content = margin
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	# Topo: título · busca · filtro · pontos · resetar
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)
	_title = Label.new()
	_title.theme_type_variation = &"TitleLabel"
	_title.text = "Talentos"
	header.add_child(_title)
	_search_edit = LineEdit.new()
	_search_edit.name = "Search"
	_search_edit.placeholder_text = "Buscar talento ( / )"
	_search_edit.clear_button_enabled = true
	_search_edit.custom_minimum_size = Vector2(230, 36)
	_search_edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_search_edit.text_changed.connect(func(t: String): set_search(t))
	_search_edit.text_submitted.connect(func(_t): _jump_to_first_match())
	# Esc/B dentro da busca: volta pro grafo/lista (sem fechar o menu).
	_search_edit.gui_input.connect(func(ev: InputEvent):
		if ev.is_action_pressed("ui_cancel"):
			_search_edit.accept_event()
			_focus_graph_or_list())
	header.add_child(_search_edit)
	_filter_opt = OptionButton.new()
	_filter_opt.name = "SkillFilter"
	_filter_opt.custom_minimum_size = Vector2(210, 36)
	_filter_opt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_filter_opt.add_item("Todas as skills (Y / F)")
	for id in SkillUI.SKILL_IDS:
		_filter_opt.add_icon_item(SkillUI.icon(id), SkillUI.skill_name(id))
	_filter_opt.item_selected.connect(func(i: int): set_filter_skill("" if i == 0 else SkillUI.SKILL_IDS[i - 1]))
	header.add_child(_filter_opt)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_points_label = Label.new()
	_points_label.theme_type_variation = &"HeaderLabel"
	_points_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_points_label)
	_reset_button = Button.new()
	_reset_button.name = "Reset"
	_reset_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_reset_button.pressed.connect(_on_reset_pressed)
	_reset_button.focus_exited.connect(func():
		_reset_armed = false
		_refresh_reset())
	header.add_child(_reset_button)

	# Corpo: ramos | grafo | detalhes
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(body)

	var left := PanelContainer.new()
	left.theme_type_variation = &"InsetPanel"
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	left.add_child(lv)
	var lt := Label.new()
	lt.text = "Ramos"
	lt.theme_type_variation = &"HeaderLabel"
	lv.add_child(lt)
	_branch_scroll = ScrollContainer.new()
	_branch_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_branch_scroll.follow_focus = true
	_branch_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_branch_scroll.custom_minimum_size = Vector2(BRANCH_BTN_SIZE.x * 2 + 4 + 10, 0)
	lv.add_child(_branch_scroll)
	_branch_grid = GridContainer.new()
	_branch_grid.name = "Branches"
	_branch_grid.columns = 2
	_branch_grid.add_theme_constant_override("h_separation", 4)
	_branch_grid.add_theme_constant_override("v_separation", 4)
	_branch_scroll.add_child(_branch_grid)

	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 0)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(mid)
	var mh := HBoxContainer.new()
	mid.add_child(mh)
	_branch_title = Label.new()
	_branch_title.theme_type_variation = &"HeaderLabel"
	mh.add_child(_branch_title)
	_branch_sub = Label.new()
	_branch_sub.theme_type_variation = &"MutedLabel"
	_branch_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_branch_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_branch_sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_branch_sub.clip_text = true
	_branch_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mh.add_child(_branch_sub)
	_graph_scroll = ScrollContainer.new()
	_graph_scroll.name = "Graph"
	_graph_scroll.follow_focus = true
	_graph_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_graph_scroll.custom_minimum_size = Vector2(300, 200)
	mid.add_child(_graph_scroll)
	_tree_area = Control.new()
	_tree_area.name = "Nodes"
	_graph_scroll.add_child(_tree_area)

	var details := PanelContainer.new()
	details.theme_type_variation = &"InsetPanel"
	details.custom_minimum_size = Vector2(DETAILS_W, 0)
	body.add_child(details)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	details.add_child(dv)
	_detail_name = Label.new()
	_detail_name.theme_type_variation = &"HeaderLabel"
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_name.custom_minimum_size = Vector2(DETAILS_W - 30, 0)
	dv.add_child(_detail_name)
	_detail_body = RichTextLabel.new()
	_detail_body.bbcode_enabled = true
	_detail_body.scroll_active = true
	_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_body.focus_mode = Control.FOCUS_NONE
	_detail_body.custom_minimum_size = Vector2(DETAILS_W - 30, 120)
	dv.add_child(_detail_body)
	_buy_button = Button.new()
	_buy_button.text = "Comprar"
	_buy_button.clip_text = true
	_buy_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_buy_button.pressed.connect(_on_buy_pressed)
	dv.add_child(_buy_button)
	_place_button = Button.new()
	_place_button.text = "Colocar na barra"
	_place_button.pressed.connect(_on_place_pressed)
	dv.add_child(_place_button)

	_hint_label = Label.new()
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hint_label.clip_text = true
	_hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vbox.add_child(_hint_label)

	# v10: blocos quadrados (ícone + nome + tecla) numa faixa só:
	# [Ataque padrão] | [Barra: 5 slots] | [Fora da barra (rola)] [Fechar].
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	vbox.add_child(bar)
	# v8 (Agente K): ataque padrão (clique / RT) — abre o AttackPicker.
	_primary_button = _make_tile("Primary")
	_primary_button.pressed.connect(func():
		var picker := get_tree().get_first_node_in_group("attack_picker")
		if picker:
			picker.open_picker())
	bar.add_child(_tile_section("Ataque padrão", _primary_button))
	bar.add_child(VSeparator.new())
	_slots_row = HBoxContainer.new()
	_slots_row.add_theme_constant_override("separation", 4)
	for i in SpellCaster.MAX_SLOTS:
		var b := _make_tile("Slot%d" % (i + 1))
		b.pressed.connect(_on_slot_pressed.bind(i))
		_slots_row.add_child(b)
	bar.add_child(_tile_section("Barra (atalhos)", _slots_row))
	bar.add_child(VSeparator.new())
	var extra_scroll := ScrollContainer.new()
	extra_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	extra_scroll.follow_focus = true
	extra_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extra_scroll.custom_minimum_size = Vector2(TILE_SIZE.x + 8, TILE_SIZE.y + 10)
	_extra_row = HBoxContainer.new()
	_extra_row.add_theme_constant_override("separation", 4)
	extra_scroll.add_child(_extra_row)
	var extra := _tile_section("Fora da barra — clique para equipar", extra_scroll)
	extra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(extra)
	_close_button = Button.new()
	_close_button.text = "Fechar (P / Esc)"
	_close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close_button.pressed.connect(close)
	bar.add_child(_close_button)

## Recria os botões dos ramos (as árvores podem ter mudado: load, dados).
func _rebuild_branches() -> void:
	var ids := all_branches()
	if ids == _branch_ids and _branch_buttons.size() == ids.size():
		if _branch.is_empty() or not ids.has(_branch):
			_branch = ids[0] if not ids.is_empty() else ""
			_rebuild_graph()
		return
	for c in _branch_grid.get_children():
		_branch_grid.remove_child(c)
		c.queue_free()
	_branch_buttons.clear()
	_branch_ids = ids
	for id in ids:
		var b := Button.new()
		b.name = "Branch_" + id
		b.custom_minimum_size = BRANCH_BTN_SIZE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.toggle_mode = true
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 22)
		b.add_theme_font_size_override("font_size", 20)
		var sk := branch_skill(id)
		b.icon = SkillUI.icon(sk) if not sk.is_empty() else null
		# Faixa da cor da skill na lateral esquerda.
		var strip := ColorRect.new()
		strip.name = "Strip"
		strip.color = SkillUI.color(sk)
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		strip.offset_left = 3
		strip.offset_right = 7
		strip.offset_top = 5
		strip.offset_bottom = -5
		b.add_child(strip)
		var pts := Label.new()
		pts.name = "Spent"
		pts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pts.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
		pts.offset_left = -30
		pts.offset_right = -6
		pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pts.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pts.add_theme_color_override("font_color", INK_GOLD)
		b.add_child(pts)
		b.focus_entered.connect(select_branch.bind(id))
		b.pressed.connect(func():
			select_branch(id)
			_focus_first_node())
		_branch_grid.add_child(b)
		_branch_buttons[id] = b
	if _branch.is_empty() or not ids.has(_branch):
		_branch = ids[0] if not ids.is_empty() else ""
	_apply_filters()
	_rebuild_graph()

func _branch_tooltip(tree_id: String) -> String:
	var sk := branch_skill(tree_id)
	var n := PerkSystem.get_nodes(tree_id).size()
	return "%s — %d talentos\nSkill: %s\nPontos gastos aqui: %d" % [
		SkillUI.branch_name(tree_id, PerkSystem.get_tree_def(tree_id)), n,
		SkillUI.skill_name(sk) if not sk.is_empty() else "variada", branch_spent(tree_id)]

## Mostra/esconde ramos e apaga nós conforme a busca e o filtro.
func _apply_filters() -> void:
	for id in _branch_ids:
		(_branch_buttons[id] as Button).visible = _branch_has_match(id)
	var vis := visible_branches()
	if not vis.is_empty() and not vis.has(_branch):
		_branch = vis[0]
		_selected = ""
		_rebuild_graph()
	_refresh()

func _jump_to_first_match() -> void:
	for id in visible_branches():
		for pid in _sorted_nodes(id):
			if node_matches(id, pid):
				select_branch(id)
				if _node_buttons.has(pid):
					(_node_buttons[pid] as Button).grab_focus()
				return

func _focus_first_node() -> void:
	for pid in _sorted_nodes(_branch):
		if _node_buttons.has(pid):
			(_node_buttons[pid] as Button).grab_focus()
			return

func _focus_graph_or_list() -> void:
	if _node_buttons.has(_selected):
		UIFocus.grab_deferred(_node_buttons[_selected] as Button)
	elif _branch_buttons.has(_branch):
		UIFocus.grab_deferred(_branch_buttons[_branch] as Button)
	else:
		UIFocus.focus_first(_tree_area)

# --- Grafo do ramo ------------------------------------------------------------

## Nós do ramo em ordem de leitura (linha, depois coluna).
func _sorted_nodes(tree_id: String) -> Array[String]:
	var pos := _layout(tree_id)
	var ids: Array[String] = []
	for k in pos:
		ids.append(String(k))
	ids.sort_custom(func(a, b):
		var pa: Vector2i = pos[a]
		var pb: Vector2i = pos[b]
		return pa.y < pb.y or (pa.y == pb.y and pa.x < pb.x))
	return ids

## Posição (col, row) de cada nó: a do JSON se todos tiverem e não
## colidirem; senão automática (linha = profundidade nos requires).
func _layout(tree_id: String) -> Dictionary:
	var nodes := PerkSystem.get_nodes(tree_id)
	var pos := {}
	var used := {}
	var ok := true
	for id in nodes:
		var d: Dictionary = nodes[id]
		if not (d.has("col") and d.has("row")):
			ok = false
			break
		var p := Vector2i(int(d["col"]), int(d["row"]))
		if used.has(p) or p.x < 0 or p.y < 0:
			ok = false
			break
		used[p] = true
		pos[String(id)] = p
	if ok:
		return pos
	pos.clear()
	var depth := {}
	var order: Array = nodes.keys()
	for _i in nodes.size():
		var changed := false
		for id in order:
			var dd := 0
			for r in (nodes[id] as Dictionary).get("requires", []):
				if nodes.has(r):
					dd = maxi(dd, int(depth.get(String(r), 0)) + 1)
			if int(depth.get(String(id), -1)) != dd:
				depth[String(id)] = dd
				changed = true
		if not changed:
			break
	var per_row := {}
	for id in order:
		var r := mini(int(depth.get(String(id), 0)), 20)
		var c := int(per_row.get(r, 0))
		per_row[r] = c + 1
		pos[String(id)] = Vector2i(c, r)
	return pos

var _geo := {"col_w": COL_W_MAX, "row_h": ROW_H_MAX, "node_w": NODE_W_MAX}

func _node_pos(p: Vector2i) -> Vector2:
	return Vector2(TREE_LEFT + p.x * float(_geo["col_w"]), TREE_TOP + p.y * float(_geo["row_h"]))

func _rebuild_graph() -> void:
	for child in _tree_area.get_children():
		_tree_area.remove_child(child)
		child.queue_free()
	_node_buttons.clear()
	_lines.clear()
	if _branch.is_empty():
		_branch_title.text = "Nenhum ramo"
		_branch_sub.text = ""
		return
	var tdef: Dictionary = PerkSystem.get_tree_def(_branch)
	var sk := branch_skill(_branch)
	_branch_title.text = SkillUI.branch_name(_branch, tdef)
	_branch_title.add_theme_color_override("font_color", SkillUI.color(sk).darkened(0.45))
	var nodes := PerkSystem.get_nodes(_branch)
	var pos := _layout(_branch)
	var cols := 1
	var rows := 1
	for p: Vector2i in pos.values():
		cols = maxi(cols, p.x + 1)
		rows = maxi(rows, p.y + 1)
	var avail := _graph_scroll.size if _graph_scroll.size.x > 10 else Vector2(560, 400)
	# Ramo longo numa coluna só (ex.: 8 nós em sequência) não cabe na altura:
	# quebra em 2 colunas (metade de cima à esquerda, resto à direita).
	if cols == 1 and rows > 1 and TREE_TOP + rows * ROW_H_MIN > avail.y - 4:
		var per_col := int(ceil(rows / 2.0))
		for k in pos.keys():
			var q: Vector2i = pos[k]
			pos[k] = Vector2i(q.y / per_col, q.y % per_col)
		cols = 2
		rows = per_col
	var col_w := clampf((avail.x - TREE_LEFT - 12) / cols, COL_W_MIN, COL_W_MAX)
	var row_h := clampf((avail.y - TREE_TOP - 4) / rows, ROW_H_MIN, ROW_H_MAX)
	_geo = {"col_w": col_w, "row_h": row_h, "node_w": minf(NODE_W_MAX, col_w - 22.0)}
	var node_size := Vector2(float(_geo["node_w"]), NODE_H)
	_tree_area.custom_minimum_size = Vector2(TREE_LEFT + cols * col_w, TREE_TOP + rows * row_h)
	# Linhas primeiro (ficam atrás dos botões).
	var lanes_used: Array = []
	for perk_id in nodes:
		for req in (nodes[perk_id] as Dictionary).get("requires", []):
			if not pos.has(String(req)):
				continue
			var line := Line2D.new()
			line.width = 3.0
			line.joint_mode = Line2D.LINE_JOINT_ROUND
			for pt in _link_points(pos, pos[String(req)], pos[String(perk_id)], node_size, lanes_used):
				line.add_point(pt)
			line.set_meta("from", String(req))
			line.set_meta("to", String(perk_id))
			_tree_area.add_child(line)
			_lines.append(line)
	for perk_id in _sorted_nodes(_branch):
		var def: Dictionary = nodes[perk_id]
		var b := Button.new()
		b.name = "Node_" + perk_id
		b.custom_minimum_size = node_size
		b.size = node_size
		b.position = _node_pos(pos[perk_id])
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 24)
		var is_active := String(def.get("type", "")) == "active"
		var nsk := node_skill(_branch, perk_id)
		b.icon = SpriteLookup.for_spell(String(def.get("spell", ""))) if is_active else null
		if b.icon == null:
			b.icon = SkillUI.icon(nsk) if not nsk.is_empty() else null
		var bar := ColorRect.new()
		bar.name = "Match"
		bar.color = Color("f2c14e")
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		bar.offset_top = -5
		bar.offset_left = 6
		bar.offset_right = -6
		bar.offset_bottom = -2
		bar.visible = false
		b.add_child(bar)
		b.pressed.connect(_on_node_pressed.bind(perk_id))
		b.focus_entered.connect(_select.bind(perk_id))
		b.mouse_entered.connect(_select.bind(perk_id))
		_tree_area.add_child(b)
		_node_buttons[perk_id] = b
	# Do 1º nó, ← volta pro ramo na lista.
	for pid in _node_buttons:
		var nb: Button = _node_buttons[pid]
		if (pos[pid] as Vector2i).x == 0 and _branch_buttons.has(_branch):
			nb.focus_neighbor_left = nb.get_path_to(_branch_buttons[_branch])

## Pontos da linha requisito -> nó (reto, ou contornando pela lateral se
## houver nó no meio da coluna).
func _link_points(pos: Dictionary, pa: Vector2i, pb: Vector2i, node_size: Vector2, lanes_used: Array) -> Array:
	var a := _node_pos(pa)
	var b := _node_pos(pb)
	var blocked := false
	if pa.x == pb.x and absi(pb.y - pa.y) > 1:
		for p: Vector2i in pos.values():
			if p.x == pa.x and p.y > mini(pa.y, pb.y) and p.y < maxi(pa.y, pb.y):
				blocked = true
				break
	if not blocked:
		if pa.y == pb.y:  # mesma linha: lado a lado
			var left := a if a.x < b.x else b
			var right := b if a.x < b.x else a
			return [left + Vector2(node_size.x, node_size.y / 2.0), right + Vector2(0, node_size.y / 2.0)]
		return [a + Vector2(node_size.x / 2.0, node_size.y), b + Vector2(node_size.x / 2.0, 0)]
	var lo := mini(pa.y, pb.y)
	var hi := maxi(pa.y, pb.y)
	var pick_x := a.x + node_size.x + LANE_OFFSETS[0]
	var pick_side := 1
	var pick_lane := 0
	var found := false
	for lane in LANE_OFFSETS.size():
		for side in [1, -1]:
			var x_edge_c := a.x + node_size.x if side > 0 else a.x
			var x_c: float = x_edge_c + float(LANE_OFFSETS[lane]) * side
			if x_c < 1.0:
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
	var x_edge := a.x + node_size.x if pick_side > 0 else a.x
	var dy := 6.0 * float(pick_lane)
	var y0 := a.y + node_size.y / 2.0 + dy
	var y1 := b.y + node_size.y / 2.0 - dy
	return [Vector2(x_edge, y0), Vector2(pick_x, y0), Vector2(pick_x, y1), Vector2(x_edge, y1)]

# --- Estado / redesenho ------------------------------------------------------

func _refresh() -> void:
	var spent := PerkSystem.spent_points()
	_points_label.text = "Pontos livres: %d" % PerkSystem.points
	_points_label.add_theme_color_override("font_color", INK_GREEN if PerkSystem.points > 0 else INK_MUTED)
	_points_label.tooltip_text = "Pontos gastos na árvore: %d\nCada nível dá %d pontos de talento." % [spent, PerkSystem.POINTS_PER_LEVEL]
	for id in _branch_ids:
		var b: Button = _branch_buttons[id]
		var bs := branch_spent(id)
		b.text = SkillUI.branch_name(id, PerkSystem.get_tree_def(id))
		# QA v9: nomes longos ("Mago de Batalha") diminuem a fonte em vez de cortar.
		fit_font(b, 20, 15, BRANCH_BTN_SIZE.x - 66.0)
		(b.get_node("Spent") as Label).text = str(bs) if bs > 0 else ""
		b.tooltip_text = _branch_tooltip(id)
		b.set_pressed_no_signal(id == _branch)
		b.modulate = COLOR_MAXED if id == _branch else (Color(1, 1, 1) if bs == 0 else COLOR_PARTIAL)
	if not _branch.is_empty():
		var n := PerkSystem.get_nodes(_branch).size()
		var sk := branch_skill(_branch)
		var st := SkillUI.player_stats(get_tree())
		var scale_txt := ""
		if not sk.is_empty():
			scale_txt = "escala com %s" % SkillUI.skill_name(sk)
			if SkillUI.has_api(st):
				scale_txt += " (nv %d, %s)" % [SkillUI.level(st, sk), SkillUI.fmt_mult(SkillUI.mult(st, sk))]
		_branch_sub.text = "%d talentos · %d pt gastos%s" % [n, branch_spent(_branch), (" · " + scale_txt) if not scale_txt.is_empty() else ""]
	var filtering := not _filter_skill.is_empty() or not _search.is_empty()
	for perk_id: String in _node_buttons:
		var b: Button = _node_buttons[perk_id]
		var def := PerkSystem.get_perk(perk_id)
		var rank := PerkSystem.get_rank(perk_id)
		var mx := PerkSystem.max_rank(perk_id)
		var kind := "Ativa" if String(def.get("type", "")) == "active" else "Passiva"
		b.text = "%s\n%s · %d/%d" % [def.get("name", perk_id), kind, rank, mx]
		fit_font(b, -1, 14, b.custom_minimum_size.x - 58.0)
		var c := _state_color(perk_id)
		var hit := node_matches(_branch, perk_id)
		if filtering and not hit:
			c.a = DIM_ALPHA
		b.modulate = c
		(b.get_node("Match") as Control).visible = filtering and hit
		b.tooltip_text = _describe(perk_id, false)
	for line: Line2D in _lines:
		var owned := PerkSystem.get_rank(String(line.get_meta("from"))) > 0
		line.default_color = Color(INK_GOLD, 0.95) if owned else Color(0.42, 0.34, 0.24, 0.55)
	_refresh_reset()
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

func _refresh_reset() -> void:
	var has_reset := PerkSystem.has_method("reset_with_gold")
	_reset_button.visible = has_reset
	if not has_reset:
		return
	var cost := int(PerkSystem.reset_cost()) if PerkSystem.has_method("reset_cost") else 0
	_reset_button.disabled = PerkSystem.ranks.is_empty()
	_reset_button.text = ("Confirmar? (%d g)" % cost) if _reset_armed else ("Resetar (%d g)" % cost)
	_reset_button.tooltip_text = "Esquece todos os talentos e devolve os pontos.\nCusta %d de ouro. Aperte duas vezes para confirmar." % cost

func _select(perk_id: String) -> void:
	_selected = perk_id
	_refresh_details()

func _refresh_details() -> void:
	if _selected.is_empty() or PerkSystem.get_perk(_selected).is_empty():
		_detail_name.text = "Árvore livre"
		_detail_body.text = "Todos os ramos estão abertos: gaste pontos em qualquer um. Dentro do ramo, cada talento pede o anterior e as camadas mais fundas pedem pontos gastos no ramo.\nCada nível dá [b]2 pontos de talento[/b] e 1 de skill; o poder dos talentos [b]escala com a skill[/b] deles.\n\n[color=#2e7d1f]Verde[/color]: dá pra comprar.\n[color=#8a5a00]Dourado[/color]: comprado.\n[color=#7a7068]Cinza[/color]: bloqueado."
		_buy_button.disabled = true
		_buy_button.text = "Comprar"
		_place_button.visible = false
		return
	var def := PerkSystem.get_perk(_selected)
	_detail_name.text = String(def.get("name", _selected))
	_detail_body.text = _describe(_selected, true)
	var reason := PerkSystem.buy_block_reason(_selected)
	_buy_button.disabled = not reason.is_empty()
	_buy_button.text = ("Comprar (%d pt)" % PerkSystem.perk_cost(_selected)) if reason.is_empty() else reason
	_buy_button.tooltip_text = _buy_button.text
	var sid := _spell_of(_selected)
	_place_button.visible = not sid.is_empty() and PerkSystem.get_rank(_selected) > 0
	var caster := _caster()
	_place_button.text = "Na barra (trocar slot)" if caster and caster.knows_spell(sid) else "Colocar na barra"

func _spell_of(perk_id: String) -> String:
	var def := PerkSystem.get_perk(perk_id)
	if String(def.get("type", "")) != "active":
		return ""
	var sid := String(def.get("spell", ""))
	return sid if SpellDB.has_spell(sid) else ""

## Texto do nó (tooltip / painel de detalhes).
func _describe(perk_id: String, bbcode: bool) -> String:
	var def := PerkSystem.get_perk(perk_id)
	var lines: Array[String] = []
	var rank := PerkSystem.get_rank(perk_id)
	var mx := PerkSystem.max_rank(perk_id)
	var is_active := String(def.get("type", "")) == "active"
	if not bbcode:
		lines.append(String(def.get("name", perk_id)))
	lines.append(("Ativa" if is_active else "Passiva") + " — rank %d/%d — custo %d pt" % [rank, mx, PerkSystem.perk_cost(perk_id)])
	var desc := String(def.get("description", ""))
	if not desc.is_empty():
		lines.append(desc)
	# Escala pela skill do nó (API do Stats do Agente S).
	var tree_id := _tree_of(perk_id)
	var sk := node_skill(tree_id, perk_id) if not tree_id.is_empty() else String(def.get("skill", ""))
	if SkillUI.is_skill(sk):
		var st := SkillUI.player_stats(get_tree())
		var txt := "Escala com %s" % SkillUI.skill_name(sk)
		if SkillUI.has_api(st):
			txt += ": nível %d → %s" % [SkillUI.level(st, sk), SkillUI.fmt_mult(SkillUI.mult(st, sk))]
		lines.append(("[color=%s]%s[/color]" % [SkillUI.color(sk).darkened(0.5).to_html(false), txt]) if bbcode else txt)
	if is_active:
		var sid := String(def.get("spell", ""))
		var sp := SpellDB.get_spell(sid) if SpellDB.has_spell(sid) else {}
		# v14: recarga e poder no rank atual (rank_scaling do nó).
		var rm := PerkSystem.rank_mods_for(perk_id, maxi(1, rank))
		lines.append("Magia: %s (%s %d, recarga %.1fs)" % [sp.get("name", sid), sp.get("resource", "?"), int(sp.get("cost", 0)), float(sp.get("cooldown", 0)) * float(rm["cooldown"])])
		if rank > 1:
			lines.append("Poder do rank %d: %d%%" % [rank, int(round(float(rm["power"]) * 100.0))])
	else:
		var effects: Dictionary = def.get("effects", {})
		if not effects.is_empty() and not desc.contains("Por rank:"):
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
		lines.append("Nível mínimo: %d" % min_level)
	# v14: camada (portão) do nó.
	if not tree_id.is_empty():
		var g := PerkSystem.gate_for_row(tree_id, int(def.get("row", 0)))
		if int(g["points"]) > 0:
			var gate_ok := PerkSystem.gate_points_missing(perk_id) <= 0
			var gtxt := "Camada %s: %d pontos gastos no ramo (%d/%d)" % [String(g["name"]), int(g["points"]), PerkSystem.tree_points(tree_id), int(g["points"])]
			lines.append(("[color=%s]%s[/color]" % ["#2e7d1f" if gate_ok else "#b0281a", gtxt]) if bbcode else gtxt)
	if not bbcode:
		var reason := PerkSystem.buy_block_reason(perk_id)
		lines.append("Clique / A: comprar" if reason.is_empty() else reason)
	return "\n".join(lines)

func _tree_of(perk_id: String) -> String:
	if PerkSystem.get_nodes(_branch).has(perk_id):
		return _branch
	for id in _branch_ids:
		if PerkSystem.get_nodes(id).has(perk_id):
			return id
	return ""

# --- Blocos da barra (v10) ----------------------------------------------------

const TILE_SIZE := Vector2(80, 70)

## Título pequeno em cima de um grupo de blocos.
func _tile_section(title: String, content: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var l := Label.new()
	l.text = title
	l.theme_type_variation = &"MutedLabel"
	l.add_theme_font_size_override("font_size", 13)
	v.add_child(l)
	v.add_child(content)
	return v

## Bloco quadrado: tecla em cima, ícone no meio, nome (até 2 linhas) embaixo.
static func _make_tile(node_name: String) -> Button:
	var b := Button.new()
	b.name = node_name
	b.custom_minimum_size = TILE_SIZE
	var v := VBoxContainer.new()
	v.name = "Face"
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 3
	v.offset_right = -3
	v.offset_top = 2
	v.offset_bottom = -2
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var key := Label.new()
	key.name = "Key"
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.add_theme_font_size_override("font_size", 12)
	key.add_theme_color_override("font_color", Color(0.98, 0.84, 0.45))
	key.add_theme_constant_override("outline_size", 3)
	key.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	key.clip_text = true
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(key)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.custom_minimum_size = Vector2(28, 28)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(icon)
	var nm := Label.new()
	nm.name = "Name"
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.max_lines_visible = 2
	nm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nm.add_theme_font_size_override("font_size", 11)
	nm.add_theme_constant_override("line_spacing", -3)
	nm.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
	nm.add_theme_constant_override("outline_size", 3)
	nm.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.9))
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nm)
	return b

static func _set_tile(b: Button, key_text: String, spell_id: String, label: String) -> void:
	(b.get_node("Face/Key") as Label).text = key_text
	(b.get_node("Face/Icon") as TextureRect).texture = SpriteLookup.for_spell(spell_id) if not spell_id.is_empty() else null
	(b.get_node("Face/Name") as Label).text = label


func _refresh_loadout() -> void:
	var caster := _caster()
	if caster == null:
		return
	var prim := caster.get_primary()
	var prim_name := String(SpellDB.get_spell(prim).get("name", prim))
	_set_tile(_primary_button, InputHints.hint("attack"), prim, prim_name)
	_primary_button.tooltip_text = "Ataque: %s\nAtaque padrão (%s). Aperte para trocar." % [prim_name, InputHints.hint("attack")]
	for i in _slots_row.get_child_count():
		var b: Button = _slots_row.get_child(i)
		var sid := caster.get_spell_id(i)
		var nm := "—" if sid.is_empty() else String(SpellDB.get_spell(sid).get("name", sid))
		var keys := InputHints.hint("cast_%d" % (i + 1))
		# v12: magia de arco sem arco fica guardada no slot, mas some da barra.
		var hidden := not sid.is_empty() and not caster.is_spell_available(sid)
		_set_tile(b, keys, "" if hidden else sid, "—" if hidden else nm)
		b.tooltip_text = "Slot %d (%s): %s" % [i + 1, keys, nm]
		if hidden:
			b.tooltip_text = "Slot %d (%s): — (magia guardada: %s; %s)" % [i + 1, keys, nm, caster.weapon_block_reason(sid).to_lower()]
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
		# v12: as que exigem arma ausente (arco) não aparecem.
		if not caster.knows_spell(sid) and caster.is_spell_available(sid):
			off_bar.append(sid)
	if off_bar.is_empty():
		var l := Label.new()
		l.text = "— (tudo equipado)"
		l.theme_type_variation = &"MutedLabel"
		_extra_row.add_child(l)
	for sid in off_bar:
		var nm := String(SpellDB.get_spell(sid).get("name", sid))
		var b := _make_tile("Extra_" + sid)
		_set_tile(b, "+ equipar", sid, nm)
		b.tooltip_text = "%s — clique e depois escolha o slot da barra." % nm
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
		_hint_label.text = "Clique / A num talento compra. Clique num slot e depois em outro para reorganizar a barra. Busca: / · Filtro de skill: Y ou F."
		_hint_label.add_theme_color_override("font_color", INK_MUTED)

func _enter_place_mode(spell_id: String) -> void:
	var caster := _caster()
	if caster and not caster.is_spell_available(spell_id):
		EventBus.toast_requested.emit(caster.weapon_block_reason(spell_id))
		return
	_place_spell = spell_id
	_swap_from = -1
	_refresh_loadout()
	UIFocus.focus_first(_slots_row)

# --- Ações -------------------------------------------------------------------

## Clique / A no nó: compra se der; ativo comprado fora da barra → escolher
## slot; senão mostra o motivo.
func _on_node_pressed(perk_id: String) -> void:
	_select(perk_id)
	if PerkSystem.can_buy(perk_id):
		buy_selected()
		return
	var sid := _spell_of(perk_id)
	var caster := _caster()
	if not sid.is_empty() and PerkSystem.get_rank(perk_id) > 0 and caster and not caster.knows_spell(sid):
		_enter_place_mode(sid)
		return
	EventBus.toast_requested.emit(PerkSystem.buy_block_reason(perk_id))

## Compra 1 rank do nó selecionado (true se comprou).
func buy_selected() -> bool:
	if _selected.is_empty():
		return false
	var focus_back := _selected
	if not PerkSystem.buy(_selected):
		return false
	_refresh()
	# Sem modo de colocação, volta o foco pro nó comprado.
	if _place_spell.is_empty() and _node_buttons.has(focus_back):
		(_node_buttons[focus_back] as Button).grab_focus()
	return true

func _on_buy_pressed() -> void:
	buy_selected()

func _on_place_pressed() -> void:
	var sid := _spell_of(_selected)
	if not sid.is_empty():
		_enter_place_mode(sid)

func _on_reset_pressed() -> void:
	if not _reset_armed:
		_reset_armed = true
		_refresh_reset()
		return
	_reset_armed = false
	PerkSystem.reset_with_gold()
	_refresh()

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
		_refresh_details()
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
