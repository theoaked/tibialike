extends CanvasLayer
## Tela de seleção de classe ao iniciar partida nova. Pausada em runtime
## (process_mode = ALWAYS no CanvasLayer + filhos herdam) e cobre toda a
## tela com um dim ColorRect. Constrói um card por classe lendo do
## PlayerClassDB. Emite `class_chosen(class_id)` e se autodestrói.

signal class_chosen(class_id: String)

const CARD_SIZE := Vector2(260, 400)
## Tintas sobre o pergaminho dos cards (tema medieval global).
const INK_GREEN := Color("2e6b1e")
const INK_GOLD := Color("8a5a00")
const INK_BLUE := Color("1f4f9a")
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
	panel.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	margin.add_child(v)

	var name_l := Label.new()
	name_l.text = String(def.get("name", class_id))
	name_l.theme_type_variation = &"TitleLabel"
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
	v.add_child(btn)

	return panel

func _on_chosen(class_id: String) -> void:
	class_chosen.emit(class_id)
	queue_free()
