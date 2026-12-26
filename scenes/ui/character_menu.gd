extends CanvasLayer
class_name CharacterMenu
## Menu de personagem (v8): UMA janela com abas — Inventário, Talentos,
## Skills, Mapa e Missões. Instanciado no `hud.tscn` (nó `CharacterMenu`).
##
## Atalhos (todos abrem o menu já na aba certa; apertar de novo fecha):
##   toggle_inventory (I / Back) → "inventory"
##   toggle_perks     (P / Start) → "talents"
##   world_map        (M / R3)    → "map"
## Dentro do menu: Q/E ou LB/RB (ações `menu_tab_prev`/`menu_tab_next`)
## trocam de aba; clique na aba também; Esc/B (`ui_cancel`) fecha.
##
## API (para o HUD e outros):
##   CharacterMenu.open_at("talents")      # estático: acha a instância
##   menu.open_tab("skills") / close() / is_open() / current_tab()
##   get_tree().get_first_node_in_group("character_menu")
## Ids de aba: TAB_IDS ("inventory", "talents", "skills", "map", "quests").
##
## Como as abas funcionam ("provedores"): cada aba tem um objeto que entrega
## o conteúdo (`get_tab_content() -> Control`) e é avisado quando a aba
## aparece/some. Inventário, Talentos e Mapa continuam sendo os painéis
## antigos (InventoryPanel no main.tscn, PerkTreePanel criado pelo player,
## WorldMap no HUD): eles entram no grupo `character_menu_tab` e se
## registram aqui (`register_tab`); o menu MUDA o conteúdo deles de lugar
## para dentro da página da aba. A lógica continua toda no painel original.
## Skills e Missões são Controls criados pelo próprio menu.
##
## Métodos que um provedor pode ter (todos opcionais, menos o 1º):
##   get_tab_content() -> Control   conteúdo da aba
##   attach_menu(menu)              recebe o menu (passa a se abrir por ele)
##   can_show_tab() -> bool         false = não abre agora (ex: mapa sem chão)
##   on_tab_shown() / on_tab_hidden()
##   tab_cancel(event) -> bool      Esc/B: true = a aba consumiu (ex: sair
##                                  do modo "escolher slot" dos talentos)
##   tab_input(event) -> bool       teclas próprias da aba (zoom do mapa...)
##
## Pausa: o menu segura a pausa (UIPause) enquanto aberto; os painéis
## embutidos não pausam sozinhos. Não abre por cima de outro modal (loja,
## diálogo, saque).

signal tab_changed(tab_id: String)
signal opened
signal closed

const TAB_IDS: Array[String] = ["inventory", "talents", "skills", "map", "quests"]
const TAB_NAMES := {
	"inventory": "Inventário",
	"talents": "Talentos",
	"skills": "Skills",
	"map": "Mapa",
	"quests": "Missões",
}
## Ação de input -> aba que ela abre.
const SHORTCUTS := {
	"toggle_inventory": "inventory",
	"toggle_perks": "talents",
	"world_map": "map",
}
const ACTION_PREV := "menu_tab_prev"
const ACTION_NEXT := "menu_tab_next"
const TAB_BUTTON_SIZE := Vector2(150, 40)
const TAB_ACTIVE_TEXT := Color("ffd75a")
const TAB_ACTIVE_BAR := Color("f2c14e")
const STATUS_TIME := 2.5

var _root: Control
var _tab_bar: HBoxContainer
var _pages: Control
var _status: Label
var _close_btn: Button
var _buttons: Dictionary = {}    # tab_id -> Button
var _pages_by_id: Dictionary = {}  # tab_id -> MarginContainer
var _providers: Dictionary = {}  # tab_id -> Object
var _current := ""
var _status_left := 0.0
var _group := ButtonGroup.new()

# --- API estática ------------------------------------------------------------

## A instância do menu (ou null). Também está no grupo `character_menu`.
static func instance() -> CharacterMenu:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.get_first_node_in_group("character_menu") as CharacterMenu

## Atalho estático: `CharacterMenu.open_at("talents")`. false se não há
## menu, a aba não existe ou outro painel modal está aberto.
static func open_at(tab_id: String) -> bool:
	var m := instance()
	return m != null and m.open_tab(tab_id)

# --- Ciclo de vida -------------------------------------------------------------

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 9
	add_to_group("character_menu")
	tab_changed.connect(func(_tab): GameAudio.ui("page"))
	closed.connect(GameAudio.ui.bind("back"))
	_ensure_input()
	_build()
	hide()
	# Abas próprias do menu.
	register_tab("skills", (load("res://scenes/ui/skills_tab.gd") as GDScript).new())
	register_tab("quests", (load("res://scenes/ui/quest_log_tab.gd") as GDScript).new())
	# Painéis que já existem (os outros se registram ao nascer).
	_adopt_existing.call_deferred()
	EventBus.toast_requested.connect(_on_toast)
	PerkSystem.points_changed.connect(func(_p): _refresh_tab_labels())
	PerkSystem.perks_changed.connect(_refresh_tab_labels)

## Registra as ações de troca de aba se o project.godot não tiver (Q/E,
## LB/RB). O normal é virem do project.godot.
static func _ensure_input() -> void:
	var defs := {ACTION_PREV: [KEY_Q, JOY_BUTTON_LEFT_SHOULDER], ACTION_NEXT: [KEY_E, JOY_BUTTON_RIGHT_SHOULDER]}
	for action: String in defs:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.5)
		var k := InputEventKey.new()
		k.physical_keycode = defs[action][0]
		InputMap.action_add_event(action, k)
		var j := InputEventJoypadButton.new()
		j.button_index = defs[action][1]
		j.device = -1
		InputMap.action_add_event(action, j)

func _adopt_existing() -> void:
	for n in get_tree().get_nodes_in_group("character_menu_tab"):
		var id := String(n.get("TAB_ID")) if n.get("TAB_ID") != null else ""
		if not id.is_empty() and not _providers.has(id):
			register_tab(id, n)

## Liga um provedor a uma aba (ver cabeçalho). Chamado pelos painéis.
func register_tab(tab_id: String, provider: Object) -> void:
	if not _pages_by_id.has(tab_id) or provider == null:
		return
	if _providers.get(tab_id) == provider:
		return
	_providers[tab_id] = provider
	var page: MarginContainer = _pages_by_id[tab_id]
	var content: Control = provider.get_tab_content()
	if content != null:
		if content.get_parent() != null:
			content.get_parent().remove_child(content)
		page.add_child(content)
	if provider.has_method("attach_menu"):
		provider.attach_menu(self)
	_buttons[tab_id].disabled = false
	_refresh_tab_labels()

func has_tab(tab_id: String) -> bool:
	return _providers.has(tab_id)

func get_provider(tab_id: String) -> Object:
	return _providers.get(tab_id)

func get_page(tab_id: String) -> Control:
	return _pages_by_id.get(tab_id)

# --- Abrir / fechar / trocar ---------------------------------------------------

func is_open() -> bool:
	return visible

func current_tab() -> String:
	return _current if visible else ""

## A aba `tab_id` está na tela?
func is_tab_open(tab_id: String) -> bool:
	return visible and _current == tab_id

## Abre o menu na aba (ou troca de aba se já estiver aberto). false se não
## deu (outro modal aberto, aba inexistente, aba recusou).
func open_tab(tab_id: String) -> bool:
	if not visible:
		_adopt_existing()
	if not _providers.has(tab_id):
		return false
	if not visible and UIPause.is_blocked(self):
		return false
	if not _can_show(tab_id):
		return false
	if not visible:
		show()
		UIPause.acquire(self)
		_current = ""
		opened.emit()
	_switch_to(tab_id)
	return true

func close() -> void:
	if not visible:
		return
	var p: Object = _providers.get(_current)
	if p and p.has_method("on_tab_hidden"):
		p.on_tab_hidden()
	hide()
	_current = ""
	_status.text = ""
	_status_left = 0.0
	get_viewport().gui_release_focus()
	UIPause.release(self)
	closed.emit()

## Atalho: aberto nessa aba = fecha; senão abre/troca para ela.
func toggle_tab(tab_id: String) -> void:
	if is_tab_open(tab_id):
		close()
	else:
		open_tab(tab_id)

func next_tab() -> void:
	_step_tab(1)

func prev_tab() -> void:
	_step_tab(-1)

func _step_tab(dir: int) -> void:
	if not visible:
		return
	var order := _available_tabs()
	if order.is_empty():
		return
	var i := order.find(_current)
	for k in order.size():
		i = posmod(i + dir, order.size())
		if _can_show(order[i], false):
			_switch_to(order[i])
			return

func _available_tabs() -> Array[String]:
	var out: Array[String] = []
	for id in TAB_IDS:
		if _providers.has(id):
			out.append(id)
	return out

func _can_show(tab_id: String, warn := true) -> bool:
	var p: Object = _providers.get(tab_id)
	if p == null:
		return false
	if p.has_method("can_show_tab") and not p.can_show_tab():
		if warn and p.has_method("tab_unavailable_reason"):
			_show_status(String(p.tab_unavailable_reason()))
		return false
	return true

func _switch_to(tab_id: String) -> void:
	if tab_id == _current:
		var same: Object = _providers.get(tab_id)
		if same and same.has_method("on_tab_shown"):
			same.on_tab_shown()
		return
	var old: Object = _providers.get(_current)
	if old and old.has_method("on_tab_hidden"):
		old.on_tab_hidden()
	get_viewport().gui_release_focus()
	_current = tab_id
	for id: String in _pages_by_id:
		(_pages_by_id[id] as Control).visible = id == tab_id
	(_buttons[tab_id] as Button).set_pressed_no_signal(true)
	_refresh_tab_labels()
	var p: Object = _providers.get(tab_id)
	if p and p.has_method("on_tab_shown"):
		p.on_tab_shown()
	tab_changed.emit(tab_id)

# --- Entrada -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	# R3 abre o mapa, exceto quando o inventário oferece um segundo
	# destino para o item selecionado (faca na mão oposta ou outro anel).
	if visible and _current == "inventory" and event is InputEventJoypadButton \
			and event.button_index == JOY_BUTTON_RIGHT_STICK and event.pressed:
		var inventory: Object = _providers.get(_current)
		if inventory and inventory.has_method("tab_input") and inventory.tab_input(event):
			get_viewport().set_input_as_handled()
			return
	for action: String in SHORTCUTS:
		if event.is_action_pressed(action):
			var tab: String = SHORTCUTS[action]
			if visible:
				toggle_tab(tab)
				get_viewport().set_input_as_handled()
			elif not UIPause.is_blocked(self):
				open_tab(tab)
				get_viewport().set_input_as_handled()
			return
	if not visible:
		return
	if event.is_action_pressed(ACTION_PREV):
		prev_tab()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(ACTION_NEXT):
		next_tab()
		get_viewport().set_input_as_handled()
		return
	var p: Object = _providers.get(_current)
	if event.is_action_pressed("ui_cancel"):
		if not (p and p.has_method("tab_cancel") and p.tab_cancel(event)):
			close()
		get_viewport().set_input_as_handled()
		return
	if p and p.has_method("tab_input") and p.tab_input(event):
		get_viewport().set_input_as_handled()

# --- Mensagens (os toasts do HUD ficam atrás do menu) -----------------------

func _on_toast(message: String) -> void:
	if visible:
		_show_status(message)

func _show_status(message: String) -> void:
	_status.text = message
	_status.modulate.a = 1.0
	_status_left = STATUS_TIME

func _process(delta: float) -> void:
	if _status_left > 0.0:
		_status_left -= delta
		if _status_left <= 0.5:
			_status.modulate.a = maxf(0.0, _status_left / 0.5)

# --- Montagem ----------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var outer := MarginContainer.new()
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		outer.add_theme_constant_override("margin_" + side, 14)
	_root.add_child(outer)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	outer.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	# Cabeçalho: [Q/LB ◀] abas [▶ E/RB] ...... status  [Fechar]
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vbox.add_child(header)
	header.add_child(_hint_label("◀ Q / LB"))
	_tab_bar = HBoxContainer.new()
	_tab_bar.name = "Tabs"
	_tab_bar.add_theme_constant_override("separation", 4)
	header.add_child(_tab_bar)
	for id in TAB_IDS:
		var b := Button.new()
		b.name = "Tab_" + id
		b.text = TAB_NAMES[id]
		b.toggle_mode = true
		b.button_group = _group
		b.focus_mode = Control.FOCUS_NONE  # d-pad fica no conteúdo; abas = LB/RB
		b.custom_minimum_size = TAB_BUTTON_SIZE
		b.disabled = true
		b.pressed.connect(func(): open_tab(id))
		for k in ["font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(k, TAB_ACTIVE_TEXT)
		# Faixa dourada embaixo da aba ativa.
		var bar := ColorRect.new()
		bar.name = "Active"
		bar.color = TAB_ACTIVE_BAR
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		bar.offset_top = -5
		bar.offset_left = 6
		bar.offset_right = -6
		bar.offset_bottom = -2
		bar.visible = false
		b.add_child(bar)
		_tab_bar.add_child(b)
		_buttons[id] = b
	header.add_child(_hint_label("E / RB ▶"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var saves := Button.new()
	saves.text = "Partidas"
	saves.tooltip_text = "Salvar, carregar ou voltar ao menu inicial"
	saves.pressed.connect(func():
		var menu := get_tree().current_scene.get_node_or_null("SaveMenu")
		if menu and not WorldManager.is_changing():
			close()
			menu.open_pause()
	)
	header.add_child(saves)
	_close_btn = Button.new()
	_close_btn.text = "Fechar (Esc / B)"
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.pressed.connect(close)
	header.add_child(_close_btn)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	_pages = Control.new()
	_pages.name = "Pages"
	_pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_pages)
	for id in TAB_IDS:
		var page := MarginContainer.new()
		page.name = "Page_" + id
		page.set_anchors_preset(Control.PRESET_FULL_RECT)
		page.visible = false
		_pages.add_child(page)
		_pages_by_id[id] = page

	# Rodapé: mensagens (toasts) enquanto o menu está aberto.
	_status = Label.new()
	_status.name = "Status"
	_status.theme_type_variation = &"HeaderLabel"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.clip_text = true
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status.custom_minimum_size = Vector2(0, 24)
	vbox.add_child(_status)

func _hint_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"MutedLabel"
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

## Rótulo das abas: aba ativa em dourado; Talentos mostra os pontos livres.
func _refresh_tab_labels() -> void:
	for id: String in _buttons:
		var b: Button = _buttons[id]
		var txt: String = TAB_NAMES[id]
		if id == "talents" and PerkSystem.points > 0:
			txt += " (%d)" % PerkSystem.points
		b.text = txt
		b.visible = _providers.has(id)
		var active := visible and id == _current
		b.set_pressed_no_signal(active)
		(b.get_node("Active") as Control).visible = active
