extends CanvasLayer
## Tela de seleção de classe ao iniciar partida nova. Pausada em runtime
## (process_mode = ALWAYS no CanvasLayer + filhos herdam) e cobre toda a
## tela com um dim ColorRect. Constrói um card por classe lendo do
## PlayerClassDB. Emite `class_chosen(class_id)` e se autodestrói.
##
## v6 — criador de personagem: painel "Aparência" à esquerda dos cards, com
## cor de pele, de cabelo e da roupa inicial (túnica/calça) em quadradinhos
## de cor (data/character_options.json) e uma prévia animada do boneco
## (andando e girando as 4 direções). A prévia segue o card em foco/sob o
## mouse e pode mostrar o equipamento inicial da classe. Ao escolher a
## classe, grava a aparência em GameState (e daí no save). O retrato de cada
## card é o próprio paper doll da classe (equipamento inicial, cores
## escolhidas), parado de frente, em 2x inteiro.
## Teclado/gamepad: setas/d-pad/analógico navegam (foco do Godot), Enter/
## Espaço/A escolhe a cor ou a classe.

signal class_chosen(class_id: String)

const CARD_SIZE := Vector2(260, 400)
## Tintas sobre o pergaminho dos cards (tema medieval global).
const INK_GREEN := Color("2e6b1e")
const INK_GOLD := Color("8a5a00")
const INK_BLUE := Color("1f4f9a")
const CLASS_ORDER := ["knight", "mage", "paladin"]

const APPEARANCE_PANEL_W := 300.0
const PREVIEW_SIZE := Vector2(260, 170)
## Prévia em 3x (só na UI; no jogo o boneco é 1:1).
const PREVIEW_SCALE := 3.0
## Centro da arte fica ~12 px acima do nó do Visual (pé em +12).
const PREVIEW_ART_CENTER_Y := -12.0
## Ordem das direções da prévia (gira a cada PREVIEW_TURN s).
const PREVIEW_DIRS := [Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.RIGHT]
const PREVIEW_TURN := 1.4
## Retrato do card: paper doll da classe em 2x (inteiro, nearest).
const PORTRAIT_SIZE := Vector2(96, 84)
const PORTRAIT_SCALE := 2.0
const SWATCH_SIZE := Vector2(30, 30)
const SWATCH_BORDER := Color("2a1d10")
const SWATCH_SELECTED := Color("f2c14e")
const GROUP_LABELS := {"skin": "Pele", "hair": "Cabelo", "outfit": "Roupa"}

## Aparência sendo montada (vai para GameState ao escolher a classe).
var _app: Dictionary = {}
var _preview: CharacterVisual
var _preview_anchor: Node2D
var _preview_class := "knight"
var _preview_label: Label
var _show_gear := false
var _swatches: Dictionary = {}       # grupo -> Array[Button]
var _value_labels: Dictionary = {}   # grupo -> Label
var _portraits: Array[CharacterVisual] = []
var _dir_i := 0
var _dir_time := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_app = LpcAppearance.normalize_appearance(GameState.appearance)
	_build()

func _process(delta: float) -> void:
	if _preview == null:
		return
	_dir_time += delta
	if _dir_time >= PREVIEW_TURN:
		_dir_time = 0.0
		_dir_i = (_dir_i + 1) % PREVIEW_DIRS.size()
	_preview.set_motion(PREVIEW_DIRS[_dir_i] * 60.0)

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.78)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	center.add_child(vbox)

	var banner := PanelContainer.new()
	banner.theme_type_variation = &"BannerPanel"
	banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(banner)
	var title := Label.new()
	title.text = "Escolha sua classe"
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override("font_size", 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row)
	row.add_child(_build_appearance_panel())

	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 18)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(cards)

	for class_id in CLASS_ORDER:
		if not PlayerClassDB.has_class(class_id):
			continue
		cards.add_child(_build_card(class_id))
	# Gamepad: d-pad/analógico troca de card, A escolhe.
	UIFocus.focus_first(cards)

func _build_card(class_id: String) -> Control:
	var def := PlayerClassDB.get_class_def(class_id)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = CARD_SIZE

	var margin := MarginContainer.new()
	panel.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	margin.add_child(v)

	var name_l := Label.new()
	name_l.text = String(def.get("name", class_id))
	name_l.theme_type_variation = &"TitleLabel"
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_l)

	# Retrato (v6): o próprio paper doll PixelLab da classe, com o
	# equipamento inicial e a aparência escolhida, parado de frente,
	# ampliado por inteiro (nearest global do projeto).
	var portrait := _make_visual_holder(PORTRAIT_SIZE, PORTRAIT_SCALE)
	v.add_child(portrait["holder"])
	var pv: CharacterVisual = portrait["visual"]
	_portraits.append(pv)
	_setup_portrait.call_deferred(pv, portrait["anchor"], class_id)

	var desc := Label.new()
	desc.text = String(def.get("description", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.theme_type_variation = &"MutedLabel"
	desc.custom_minimum_size = Vector2(CARD_SIZE.x - 36, 0)
	v.add_child(desc)

	var s: Dictionary = def.get("stats", {})
	var stats_l := Label.new()
	stats_l.text = "HP %d   Mana %d\nStamina %d\nMelee %d" % [
		int(s.get("max_hp", 0)),
		int(s.get("max_mana", 0)),
		int(s.get("max_stamina", 0)),
		int(def.get("melee_damage", 0)),
	]
	v.add_child(stats_l)

	var growth: Dictionary = def.get("stats_per_level", {})
	if not growth.is_empty():
		var growth_l := Label.new()
		growth_l.text = "Por level: +%d HP  +%d Mana  +%d Stamina" % [
			int(growth.get("max_hp", 0)),
			int(growth.get("max_mana", 0)),
			int(growth.get("max_stamina", 0)),
		]
		growth_l.add_theme_color_override("font_color", INK_GREEN)
		growth_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		growth_l.custom_minimum_size = Vector2(CARD_SIZE.x - 36, 0)
		v.add_child(growth_l)

	var gear: Dictionary = def.get("starting_equipment", {})
	if not gear.is_empty():
		var gear_names: Array[String] = []
		for slot in gear.keys():
			var item_id := String(gear[slot])
			gear_names.append(String(ItemDB.get_item(item_id).get("name", item_id)))
		var gear_l := Label.new()
		gear_l.text = "Equipamento: " + ", ".join(gear_names)
		gear_l.add_theme_color_override("font_color", INK_GOLD)
		gear_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gear_l.custom_minimum_size = Vector2(CARD_SIZE.x - 36, 0)
		v.add_child(gear_l)

	var loadout_l := Label.new()
	var spell_names: Array[String] = []
	for sid_v in def.get("loadout", []) as Array:
		var sid := String(sid_v)
		if sid.is_empty():
			continue
		var sp := SpellDB.get_spell(sid)
		spell_names.append(String(sp.get("name", sid)))
	loadout_l.text = "Magias iniciais: " + (", ".join(spell_names) if not spell_names.is_empty() else "—") + "\nNovas magias: árvore de talentos (P)"
	loadout_l.add_theme_color_override("font_color", INK_BLUE)
	loadout_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	loadout_l.custom_minimum_size = Vector2(CARD_SIZE.x - 36, 0)
	v.add_child(loadout_l)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)

	var btn := Button.new()
	btn.text = "Escolher"
	btn.pressed.connect(_on_chosen.bind(class_id))
	# Prévia mostra a classe em foco (gamepad/teclado) ou sob o mouse.
	btn.focus_entered.connect(_set_preview_class.bind(class_id))
	panel.mouse_entered.connect(_set_preview_class.bind(class_id))
	v.add_child(btn)

	return panel

# ---------------------------------------------------------------------------
# Aparência (v6)
# ---------------------------------------------------------------------------

func _build_appearance_panel() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(APPEARANCE_PANEL_W, CARD_SIZE.y)
	var margin := MarginContainer.new()
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	margin.add_child(v)

	var title := Label.new()
	title.text = "Aparência"
	title.theme_type_variation = &"TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var pv := _make_visual_holder(PREVIEW_SIZE, PREVIEW_SCALE)
	v.add_child(pv["holder"])
	_preview_anchor = pv["anchor"]
	_preview = pv["visual"]
	_preview.name = "PreviewVisual"
	_preview_label = Label.new()
	_preview_label.theme_type_variation = &"MutedLabel"
	_preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_preview_label)

	for group: String in LpcAppearance.APPEARANCE_GROUPS:
		var opts := LpcAppearance.appearance_options(group)
		if opts.is_empty():
			continue
		var head := Label.new()
		_value_labels[group] = head
		v.add_child(head)
		var swatch_row := HBoxContainer.new()
		swatch_row.add_theme_constant_override("separation", 6)
		swatch_row.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(swatch_row)
		var buttons: Array[Button] = []
		for o: Dictionary in opts:
			var oid := String(o.get("id", ""))
			var b := Button.new()
			b.custom_minimum_size = SWATCH_SIZE
			b.focus_mode = Control.FOCUS_ALL
			b.tooltip_text = String(o.get("name", oid))
			b.set_meta("option_id", oid)
			UIFocus.set_key(b, "%s:%s" % [group, oid])
			b.pressed.connect(_pick.bind(group, oid))
			swatch_row.add_child(b)
			buttons.append(b)
		_swatches[group] = buttons

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)
	var gear := CheckButton.new()
	gear.text = "Ver equipamento inicial"
	gear.toggled.connect(_on_gear_toggled)
	v.add_child(gear)

	_refresh_swatches()
	_refresh_preview.call_deferred()  # Visual precisa do _ready antes
	return panel

## Node2D dentro de um Control (a CanvasLayer desenha os dois), com um
## CharacterVisual parado (auto_motion off). Usado pela prévia e pelos
## retratos dos cards. Retorna {holder, anchor, visual}.
func _make_visual_holder(box: Vector2, zoom: float) -> Dictionary:
	var holder := Control.new()
	holder.custom_minimum_size = box
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	var anchor := Node2D.new()
	anchor.scale = Vector2(zoom, zoom)
	anchor.position = Vector2(box.x * 0.5, box.y * 0.5 - PREVIEW_ART_CENTER_Y * zoom)
	holder.add_child(anchor)
	var vis := (load("res://scripts/visual/character_visual.gd") as GDScript).new() as CharacterVisual
	vis.auto_motion = false
	anchor.add_child(vis)
	return {"holder": holder, "anchor": anchor, "visual": vis}

## Monta o retrato (depois do _ready do Visual) e centraliza a arte real
## (topo medido por visual_top() até o pé) no quadro, em pixel inteiro.
func _setup_portrait(pv: CharacterVisual, anchor: Node2D, class_id: String) -> void:
	if not is_instance_valid(pv):
		return
	pv.set_appearance(_app)
	pv.set_class(class_id)
	var gear: Dictionary = {"weapon": "", "armor": "", "helmet": "", "shield": ""}
	var start: Dictionary = PlayerClassDB.get_class_def(class_id).get("starting_equipment", {})
	for slot in start:
		gear[slot] = String(start[slot])
	pv.set_equipment(gear)
	pv.face(Vector2.DOWN)
	var top := pv.visual_top()
	if not is_nan(top):
		var mid := (top + CharacterVisual.FOOT_Y) * 0.5
		anchor.position.y = roundf(PORTRAIT_SIZE.y * 0.5 - mid * PORTRAIT_SCALE)

func _on_gear_toggled(on: bool) -> void:
	_show_gear = on
	_refresh_preview()

func _pick(group: String, id: String) -> void:
	_app[group] = id
	_app = LpcAppearance.normalize_appearance(_app)
	_refresh_swatches()
	if _preview:
		_preview.set_appearance(_app)
	for pv: CharacterVisual in _portraits:
		if is_instance_valid(pv):
			pv.set_appearance(_app)

func _set_preview_class(class_id: String) -> void:
	if class_id == _preview_class:
		return
	_preview_class = class_id
	_refresh_preview()

func _refresh_preview() -> void:
	if _preview == null or not is_instance_valid(_preview):
		return
	_preview.set_appearance(_app)
	_preview.set_class(_preview_class)
	var gear: Dictionary = {"weapon": "", "armor": "", "helmet": "", "shield": ""}
	if _show_gear:
		var start: Dictionary = PlayerClassDB.get_class_def(_preview_class).get("starting_equipment", {})
		for slot in start:
			gear[slot] = String(start[slot])
	_preview.set_equipment(gear)
	var cname := String(PlayerClassDB.get_class_def(_preview_class).get("name", _preview_class))
	_preview_label.text = cname + (" (equipamento inicial)" if _show_gear else " (sem equipamento)")

func _refresh_swatches() -> void:
	for group: String in _swatches:
		var chosen := String(_app.get(group, ""))
		var opt := LpcAppearance.appearance_option(group, chosen)
		(_value_labels[group] as Label).text = "%s: %s" % [GROUP_LABELS.get(group, group), String(opt.get("name", chosen))]
		for b: Button in _swatches[group]:
			var id := String(b.get_meta("option_id"))
			var o := LpcAppearance.appearance_option(group, id)
			var col := Color(String(o.get("swatch", "#808080")))
			var sel := id == chosen
			for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
				var sb := StyleBoxFlat.new()
				sb.bg_color = col.lightened(0.12) if state == "hover" else col
				sb.set_border_width_all(3 if sel else 1)
				sb.border_color = SWATCH_SELECTED if sel else SWATCH_BORDER
				sb.set_corner_radius_all(3)
				b.add_theme_stylebox_override(state, sb)

func _on_chosen(class_id: String) -> void:
	# Aparência antes do sinal: o Visual do player já escuta GameState.
	GameState.set_appearance(_app)
	class_chosen.emit(class_id)
	queue_free()
