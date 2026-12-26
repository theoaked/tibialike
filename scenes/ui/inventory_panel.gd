extends CanvasLayer
## Inventário (v8): aba "inventory" do menu de personagem (CharacterMenu).
##
## Três colunas:
##  - **Mochila** (lista): uma linha por pilha — ícone, nome na cor da
##    raridade, resumo (tipo/atributos ou efeito) e quantidade. Ordenar
##    (botão / Y do gamepad: tipo → nome → raridade → valor) e filtrar
##    (Tudo, Equipáveis, Consumíveis, Materiais, Missão).
##  - **Equipamento**: o boneco do player (CharacterVisual com a aparência e
##    o equipamento atuais) com os 11 slots em volta — elmo no topo;
##    coluna da esquerda: ombros, arma, luvas, calças; da direita: armadura,
##    mão oposta (escudo, foco ou faca), cinto, botas — e o bônus total.
##  - **Detalhes** (ItemDetails: descrição + comparação com o equipado) e os
##    botões de ação do item selecionado: Usar/Equipar/Desequipar e Soltar.
##
## Seleção e ações:
##  - Teclado/gamepad: o foco é a seleção; A/Enter = ação principal
##    (usar poção, equipar, desequipar), X/Delete = soltar (pede
##    confirmação: aperte de novo), Y = trocar a ordenação.
##  - Mouse: clique seleciona; duplo clique ou botão direito = ação
##    principal; botões "Usar/Equipar" e "Soltar" ao lado dos detalhes.
##  - Soltar: o item vai para um tile livre ao lado do player (some ao
##    trocar de mapa, como qualquer item no chão). Itens de missão não saem.
##  - v11 — Mão oposta: faca selecionada na mochila ganha o botão "Mão
##    oposta" (atalho R no teclado / R3 no controle) que a equipa na mão
##    oposta (dual wield, precisa de faca na mão principal). Equipar
##    normal (A/Enter/duplo clique) põe na mão principal.
##
## Embutido no menu: o conteúdo (`get_tab_content`) é movido para a página
## da aba; este CanvasLayer fica escondido e `open()/close()/is_open()`
## passam a falar com o menu (compat com código/checagens antigas). Sem
## menu (cena de teste sem HUD), abre sozinho como antes, pausando via
## UIPause.

const TAB_ID := "inventory"
const ROW_HEIGHT := 50
const ICON_SIZE := Vector2(32, 32)
## Equipamento ao redor do boneco, com os anéis abaixo dos pés.
const EQUIP_SLOT_SIZE := Vector2(56, 56)
const DOLL_SIZE := Vector2(340, 360)
## Boneco em 4x (só na UI).
const DOLL_SCALE := 4.0
## Posição de cada slot em volta do boneco (canto superior esquerdo; o
## rótulo fica logo acima). Quadro útil: 320×344. Elmo no topo, no meio;
## colunas dos lados com 4 linhas (y = 18, 102, 186, 270).
const DOLL_SLOTS := {
	"helmet": Vector2(132, 18),
	"shoulders": Vector2(8, 18),
	"armor": Vector2(256, 18),
	"weapon": Vector2(8, 102),
	"shield": Vector2(256, 102),
	"gloves": Vector2(8, 186),
	"belt": Vector2(256, 186),
	"legs": Vector2(8, 270),
	"ring": Vector2(91, 270),
	"ring2": Vector2(173, 270),
	"boots": Vector2(256, 270),
}
## Largura do rótulo do slot (centrado no slot).
const DOLL_CAPTION_W := 84.0
## Altura (no quadro do boneco) onde fica o meio da arte do personagem.
const DOLL_FIGURE_Y := 166.0
## Ordem dos tipos na ordenação "Tipo".
const TYPE_ORDER := ["weapon", "armor", "helmet", "shield", "shoulders", "gloves", "belt", "legs", "boots", "ring", "elemental", "passive", "potion", "misc", "quest"]
const RARITY_ORDER := ["legendary", "epic", "rare", "uncommon", "common", "quest"]
const SORT_MODES := ["type", "name", "rarity", "value"]
const SORT_NAMES := {"type": "Tipo", "name": "Nome", "rarity": "Raridade", "value": "Valor"}
const FILTERS := ["all", "equip", "use", "misc", "quest"]
const FILTER_NAMES := {"all": "Tudo", "equip": "Equipáveis", "use": "Consumíveis", "misc": "Materiais", "quest": "Missão"}
const DROP_CONFIRM_TIME := 3.0
const ROW_SELECTED_BG := Color(0.55, 0.36, 0.12, 0.30)
const ROW_HOVER_BG := Color(0.47, 0.33, 0.16, 0.16)
const ROW_LINE := Color(0.47, 0.35, 0.2, 0.25)
const INK_RED := Color("b0281a")
const SLOT_SELECTED := Color(1.25, 1.1, 0.7)

@onready var _frame_margin: MarginContainer = $Root/Panel/Margin

var inventory: Inventory
var equipment: Equipment
var details: ItemDetails

var sort_mode := "type"
var filter := "all"

var _menu: Node = null
var _content: HBoxContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
var _bag_label: Label
var _expand_btn: Button
var _expand_left := 0.0
var _sort_btn: Button
var _filter_btns: Dictionary = {}
var _equip_buttons: Dictionary = {}  # slot -> ItemButton
var _equip_stats_label: Label
var _gold_label: Label
var _sel_label: Label
var _use_btn: Button
var _offhand_btn: Button
var _drop_btn: Button
var _quick_row: HBoxContainer
var _quick_btns: Array[Button] = []
var _doll_anchor: Node2D
var _doll: CharacterVisual

## Seleção: {kind: "bag"|"equip", index (bag), slot (equip), key}.
var _selected: Dictionary = {}
var _drop_armed := ""
var _drop_armed_left := 0.0
var _mouse_frame := -1
var _refresh_queued := false
var _styles: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_to_group("character_menu_tab")
	_make_styles()
	_build()
	_frame_margin.add_child(_content)
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_node("Inventory"):
		bind(player.get_node("Inventory") as Inventory)
	else:
		push_warning("InventoryPanel: player ou Inventory não encontrado")
	if player and player.has_node("Equipment"):
		bind_equipment(player.get_node("Equipment") as Equipment)
	EventBus.class_applied.connect(func(_c): _refresh_doll.call_deferred())
	_register_with_menu.call_deferred()

func _register_with_menu() -> void:
	var m := CharacterMenu.instance()
	if m and _menu == null:
		m.register_tab(TAB_ID, self)

# --- Interface de aba (CharacterMenu) ----------------------------------------

func get_tab_content() -> Control:
	return _content

func attach_menu(menu: Node) -> void:
	_menu = menu
	if visible:
		visible = false
		UIPause.release(self)

func on_tab_shown() -> void:
	_refresh()
	_refresh_equipment()
	_refresh_doll()
	_select_none()
	var target := UIFocus.find_first(_list)
	if target == null:
		target = UIFocus.find_first(_content)
	if target:
		UIFocus.grab_deferred(target)

func on_tab_hidden() -> void:
	_cancel_expansion()
	_disarm_drop()

func tab_input(event: InputEvent) -> bool:
	if event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_X:
				drop_selected()
				return true
			JOY_BUTTON_Y:
				cycle_sort()
				return true
			JOY_BUTTON_RIGHT_STICK:
				return equip_selected_offhand()
	elif event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).physical_keycode == KEY_DELETE:
			drop_selected()
			return true
		if (event as InputEventKey).physical_keycode == KEY_R:
			return equip_selected_offhand()
	return false

# --- Abrir / fechar (compat) -------------------------------------------------

func is_open() -> bool:
	if _menu:
		return _menu.is_tab_open(TAB_ID)
	return visible

func open() -> void:
	if _menu:
		_menu.open_tab(TAB_ID)
		return
	if visible or UIPause.is_blocked(self):
		return
	visible = true
	UIPause.acquire(self)
	on_tab_shown()

func close() -> void:
	if _menu:
		if _menu.is_tab_open(TAB_ID):
			_menu.close()
		return
	if not visible:
		return
	on_tab_hidden()
	visible = false
	get_viewport().gui_release_focus()
	UIPause.release(self)

## Só sem menu (modo antigo). Com menu, os atalhos são dele.
func _unhandled_input(event: InputEvent) -> void:
	if _menu:
		return
	if event.is_action_pressed("toggle_inventory"):
		if visible:
			close()
			get_viewport().set_input_as_handled()
		elif not UIPause.is_blocked(self):
			open()
			get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif visible and tab_input(event):
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _expand_left > 0.0:
		_expand_left -= delta
		if _expand_left <= 0.0:
			_cancel_expansion()
	if _drop_armed_left > 0.0:
		_drop_armed_left -= delta
		if _drop_armed_left <= 0.0:
			_disarm_drop()

# --- Ligação com o player ----------------------------------------------------

func bind(inv: Inventory) -> void:
	inventory = inv
	inventory.changed.connect(_queue_refresh)
	_refresh()

func bind_equipment(eq: Equipment) -> void:
	equipment = eq
	equipment.changed.connect(_refresh_equipment)
	_refresh_equipment()

func _player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D

func _shown() -> bool:
	return is_open()

# --- Montagem ----------------------------------------------------------------

func _make_styles() -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.border_width_bottom = 1
	normal.border_color = ROW_LINE
	normal.content_margin_left = 8
	normal.content_margin_right = 10
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = ROW_HOVER_BG
	var selected := normal.duplicate() as StyleBoxFlat
	selected.bg_color = ROW_SELECTED_BG
	selected.border_width_left = 3
	selected.border_color = Color("b07a1e")
	_styles = {"normal": normal, "hover": hover, "selected": selected}

func _build() -> void:
	_content = HBoxContainer.new()
	_content.name = "InventoryTab"
	_content.add_theme_constant_override("separation", 14)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL

	# --- Mochila (lista) ---
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(470, 0)
	left.add_theme_constant_override("separation", 6)
	_content.add_child(left)
	var top := HBoxContainer.new()
	left.add_child(top)
	_bag_label = Label.new()
	_bag_label.theme_type_variation = &"HeaderLabel"
	_bag_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_bag_label)
	_expand_btn = Button.new()
	_expand_btn.name = "ExpandBag"
	_expand_btn.pressed.connect(_expand_bag)
	_expand_btn.focus_exited.connect(_cancel_expansion)
	top.add_child(_expand_btn)
	_sort_btn = Button.new()
	_sort_btn.name = "Sort"
	_sort_btn.tooltip_text = "Trocar a ordem da lista (Y no controle)"
	_sort_btn.pressed.connect(cycle_sort)
	top.add_child(_sort_btn)
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 4)
	left.add_child(filters)
	var group := ButtonGroup.new()
	for f: String in FILTERS:
		var b := Button.new()
		b.text = FILTER_NAMES[f]
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.button_pressed = f == filter
		b.pressed.connect(set_filter.bind(f))
		for k in ["font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(k, Color("ffd75a"))
		filters.add_child(b)
		_filter_btns[f] = b
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"InsetPanel"
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(frame)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	frame.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "List"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 0)
	_list.set_meta("focus_list", true)
	_scroll.add_child(_list)

	# --- Equipamento (boneco) ---
	var center := VBoxContainer.new()
	center.custom_minimum_size = Vector2(DOLL_SIZE.x, 0)
	center.add_theme_constant_override("separation", 4)
	_content.add_child(center)
	var eq_title := Label.new()
	eq_title.theme_type_variation = &"HeaderLabel"
	eq_title.text = "Equipamento"
	eq_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(eq_title)
	var doll_frame := PanelContainer.new()
	doll_frame.theme_type_variation = &"InsetPanel"
	center.add_child(doll_frame)
	var doll := Control.new()
	doll.name = "Doll"
	doll.custom_minimum_size = DOLL_SIZE - Vector2(20, 16)
	doll_frame.add_child(doll)
	_build_doll(doll)
	_equip_stats_label = Label.new()
	_equip_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_equip_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	center.add_child(_equip_stats_label)
	_gold_label = Label.new()
	_gold_label.theme_type_variation = &"HeaderLabel"
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gold_label.add_theme_color_override("font_color", Color("8a5a00"))
	center.add_child(_gold_label)

	# --- Detalhes + ações ---
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	_content.add_child(right)
	details = ItemDetails.new()
	details.custom_minimum_size = Vector2(300, 0)
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.set_hint("Selecione um item da mochila ou do boneco para ver os detalhes e comparar com o que está equipado.")
	right.add_child(details)
	_sel_label = Label.new()
	_sel_label.theme_type_variation = &"MutedLabel"
	_sel_label.clip_text = true
	_sel_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	right.add_child(_sel_label)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	right.add_child(actions)
	_use_btn = Button.new()
	_use_btn.name = "Use"
	_use_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_use_btn.pressed.connect(use_selected)
	actions.add_child(_use_btn)
	_offhand_btn = Button.new()
	_offhand_btn.name = "Offhand"
	_offhand_btn.text = "Mão oposta"
	_offhand_btn.tooltip_text = "Equipar esta faca na mão oposta (R / R3)"
	_offhand_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_offhand_btn.pressed.connect(equip_selected_offhand)
	_offhand_btn.visible = false
	actions.add_child(_offhand_btn)
	_drop_btn = Button.new()
	_drop_btn.name = "Drop"
	_drop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drop_btn.pressed.connect(drop_selected)
	actions.add_child(_drop_btn)
	# v13: poção selecionada → atalho de poção rápida 1 ou 2.
	_quick_row = HBoxContainer.new()
	_quick_row.name = "QuickRow"
	_quick_row.add_theme_constant_override("separation", 6)
	_quick_row.visible = false
	right.add_child(_quick_row)
	var ql := Label.new()
	ql.text = "Poção rápida:"
	ql.theme_type_variation = &"MutedLabel"
	_quick_row.add_child(ql)
	for i in Inventory.QUICK_COUNT:
		var qb := Button.new()
		qb.name = "Quick%d" % (i + 1)
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.pressed.connect(set_selected_quick.bind(i))
		_quick_row.add_child(qb)
		_quick_btns.append(qb)
	var hint := Label.new()
	hint.theme_type_variation = &"MutedLabel"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "A / Enter / duplo clique: usar · R / R3: outro anel ou faca na mão oposta · X / Delete: soltar · Y: ordenar"
	right.add_child(hint)
	_refresh_actions()

## Boneco no meio, slots em volta (posições em DOLL_SLOTS).
func _build_doll(doll: Control) -> void:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = Vector2.ZERO
	doll.add_child(holder)
	_doll_anchor = Node2D.new()
	_doll_anchor.scale = Vector2(DOLL_SCALE, DOLL_SCALE)
	_doll_anchor.position = Vector2((DOLL_SIZE.x - 20) * 0.5, DOLL_FIGURE_Y + 12.0)
	holder.add_child(_doll_anchor)
	_doll = (load("res://scripts/visual/character_visual.gd") as GDScript).new() as CharacterVisual
	_doll.name = "DollVisual"
	_doll.auto_motion = false
	_doll_anchor.add_child(_doll)
	for slot: String in DOLL_SLOTS:
		var pos: Vector2 = DOLL_SLOTS[slot]
		var cap := Label.new()
		cap.name = "Cap_" + slot
		cap.theme_type_variation = &"MutedLabel"
		cap.text = String(Equipment.SLOT_NAMES.get(slot, slot))
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.add_theme_font_size_override("font_size", 14)
		var cap_x := clampf(pos.x + (EQUIP_SLOT_SIZE.x - DOLL_CAPTION_W) * 0.5, 0.0, DOLL_SIZE.x - 20.0 - DOLL_CAPTION_W)
		cap.position = Vector2(cap_x, pos.y - 18)
		cap.size = Vector2(DOLL_CAPTION_W, 18)
		cap.clip_text = true
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		doll.add_child(cap)
		var b := ItemButton.new()
		b.name = "Slot_" + slot
		b.position = pos
		b.size = EQUIP_SLOT_SIZE
		b.custom_minimum_size = EQUIP_SLOT_SIZE
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width", 42)
		b.add_theme_font_size_override("font_size", 10)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.clip_text = true
		UIFocus.set_key(b, "eq:" + slot)
		b.item_hovered.connect(_on_item_hovered)
		b.mouse_exited.connect(_sync_details)
		b.focus_entered.connect(_select_equip.bind(slot))
		b.gui_input.connect(_on_row_gui_input.bind(b, func(): _select_equip(slot), func(): _unequip(slot)))
		b.pressed.connect(_on_row_pressed.bind(func(): _select_equip(slot), func(): _unequip(slot)))
		doll.add_child(b)
		_equip_buttons[slot] = b

# --- Lista -------------------------------------------------------------------

func _queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	_deferred_refresh.call_deferred()

## Fechado: não remonta a lista (a aba remonta ao aparecer).
func _deferred_refresh() -> void:
	_refresh_queued = false
	if _shown():
		_refresh()

## Entradas da mochila já filtradas e ordenadas: [{index, item_id, count}].
func list_entries() -> Array:
	var out: Array = []
	if inventory == null:
		return out
	for i in inventory.slots.size():
		var s: Dictionary = inventory.slots[i]
		if s.is_empty():
			continue
		var id := String(s["item_id"])
		if _passes_filter(id):
			out.append({"index": i, "item_id": id, "count": int(s["count"])})
	out.sort_custom(_sort_less)
	return out

func _passes_filter(item_id: String) -> bool:
	var item := ItemDB.get_item(item_id)
	match filter:
		"equip":
			return ItemDB.is_equipable(item_id)
		"use":
			return not (item.get("use_effect", {}) as Dictionary).is_empty()
		"quest":
			return String(item.get("type", "")) == "quest"
		"misc":
			return not ItemDB.is_equipable(item_id) and (item.get("use_effect", {}) as Dictionary).is_empty() and String(item.get("type", "")) != "quest"
	return true

func _sort_less(a: Dictionary, b: Dictionary) -> bool:
	var ia := ItemDB.get_item(a["item_id"])
	var ib := ItemDB.get_item(b["item_id"])
	var na := String(ia.get("name", a["item_id"]))
	var nb := String(ib.get("name", b["item_id"]))
	var ka: Variant
	var kb: Variant
	match sort_mode:
		"name":
			ka = na.naturalnocasecmp_to(nb)
			if ka != 0:
				return ka < 0
		"rarity":
			ka = RARITY_ORDER.find(ItemDB.tier(a["item_id"]))
			kb = RARITY_ORDER.find(ItemDB.tier(b["item_id"]))
			if ka != kb:
				return ka < kb
		"value":
			ka = int(ia.get("value", 0))
			kb = int(ib.get("value", 0))
			if ka != kb:
				return ka > kb
		_:
			ka = _type_rank(a["item_id"])
			kb = _type_rank(b["item_id"])
			if ka != kb:
				return ka < kb
	var c := na.naturalnocasecmp_to(nb)
	if c != 0:
		return c < 0
	return int(a["index"]) < int(b["index"])

func _type_rank(item_id: String) -> int:
	var item := ItemDB.get_item(item_id)
	var t := String(item.get("type", "misc"))
	if ItemDB.is_equipable(item_id):
		t = String(ItemDB.get_equip(item_id).get("slot", t))
	var r := TYPE_ORDER.find(t)
	return r if r >= 0 else TYPE_ORDER.size()

func cycle_sort() -> void:
	sort_mode = SORT_MODES[(SORT_MODES.find(sort_mode) + 1) % SORT_MODES.size()]
	_refresh()

func set_sort(mode: String) -> void:
	if SORT_MODES.has(mode):
		sort_mode = mode
		_refresh()

func set_filter(f: String) -> void:
	if not FILTERS.has(f):
		return
	filter = f
	for k: String in _filter_btns:
		(_filter_btns[k] as Button).set_pressed_no_signal(k == f)
	_refresh()

func _cancel_expansion() -> void:
	_expand_left = 0.0
	if not inventory or not _expand_btn:
		return
	var price := inventory.expansion_price()
	if price == 0 and _expand_btn.has_focus():
		_sort_btn.grab_focus()
	_expand_btn.disabled = price == 0
	_expand_btn.text = "+%d espaços · %d g" % [Inventory.EXPANSION_SIZE, price] if price else "Capacidade máxima"

func _expand_bag() -> void:
	var price := inventory.expansion_price()
	if inventory.gold < price:
		EventBus.toast_requested.emit("Faltam %d de ouro para ampliar a mochila." % (price - inventory.gold))
	elif _expand_left <= 0.0:
		_expand_left = DROP_CONFIRM_TIME
		_expand_btn.text = "Confirmar %d g?" % price
	elif inventory.expand_bag():
		_cancel_expansion()
		EventBus.toast_requested.emit("Mochila ampliada para %d espaços." % inventory.slots.size())

func _refresh() -> void:
	if inventory == null or _list == null:
		return
	var memo := UIFocus.remember(_content) if _shown() else {}
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var used := 0
	for s: Dictionary in inventory.slots:
		if not s.is_empty():
			used += 1
	_cancel_expansion()
	_bag_label.text = "Mochila  %d / %d" % [used, inventory.slots.size()]
	_sort_btn.text = "Ordenar: %s" % SORT_NAMES[sort_mode]
	_gold_label.text = "Ouro: %d" % inventory.gold
	var seen: Dictionary = {}
	var entries := list_entries()
	for e: Dictionary in entries:
		var id: String = e["item_id"]
		var n := int(seen.get(id, 0))
		seen[id] = n + 1
		_list.add_child(_make_row(e, "inv:%s#%d" % [id, n]))
	if entries.is_empty():
		var empty := Label.new()
		empty.theme_type_variation = &"MutedLabel"
		empty.text = "Nada aqui." if used > 0 else "A mochila está vazia."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.custom_minimum_size = Vector2(0, 60)
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_list.add_child(empty)
	_revalidate_selection()
	if not memo.is_empty():
		UIFocus.restore(_content, memo)
	_sync_details()

func _make_row(e: Dictionary, key: String) -> ItemButton:
	var id: String = e["item_id"]
	var index: int = e["index"]
	var item := ItemDB.get_item(id)
	var b := ItemButton.new()
	b.item_id = id
	b.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.set_meta("slot_index", index)
	UIFocus.set_key(b, key)
	var selected := String(_selected.get("key", "")) == key
	_apply_row_style(b, selected)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8
	row.offset_right = -10
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var icon := TextureRect.new()
	icon.texture = SpriteLookup.for_item(id)
	icon.custom_minimum_size = ICON_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", -4)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(texts)
	var name_l := Label.new()
	name_l.text = String(item.get("name", id))
	name_l.add_theme_color_override("font_color", Color(ItemDB.tier_color(id)))
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(name_l)
	var sub := Label.new()
	sub.theme_type_variation = &"MutedLabel"
	var summary := item_summary(id)
	sub.text = summary["text"]
	if summary["bad"]:
		sub.add_theme_color_override("font_color", INK_RED)
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(sub)
	var count_l := Label.new()
	count_l.theme_type_variation = &"HeaderLabel"
	count_l.text = "x%d" % int(e["count"]) if int(e["count"]) > 1 else ""
	count_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	count_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(count_l)
	var select_cb := func(): _select_bag(index, key)
	var act_cb := func(): _use_bag(index)
	b.item_hovered.connect(_on_item_hovered)
	b.mouse_exited.connect(_sync_details)
	b.focus_entered.connect(select_cb)
	b.gui_input.connect(_on_row_gui_input.bind(b, select_cb, act_cb))
	b.pressed.connect(_on_row_pressed.bind(select_cb, act_cb))
	return b

func _apply_row_style(b: Button, selected: bool) -> void:
	var st: StyleBox = _styles["selected"] if selected else _styles["normal"]
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", _styles["selected"] if selected else _styles["hover"])
	b.add_theme_stylebox_override("pressed", _styles["selected"])
	b.add_theme_stylebox_override("hover_pressed", _styles["selected"])
	b.add_theme_stylebox_override("disabled", st)

## Resumo de 1 linha: {text, bad}. v9: sem trava de classe — `bad` é sempre
## false para equipáveis (mantido pelo formato).
static func item_summary(item_id: String) -> Dictionary:
	var item := ItemDB.get_item(item_id)
	var t := String(item.get("type", "misc"))
	if ItemDB.is_equipable(item_id):
		var eq := ItemDB.get_equip(item_id)
		var parts: Array[String] = [String(Equipment.SLOT_NAMES.get(String(eq.get("slot", "")), "Equipável"))]
		if t == "ring":
			parts[0] = "Anel"
		# v11: arma/mão oposta mostram o tipo e as mãos ("Faca · 1 mão").
		var wt := WeaponTypes.type_name(item_id)
		if not wt.is_empty():
			var hands := "mão oposta" if String(eq.get("slot", "")) == "shield" else ("2 mãos" if WeaponTypes.is_two_handed(item_id) else "1 mão")
			parts = [wt, hands]
		var st := ItemDB.equip_stats(item_id)
		for k: String in st:
			if int(st[k]) != 0:
				parts.append("%s %d" % [k, int(st[k])])
		# v12: bônus passivos curtos (velocidade das botas, crítico das luvas...).
		if not ItemDB.is_legendary(item_id):
			for row: Dictionary in ItemDB.compare_passives(item_id, ""):
				var d := float(row["delta"])
				parts.append("%s %s%s" % [row["label"], "+" if d > 0.0 else "-",
					ItemDB._pct(absf(d)) if bool(row["pct"]) else ItemDB._num(absf(d))])
		if ItemDB.is_legendary(item_id):
			parts.append("Lendário")
		return {"text": " · ".join(parts), "bad": false}
	var effect: Dictionary = item.get("use_effect", {})
	if not effect.is_empty():
		return {"text": "Consumível · " + ItemDB.describe_use_effect(effect), "bad": false}
	var type_name := String(ItemDB.TYPE_NAMES.get(t, "Item"))
	if t == "quest":
		return {"text": type_name, "bad": false}
	return {"text": "%s · vende por %d g" % [type_name, ItemDB.sell_price(item_id)], "bad": false}

# --- Equipamento / boneco ----------------------------------------------------

func _refresh_equipment() -> void:
	if equipment == null or _equip_stats_label == null:
		return
	for slot: String in _equip_buttons:
		var btn: ItemButton = _equip_buttons[slot]
		var item_id := equipment.get_item(slot)
		btn.item_id = item_id
		btn.icon = SpriteLookup.for_item(item_id) if not item_id.is_empty() else null
		btn.text = "—" if item_id.is_empty() else ""
		# v12: item sem ícone (arte ainda não feita) mostra o nome no slot.
		if not item_id.is_empty() and btn.icon == null:
			btn.text = String(ItemDB.get_item(item_id).get("name", item_id))
		btn.modulate = SLOT_SELECTED if _is_selected_equip(slot) else Color.WHITE
	_equip_stats_label.text = "Ataque %d · Distância %d\nDefesa %d · Poder mágico %d" % [
		equipment.get_attack("melee"),
		equipment.get_attack("ranged"),
		equipment.get_defense(),
		equipment.get_magic_power(),
	]
	_refresh_doll()
	_refresh_actions()
	_sync_details()

## Boneco: aparência + classe + equipamento atuais, de frente, centrado.
func _refresh_doll() -> void:
	if _doll == null or not is_instance_valid(_doll) or not _doll.is_inside_tree():
		return
	var cls := GameState.player_class if not GameState.player_class.is_empty() else "knight"
	_doll.set_appearance(GameState.appearance)
	_doll.set_class(cls)
	var gear: Dictionary = {}
	for s in Equipment.SLOTS:
		gear[s] = equipment.get_item(s) if equipment else ""
	_doll.set_equipment(gear)
	_doll.face(Vector2.DOWN)
	var top := _doll.visual_top()
	if not is_nan(top):
		var mid := (top + CharacterVisual.FOOT_Y) * 0.5
		_doll_anchor.position.y = roundf(DOLL_FIGURE_Y - mid * DOLL_SCALE)

## Item de cada slot como o boneco mostra (testes).
func doll_equipment() -> Dictionary:
	return _doll.get("_equipped") if _doll else {}

# --- Seleção / ações ---------------------------------------------------------

func _on_row_gui_input(event: InputEvent, b: Control, select_cb: Callable, act_cb: Callable) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			# O `pressed` do botão sai neste mesmo frame: foi clique de mouse.
			_mouse_frame = Engine.get_process_frames()
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click:
			select_cb.call()
			act_cb.call()
			b.accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			b.grab_focus()
			select_cb.call()
			act_cb.call()
			b.accept_event()

## Clique de mouse só seleciona; A/Enter (foco) faz a ação principal.
func _on_row_pressed(select_cb: Callable, act_cb: Callable) -> void:
	select_cb.call()
	if _mouse_frame == Engine.get_process_frames():
		return
	act_cb.call()

func _select_bag(index: int, key: String) -> void:
	if String(_selected.get("key", "")) != key:
		_disarm_drop()
	_selected = {"kind": "bag", "index": index, "key": key}
	_apply_selection_styles()

func _select_equip(slot: String) -> void:
	if String(_selected.get("key", "")) != "eq:" + slot:
		_disarm_drop()
	_selected = {"kind": "equip", "slot": slot, "key": "eq:" + slot}
	_apply_selection_styles()

func _select_none() -> void:
	_selected = {}
	_disarm_drop()
	_apply_selection_styles()
	if details:
		details.clear()

func _is_selected_equip(slot: String) -> bool:
	return String(_selected.get("kind", "")) == "equip" and String(_selected.get("slot", "")) == slot

## Item selecionado ("" = nada).
func selected_item() -> String:
	match String(_selected.get("kind", "")):
		"bag":
			var i := int(_selected["index"])
			if inventory and i >= 0 and i < inventory.slots.size() and not (inventory.slots[i] as Dictionary).is_empty():
				return String(inventory.slots[i]["item_id"])
		"equip":
			return equipment.get_item(String(_selected["slot"])) if equipment else ""
	return ""

## Depois de reconstruir a lista: a linha selecionada ainda existe? (O
## índice do slot pode ter outro item; a chave diz qual é.)
func _revalidate_selection() -> void:
	if String(_selected.get("kind", "")) != "bag":
		_apply_selection_styles()
		return
	for b in _list.get_children():
		if b is ItemButton and String(b.get_meta("focus_key", "")) == String(_selected["key"]):
			_selected["index"] = int(b.get_meta("slot_index"))
			_apply_selection_styles()
			return
	_selected = {}
	_disarm_drop()
	_apply_selection_styles()

func _apply_selection_styles() -> void:
	if _list == null:
		return
	var key := String(_selected.get("key", ""))
	for b in _list.get_children():
		if b is ItemButton:
			_apply_row_style(b, String(b.get_meta("focus_key", "")) == key and not key.is_empty())
	for slot: String in _equip_buttons:
		(_equip_buttons[slot] as Control).modulate = SLOT_SELECTED if _is_selected_equip(slot) else Color.WHITE
	_refresh_actions()
	_sync_details()

func _refresh_actions() -> void:
	if _use_btn == null:
		return
	var id := selected_item()
	var kind := String(_selected.get("kind", ""))
	_refresh_offhand_btn(id, kind)
	_refresh_quick_row(id, kind)
	if id.is_empty():
		_sel_label.text = "Nenhum item selecionado."
		_use_btn.text = "Usar"
		_use_btn.disabled = true
		_drop_btn.text = "Soltar"
		_drop_btn.disabled = true
		return
	_sel_label.text = "Selecionado: %s" % String(ItemDB.get_item(id).get("name", id))
	if kind == "equip":
		_use_btn.text = "Desequipar"
		_use_btn.disabled = false
		_drop_btn.text = "Soltar"
		_drop_btn.disabled = true
		return
	var item := ItemDB.get_item(id)
	if ItemDB.is_equipable(id):
		_use_btn.text = "Equipar"
		if item.get("type") == "ring" and equipment:
			_use_btn.text = Equipment.SLOT_NAMES[equipment.target_slot_for(id)]
		_use_btn.disabled = false
	elif not (item.get("use_effect", {}) as Dictionary).is_empty():
		_use_btn.text = "Usar"
		_use_btn.disabled = false
	else:
		_use_btn.text = "Usar"
		_use_btn.disabled = true
	var is_quest := String(item.get("type", "")) == "quest"
	_drop_btn.disabled = is_quest
	_drop_btn.text = "Confirmar: soltar?" if _drop_armed == String(_selected["key"]) else ("Soltar" if not is_quest else "Item de missão")

## v13: linha "Poção rápida" só para consumível da mochila; o botão do
## atalho que já tem esta poção aparece marcado.
func _refresh_quick_row(id: String, kind: String) -> void:
	if _quick_row == null:
		return
	var show := kind == "bag" and not id.is_empty() and Inventory.can_quick(id)
	_quick_row.visible = show
	if not show or inventory == null:
		return
	for i in _quick_btns.size():
		var b: Button = _quick_btns[i]
		var keys := InputHints.hint("potion_%d" % (i + 1))
		var on := inventory.quick[i] == id
		b.text = "%sAtalho %d (%s)" % ["✓ " if on else "", i + 1, keys]
		b.tooltip_text = "Já está no atalho %d." % (i + 1) if on else "Beber esta poção com %s." % keys

## Põe a poção selecionada no atalho `i` (barra do HUD, teclas Q/R).
func set_selected_quick(i: int) -> void:
	var id := selected_item()
	if inventory == null or String(_selected.get("kind", "")) != "bag" or not Inventory.can_quick(id):
		return
	if inventory.set_quick(i, id):
		EventBus.toast_requested.emit("%s no atalho %d." % [String(ItemDB.get_item(id).get("name", id)), i + 1])
	_refresh_actions()

## O mesmo botão e atalho permitem escolher o outro anel.
func _refresh_offhand_btn(id: String, kind: String) -> void:
	if _offhand_btn == null:
		return
	if kind == "bag" and equipment and ItemDB.get_equip(id).get("slot") == "ring":
		_offhand_btn.visible = true
		_offhand_btn.disabled = false
		_offhand_btn.text = Equipment.SLOT_NAMES[equipment.target_slot_for(id, true)]
		_offhand_btn.tooltip_text = "Equipar no outro espaço de anel (R / R3)"
		return
	_offhand_btn.text = "Mão oposta"
	var show := kind == "bag" and not id.is_empty() and WeaponTypes.can_offhand(id)
	_offhand_btn.visible = show
	if not show:
		return
	var reason := equipment.offhand_block_reason(id) if equipment else "Sem equipamento."
	_offhand_btn.disabled = not reason.is_empty()
	_offhand_btn.tooltip_text = reason if not reason.is_empty() else "Equipar esta faca na mão oposta (R / R3)"

## O atalho segue adiante se a seleção não tem destino alternativo.
func equip_selected_offhand() -> bool:
	if String(_selected.get("kind", "")) != "bag" or equipment == null:
		return false
	var id := selected_item()
	if id.is_empty() or (not WeaponTypes.can_offhand(id) and ItemDB.get_equip(id).get("slot") != "ring"):
		return false
	equipment.equip_offhand_from_inventory(int(_selected["index"]))
	return true

func use_selected() -> void:
	match String(_selected.get("kind", "")):
		"bag":
			_use_bag(int(_selected["index"]))
		"equip":
			_unequip(String(_selected["slot"]))

func _use_bag(index: int) -> void:
	if inventory == null or index < 0 or index >= inventory.slots.size():
		return
	var s: Dictionary = inventory.slots[index]
	if s.is_empty():
		return
	var id := String(s["item_id"])
	var item := ItemDB.get_item(id)
	if not ItemDB.is_equipable(id) and (item.get("use_effect", {}) as Dictionary).is_empty():
		EventBus.toast_requested.emit("%s não pode ser usado." % String(item.get("name", id)))
		return
	inventory.use_item(index)

func _unequip(slot: String) -> void:
	if equipment and not equipment.get_item(slot).is_empty():
		equipment.unequip(slot)

## Soltar a pilha selecionada no chão (1º aperto arma, 2º confirma).
func drop_selected(confirmed := false) -> bool:
	if String(_selected.get("kind", "")) != "bag":
		return false
	var key := String(_selected["key"])
	var id := selected_item()
	if id.is_empty() or String(ItemDB.get_item(id).get("type", "")) == "quest":
		return false
	if not confirmed and _drop_armed != key:
		_drop_armed = key
		_drop_armed_left = DROP_CONFIRM_TIME
		_refresh_actions()
		return false
	_disarm_drop()
	return _drop_slot(int(_selected["index"]))

func _drop_slot(index: int) -> bool:
	var s: Dictionary = inventory.slots[index]
	var player := _player()
	if s.is_empty() or player == null:
		return false
	var id := String(s["item_id"])
	var count := int(s["count"])
	var here: Vector2i = Grid.world_to_cell(player.global_position)
	var cell := Grid.nearest_free(here, null, 2)
	var map: Node = WorldManager.get_current_map()
	if cell == here or map == null:
		EventBus.toast_requested.emit("Sem espaço livre para soltar aqui.")
		return false
	var pickup := (load("res://scenes/world/item_pickup.tscn") as PackedScene).instantiate()
	pickup.item_id = id
	pickup.count = count
	pickup.position = (map as Node2D).to_local(Grid.cell_to_world(cell)) if map is Node2D else Grid.cell_to_world(cell)
	map.add_child(pickup)
	inventory.take_from_slot(index, count)
	var nm := String(ItemDB.get_item(id).get("name", id))
	EventBus.toast_requested.emit("Você soltou %s%s." % [nm, " x%d" % count if count > 1 else ""])
	return true

func _disarm_drop() -> void:
	if _drop_armed.is_empty():
		return
	_drop_armed = ""
	_drop_armed_left = 0.0
	_refresh_actions()

# --- Detalhes ----------------------------------------------------------------

## O painel de detalhes mostra o item selecionado (o hover mostra outro
## por cima até o mouse sair; ver _on_item_hovered).
func _sync_details() -> void:
	if details == null:
		return
	var id := selected_item()
	if id.is_empty():
		details.clear()
	else:
		details.show_item(id)

func _on_item_hovered(item_id: String) -> void:
	details.show_item(item_id)
