extends CanvasLayer
## Criação de personagem (v9 — substitui a antiga seleção de classe; o
## arquivo manteve o nome `class_select` para não mexer em main.tscn/testes).
## Pausada em runtime (process_mode = ALWAYS) e cobre a tela com um dim.
##
## Três colunas:
##  1. **Aparência** (criador da v6, igual): cor de pele, cabelo e roupa em
##     quadradinhos (data/character_options.json) + prévia animada (andando e
##     girando). "Ver equipamento inicial" veste o kit que sai das skills.
##  2. **Skills**: distribuir `Stats.CREATION_POINTS` (10) pontos nas 10
##     skills, no máximo `Stats.CREATION_MAX_PER_SKILL` (5) em cada, com −/+.
##     "Sugestão" preenche com o perfil de um arquétipo (atalho p/ iniciante).
##  3. **Resultado**: o arquétipo mais parecido (classe informativa, por
##     similaridade de cosseno — PlayerClassDB.closest_archetype), os 2
##     seguintes, a vida/mana/vigor do nível 1, o kit inicial (2 skills mais
##     altas) e o botão "Começar aventura" (só com os 10 pontos gastos).
##
## Sinais: `character_created(skills)` (o Main cria o personagem) e, por
## compatibilidade, `class_chosen(archetype_id)` logo depois.
## Atalho de teste/compat: `_on_chosen(id)` aplica o perfil do arquétipo `id`
## (ex.: "knight", "mage", "paladin") e confirma.
## Teclado/gamepad: foco do Godot (setas/d-pad), Enter/A aperta.

signal character_created(skills: Dictionary)
signal class_chosen(class_id: String)

## Tintas sobre o pergaminho (tema medieval global).
const INK_GREEN := Color("2e6b1e")
const INK_GOLD := Color("8a5a00")
const INK_BLUE := Color("1f4f9a")
const INK_RED := Color("9a1f1f")

const COL_H := 560.0
const APPEARANCE_PANEL_W := 280.0
const SKILLS_PANEL_W := 430.0
const RESULT_PANEL_W := 330.0
const PREVIEW_SIZE := Vector2(240, 150)
## Prévia em 3x (só na UI; no jogo o boneco é 1:1).
const PREVIEW_SCALE := 3.0
## Centro da arte fica ~12 px acima do nó do Visual (pé em +12).
const PREVIEW_ART_CENTER_Y := -12.0
## Ordem das direções da prévia (gira a cada PREVIEW_TURN s).
const PREVIEW_DIRS := [Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.RIGHT]
const PREVIEW_TURN := 1.4
const SWATCH_SIZE := Vector2(28, 28)
const SWATCH_BORDER := Color("2a1d10")
const SWATCH_SELECTED := Color("f2c14e")
const GROUP_LABELS := {"skin": "Pele", "hair": "Cabelo", "outfit": "Roupa"}
const PIP_ON := Color("c8902a")
const PIP_OFF := Color(0.3, 0.22, 0.14, 0.35)

## Aparência sendo montada (vai para GameState ao confirmar).
var _app: Dictionary = {}
## Distribuição sendo montada: skill_id -> pontos.
var _skills: Dictionary = {}
var _preview: CharacterVisual
var _preview_label: Label
var _show_gear := true
var _swatches: Dictionary = {}       # grupo -> Array[Button]
var _value_labels: Dictionary = {}   # grupo -> Label
var _rows: Dictionary = {}           # skill -> {value, minus, plus, pips}
var _points_label: Label
var _arch_name: Label
var _arch_desc: Label
var _arch_others: Label
var _stats_label: Label
var _kit_label: RichTextLabel
var _start_btn: Button
var _preset: OptionButton
var _calc: Stats
var _dir_i := 0
var _dir_time := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_app = LpcAppearance.normalize_appearance(GameState.appearance)
	for s: String in Stats.SKILL_IDS:
		_skills[s] = 0
	_calc = Stats.new()
	_build()
	_refresh_all()

func _exit_tree() -> void:
	if _calc and is_instance_valid(_calc):
		_calc.free()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back_to_title()

func _back_to_title() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/start_menu.tscn")

func _process(delta: float) -> void:
	if _preview == null:
		return
	_dir_time += delta
	if _dir_time >= PREVIEW_TURN:
		_dir_time = 0.0
		_dir_i = (_dir_i + 1) % PREVIEW_DIRS.size()
	_preview.set_motion(PREVIEW_DIRS[_dir_i] * 60.0)

# ---------------------------------------------------------------------------
# API (também usada pelos testes)
# ---------------------------------------------------------------------------

## Pontos ainda não distribuídos.
func points_left() -> int:
	var used := 0
	for s in _skills:
		used += int(_skills[s])
	return Stats.CREATION_POINTS - used

## +1 / −1 numa skill respeitando as regras. Retorna se mudou.
func change_skill(skill_id: String, delta: int) -> bool:
	if not _skills.has(skill_id):
		return false
	var v := int(_skills[skill_id]) + delta
	if v < 0 or v > Stats.CREATION_MAX_PER_SKILL:
		return false
	if delta > 0 and points_left() < delta:
		return false
	_skills[skill_id] = v
	_refresh_all()
	return true

## Substitui a distribuição inteira (valores inválidos são cortados; o total
## nunca passa de CREATION_POINTS).
func set_distribution(values: Dictionary) -> void:
	for s: String in Stats.SKILL_IDS:
		_skills[s] = 0
	for s: String in Stats.SKILL_IDS:
		var v := clampi(int(values.get(s, 0)), 0, Stats.CREATION_MAX_PER_SKILL)
		_skills[s] = mini(v, points_left())
	_refresh_all()

func get_distribution() -> Dictionary:
	return _skills.duplicate()

## Arquétipo da distribuição atual ("" se nenhum ponto gasto).
func current_archetype() -> String:
	if points_left() == Stats.CREATION_POINTS:
		return ""
	return PlayerClassDB.closest_archetype(_skills)

## Pode começar? (10 pontos gastos, nenhuma skill acima de 5.)
func can_confirm() -> bool:
	return Stats.is_valid_creation(_skills)

## Confirma a criação: grava a aparência, emite os sinais e fecha.
func confirm() -> bool:
	if not can_confirm():
		return false
	GameState.set_appearance(_app)
	var skills := _skills.duplicate()
	character_created.emit(skills)
	class_chosen.emit(PlayerClassDB.closest_archetype(skills))
	queue_free()
	return true

## Compat (testes antigos / atalho): usa o perfil do arquétipo e confirma.
func _on_chosen(class_id: String) -> void:
	if PlayerClassDB.has_archetype(class_id):
		set_distribution(PlayerClassDB.archetype_profile(class_id))
	confirm()

# ---------------------------------------------------------------------------
# Montagem
# ---------------------------------------------------------------------------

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
	vbox.add_theme_constant_override("separation", 12)
	center.add_child(vbox)

	var banner := PanelContainer.new()
	banner.theme_type_variation = &"BannerPanel"
	banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(banner)
	var title := Label.new()
	title.text = "Crie seu personagem"
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override("font_size", 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_child(title)
	var back := Button.new()
	back.text = "Voltar (Esc / B)"
	back.position = Vector2(20, 18)
	back.pressed.connect(_back_to_title)
	add_child(back)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row)
	row.add_child(_build_appearance_panel())
	row.add_child(_build_skills_panel())
	row.add_child(_build_result_panel())
	# Gamepad/teclado: começa no "+" da primeira skill.
	var first: Dictionary = _rows.get(Stats.SKILL_IDS[0], {})
	if first.has("plus"):
		(first["plus"] as Button).grab_focus.call_deferred()

func _panel(w: float) -> Dictionary:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(w, COL_H)
	var margin := MarginContainer.new()
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	margin.add_child(v)
	return {"panel": panel, "box": v}

func _title(text: String) -> Label:
	var t := Label.new()
	t.text = text
	t.theme_type_variation = &"TitleLabel"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return t

# --- Skills ------------------------------------------------------------------

func _build_skills_panel() -> Control:
	var p := _panel(SKILLS_PANEL_W)
	var v: VBoxContainer = p["box"]
	v.add_child(_title("Skills"))
	_points_label = Label.new()
	_points_label.theme_type_variation = &"HeaderLabel"
	_points_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_points_label)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 2)
	v.add_child(grid)
	for s: String in Stats.SKILL_IDS:
		var info: Dictionary = Stats.SKILL_INFO[s]
		var name_l := Label.new()
		name_l.text = String(info["name"])
		name_l.tooltip_text = String(info["desc"])
		name_l.mouse_filter = Control.MOUSE_FILTER_PASS
		name_l.custom_minimum_size = Vector2(150, 0)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name_l)
		var minus := Button.new()
		minus.text = "−"
		minus.custom_minimum_size = Vector2(32, 30)
		minus.tooltip_text = String(info["desc"])
		minus.pressed.connect(change_skill.bind(s, -1))
		UIFocus.set_key(minus, "skill-:" + s)
		grid.add_child(minus)
		var pips := HBoxContainer.new()
		pips.add_theme_constant_override("separation", 3)
		pips.custom_minimum_size = Vector2(110, 0)
		pips.alignment = BoxContainer.ALIGNMENT_CENTER
		pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in Stats.CREATION_MAX_PER_SKILL:
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(16, 16)
			pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pips.add_child(pip)
		grid.add_child(pips)
		var plus := Button.new()
		plus.text = "+"
		plus.custom_minimum_size = Vector2(32, 30)
		plus.tooltip_text = String(info["desc"])
		plus.pressed.connect(change_skill.bind(s, 1))
		UIFocus.set_key(plus, "skill+:" + s)
		grid.add_child(plus)
		_rows[s] = {"name": name_l, "minus": minus, "plus": plus, "pips": pips}

	var hint := Label.new()
	hint.theme_type_variation = &"MutedLabel"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(SKILLS_PANEL_W - 30, 0)
	hint.text = "Cada ponto: +%d%% de dano/efeito no que a skill afeta e mais vida/mana/vigor. A cada nível: +1 ponto de skill e +2 de talento. Passe o mouse no nome para ver o que a skill faz." % int(round(Stats.SKILL_DAMAGE_PER_POINT * 100.0))
	v.add_child(hint)

	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 6)
	v.add_child(preset_row)
	var pl := Label.new()
	pl.text = "Sugestão:"
	preset_row.add_child(pl)
	_preset = OptionButton.new()
	_preset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preset.add_item("— escolher arquétipo —")
	_preset.set_item_metadata(0, "")
	for id in PlayerClassDB.archetype_ids():
		_preset.add_item(PlayerClassDB.archetype_name(id))
		_preset.set_item_metadata(_preset.item_count - 1, id)
	_preset.item_selected.connect(_on_preset)
	preset_row.add_child(_preset)
	var clear := Button.new()
	clear.text = "Limpar"
	clear.pressed.connect(set_distribution.bind({}))
	preset_row.add_child(clear)
	return p["panel"]

func _on_preset(index: int) -> void:
	var id := String(_preset.get_item_metadata(index))
	if not id.is_empty():
		set_distribution(PlayerClassDB.archetype_profile(id))

# --- Resultado ---------------------------------------------------------------

func _build_result_panel() -> Control:
	var p := _panel(RESULT_PANEL_W)
	var v: VBoxContainer = p["box"]
	v.add_child(_title("Seu estilo"))
	_arch_name = Label.new()
	_arch_name.theme_type_variation = &"HeaderLabel"
	_arch_name.add_theme_font_size_override("font_size", 30)
	_arch_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_arch_name.add_theme_color_override("font_color", INK_GOLD)
	v.add_child(_arch_name)
	_arch_desc = Label.new()
	_arch_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_arch_desc.custom_minimum_size = Vector2(RESULT_PANEL_W - 30, 0)
	_arch_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_arch_desc)
	_arch_others = Label.new()
	_arch_others.theme_type_variation = &"MutedLabel"
	_arch_others.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_arch_others.custom_minimum_size = Vector2(RESULT_PANEL_W - 30, 0)
	_arch_others.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_arch_others)
	v.add_child(HSeparator.new())
	_stats_label = Label.new()
	_stats_label.add_theme_color_override("font_color", INK_GREEN)
	v.add_child(_stats_label)
	_kit_label = RichTextLabel.new()
	_kit_label.bbcode_enabled = true
	_kit_label.fit_content = true
	_kit_label.scroll_active = false
	_kit_label.focus_mode = Control.FOCUS_NONE
	_kit_label.custom_minimum_size = Vector2(RESULT_PANEL_W - 30, 0)
	v.add_child(_kit_label)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)
	var note := Label.new()
	note.theme_type_variation = &"MutedLabel"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(RESULT_PANEL_W - 30, 0)
	note.text = "A classe é só um nome: muda conforme você distribui pontos. Qualquer item e qualquer talento servem para qualquer personagem."
	v.add_child(note)
	_start_btn = Button.new()
	_start_btn.text = "Começar aventura"
	_start_btn.custom_minimum_size = Vector2(0, 40)
	_start_btn.pressed.connect(confirm)
	v.add_child(_start_btn)
	return p["panel"]

# --- Aparência (v6) ----------------------------------------------------------

func _build_appearance_panel() -> Control:
	var p := _panel(APPEARANCE_PANEL_W)
	var v: VBoxContainer = p["box"]
	v.add_child(_title("Aparência"))

	var pv := _make_visual_holder(PREVIEW_SIZE, PREVIEW_SCALE)
	v.add_child(pv["holder"])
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
		swatch_row.add_theme_constant_override("separation", 5)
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
	gear.button_pressed = _show_gear
	gear.toggled.connect(_on_gear_toggled)
	v.add_child(gear)

	_refresh_swatches()
	_refresh_preview.call_deferred()  # Visual precisa do _ready antes
	return p["panel"]

## Node2D dentro de um Control (a CanvasLayer desenha os dois), com um
## CharacterVisual parado (auto_motion off). Retorna {holder, anchor, visual}.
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

func _on_gear_toggled(on: bool) -> void:
	_show_gear = on
	_refresh_preview()

func _pick(group: String, id: String) -> void:
	_app[group] = id
	_app = LpcAppearance.normalize_appearance(_app)
	_refresh_swatches()
	if _preview:
		_preview.set_appearance(_app)

# ---------------------------------------------------------------------------
# Atualização
# ---------------------------------------------------------------------------

func _refresh_all() -> void:
	if _points_label == null:
		return
	var left := points_left()
	_points_label.text = "Pontos para distribuir: %d / %d" % [left, Stats.CREATION_POINTS]
	_points_label.add_theme_color_override("font_color", INK_GREEN if left == 0 else INK_GOLD)
	for s: String in _rows:
		var r: Dictionary = _rows[s]
		var val := int(_skills[s])
		(r["minus"] as Button).disabled = val <= 0
		(r["plus"] as Button).disabled = val >= Stats.CREATION_MAX_PER_SKILL or left <= 0
		var pips: HBoxContainer = r["pips"]
		for i in pips.get_child_count():
			(pips.get_child(i) as ColorRect).color = PIP_ON if i < val else PIP_OFF
		(r["name"] as Label).text = "%s  %d" % [String(Stats.SKILL_INFO[s]["name"]), val]
	_refresh_result()
	_refresh_preview()

func _refresh_result() -> void:
	var arch := current_archetype()
	if arch.is_empty():
		_arch_name.text = "?"
		_arch_desc.text = "Distribua os pontos para descobrir a classe que mais combina com você."
		_arch_others.text = ""
	else:
		var rank := PlayerClassDB.archetype_ranking(_skills)
		_arch_name.text = PlayerClassDB.archetype_name(arch)
		_arch_desc.text = PlayerClassDB.archetype_description(arch)
		var parts: Array[String] = []
		for i in range(0, mini(3, rank.size())):
			parts.append("%s %d%%" % [String(rank[i]["name"]), int(round(float(rank[i]["score"]) * 100.0))])
		_arch_others.text = "Parecido com: " + " · ".join(parts)
	# Vida/mana/vigor do nível 1 (mesma conta do jogo: Stats).
	var base := PlayerClassDB.base_def()
	_calc.apply_class_stats(base.get("stats", {}), base.get("stats_per_level", {}))
	_calc.set_skills(_skills, 0)
	_stats_label.text = "Nível 1:  Vida %d · Mana %d · Vigor %d" % [_calc.max_hp, int(_calc.max_mana), int(_calc.max_stamina)]
	# Kit inicial.
	var lines: Array[String] = []
	if points_left() == Stats.CREATION_POINTS:
		lines.append("[color=#%s]Kit inicial: escolhido pelas 2 skills mais altas.[/color]" % INK_GOLD.to_html(false))
	else:
		var kit := PlayerClassDB.starting_kit(_skills)
		var gear_names: Array[String] = []
		for slot in kit["equipment"]:
			var id := String(kit["equipment"][slot])
			gear_names.append(String(ItemDB.get_item(id).get("name", id)))
		if not (kit["equipment"] as Dictionary).has("weapon"):
			gear_names.push_front("punhos")
		lines.append("[color=#%s][b]Equipamento:[/b] %s[/color]" % [INK_GOLD.to_html(false), ", ".join(gear_names)])
		var prim := String(kit["primary"])
		lines.append("[color=#%s][b]Ataque padrão:[/b] %s[/color]" % [INK_BLUE.to_html(false), String(SpellDB.get_spell(prim).get("name", prim))])
		var spell_names: Array[String] = []
		for sid in kit["loadout"]:
			if not String(sid).is_empty():
				spell_names.append(String(SpellDB.get_spell(String(sid)).get("name", sid)))
		lines.append("[color=#%s][b]Magias:[/b] %s[/color]" % [INK_BLUE.to_html(false), ", ".join(spell_names) if not spell_names.is_empty() else "—"])
	_kit_label.text = "\n".join(lines)
	_start_btn.disabled = not can_confirm()
	_start_btn.text = "Começar aventura" if can_confirm() else "Faltam %d pontos" % points_left()

func _refresh_preview() -> void:
	if _preview == null or not is_instance_valid(_preview) or not _preview.is_inside_tree():
		return
	_preview.set_appearance(_app)
	var arch := current_archetype()
	_preview.set_class(arch if not arch.is_empty() else "knight")
	var gear: Dictionary = {}
	for slot in Equipment.SLOTS:
		gear[slot] = ""
	var has_points := points_left() < Stats.CREATION_POINTS
	if _show_gear and has_points:
		var eq: Dictionary = PlayerClassDB.starting_kit(_skills)["equipment"]
		for slot in eq:
			gear[slot] = String(eq[slot])
	_preview.set_equipment(gear)
	_preview_label.text = "Com o equipamento inicial" if (_show_gear and has_points) else "Sem equipamento"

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
