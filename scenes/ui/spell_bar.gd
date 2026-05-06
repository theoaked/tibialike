extends HBoxContainer
## Barra de magias na parte inferior do HUD. Lê o loadout do `SpellCaster`
## do player e renderiza 1 slot por entrada (tecla, nome, overlay de
## cooldown). Refresha a cada frame só pra pintar o overlay.

const SLOT_SIZE := Vector2(96, 56)

var _caster: SpellCaster
var _slot_panels: Array = []
var _cd_bars: Array = []
var _cost_labels: Array = []

func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	_caster = player.get_node_or_null("SpellCaster") as SpellCaster
	if _caster == null:
		return
	_build_slots()

func _build_slots() -> void:
	for i in _caster.loadout.size():
		var spell_id := _caster.loadout[i]
		var spell := SpellDB.get_spell(spell_id)
		var panel := PanelContainer.new()
		panel.custom_minimum_size = SLOT_SIZE
		var vbox := VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		var key_label := Label.new()
		key_label.text = "[%d]" % (i + 1)
		key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var name_label := Label.new()
		name_label.text = spell.get("name", spell_id)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var cost_label := Label.new()
		cost_label.text = "%s %d" % [spell.get("resource", "?"), int(spell.get("cost", 0))]
		cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cost_label.modulate = Color(0.7, 0.85, 1.0)
		var cd_bar := ProgressBar.new()
		cd_bar.show_percentage = false
		cd_bar.max_value = float(spell.get("cooldown", 1.0))
		cd_bar.value = 0.0
		cd_bar.custom_minimum_size = Vector2(0, 4)
		vbox.add_child(key_label)
		vbox.add_child(name_label)
		vbox.add_child(cost_label)
		vbox.add_child(cd_bar)
		panel.add_child(vbox)
		add_child(panel)
		_slot_panels.append(panel)
		_cd_bars.append(cd_bar)
		_cost_labels.append(cost_label)

func _process(_delta: float) -> void:
	if _caster == null:
		return
	for i in _cd_bars.size():
		var cd := _caster.get_cooldown(i)
		var bar: ProgressBar = _cd_bars[i]
		bar.value = cd
		var panel: PanelContainer = _slot_panels[i]
		panel.modulate = Color(0.6, 0.6, 0.6) if cd > 0.0 else Color(1, 1, 1)
