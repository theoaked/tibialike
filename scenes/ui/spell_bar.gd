extends HBoxContainer
## Barra de magias na parte inferior do HUD. Lê o loadout do `SpellCaster`
## do player e renderiza 1 slot por entrada (tecla, nome, overlay de
## cooldown). Refresha a cada frame só pra pintar o overlay.

const SLOT_SIZE := Vector2(96, 56)
## Botão do gamepad de cada slot (ver ações cast_N no project.godot).
const PAD_BUTTONS := ["X", "Y", "LT", "LB", "RB"]

var _caster: SpellCaster
var _slot_panels: Array = []
var _cd_bars: Array = []
var _cost_labels: Array = []

func _ready() -> void:
	add_theme_constant_override("separation", 6)
	# Com 5 slots a barra fica mais larga que o rect do .tscn — crescer pros
	# dois lados mantém ela centralizada.
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	# Com a fonte do tema os slots ficam mais altos que o rect: cresce pra
	# cima (a barra fica colada no rodapé, sem sair da tela).
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	EventBus.class_applied.connect(_on_class_applied)
	# Magia ganha por perk, barra reorganizada (PerkTree) ou save carregado.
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
	for panel in _slot_panels:
		if is_instance_valid(panel):
			panel.queue_free()
	_slot_panels.clear()
	_cd_bars.clear()
	_cost_labels.clear()
	if _caster == null:
		_try_bind_caster()
	if _caster != null:
		_build_slots()

func _build_slots() -> void:
	for i in _caster.loadout.size():
		var spell_id: String = _caster.loadout[i]
		var is_empty := spell_id.is_empty()
		var spell: Dictionary = SpellDB.get_spell(spell_id) if not is_empty else {}
		var panel := PanelContainer.new()
		panel.custom_minimum_size = SLOT_SIZE
		var vbox := VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		var key_label := Label.new()
		key_label.text = "[%d · %s]" % [i + 1, PAD_BUTTONS[i]] if i < PAD_BUTTONS.size() else "[%d]" % (i + 1)
		key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var name_label := Label.new()
		name_label.text = "—" if is_empty else String(spell.get("name", spell_id))
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var cost_label := Label.new()
		cost_label.text = "" if is_empty else "%s %d" % [spell.get("resource", "?"), int(spell.get("cost", 0))]
		cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cost_label.modulate = Color(0.7, 0.85, 1.0)
		var cd_bar := ProgressBar.new()
		cd_bar.show_percentage = false
		cd_bar.max_value = float(spell.get("cooldown", 1.0)) if not is_empty else 1.0
		cd_bar.value = 0.0
		cd_bar.custom_minimum_size = Vector2(0, 4)
		vbox.add_child(_with_spell_icon(key_label, spell_id))
		vbox.add_child(name_label)
		vbox.add_child(cost_label)
		vbox.add_child(cd_bar)
		panel.add_child(vbox)
		if is_empty:
			panel.modulate = Color(0.4, 0.4, 0.4)
		add_child(panel)
		_slot_panels.append(panel)
		_cd_bars.append(cd_bar)
		_cost_labels.append(cost_label)

## Põe o ícone da magia (assets/sprites/spells/<id>.png, fallback no sprite
## de FX) ao lado do label da tecla, na mesma linha — não aumenta a altura
## do slot. Sem arte, devolve o próprio label.
func _with_spell_icon(key_label: Label, spell_id: String) -> Control:
	var tex := SpriteLookup.for_spell(spell_id)
	if tex == null:
		return key_label
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var icon := TextureRect.new()
	icon.texture = tex
	icon.custom_minimum_size = Vector2(20, 20)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	row.add_child(key_label)
	return row

func _process(_delta: float) -> void:
	if _caster == null:
		return
	for i in _cd_bars.size():
		var cd := _caster.get_cooldown(i)
		var bar: ProgressBar = _cd_bars[i]
		bar.value = cd
		var panel: PanelContainer = _slot_panels[i]
		panel.modulate = Color(0.6, 0.6, 0.6) if cd > 0.0 else Color(1, 1, 1)
