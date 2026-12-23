extends HBoxContainer
## Barra de magias na parte inferior do HUD. Lê o loadout do `SpellCaster`
## do player e renderiza 1 slot por entrada (tecla, nome, overlay de
## cooldown). Refresha a cada frame só pra pintar o overlay.
##
## v8: o PRIMEIRO slot é o ATAQUE PADRÃO (clique esquerdo / RT —
## `SpellCaster.get_primary()`), com moldura dourada. Clicar nele abre o
## AttackPicker (escolher outro ataque). No gamepad o seletor abre pelo
## botão "Ataque padrão" da árvore de talentos.

## v12: magia com `requires_weapon` sem a arma (arco) aparece como slot
## vazio — o id continua no loadout e ela volta ao reequipar o arco.

## v10: slots compactos (só ícone + tecla; nome/custo no tooltip).
const SLOT_SIZE := Vector2(40, 40)
const ICON_SIZE := Vector2(32, 32)
const PRIMARY_BORDER := Color(0.95, 0.78, 0.35)
const SLOT_BORDER := Color(0.55, 0.45, 0.3)

var _caster: SpellCaster
var _slot_panels: Array = []
var _cd_bars: Array = []
var _primary_panel: PanelContainer
var _primary_bar: ProgressBar

func _ready() -> void:
	add_theme_constant_override("separation", 4)
	# Com 6 slots a barra fica mais larga que o rect do .tscn — crescer pros
	# dois lados mantém ela centralizada.
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	# Com a fonte do tema os slots ficam mais altos que o rect: cresce pra
	# cima (a barra fica colada no rodapé, sem sair da tela).
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	EventBus.class_applied.connect(_on_class_applied)
	# Magia ganha por perk, barra reorganizada (PerkTree), ataque padrão
	# trocado ou save carregado.
	EventBus.loadout_changed.connect(_rebuild_slots)
	_try_bind_caster()
	if _caster != null:
		_build_slots()

func _try_bind_caster() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	_caster = player.get_node_or_null("SpellCaster") as SpellCaster

func _on_class_applied(_class_id: String) -> void:
	_rebuild_slots()

func _rebuild_slots() -> void:
	# remove_child antes do queue_free: os slots novos entram já na ordem
	# certa (o do ataque padrão é sempre o 1º filho, com o nome PrimarySlot).
	for panel in _slot_panels:
		if is_instance_valid(panel):
			remove_child(panel)
			panel.queue_free()
	if _primary_panel != null and is_instance_valid(_primary_panel):
		remove_child(_primary_panel)
		_primary_panel.queue_free()
	_primary_panel = null
	_primary_bar = null
	_slot_panels.clear()
	_cd_bars.clear()
	if _caster == null:
		_try_bind_caster()
	if _caster != null:
		_build_slots()

func _build_slots() -> void:
	_build_primary_slot()
	for i in _caster.loadout.size():
		var spell_id: String = _caster.loadout[i]
		var hidden_id := ""
		if not spell_id.is_empty() and not _caster.is_spell_available(spell_id):
			hidden_id = spell_id
			spell_id = ""
		var action := "cast_%d" % (i + 1)
		var pad := InputHints.pad(action)
		var built := _make_slot(spell_id, InputHints.key(action), (" · " + pad) if not pad.is_empty() else "")
		var panel: PanelContainer = built[0]
		if spell_id.is_empty():
			panel.modulate = Color(0.4, 0.4, 0.4)
		if not hidden_id.is_empty():
			panel.set_meta("hidden_spell", hidden_id)
			panel.tooltip_text += "\n(magia guardada: %s; %s)" % [String(SpellDB.get_spell(hidden_id).get("name", hidden_id)),
				_caster.weapon_block_reason(hidden_id).to_lower()]
		add_child(panel)
		_slot_panels.append(panel)
		_cd_bars.append(built[1])

## Slot do ataque padrão (v8): primeiro da barra, moldura dourada, clicável.
func _build_primary_slot() -> void:
	if GameState.player_class.is_empty():
		return
	var spell_id := _caster.get_primary()
	var built := _make_slot(spell_id, "", InputHints.hint("attack"))
	_primary_panel = built[0]
	_primary_bar = built[1]
	_primary_panel.name = "PrimarySlot"
	_primary_panel.tooltip_text = "Ataque padrão: " + _primary_panel.tooltip_text + "\n(clique para trocar)"
	_primary_panel.add_theme_stylebox_override("panel", _slot_style(PRIMARY_BORDER))
	_primary_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_primary_panel.gui_input.connect(_on_primary_gui_input)
	add_child(_primary_panel)

func _on_primary_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			open_attack_picker()
			accept_event()

## Abre o seletor do ataque padrão (AttackPicker, criado pelo player).
func open_attack_picker() -> void:
	var picker := get_tree().get_first_node_in_group("attack_picker")
	if picker and picker.has_method("open_picker"):
		picker.open_picker()

## Monta um slot compacto: ícone 32×32, tecla pequena no canto e linha de
## recarga embaixo; nome e custo vão no tooltip. Devolve [panel, cd_bar].
func _make_slot(spell_id: String, key_text: String, pad_text: String = "") -> Array:
	var is_empty := spell_id.is_empty()
	var spell: Dictionary = SpellDB.get_spell(spell_id) if not is_empty else {}
	var spell_name := "—" if is_empty else String(spell.get("name", spell_id))
	var panel := PanelContainer.new()
	panel.custom_minimum_size = SLOT_SIZE
	panel.add_theme_stylebox_override("panel", _slot_style(SLOT_BORDER))
	panel.tooltip_text = spell_name if is_empty else "%s\n%s" % [spell_name, _cost_text(spell)]
	if not key_text.is_empty() or not pad_text.is_empty():
		panel.tooltip_text += "\nTecla: %s%s" % [key_text, pad_text]
	var face := Control.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.custom_minimum_size = ICON_SIZE
	var tex := SpriteLookup.for_spell(spell_id) if not is_empty else null
	if tex != null:
		var icon := TextureRect.new()
		icon.texture = tex
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.add_child(icon)
	else:
		# Sem arte (ou slot vazio): o nome ocupa o lugar do ícone.
		var name_label := Label.new()
		name_label.text = spell_name
		name_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.add_theme_font_size_override("font_size", 9)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.add_child(name_label)
	if not key_text.is_empty():
		var key_label := Label.new()
		key_label.text = key_text
		key_label.position = Vector2(-2, -5)
		key_label.add_theme_font_size_override("font_size", 10)
		key_label.add_theme_constant_override("outline_size", 3)
		key_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.add_child(key_label)
	var cd_bar := ProgressBar.new()
	cd_bar.show_percentage = false
	cd_bar.max_value = float(spell.get("cooldown", 1.0)) if not is_empty else 1.0
	cd_bar.value = 0.0
	cd_bar.custom_minimum_size = Vector2(0, 3)
	cd_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 1)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(face)
	vbox.add_child(cd_bar)
	panel.add_child(vbox)
	return [panel, cd_bar]

## Moldura fina (o painel do tema tem margem grande demais pro slot compacto).
static func _slot_style(border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.1, 0.08, 0.85)
	sb.border_color = border
	sb.set_border_width_all(2 if border == PRIMARY_BORDER else 1)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(3)
	return sb

func _cost_text(spell: Dictionary) -> String:
	if String(spell.get("type", "")) == "melee":
		return "vigor"
	var cost := int(spell.get("cost", 0))
	if cost <= 0:
		return "grátis"
	return "%s %d" % [spell.get("resource", "?"), cost]

func _process(_delta: float) -> void:
	if _caster == null:
		return
	for i in _cd_bars.size():
		var cd := _caster.get_cooldown(i)
		var bar: ProgressBar = _cd_bars[i]
		bar.value = cd
		var panel: PanelContainer = _slot_panels[i]
		panel.modulate = Color(0.6, 0.6, 0.6) if cd > 0.0 else Color(1, 1, 1)
	if _primary_bar != null and is_instance_valid(_primary_bar):
		var pcd := _caster.get_primary_cooldown()
		_primary_bar.value = pcd
		_primary_panel.modulate = Color(0.75, 0.75, 0.75) if pcd > 0.0 else Color(1, 1, 1)
