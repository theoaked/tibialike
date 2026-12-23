extends VBoxContainer
## Aba "skills" do menu de personagem. v9 (versão MÍNIMA do Agente S — o
## Agente U refaz a interface completa): lista as 10 skills
## (Stats.SKILL_IDS) com os pontos, o multiplicador de dano/efeito
## (Stats.skill_mult) e um botão "+" para gastar os pontos de skill livres
## (Stats.spend_skill_point). Mostra o arquétipo atual (GameState.player_class
## → PlayerClassDB.archetype_name) e os pontos livres.
##
## Skills NÃO sobem mais pelo uso: só pelos pontos (+1 por nível).
## Atualiza ao abrir a aba e com `Stats.skills_changed`.

const TAB_ID := "skills"
const INK_GREEN := "#2e7d1f"
const INK_GOLD := "#8a5a00"
const INK_MUTED := "#6e5638"

var _summary: Label
var _points: Label
var _rows: Dictionary = {}  # skill -> {value: Label, mult: Label, plus: Button}
var _footer: RichTextLabel
var _stats: Stats = null

func _init() -> void:
	name = "SkillsTab"
	add_theme_constant_override("separation", 8)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build()

func get_tab_content() -> Control:
	return self

func on_tab_shown() -> void:
	_bind()
	refresh()

func _bind() -> void:
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var st := player.get_node_or_null("Stats") as Stats if player else null
	if st == _stats:
		return
	_stats = st
	if _stats and not _stats.skills_changed.is_connected(_on_skills_changed):
		_stats.skills_changed.connect(_on_skills_changed)

func _on_skills_changed() -> void:
	if is_visible_in_tree():
		refresh()

## Dados de uma skill: {points, mult, pct, example}.
func skill_info(skill_id: String) -> Dictionary:
	var info := {"points": 0, "mult": 1.0, "pct": 0.0, "example": 100}
	if _stats == null:
		return info
	info["points"] = _stats.get_skill(skill_id)
	info["mult"] = _stats.skill_mult(skill_id)
	info["pct"] = (float(info["mult"]) - 1.0) * 100.0
	info["example"] = _stats.compute_damage(100, skill_id, false, skill_id)
	return info

func _build() -> void:
	var head := HBoxContainer.new()
	add_child(head)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "Skills"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_summary = Label.new()
	_summary.theme_type_variation = &"HeaderLabel"
	_summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_summary)
	_points = Label.new()
	_points.theme_type_variation = &"HeaderLabel"
	add_child(_points)

	var grid := GridContainer.new()
	grid.name = "SkillGrid"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(grid)
	for s: String in Stats.SKILL_IDS:
		var info: Dictionary = Stats.SKILL_INFO[s]
		var n := Label.new()
		n.text = String(info["name"])
		n.custom_minimum_size = Vector2(170, 0)
		grid.add_child(n)
		var v := Label.new()
		v.custom_minimum_size = Vector2(70, 0)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(v)
		var m := Label.new()
		m.custom_minimum_size = Vector2(90, 0)
		m.add_theme_color_override("font_color", Color(INK_GREEN))
		grid.add_child(m)
		var plus := Button.new()
		plus.name = "Plus_" + s
		plus.text = "+"
		plus.custom_minimum_size = Vector2(32, 28)
		plus.tooltip_text = String(info["desc"])
		plus.pressed.connect(_on_plus.bind(s))
		grid.add_child(plus)
		var d := Label.new()
		d.theme_type_variation = &"MutedLabel"
		d.text = String(info["desc"])
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(d)
		_rows[s] = {"value": v, "mult": m, "plus": plus}

	var foot := PanelContainer.new()
	foot.theme_type_variation = &"InsetPanel"
	add_child(foot)
	_footer = RichTextLabel.new()
	_footer.bbcode_enabled = true
	_footer.fit_content = true
	_footer.scroll_active = false
	_footer.focus_mode = Control.FOCUS_NONE
	foot.add_child(_footer)

func _on_plus(skill_id: String) -> void:
	_bind()
	if _stats and not _stats.spend_skill_point(skill_id):
		EventBus.toast_requested.emit(_stats.skill_block_reason(skill_id))
	refresh()

func refresh() -> void:
	_bind()
	if _stats:
		var arch := PlayerClassDB.archetype_name(GameState.player_class) if not GameState.player_class.is_empty() else "—"
		_summary.text = "%s · Nível %d · XP %d / %d" % [arch, _stats.level, _stats.xp, _stats.xp_to_next_level()]
		_points.text = "Pontos de skill livres: %d" % _stats.skill_points
	else:
		_summary.text = ""
		_points.text = ""
	for s: String in Stats.SKILL_IDS:
		var info := skill_info(s)
		var r: Dictionary = _rows[s]
		(r["value"] as Label).text = "%d / %d" % [int(info["points"]), Stats.SKILL_CAP]
		(r["mult"] as Label).text = "+%d%%" % int(round(float(info["pct"])))
		(r["plus"] as Button).disabled = _stats == null or not _stats.can_spend_skill_point(s)
	_footer.text = "[center]Skills sobem [b]só com pontos[/b]: cada nível dá [b]+1 ponto de skill[/b] (e +1 de talento). Cada ponto dá [color=%s][b]+%d%%[/b][/color] de dano/efeito no que a skill afeta e mais vida/mana/vigor. Máximo %d por skill. A classe mostrada é só o estilo mais parecido.[/center]" % [INK_GREEN, int(round(Stats.SKILL_DAMAGE_PER_POINT * 100.0)), Stats.SKILL_CAP]
