extends CanvasLayer
## Aba "Talentos" — v14 U: menu no espírito das árvores do Diablo 4 (arte
## própria, desenhada por código). ÁRVORE LIVRE: as 16 árvores do PerkSystem
## ficam abertas; o jogador gasta pontos em qualquer uma (dentro da árvore
## valem `requires`, `min_level` e os PORTÕES por camada).
##
## Layout (cabe em 1280×720 dentro do CharacterMenu; 1920×1080 escala igual):
##   topo:     título · busca · filtro por skill · pontos livres · Resetar
##   esquerda: "brasões" das 16 árvores em 2 colunas (faixa/ícone da cor da
##             skill, nome, pontos gastos e 5 pips = camadas liberadas)
##   meio:     QUADRO (canvas de pedra escura) com a árvore inteira:
##             - faixas horizontais por camada (Básico, Núcleo, Avançado,
##               Mestre, Supremo) com "Gaste N pts nesta árvore · x/N",
##               cadeado/progresso e sombra sobre a camada travada;
##             - tronco central; linhas de `requires` (acendem em dourado
##               quando o requisito foi comprado);
##             - ATIVAS = hexágonos grandes com o ícone da magia; PASSIVAS =
##               círculos menores; SUPREMO = círculo com anel e pontas;
##               rank "2/5" numa plaquinha; nome embaixo. Estados: travado
##               (cinza), liberado (pedra), disponível (verde, brilho),
##               parcial (âmbar), máximo (dourado, brilho).
##             Pan: arrastar com o mouse (qualquer botão, fora dos nós) ou
##             analógico direito; zoom: roda do mouse, +/- ou LT/RT; L3
##             alterna visão geral ↔ normal (R3 é o atalho do mapa). O
##             foco (teclado/D-pad) recentraliza o quadro quando o nó
##             sairia da área visível.
##             Ícone da passiva: o do 1º efeito dela (EFFECT_ICONS), senão o
##             da skill; ativa: o da magia.
##   direita:  detalhes do nó em foco: ícone, nome, tipo/camada, pips de rank,
##             efeito no rank atual e no próximo (ativas: poder/recarga/
##             duração via `rank_mods_for`; passivas: `describe_effects` com
##             rank e rank+1), escala pela skill, requisitos, portão e motivo
##             de bloqueio + Comprar / Colocar na barra
##   rodapé:   "Ataque" (abre o AttackPicker), barra de 5 slots e magias
##             conhecidas fora da barra
##
## Comprar: clique / A num nó (ou o botão Comprar). Nó ativo já comprado e
## fora da barra: clique / A entra no modo "escolher slot". Barra cheia ao
## comprar um ativo → PerkSystem.spell_needs_slot → modo "escolher slot".
## Busca: esconde árvores sem resultado e apaga os nós que não batem (Enter
## pula pro 1º resultado). Filtro por skill: árvores/nós daquela skill.
## Atalhos (aba aberta): `/` ou Ctrl+F = busca; Y (gamepad) / F = próxima
## skill no filtro; +/- (ou LT/RT) zoom; L3 alterna visão geral. Esc/B: sai da busca ou
## do modo de slot. No controle, B volta dos talentos para a lista de classes.
##
## Navegação: setas/D-pad andam entre os nós pela grade (vizinhos
## explícitos); ← da coluna mais à esquerda volta pro brasão da árvore; →
## sem vizinho vai pro Comprar; ↑ da 1ª linha vai pra busca; ↓ da última
## linha vai pra barra de slots.
##
## Estado do nó para testes/outros: `node_state(perk_id)` = "maxed" |
## "available" | "partial" | "unlocked" | "locked" (as cores COLOR_* seguem
## valendo para o nome e a barra).
##
## Dados lidos (defensivo, chaves ausentes têm padrão):
##   PerkSystem.all_class_ids() / get_tree_def / get_nodes / get_rank /
##   max_rank / perk_cost / can_buy / buy_block_reason / is_unlocked / buy /
##   points / reset_cost / reset_with_gold / known_spells / describe_effects /
##   get_gates / layer_index / tree_points / gate_points_missing /
##   rank_scaling / rank_mods_for
##   Escala pela skill: SkillUI.level / SkillUI.mult (API do Stats).
##
## v8: é a aba "talents" do menu de personagem (CharacterMenu). Sem menu,
## abre sozinha como antes (P / Start).

const TAB_ID := "talents"
const BRANCH_BTN_SIZE := Vector2(150, 44)
const DETAILS_W := 272.0
const STANDALONE_SIZE := Vector2(1220, 640)

# --- Geometria do quadro (coordenadas do "mundo", zoom 1) ---
const COL_W := 112.0
const ROW_H := 92.0
const GATE_H := 36.0
const WORLD_PAD := Vector2(14, 6)
const NODE_CY := 28.0          # centro do nó dentro da linha
const ACTIVE_SIZE := 56.0
const PASSIVE_SIZE := 42.0
const KEYSTONE_SIZE := 48.0
const NAME_W := 110.0
const NAME_MIN_FONT := 12
const TOP_OVERLAY := 50.0      # faixa do título no topo do quadro
const ZOOM_MIN := 0.5
const ZOOM_MAX := 1.4
const ZOOM_OVERVIEW := 0.6
const ZOOM_STEP := 1.12
const STICK_PAN_SPEED := 820.0
const STICK_DEADZONE := 0.22
const ROMAN := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"]

const COLOR_MAXED := Color(1.0, 0.82, 0.35)
const COLOR_PARTIAL := Color(1.0, 0.95, 0.7)
const COLOR_AVAILABLE := Color(0.55, 1.0, 0.55)
const COLOR_UNLOCKED := Color(1, 1, 1)
const COLOR_LOCKED := Color(0.45, 0.45, 0.5)
const DIM_ALPHA := 0.28
## Tintas (texto sobre pergaminho).
const INK_GREEN := Color("2e7d1f")
const INK_GOLD := Color("8a5a00")
const INK_MUTED := Color("6e5638")
const INK_RED := Color("b0281a")
## Paleta do quadro (pedra escura).
const STONE_TOP := Color("2a221c")
const STONE_BOTTOM := Color("15100d")
const RUNE_GOLD := Color("e8b65a")
const RUNE_DIM := Color("6d6458")
const LINE_OFF := Color(0.42, 0.36, 0.30, 0.75)
const LINE_ON := Color("f0b850")
const TEXT_LIGHT := Color("efe3c8")
const TEXT_DIM := Color("9c8f7a")
const NAME_COLORS := {
	"maxed": Color("f6d78c"), "partial": Color("ecd6a8"), "available": Color("c9f2b0"),
	"unlocked": Color("d8cbb2"), "locked": Color("857c70"),
}

## Ícone da passiva pelo 1º efeito com ícone ("item:id" / "spell:id").
const EFFECT_ICONS := {
	"technique_cooldown_pct": "spell:quick_recovery",
	"max_hp": "item:health_potion", "hp_regen": "item:healing_herb", "kill_heal": "spell:heal_self",
	"max_mana": "item:mana_potion", "mana_regen": "item:small_mana_potion", "kill_mana": "spell:mana_theft",
	"max_stamina": "item:stamina_potion", "stamina_regen": "item:stamina_potion",
	"magic_damage_pct": "spell:magic_bolt", "melee_damage_pct": "spell:melee_strike",
	"ranged_damage_pct": "spell:arrow_shot", "crit_chance": "item:iron_dagger",
	"summon_power": "spell:raise_skeleton", "summon_defense": "spell:raise_skeleton",
	"summon_limit": "spell:raise_skeleton", "summon_duration_pct": "spell:raise_skeleton",
	"defense": "item:iron_shield", "damage_reduction_pct": "spell:iron_skin",
	"curse_power": "spell:weakness_curse", "drain_power": "spell:life_drain",
	"move_speed_pct": "item:swift_boots", "stealth_speed_pct": "item:swift_boots",
	"aura_power_pct": "spell:battle_cry", "bleed_pct": "spell:assassin_hemorrhage",
	"bleed_chance": "spell:assassin_hemorrhage", "punch_damage_pct": "spell:punch",
	"punch_speed_pct": "spell:punch", "death_explosion": "spell:cataclysm",
	"form_duration_pct": "spell:wolf_form", "chain_jumps": "spell:chain_lightning",
	"heal_power": "spell:great_heal", "enchant_power_pct": "spell:warrior_flame_blade",
	"enchant_duration": "spell:warrior_flame_blade", "dodge_chance": "spell:archer_roll",
	"stealth_duration": "spell:thief_vanish", "stealth_bonus_pct": "spell:thief_vanish",
	"backstab_pct": "spell:assassin_backstab", "blink_range": "spell:assassin_shadow_step",
	"trap_max": "spell:archer_snare_trap", "trap_power_pct": "spell:archer_snare_trap",
	"cost_reduction_pct": "item:apprentice_tome", "portal_return": "spell:town_portal",
	"self_resurrect": "spell:blessing", "resurrect_cd_pct": "spell:blessing",
	"resurrect_hp_pct": "spell:blessing", "taunt_duration": "spell:knight_taunt",
	"taunt_weaken_pct": "spell:knight_taunt", "whirl_ticks": "spell:whirlwind",
	"counter_pct": "spell:warrior_riposte", "multishot_extra": "spell:archer_multishot",
	"rain_waves": "spell:arrow_rain", "mana_shield_pct": "spell:mana_shield",
}

## Nó da árvore desenhado por código (hexágono/círculo com moldura, ícone e
## plaquinha do rank). O texto do rank fica no filho "Rank", o nome no "Name".
class TalentNode extends Button:
	var kind := "passive"      # passive | active | keystone
	var state := "locked"
	var tint := Color.WHITE
	var tex: Texture2D = null
	var show_plate := true

	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var empty := StyleBoxEmpty.new()
		for s in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(s, empty)

	func _shape(r: float) -> PackedVector2Array:
		var c := size / 2.0
		var pts := PackedVector2Array()
		var n := 6 if kind == "active" else 32
		for i in n:
			var a := -PI / 2.0 + TAU * float(i) / float(n)
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		return pts

	static func palette(st: String) -> Array:
		match st:
			"maxed":
				return [Color("f4c95d"), Color("6b4a1a"), Color(1.0, 0.78, 0.3, 0.30)]
			"partial":
				return [Color("cf9a3c"), Color("54401f"), Color(1.0, 0.7, 0.25, 0.14)]
			"available":
				return [Color("86d860"), Color("34502a"), Color(0.5, 1.0, 0.4, 0.24)]
			"unlocked":
				return [Color("a89a80"), Color("4a4034"), Color(0, 0, 0, 0)]
		return [Color("4a443d"), Color("25211d"), Color(0, 0, 0, 0)]

	func _draw() -> void:
		var r := size.x / 2.0
		var pal := palette(state)
		var frame: Color = pal[0]
		var fill: Color = pal[1]
		var glow: Color = pal[2]
		var c := size / 2.0
		if glow.a > 0.0:
			for k in 3:
				draw_colored_polygon(_shape(r + 3.0 + k * 3.0), Color(glow, glow.a * (0.55 - k * 0.17)))
		if kind == "keystone":
			for i in 4:
				var a := -PI / 2.0 + TAU * i / 4.0
				var d := Vector2(cos(a), sin(a))
				var p := d.orthogonal()
				draw_colored_polygon(PackedVector2Array([c + d * (r + 7.0), c + d * (r - 4.0) + p * 6.0, c + d * (r - 4.0) - p * 6.0]), frame.darkened(0.15))
		draw_colored_polygon(_shape(r), Color("0b0907"))
		draw_colored_polygon(_shape(r - 2.0), frame)
		draw_colored_polygon(_shape(r - 4.5), fill.lerp(tint.darkened(0.7), 0.25))
		var inner := _shape(r - 4.5)
		inner.append(inner[0])
		draw_polyline(inner, frame.darkened(0.45), 1.0)
		if kind == "keystone":
			var ring := _shape(r - 8.0)
			ring.append(ring[0])
			draw_polyline(ring, Color(frame, 0.7), 1.5)
		if tex:
			var s := (r - 5.0) * 1.4
			var mod := Color(0.5, 0.5, 0.5, 0.8) if state == "locked" else Color.WHITE
			draw_texture_rect(tex, Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s)), false, mod)
		if has_focus() or is_hovered():
			var hl := _shape(r + 5.0)
			hl.append(hl[0])
			draw_polyline(hl, Color(1.0, 0.95, 0.75, 0.95), 2.0, true)
		if show_plate:
			var plate := Rect2(c.x - 18.0, size.y - 8.0, 36.0, 16.0)
			draw_rect(plate, Color("120d0a"))
			draw_rect(plate, frame.darkened(0.1), false, 1.0)

var _branch: String = ""          # árvore (ramo) mostrada
var _selected: String = ""        # nó selecionado
var _branch_ids: Array[String] = []
var _branch_buttons: Dictionary = {}  # tree_id -> Button
var _node_buttons: Dictionary = {}    # perk_id -> TalentNode
var _node_grid: Dictionary = {}       # perk_id -> Vector2i (col, row)
var _lines: Array = []                # Line2D (uma por requisito)
var _filter_skill: String = ""        # "" = todas
var _search: String = ""
var _reset_armed := false
# Quadro: pan/zoom.
var _zoom := 1.0
var _pan := Vector2.ZERO
var _pan_target := Vector2.ZERO
var _world_size := Vector2(600, 400)
var _canvas_size := Vector2.ZERO
var _dragging := false
var _drag_moved := 0.0
var _specks: Array = []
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
var _layer_label: Label
var _canvas: Control
var _tree_area: Control
var _detail_node: TalentNode
var _detail_name: Label
var _detail_kind: Label
var _detail_pips: Control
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
	_dragging = false

## A busca e os modos de edição da barra têm prioridade sobre a navegação.
func tab_cancel(event: InputEvent = null) -> bool:
	if _search_edit.has_focus():
		_focus_graph_or_list()
		return true
	if not _place_spell.is_empty() or _swap_from >= 0:
		_place_spell = ""
		_swap_from = -1
		_refresh_loadout()
		_focus_graph_or_list()
		return true
	if event is InputEventJoypadButton and get_viewport().gui_get_focus_owner() is TalentNode:
		var branch := branch_button(_branch)
		if branch and branch.is_visible_in_tree():
			branch.grab_focus()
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
		if k.physical_keycode in [KEY_EQUAL, KEY_KP_ADD]:
			zoom_by(ZOOM_STEP)
			return true
		if k.physical_keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
			zoom_by(1.0 / ZOOM_STEP)
			return true
	if event is InputEventJoypadButton and event.pressed:
		var jb := (event as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_Y:
			cycle_filter(1)
			return true
		if jb == JOY_BUTTON_LEFT_STICK:
			toggle_overview()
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

## Remonta a lista de árvores, redesenha e põe o foco.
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

func _process(delta: float) -> void:
	if _pending_open and not is_open() and not _blocked():
		open(_pending_place)
	if not (is_open() and _canvas.is_visible_in_tree()):
		return
	# Quadro mudou de tamanho (1ª vez na tela, janela redimensionada).
	if _canvas.size.distance_to(_canvas_size) > 1.0:
		var first := _canvas_size.x < 10.0
		_canvas_size = _canvas.size
		if first:
			_reset_view()
		else:
			_pan_target = _clamp_pan(_pan_target)
			_pan = _pan_target
			_apply_view()
	# Analógico direito: arrasta o quadro.
	var stick := Vector2.ZERO
	for dev in Input.get_connected_joypads():
		var v := Vector2(Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X), Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y))
		if v.length() > stick.length():
			stick = v
	if stick.length() > STICK_DEADZONE:
		pan_by(-stick * STICK_PAN_SPEED * delta)
	# Gatilhos: LT afasta, RT aproxima (o R3 é do mapa no menu).
	var trig := 0.0
	for dev in Input.get_connected_joypads():
		trig += Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT)
	if absf(trig) > 0.3:
		zoom_by(pow(2.2, trig * delta))
	if _pan.distance_to(_pan_target) > 0.5:
		_pan = _pan.lerp(_pan_target, 1.0 - exp(-14.0 * maxf(delta, 1.0 / 120.0)))
		_apply_view()
	elif _pan != _pan_target:
		_pan = _pan_target
		_apply_view()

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
		if not tab_cancel(event):
			close()
		get_viewport().set_input_as_handled()
		return
	if tab_input(event):
		get_viewport().set_input_as_handled()

# --- Dados das árvores -------------------------------------------------------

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

## Skill principal da árvore: "skill" da árvore ou a mais comum nos nós.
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

## Skill de um nó (a dele ou a da árvore).
func node_skill(tree_id: String, perk_id: String) -> String:
	var s := String(PerkSystem.get_nodes(tree_id).get(perk_id, {}).get("skill", ""))
	return s if SkillUI.is_skill(s) else branch_skill(tree_id)

func branch_spent(tree_id: String) -> int:
	return PerkSystem.tree_points(tree_id)

## Camadas (portões) liberadas na árvore.
func layers_open(tree_id: String) -> int:
	var spent := PerkSystem.tree_points(tree_id)
	var n := 0
	for g in PerkSystem.get_gates(tree_id):
		if spent >= int(g["points"]):
			n += 1
	return n

## O nó bate com a busca e o filtro atuais?
func node_matches(tree_id: String, perk_id: String) -> bool:
	if not _filter_skill.is_empty():
		if node_skill(tree_id, perk_id) != _filter_skill:
			return false
	if not _search.is_empty():
		var def: Dictionary = PerkSystem.get_nodes(tree_id).get(perk_id, {})
		var hay := String(def.get("name", perk_id)).to_lower()
		if not hay.contains(_search.to_lower()):
			return false
	return true

## Árvores que aparecem com a busca/filtro atuais.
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

## Ícone do nó: magia (ativa), 1º efeito com ícone (passiva) ou a skill.
func node_icon(perk_id: String, skill_id: String = "") -> Texture2D:
	var def := PerkSystem.get_perk(perk_id)
	var tex: Texture2D = null
	if String(def.get("type", "")) == "active":
		tex = SpriteLookup.for_spell(String(def.get("spell", "")))
	else:
		for key in (def.get("effects", {}) as Dictionary).keys():
			var ref := String(EFFECT_ICONS.get(String(key), ""))
			if ref.is_empty():
				continue
			var parts := ref.split(":")
			tex = SpriteLookup.for_item(parts[1]) if parts[0] == "item" else SpriteLookup.for_spell(parts[1])
			if tex:
				break
	if tex == null and SkillUI.is_skill(skill_id):
		tex = SkillUI.icon(skill_id)
	return tex

## Estado visual do nó: "maxed" | "available" | "partial" | "unlocked" | "locked".
func node_state(perk_id: String) -> String:
	var rank := PerkSystem.get_rank(perk_id)
	if rank >= PerkSystem.max_rank(perk_id):
		return "maxed"
	if PerkSystem.can_buy(perk_id):
		return "available"
	if rank > 0:
		return "partial"
	if PerkSystem.is_unlocked(perk_id):
		return "unlocked"
	return "locked"

func _state_color(perk_id: String) -> Color:
	return {"maxed": COLOR_MAXED, "available": COLOR_AVAILABLE, "partial": COLOR_PARTIAL,
		"unlocked": COLOR_UNLOCKED}.get(node_state(perk_id), COLOR_LOCKED)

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
	_center_first_match()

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

## Retângulo visível do quadro (coordenadas do quadro), sem a faixa do título.
func canvas_view_rect() -> Rect2:
	var cs := _canvas.size
	return Rect2(Vector2(0, TOP_OVERLAY), Vector2(cs.x, maxf(1.0, cs.y - TOP_OVERLAY)))

## Retângulo do nó (com o nome embaixo) em coordenadas do quadro, no pan alvo.
func node_canvas_rect(perk_id: String, use_target := true) -> Rect2:
	var b: Control = _node_buttons.get(perk_id)
	if b == null:
		return Rect2()
	var pan := _pan_target if use_target else _pan
	var r := Rect2(b.position, b.size + Vector2(0, 40.0))
	r.position.x = minf(r.position.x, b.position.x + b.size.x / 2.0 - NAME_W / 2.0)
	r.size.x = maxf(r.size.x, NAME_W)
	return Rect2(pan + r.position * _zoom, r.size * _zoom)

## O nó (com o nome) está inteiro na área visível do quadro?
func node_visible_in_canvas(perk_id: String, use_target := true) -> bool:
	return canvas_view_rect().grow(1.0).encloses(node_canvas_rect(perk_id, use_target))

func pan_offset() -> Vector2:
	return _pan_target

func zoom_level() -> float:
	return _zoom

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
	# Esc/B dentro da busca: volta pro quadro/lista (sem fechar o menu).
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
	_points_label.name = "Points"
	_points_label.theme_type_variation = &"HeaderLabel"
	_points_label.add_theme_font_size_override("font_size", 24)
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

	# Corpo: brasões | quadro | detalhes
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(body)

	var left := PanelContainer.new()
	left.theme_type_variation = &"InsetPanel"
	body.add_child(left)
	_branch_scroll = ScrollContainer.new()
	_branch_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_branch_scroll.follow_focus = true
	_branch_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_branch_scroll.custom_minimum_size = Vector2(BRANCH_BTN_SIZE.x * 2 + 4, 0)
	left.add_child(_branch_scroll)
	_branch_grid = GridContainer.new()
	_branch_grid.name = "Branches"
	_branch_grid.columns = 2
	_branch_grid.add_theme_constant_override("h_separation", 4)
	_branch_grid.add_theme_constant_override("v_separation", 4)
	_branch_scroll.add_child(_branch_grid)

	_build_canvas(body)
	_build_details(body)

	_hint_label = Label.new()
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hint_label.clip_text = true
	_hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hint_label.add_theme_font_size_override("font_size", 18)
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

## Quadro de pedra com o "mundo" da árvore (pan/zoom) e os rótulos fixos.
func _build_canvas(body: Control) -> void:
	_canvas = Control.new()
	_canvas.name = "Graph"
	_canvas.clip_contents = true
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.custom_minimum_size = Vector2(300, 200)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.focus_mode = Control.FOCUS_NONE
	_canvas.draw.connect(_draw_canvas)
	_canvas.gui_input.connect(_on_canvas_input)
	body.add_child(_canvas)
	_tree_area = Control.new()
	_tree_area.name = "Nodes"
	_tree_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tree_area.draw.connect(_draw_world)
	_canvas.add_child(_tree_area)
	# Faixa escura do título (fixa, por cima dos nós).
	var shade := TextureRect.new()
	shade.name = "TopShade"
	var grad := Gradient.new()
	grad.set_color(0, Color(0.06, 0.045, 0.035, 0.97))
	grad.set_color(1, Color(0.06, 0.045, 0.035, 0.0))
	grad.add_point(0.62, Color(0.06, 0.045, 0.035, 0.88))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_TOP_WIDE)
	shade.offset_bottom = TOP_OVERLAY + 14.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(shade)
	var head := VBoxContainer.new()
	head.name = "Head"
	head.set_anchors_preset(Control.PRESET_TOP_WIDE)
	head.offset_left = 12
	head.offset_right = -12
	head.offset_top = 2
	head.add_theme_constant_override("separation", -4)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(head)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(top)
	_branch_title = Label.new()
	_branch_title.add_theme_font_size_override("font_size", 28)
	_branch_title.add_theme_constant_override("outline_size", 5)
	_branch_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_branch_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_branch_title)
	_layer_label = Label.new()
	_layer_label.name = "Layer"
	_layer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_layer_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_layer_label.clip_text = true
	_layer_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_layer_label.add_theme_font_size_override("font_size", 18)
	_layer_label.add_theme_color_override("font_color", RUNE_GOLD)
	_layer_label.add_theme_constant_override("outline_size", 4)
	_layer_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_layer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_layer_label)
	_branch_sub = Label.new()
	_branch_sub.clip_text = true
	_branch_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_branch_sub.add_theme_font_size_override("font_size", 16)
	_branch_sub.add_theme_color_override("font_color", TEXT_DIM)
	_branch_sub.add_theme_constant_override("outline_size", 3)
	_branch_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_branch_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_branch_sub)
	# Pontinhos da "pedra" (fixos, semente fixa).
	var rng := RandomNumberGenerator.new()
	rng.seed = 1404
	for i in 220:
		_specks.append([Vector2(rng.randf(), rng.randf()), rng.randf_range(1.0, 2.6), rng.randf_range(0.03, 0.09)])

## Painel de detalhes do nó em foco.
func _build_details(body: Control) -> void:
	var details := PanelContainer.new()
	details.theme_type_variation = &"InsetPanel"
	details.custom_minimum_size = Vector2(DETAILS_W, 0)
	body.add_child(details)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 4)
	details.add_child(dv)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	dv.add_child(head)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(56, 56)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(holder)
	_detail_node = TalentNode.new()
	_detail_node.name = "DetailIcon"
	_detail_node.focus_mode = Control.FOCUS_NONE
	_detail_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_node.show_plate = false
	_detail_node.position = Vector2(2, 2)
	_detail_node.size = Vector2(52, 52)
	holder.add_child(_detail_node)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", -2)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(hv)
	_detail_name = Label.new()
	_detail_name.theme_type_variation = &"HeaderLabel"
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_name.custom_minimum_size = Vector2(DETAILS_W - 90, 0)
	_detail_name.add_theme_font_size_override("font_size", 22)
	hv.add_child(_detail_name)
	_detail_kind = Label.new()
	_detail_kind.theme_type_variation = &"MutedLabel"
	_detail_kind.add_theme_font_size_override("font_size", 16)
	_detail_kind.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_kind.custom_minimum_size = Vector2(DETAILS_W - 90, 0)
	hv.add_child(_detail_kind)
	_detail_pips = Control.new()
	_detail_pips.name = "RankPips"
	_detail_pips.custom_minimum_size = Vector2(0, 20)
	_detail_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_pips.draw.connect(_draw_detail_pips)
	dv.add_child(_detail_pips)
	_detail_body = RichTextLabel.new()
	_detail_body.bbcode_enabled = true
	_detail_body.scroll_active = true
	_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_body.focus_mode = Control.FOCUS_NONE
	_detail_body.custom_minimum_size = Vector2(DETAILS_W - 30, 100)
	_detail_body.add_theme_font_size_override("normal_font_size", 18)
	_detail_body.add_theme_font_size_override("bold_font_size", 18)
	_detail_body.add_theme_constant_override("line_separation", -2)
	dv.add_child(_detail_body)
	_buy_button = Button.new()
	_buy_button.name = "Buy"
	_buy_button.text = "Comprar"
	_buy_button.clip_text = true
	_buy_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_buy_button.pressed.connect(_on_buy_pressed)
	dv.add_child(_buy_button)
	_place_button = Button.new()
	_place_button.name = "Place"
	_place_button.text = "Colocar na barra"
	_place_button.pressed.connect(_on_place_pressed)
	dv.add_child(_place_button)

## Recria os brasões das árvores (as árvores podem ter mudado: load, dados).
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
		pts.offset_right = -7
		pts.offset_bottom = -6
		pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pts.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pts.add_theme_font_size_override("font_size", 18)
		pts.add_theme_color_override("font_color", Color("ffd36b"))
		pts.add_theme_constant_override("outline_size", 3)
		pts.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02, 0.9))
		b.add_child(pts)
		# 5 pips embaixo = camadas liberadas na árvore.
		var pips := Control.new()
		pips.name = "Layers"
		pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips.set_anchors_preset(Control.PRESET_FULL_RECT)
		pips.draw.connect(_draw_branch_pips.bind(pips, id))
		b.add_child(pips)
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

func _draw_branch_pips(c: Control, tree_id: String) -> void:
	var gates := PerkSystem.get_gates(tree_id)
	var n := gates.size()
	if n <= 1:
		return
	var open := layers_open(tree_id)
	var x1 := c.size.x - 9.0
	var y := c.size.y - 8.0
	for i in n:
		var x := x1 - float(n - 1 - i) * 7.0
		var lit := i < open
		var col := Color("ffd36b") if lit else Color(0.15, 0.1, 0.06, 0.75)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x, y - 3), Vector2(x + 3, y), Vector2(x, y + 3), Vector2(x - 3, y)]), col)

func _branch_tooltip(tree_id: String) -> String:
	var sk := branch_skill(tree_id)
	var n := PerkSystem.get_nodes(tree_id).size()
	var gates := PerkSystem.get_gates(tree_id)
	return "%s — %d talentos\nSkill: %s\nPontos gastos aqui: %d\nCamadas liberadas: %d/%d" % [
		SkillUI.branch_name(tree_id, PerkSystem.get_tree_def(tree_id)), n,
		SkillUI.skill_name(sk) if not sk.is_empty() else "variada", branch_spent(tree_id),
		layers_open(tree_id), gates.size()]

## Mostra/esconde árvores e apaga nós conforme a busca e o filtro.
func _apply_filters() -> void:
	for id in _branch_ids:
		(_branch_buttons[id] as Button).visible = _branch_has_match(id)
	var vis := visible_branches()
	if not vis.is_empty() and not vis.has(_branch):
		_branch = vis[0]
		_selected = ""
		_rebuild_graph()
	_refresh()
	_center_first_match()

## Com busca/filtro ativo, leva o quadro ao 1º nó que bate (sem mexer no foco).
func _center_first_match() -> void:
	if _filter_skill.is_empty() and _search.is_empty():
		return
	for pid in _sorted_nodes(_branch):
		if node_matches(_branch, pid):
			ensure_visible(pid)
			return

func _jump_to_first_match() -> void:
	for id in visible_branches():
		for pid in _sorted_nodes(id):
			if node_matches(id, pid):
				select_branch(id)
				if _node_buttons.has(pid):
					(_node_buttons[pid] as Button).grab_focus()
				return

## Foco no 1º nó comprável da árvore (senão no 1º nó).
func _focus_first_node() -> void:
	var first := ""
	for pid in _sorted_nodes(_branch):
		if not _node_buttons.has(pid):
			continue
		if first.is_empty():
			first = pid
		if PerkSystem.can_buy(pid):
			first = pid
			break
	if not first.is_empty():
		(_node_buttons[first] as Button).grab_focus()

func _focus_graph_or_list() -> void:
	if _node_buttons.has(_selected):
		UIFocus.grab_deferred(_node_buttons[_selected] as Button)
	elif _branch_buttons.has(_branch):
		UIFocus.grab_deferred(_branch_buttons[_branch] as Button)
	else:
		UIFocus.focus_first(_tree_area)

# --- Quadro da árvore ---------------------------------------------------------

## Nós da árvore em ordem de leitura (linha, depois coluna).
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

var _cols := 5

## Topo (y no mundo) da linha `row`: linhas + uma faixa de portão por camada.
func _row_y(row: int) -> float:
	var li := PerkSystem.layer_index(_branch, row) if not _branch.is_empty() else 0
	return WORLD_PAD.y + float(li + 1) * GATE_H + float(row) * ROW_H

func _node_center(p: Vector2i) -> Vector2:
	return Vector2(WORLD_PAD.x + (float(p.x) + 0.5) * COL_W, _row_y(p.y) + NODE_CY)

func _node_kind(perk_id: String, row: int) -> String:
	if String(PerkSystem.get_perk(perk_id).get("type", "")) == "active":
		return "active"
	var gates := PerkSystem.get_gates(_branch)
	if gates.size() >= 3 and PerkSystem.layer_index(_branch, row) == gates.size() - 1:
		return "keystone"
	return "passive"

func _rebuild_graph() -> void:
	for child in _tree_area.get_children():
		_tree_area.remove_child(child)
		child.queue_free()
	_node_buttons.clear()
	_node_grid.clear()
	_lines.clear()
	if _branch.is_empty():
		_branch_title.text = "Nenhuma árvore"
		_branch_sub.text = ""
		_layer_label.text = ""
		return
	var tdef: Dictionary = PerkSystem.get_tree_def(_branch)
	var sk := branch_skill(_branch)
	_branch_title.text = SkillUI.branch_name(_branch, tdef)
	_branch_title.add_theme_color_override("font_color", SkillUI.color(sk).lerp(Color("f3e6c8"), 0.35))
	var nodes := PerkSystem.get_nodes(_branch)
	var pos := _layout(_branch)
	var rows := 1
	_cols = 5
	for p: Vector2i in pos.values():
		_cols = maxi(_cols, p.x + 1)
		rows = maxi(rows, p.y + 1)
	_world_size = Vector2(WORLD_PAD.x * 2.0 + _cols * COL_W, _row_y(rows - 1) + ROW_H + 8.0)
	_tree_area.size = _world_size
	_node_grid = pos
	# Linhas primeiro (ficam atrás dos nós).
	for perk_id in nodes:
		for req in (nodes[perk_id] as Dictionary).get("requires", []):
			if not pos.has(String(req)):
				continue
			var line := Line2D.new()
			line.width = 3.0
			line.joint_mode = Line2D.LINE_JOINT_ROUND
			line.begin_cap_mode = Line2D.LINE_CAP_ROUND
			line.end_cap_mode = Line2D.LINE_CAP_ROUND
			var pts := _link_points(pos[String(req)], pos[String(perk_id)])
			for pt in pts:
				line.add_point(pt)
			var glow := Line2D.new()
			glow.name = "Glow"
			glow.width = 11.0
			glow.joint_mode = Line2D.LINE_JOINT_ROUND
			glow.default_color = Color(LINE_ON, 0.16)
			for pt in pts:
				glow.add_point(pt)
			line.add_child(glow)
			line.set_meta("from", String(req))
			line.set_meta("to", String(perk_id))
			_tree_area.add_child(line)
			_lines.append(line)
	for perk_id in _sorted_nodes(_branch):
		var def: Dictionary = nodes[perk_id]
		var p: Vector2i = pos[perk_id]
		var kind := _node_kind(perk_id, p.y)
		var sz: float = ACTIVE_SIZE if kind == "active" else (KEYSTONE_SIZE if kind == "keystone" else PASSIVE_SIZE)
		var b := TalentNode.new()
		b.name = "Node_" + perk_id
		b.kind = kind
		b.custom_minimum_size = Vector2(sz, sz)
		b.size = Vector2(sz, sz)
		b.position = _node_center(p) - Vector2(sz, sz) / 2.0
		var nsk := node_skill(_branch, perk_id)
		b.tint = SkillUI.color(nsk) if not nsk.is_empty() else Color.WHITE
		b.tex = node_icon(perk_id, nsk)
		var rank_l := Label.new()
		rank_l.name = "Rank"
		rank_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rank_l.position = Vector2(sz / 2.0 - 18.0, sz - 9.0)
		rank_l.size = Vector2(36, 16)
		rank_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rank_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		rank_l.add_theme_font_size_override("font_size", 16)
		b.add_child(rank_l)
		var name_l := Label.new()
		name_l.name = "Name"
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.clip_text = true
		name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_l.add_theme_font_size_override("font_size", 16)
		name_l.add_theme_constant_override("outline_size", 4)
		name_l.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 0.95))
		name_l.text = String(def.get("name", perk_id))
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color(0.05, 0.04, 0.03, 0.72)
		plate.set_corner_radius_all(3)
		plate.content_margin_left = 2
		plate.content_margin_right = 2
		name_l.add_theme_stylebox_override("normal", plate)
		b.add_child(name_l)
		var match_ring := Control.new()
		match_ring.name = "Match"
		match_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		match_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
		match_ring.visible = false
		match_ring.draw.connect(func():
			match_ring.draw_arc(match_ring.size / 2.0, match_ring.size.x / 2.0 + 9.0, 0.0, TAU, 40, Color("f2c14e"), 2.5, true))
		b.add_child(match_ring)
		b.pressed.connect(_on_node_pressed.bind(perk_id))
		b.focus_entered.connect(_on_node_focused.bind(perk_id))
		b.mouse_entered.connect(_select.bind(perk_id))
		_tree_area.add_child(b)
		_fit_name(name_l, sz, _name_room(pos, p))
		_node_buttons[perk_id] = b
	_wire_focus(pos)
	_reset_view()
	_tree_area.queue_redraw()

## Largura livre para o nome do nó na célula `p`: a coluna dele e, se a
## célula vizinha na mesma linha estiver vazia, parte dela (simétrico).
func _name_room(pos: Dictionary, p: Vector2i) -> float:
	var used := {}
	for q: Vector2i in pos.values():
		used[q] = true
	var extra := COL_W * 0.42
	var half_l := COL_W / 2.0 - 3.0 + (extra if p.x > 0 and not used.has(p + Vector2i(-1, 0)) else (WORLD_PAD.x - 2.0 if p.x == 0 else 0.0))
	var half_r := COL_W / 2.0 - 3.0 + (extra if p.x < _cols - 1 and not used.has(p + Vector2i(1, 0)) else (WORLD_PAD.x - 2.0 if p.x == _cols - 1 else 0.0))
	return 2.0 * minf(half_l, half_r)

## Nome embaixo do nó, numa linha só (não invade a linha de baixo): a
## fonte desce de 16 até NAME_MIN_FONT para caber em NAME_W; o nome inteiro
## fica no painel de detalhes. Mede já dentro da árvore (fonte do tema).
func _fit_name(name_l: Label, sz: float, room: float = NAME_W) -> void:
	var font := name_l.get_theme_font("font")
	var fs := 16
	var tw: float = NAME_W
	if font:
		tw = font.get_string_size(name_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		while fs > NAME_MIN_FONT and tw + 8.0 > room:
			fs -= 1
			tw = font.get_string_size(name_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	name_l.add_theme_font_size_override("font_size", fs)
	var w := minf(room, tw + 8.0)
	var h: float = (font.get_height(fs) if font else 18.0) + 1.0
	name_l.position = Vector2(round(sz / 2.0 - w / 2.0), sz + 8.0)
	name_l.custom_minimum_size = Vector2(w, h)
	name_l.size = name_l.custom_minimum_size

## Vizinhos de foco explícitos pela grade (setas/D-pad previsíveis).
func _wire_focus(pos: Dictionary) -> void:
	for pid in _node_buttons:
		var b: Button = _node_buttons[pid]
		var p: Vector2i = pos[pid]
		var best := {"up": "", "down": "", "left": "", "right": ""}
		var score := {"up": INF, "down": INF, "left": INF, "right": INF}
		for qid in _node_buttons:
			if qid == pid:
				continue
			var q: Vector2i = pos[qid]
			var d := q - p
			if d.y < 0:
				var s := float(-d.y) * 100.0 + absf(d.x)
				if s < score["up"]:
					score["up"] = s
					best["up"] = qid
			if d.y > 0:
				var s := float(d.y) * 100.0 + absf(d.x)
				if s < score["down"]:
					score["down"] = s
					best["down"] = qid
			if d.x < 0 and absi(d.y) <= 2:
				var s := float(absi(d.y)) * 10.0 + float(-d.x)
				if s < score["left"]:
					score["left"] = s
					best["left"] = qid
			if d.x > 0 and absi(d.y) <= 2:
				var s := float(absi(d.y)) * 10.0 + float(d.x)
				if s < score["right"]:
					score["right"] = s
					best["right"] = qid
		b.focus_neighbor_top = b.get_path_to(_node_buttons[best["up"]]) if best["up"] != "" else b.get_path_to(_search_edit)
		b.focus_neighbor_bottom = b.get_path_to(_node_buttons[best["down"]]) if best["down"] != "" else b.get_path_to(_slots_row.get_child(0))
		if best["left"] != "":
			b.focus_neighbor_left = b.get_path_to(_node_buttons[best["left"]])
		elif _branch_buttons.has(_branch):
			b.focus_neighbor_left = b.get_path_to(_branch_buttons[_branch])
		b.focus_neighbor_right = b.get_path_to(_node_buttons[best["right"]]) if best["right"] != "" else b.get_path_to(_buy_button)
		b.focus_previous = b.focus_neighbor_left
		b.focus_next = b.focus_neighbor_right

## Linha requisito -> nó: reta na mesma linha/coluna; senão em "L" (sai de
## lado do requisito e desce na coluna do nó).
func _link_points(pa: Vector2i, pb: Vector2i) -> Array:
	var a := _node_center(pa)
	var b := _node_center(pb)
	if pa.x == pb.x or pa.y == pb.y:
		return [a, b]
	return [a, b]

# --- Pan / zoom ---------------------------------------------------------------

func _apply_view() -> void:
	_tree_area.position = _pan
	_tree_area.scale = Vector2(_zoom, _zoom)

func _clamp_pan(p: Vector2) -> Vector2:
	var cs := _canvas.size
	var ws := _world_size * _zoom
	var out := p
	if ws.x <= cs.x - 8.0:
		out.x = round((cs.x - ws.x) / 2.0)
	else:
		out.x = clampf(p.x, cs.x - ws.x - 12.0, 12.0)
	var top := TOP_OVERLAY - 4.0
	if ws.y <= cs.y - top - 22.0:
		out.y = top
	else:
		out.y = clampf(p.y, cs.y - ws.y - 22.0, top)
	return out

## Quadro no topo da árvore (Básico), centralizado na horizontal.
func _reset_view() -> void:
	_pan_target = _clamp_pan(Vector2(0, TOP_OVERLAY))
	_pan = _pan_target
	_apply_view()
	_canvas.queue_redraw()

func pan_by(delta: Vector2) -> void:
	_pan_target = _clamp_pan(_pan_target + delta)
	_pan = _pan_target
	_apply_view()

func zoom_by(k: float, pivot: Variant = null) -> void:
	var pv: Vector2 = pivot if pivot is Vector2 else _canvas.size / 2.0
	var wp := (pv - _pan) / _zoom
	_zoom = clampf(_zoom * k, ZOOM_MIN, ZOOM_MAX)
	_pan_target = _clamp_pan(pv - wp * _zoom)
	_pan = _pan_target
	_apply_view()

## L3: alterna visão geral (zoom afastado) e normal, mantendo o nó em foco.
func toggle_overview() -> void:
	_zoom = 1.0 if _zoom < 0.95 else ZOOM_OVERVIEW
	if _node_buttons.has(_selected):
		center_on(_selected, true)
	else:
		_pan_target = _clamp_pan(_pan_target)
		_pan = _pan_target
		_apply_view()

## Centraliza o quadro no nó (suave, ou na hora com `instant`).
func center_on(perk_id: String, instant := false) -> void:
	var b: Control = _node_buttons.get(perk_id)
	if b == null:
		return
	var view := canvas_view_rect()
	var c := (b.position + b.size / 2.0 + Vector2(0, 14)) * _zoom
	_pan_target = _clamp_pan(view.get_center() - c)
	if instant:
		_pan = _pan_target
		_apply_view()

## Recentraliza só se o nó (com o nome e uma folga) sair da área visível.
func ensure_visible(perk_id: String, instant := false) -> void:
	var r := node_canvas_rect(perk_id).grow_individual(0, 18.0 * _zoom, 0, 30.0 * _zoom)
	if not canvas_view_rect().grow(1.0).encloses(r):
		center_on(perk_id, instant)

func _on_canvas_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(ZOOM_STEP, mb.position)
			_canvas.accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0 / ZOOM_STEP, mb.position)
			_canvas.accept_event()
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_dragging = mb.pressed
			_drag_moved = 0.0
			_canvas.accept_event()
	elif ev is InputEventMouseMotion and _dragging:
		var mm := ev as InputEventMouseMotion
		if mm.button_mask == 0:
			_dragging = false
			return
		_drag_moved += mm.relative.length()
		pan_by(mm.relative)
		_canvas.accept_event()

# --- Desenho -------------------------------------------------------------------

## Fundo do quadro: pedra escura com gradiente, pontinhos e moldura.
func _draw_canvas() -> void:
	var s := _canvas.size
	_canvas.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
		PackedColorArray([STONE_TOP, STONE_TOP, STONE_BOTTOM, STONE_BOTTOM]))
	for sp in _specks:
		var p: Vector2 = (sp[0] as Vector2) * s
		_canvas.draw_rect(Rect2(p, Vector2(sp[1], sp[1])), Color(1, 0.92, 0.8, float(sp[2])))
	_canvas.draw_rect(Rect2(Vector2.ZERO, s), Color("0a0705"), false, 3.0)
	_canvas.draw_rect(Rect2(Vector2(3, 3), s - Vector2(6, 6)), Color(RUNE_GOLD, 0.35), false, 1.0)

## Faixas das camadas, cabeçalhos dos portões e o tronco (no "mundo").
func _draw_world() -> void:
	if _branch.is_empty():
		return
	var ci := _tree_area
	var font := ci.get_theme_font("font")
	var w := _world_size.x
	var trunk_x := WORLD_PAD.x + (floorf(_cols / 2.0) + 0.5) * COL_W
	# Tronco: faixa vertical suave (várias camadas finas = borda difusa).
	for k in 6:
		var hw := 12.0 + k * 6.0
		ci.draw_rect(Rect2(trunk_x - hw, _row_y(0) - GATE_H * 0.5, hw * 2.0, _world_size.y - _row_y(0) + GATE_H * 0.5), Color(1.0, 0.8, 0.5, 0.012))
	var gates := PerkSystem.get_gates(_branch)
	var spent := PerkSystem.tree_points(_branch)
	for i in gates.size():
		var g: Dictionary = gates[i]
		var y0 := _row_y(int(g["row"])) - GATE_H
		var y1 := (_row_y(int(gates[i + 1]["row"])) - GATE_H) if i + 1 < gates.size() else _world_size.y
		var need := int(g["points"])
		var open := spent >= need
		if i % 2 == 1:
			ci.draw_rect(Rect2(0, y0, w, y1 - y0), Color(1.0, 0.9, 0.7, 0.03))
		if not open:
			ci.draw_rect(Rect2(0, y0 + GATE_H - 4.0, w, y1 - y0 - GATE_H + 4.0), Color(0, 0, 0, 0.32))
		var col := RUNE_GOLD if open else RUNE_DIM
		var hy := y0 + GATE_H / 2.0
		ci.draw_line(Vector2(8, hy), Vector2(w - 8, hy), Color(col, 0.45), 1.0)
		if font == null:
			continue
		# Placa da esquerda: numeral + nome da camada.
		var lname := String(g.get("name", ""))
		var title := ("%s · %s" % [ROMAN[mini(i, ROMAN.size() - 1)], lname.to_upper()]) if not lname.is_empty() else "Camada %s" % ROMAN[mini(i, ROMAN.size() - 1)]
		var tsz := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
		var plate := Rect2(10, hy - 11, tsz.x + 16, 22)
		ci.draw_rect(plate, Color("120d0a"))
		ci.draw_rect(plate, Color(col, 0.9), false, 1.0)
		ci.draw_string(font, Vector2(18, hy + 6), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col.lightened(0.15) if open else col)
		# Direita: requisito / progresso.
		var req := ""
		if need <= 0:
			req = "aberta"
		elif open:
			req = "liberada · %d pts" % need
		else:
			req = "Gaste %d pts nesta árvore · %d/%d" % [need, spent, need]
		var rsz := font.get_string_size(req, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
		var rx := w - 12.0 - rsz.x
		var rplate := Rect2(rx - (22.0 if not open else 8.0), hy - 10, rsz.x + (30.0 if not open else 16.0), 20)
		ci.draw_rect(rplate, Color("120d0a"))
		ci.draw_rect(rplate, Color(col, 0.6), false, 1.0)
		ci.draw_string(font, Vector2(rx, hy + 5), req, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("e9c98a") if open else Color("c9b9a0"))
		if not open:
			_draw_lock(ci, Vector2(rx - 12.0, hy + 1.0), col.lightened(0.2))
			# Barrinha de progresso sob o requisito.
			var bar := Rect2(rplate.position.x + 2, rplate.end.y + 1, rplate.size.x - 4, 3)
			ci.draw_rect(bar, Color(0, 0, 0, 0.6))
			ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(float(spent) / float(need), 0.0, 1.0), bar.size.y)), Color("d08a2e"))

## Cadeado simples (corpo + alça).
func _draw_lock(ci: CanvasItem, c: Vector2, col: Color) -> void:
	ci.draw_arc(c + Vector2(0, -3), 3.5, PI, TAU, 8, col, 1.6)
	ci.draw_rect(Rect2(c + Vector2(-5, -3), Vector2(10, 8)), col)
	ci.draw_rect(Rect2(c + Vector2(-1, 0), Vector2(2, 3)), Color("120d0a"))

func _draw_detail_pips() -> void:
	var c := _detail_pips
	if _selected.is_empty() or PerkSystem.get_perk(_selected).is_empty():
		return
	var font := c.get_theme_font("font")
	var rank := PerkSystem.get_rank(_selected)
	var mx := PerkSystem.max_rank(_selected)
	var txt := "Rank %d/%d" % [rank, mx]
	c.draw_string(font, Vector2(0, 16), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK_GOLD if rank > 0 else INK_MUTED)
	var x0 := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 12.0 if font else 80.0
	for i in mx:
		var x := x0 + i * 15.0
		var pts := PackedVector2Array([Vector2(x, 4), Vector2(x + 6, 10), Vector2(x, 16), Vector2(x - 6, 10)])
		c.draw_colored_polygon(pts, Color("d99a2b") if i < rank else Color(0.35, 0.28, 0.2, 0.35))
		pts.append(pts[0])
		c.draw_polyline(pts, Color("5a3a12"), 1.0)

# --- Estado / redesenho ------------------------------------------------------

func _refresh() -> void:
	var spent := PerkSystem.spent_points()
	_points_label.text = "Pontos livres: %d" % PerkSystem.points
	_points_label.add_theme_color_override("font_color", INK_GREEN if PerkSystem.points > 0 else INK_MUTED)
	_points_label.tooltip_text = "Pontos gastos nas árvores: %d\nCada nível dá %d pontos de talento." % [spent, PerkSystem.POINTS_PER_LEVEL]
	_points_label.mouse_filter = Control.MOUSE_FILTER_PASS
	for id in _branch_ids:
		var b: Button = _branch_buttons[id]
		var bs := branch_spent(id)
		b.text = SkillUI.branch_name(id, PerkSystem.get_tree_def(id))
		# QA v9: nomes longos ("Mago de Batalha") diminuem a fonte em vez de cortar.
		fit_font(b, 20, 15, BRANCH_BTN_SIZE.x - 66.0)
		(b.get_node("Spent") as Label).text = str(bs) if bs > 0 else ""
		(b.get_node("Layers") as Control).queue_redraw()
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
		_branch_sub.text = "%d talentos · %d pts gastos%s" % [n, branch_spent(_branch), (" · " + scale_txt) if not scale_txt.is_empty() else ""]
		_layer_label.text = _layer_summary(_branch)
	var filtering := not _filter_skill.is_empty() or not _search.is_empty()
	for perk_id: String in _node_buttons:
		var b: TalentNode = _node_buttons[perk_id]
		var rank := PerkSystem.get_rank(perk_id)
		var mx := PerkSystem.max_rank(perk_id)
		var st := node_state(perk_id)
		b.state = st
		(b.get_node("Rank") as Label).text = "%d/%d" % [rank, mx]
		var rl := b.get_node("Rank") as Label
		rl.add_theme_color_override("font_color", Color("ffd36b") if rank > 0 else Color("b9ab92"))
		(b.get_node("Name") as Label).add_theme_color_override("font_color", NAME_COLORS.get(st, TEXT_LIGHT))
		var hit := node_matches(_branch, perk_id)
		b.modulate = Color(1, 1, 1, DIM_ALPHA if (filtering and not hit) else 1.0)
		(b.get_node("Match") as Control).visible = filtering and hit
		b.tooltip_text = _describe(perk_id, false)
		b.queue_redraw()
	for line: Line2D in _lines:
		var owned := PerkSystem.get_rank(String(line.get_meta("from"))) > 0
		line.default_color = LINE_ON if owned else LINE_OFF
		(line.get_node("Glow") as Line2D).visible = owned
		line.modulate.a = 0.3 if filtering else 1.0
	_tree_area.queue_redraw()
	_refresh_reset()
	_refresh_details()
	_refresh_loadout()

## "Camada atual · próxima em N pts" para o topo do quadro.
func _layer_summary(tree_id: String) -> String:
	var gates := PerkSystem.get_gates(tree_id)
	var spent := PerkSystem.tree_points(tree_id)
	var cur := ""
	for g in gates:
		if spent >= int(g["points"]):
			cur = String(g["name"])
		else:
			var nm := String(g["name"])
			return "Próxima camada%s: faltam %s" % [(" (" + nm + ")") if not nm.is_empty() else "", _pts(int(g["points"]) - spent)]
	if gates.size() <= 1:
		return ""
	return "Todas as camadas liberadas%s" % ((" · " + cur) if not cur.is_empty() else "")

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

## Foco (teclado/gamepad/clique): detalhes + quadro acompanha o nó.
func _on_node_focused(perk_id: String) -> void:
	_select(perk_id)
	ensure_visible(perk_id)

func _refresh_details() -> void:
	_detail_pips.queue_redraw()
	if _selected.is_empty() or PerkSystem.get_perk(_selected).is_empty():
		_detail_name.text = "Árvore livre"
		_detail_kind.text = "%d pontos por nível" % PerkSystem.POINTS_PER_LEVEL
		_detail_node.get_parent().visible = false
		_detail_body.text = "Todas as árvores estão abertas: gaste pontos em qualquer uma. Dentro da árvore, cada talento pede o anterior e cada [b]camada[/b] pede pontos gastos naquela árvore.\nAs [b]ativas[/b] (hexágonos) dão uma magia e ficam mais fortes até o rank 5; as [b]passivas[/b] (círculos) somam bônus por rank. O poder escala com a [b]skill[/b] da árvore.\n\n[color=#2e7d1f]Verde[/color]: dá pra comprar.\n[color=#8a5a00]Dourado[/color]: comprado.\n[color=#7a7068]Cinza[/color]: bloqueado."
		_buy_button.disabled = true
		_buy_button.text = "Comprar"
		_place_button.visible = false
		return
	var def := PerkSystem.get_perk(_selected)
	_detail_name.text = String(def.get("name", _selected))
	var tree_id := _tree_of(_selected)
	var row := int(def.get("row", 0))
	var kind := _node_kind(_selected, row) if tree_id == _branch else ("active" if String(def.get("type", "")) == "active" else "passive")
	var layer := PerkSystem.layer_name(tree_id, row) if not tree_id.is_empty() else ""
	_detail_kind.text = "%s%s" % ["Ativa" if kind == "active" else "Passiva",
		(" · camada " + layer) if not layer.is_empty() else ""]
	_detail_node.get_parent().visible = true
	_detail_node.kind = kind
	_detail_node.state = node_state(_selected)
	var sk := node_skill(tree_id, _selected) if not tree_id.is_empty() else ""
	_detail_node.tint = SkillUI.color(sk) if not sk.is_empty() else Color.WHITE
	var btn := _node_buttons.get(_selected) as TalentNode
	_detail_node.tex = btn.tex if btn else (SkillUI.icon(sk) if not sk.is_empty() else null)
	_detail_node.queue_redraw()
	_detail_body.text = _describe(_selected, true)
	var reason := PerkSystem.buy_block_reason(_selected)
	_buy_button.disabled = not reason.is_empty()
	_buy_button.text = ("Comprar (%d pt)" % PerkSystem.perk_cost(_selected)) if reason.is_empty() else _short_reason(_selected, reason)
	_buy_button.tooltip_text = reason if not reason.is_empty() else _buy_button.text
	var sid := _spell_of(_selected)
	_place_button.visible = not sid.is_empty() and PerkSystem.get_rank(_selected) > 0
	var caster := _caster()
	_place_button.text = "Na barra (trocar slot)" if caster and caster.knows_spell(sid) else "Colocar na barra"

## Motivo de bloqueio curto (cabe no botão); o completo fica no detalhe.
func _short_reason(perk_id: String, reason: String) -> String:
	var gm := PerkSystem.gate_points_missing(perk_id)
	if gm > 0 and reason == PerkSystem.gate_block_reason(perk_id):
		return "Camada travada (faltam %s)" % _pts(gm)
	if reason.begins_with("Requer: "):
		return "Requer o talento anterior"
	return reason

func _spell_of(perk_id: String) -> String:
	var def := PerkSystem.get_perk(perk_id)
	if String(def.get("type", "")) != "active":
		return ""
	var sid := String(def.get("spell", ""))
	return sid if SpellDB.has_spell(sid) else ""

static func _pts(n: int) -> String:
	return "%d pt" % n if absi(n) == 1 else "%d pts" % n

static func _num(v: float) -> String:
	if is_equal_approx(v, round(v)):
		return str(int(round(v)))
	if v < 3.0:
		return ("%.2f" % v).replace(".", ",")
	return ("%.1f" % v).replace(".", ",")

## Efeito de uma ativa num rank: poder, recarga e duração.
func _active_rank_text(perk_id: String, sp: Dictionary, rank: int) -> String:
	var rm := PerkSystem.rank_mods_for(perk_id, rank)
	var sc := PerkSystem.rank_scaling(perk_id)
	var parts: Array[String] = []
	parts.append("poder %d%%" % int(round(float(rm["power"]) * 100.0)))
	if sp.has("cooldown"):
		parts.append("recarga %s s" % _num(float(sp.get("cooldown", 0)) * float(rm["cooldown"])))
	if absf(float(sc.get("duration_pct", 0.0))) > 0.0001:
		parts.append("duração %d%%" % int(round(float(rm["duration"]) * 100.0)))
	return ", ".join(parts)

## Texto do nó (tooltip / painel de detalhes).
func _describe(perk_id: String, bbcode: bool) -> String:
	var def := PerkSystem.get_perk(perk_id)
	var lines: Array[String] = []
	var rank := PerkSystem.get_rank(perk_id)
	var mx := PerkSystem.max_rank(perk_id)
	var is_active := String(def.get("type", "")) == "active"
	var green := "#2e7d1f"
	var red := "#b0281a"
	if not bbcode:
		lines.append(String(def.get("name", perk_id)))
		lines.append(("Ativa" if is_active else "Passiva") + " — rank %d/%d — custo %d pt" % [rank, mx, PerkSystem.perk_cost(perk_id)])
	else:
		lines.append("[color=#6e5638]Custo: %d pt por rank · %d pts neste talento[/color]" % [PerkSystem.perk_cost(perk_id), rank * PerkSystem.perk_cost(perk_id)])
	var desc := String(def.get("description", ""))
	if not desc.is_empty():
		lines.append(desc)
	var tree_id := _tree_of(perk_id)
	if is_active:
		var sid := String(def.get("spell", ""))
		var sp := SpellDB.get_spell(sid) if SpellDB.has_spell(sid) else {}
		lines.append("Magia: %s (%s %d)" % [sp.get("name", sid), sp.get("resource", "?"), int(sp.get("cost", 0))])
		if rank > 0:
			lines.append("Rank %d: %s" % [rank, _active_rank_text(perk_id, sp, rank)])
		if rank < mx:
			var nxt := "Próximo (rank %d): %s" % [rank + 1, ("aprende a magia — " if rank == 0 else "") + _active_rank_text(perk_id, sp, rank + 1)]
			lines.append(("[color=%s]%s[/color]" % [green, nxt]) if bbcode else nxt)
		var sc := PerkSystem.rank_scaling(perk_id)
		if not sc.is_empty() and mx > 1:
			var per: Array[String] = []
			if absf(float(sc.get("power_pct", 0.0))) > 0.0001:
				per.append("+%s%% poder" % _num(float(sc["power_pct"]) * 100.0))
			if absf(float(sc.get("duration_pct", 0.0))) > 0.0001:
				per.append("%+d%% duração" % int(round(float(sc["duration_pct"]) * 100.0)))
			if absf(float(sc.get("cooldown_pct", 0.0))) > 0.0001:
				per.append("%s%% recarga" % _num(float(sc["cooldown_pct"]) * 100.0))
			if not per.is_empty() and not desc.contains("Cada rank"):
				var t := "Cada rank acima do 1: " + ", ".join(per)
				lines.append(("[color=#6e5638]%s[/color]" % t) if bbcode else t)
	else:
		var effects: Dictionary = def.get("effects", {})
		if not effects.is_empty() and not desc.contains("Por rank:"):
			lines.append("Por rank: " + PerkSystem.describe_effects(effects))
		if not effects.is_empty():
			if rank > 0:
				lines.append("Atual (rank %d): %s" % [rank, PerkSystem.describe_effects(effects, rank)])
			if rank < mx:
				var nxt := "Próximo (rank %d): %s" % [rank + 1, PerkSystem.describe_effects(effects, rank + 1)]
				lines.append(("[color=%s]%s[/color]" % [green, nxt]) if bbcode else nxt)
	# Escala pela skill do nó (API do Stats).
	var sk := node_skill(tree_id, perk_id) if not tree_id.is_empty() else String(def.get("skill", ""))
	if SkillUI.is_skill(sk):
		var st := SkillUI.player_stats(get_tree())
		var txt := "Escala com %s" % SkillUI.skill_name(sk)
		if SkillUI.has_api(st):
			txt += ": nível %d → %s" % [SkillUI.level(st, sk), SkillUI.fmt_mult(SkillUI.mult(st, sk))]
		lines.append(("[color=#6b4a1e]%s[/color]" % txt) if bbcode else txt)
	var reqs: Array[String] = []
	for r in def.get("requires", []):
		var ok := PerkSystem.get_rank(String(r)) > 0
		var nm := String(PerkSystem.get_perk(String(r)).get("name", r))
		reqs.append(nm if not bbcode else ("[color=%s]%s[/color]" % [green if ok else red, nm]))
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
			var gtxt := "Camada %s: %d pontos gastos na árvore (%d/%d)" % [String(g["name"]), int(g["points"]), PerkSystem.tree_points(tree_id), int(g["points"])]
			if not gate_ok:
				gtxt += " — faltam %d" % PerkSystem.gate_points_missing(perk_id)
			lines.append(("[color=%s]%s[/color]" % [green if gate_ok else red, gtxt]) if bbcode else gtxt)
	var reason := PerkSystem.buy_block_reason(perk_id)
	if not bbcode:
		lines.append("Clique / A: comprar" if reason.is_empty() else reason)
	elif not reason.is_empty() and reason != "Já no máximo." and PerkSystem.gate_points_missing(perk_id) <= 0:
		lines.append("[color=%s][b]%s[/b][/color]" % [red, reason])
	return "\n".join(lines)

func _tree_of(perk_id: String) -> String:
	if PerkSystem.get_nodes(_branch).has(perk_id):
		return _branch
	for id in _branch_ids:
		if PerkSystem.get_nodes(id).has(perk_id):
			return id
	return PerkSystem.tree_of(perk_id)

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
		var srank := PerkSystem.spell_rank(sid) if not sid.is_empty() else 0
		if srank > 0:
			b.tooltip_text += " (rank %d)" % srank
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
		_hint_label.text = "Clique/A compra · B volta às classes · Arraste ou use o analógico dir. · Zoom com roda, +/- ou LT/RT · L3 visão geral · / busca · Y/F filtro · Clique em dois slots para trocar"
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
