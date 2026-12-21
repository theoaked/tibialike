extends CanvasLayer
## Tela de seleção de classe ao iniciar partida nova. Pausada em runtime
## (process_mode = ALWAYS no CanvasLayer + filhos herdam) e cobre toda a
## tela com um dim ColorRect. Constrói um card por classe lendo do
## PlayerClassDB. Emite `class_chosen(class_id)` e se autodestrói.

signal class_chosen(class_id: String)

const CARD_SIZE := Vector2(240, 360)
const CLASS_ORDER := ["knight", "mage", "paladin"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()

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

	var title := Label.new()
	title.text = "Escolha sua classe"
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 18)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(cards)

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
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	margin.add_child(v)

	var name_l := Label.new()
	name_l.text = String(def.get("name", class_id))
	name_l.add_theme_font_size_override("font_size", 22)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_l)

	var portrait_tex := SpriteLookup.for_class(class_id)
	if portrait_tex != null:
		var portrait := TextureRect.new()
		portrait.texture = portrait_tex
		portrait.custom_minimum_size = Vector2(64, 64)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		v.add_child(portrait)

	var desc := Label.new()
	desc.text = String(def.get("description", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.modulate = Color(0.85, 0.85, 0.85)
	desc.custom_minimum_size = Vector2(CARD_SIZE.x - 28, 0)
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
		growth_l.modulate = Color(0.75, 1.0, 0.75)
		growth_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		growth_l.custom_minimum_size = Vector2(CARD_SIZE.x - 28, 0)
		v.add_child(growth_l)

	var gear: Dictionary = def.get("starting_equipment", {})
	if not gear.is_empty():
		var gear_names: Array[String] = []
		for slot in gear.keys():
			var item_id := String(gear[slot])
			gear_names.append(String(ItemDB.get_item(item_id).get("name", item_id)))
		var gear_l := Label.new()
		gear_l.text = "Equipamento: " + ", ".join(gear_names)
		gear_l.modulate = Color(1.0, 0.9, 0.7)
		gear_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gear_l.custom_minimum_size = Vector2(CARD_SIZE.x - 28, 0)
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
	loadout_l.modulate = Color(0.7, 0.85, 1.0)
	loadout_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	loadout_l.custom_minimum_size = Vector2(CARD_SIZE.x - 28, 0)
	v.add_child(loadout_l)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)

	var btn := Button.new()
	btn.text = "Escolher"
	btn.pressed.connect(_on_chosen.bind(class_id))
	v.add_child(btn)

	return panel

func _on_chosen(class_id: String) -> void:
	class_chosen.emit(class_id)
	queue_free()
