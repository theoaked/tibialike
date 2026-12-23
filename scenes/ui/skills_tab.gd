extends VBoxContainer
## Aba "skills" do menu de personagem (v9): DISTRIBUIÇÃO dos pontos de
## skill. Mostra as 10 skills (Lâminas, Armas Pesadas, Arquearia, Punhos,
## Defesa, Furtividade, Magia Elemental/Sombria/Sagrada/Natural) com nível,
## teto, o que afetam, multiplicador atual e um botão "+" que gasta 1
## ponto; os pontos livres ficam no topo. À direita, o ARQUÉTIPO atual
## (classe que mais se parece com a distribuição — só informativo): nome,
## descrição e "por quê" (as skills mais altas) + os parecidos.
##
## Os números vêm do Stats do player (API do Agente S, lida de forma
## defensiva por SkillUI): get_skill, skill_mult, skill_points,
## spend_skill_point, skill_cap/SKILL_CAP, sinal skills_changed e,
## opcional, get_archetype(). Sem a API a aba mostra "—" e avisa.
##
## Teclado/gamepad: ↑/↓ percorre os "+" (o foco mostra os detalhes da
## skill à direita), Enter/A gasta o ponto. Mouse: clique no "+"; passar
## o mouse na linha também mostra os detalhes.
##
## Criada pelo CharacterMenu (não tem .tscn); atualiza ao abrir a aba,
## quando as skills mudam e quando o player sobe de nível.

const TAB_ID := "skills"
const INK_GREEN := "#2e7d1f"
const INK_GOLD := "#8a5a00"
const INK_MUTED := "#6e5638"
const RIGHT_W := 380.0
const ROW_H := 38.0

var _summary: Label
var _points_label: Label
var _api_warning: Label
var _rows: Dictionary = {}   # skill_id -> {row, level, bar, mult, plus, affects}
var _arch_name: Label
var _arch_body: RichTextLabel
var _detail_title: Label
var _detail_body: RichTextLabel
var _footer: RichTextLabel
var _stats: Node = null
var _focused_skill := "blades"
## Perfis de arquétipo usados no cálculo local ({} = data/archetypes.json).
## Testes podem trocar por dados sintéticos.
var archetypes_override: Dictionary = {}

func _init() -> void:
	name = "SkillsTab"
	add_theme_constant_override("separation", 6)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build()

func get_tab_content() -> Control:
	return self

func on_tab_shown() -> void:
	_bind()
	refresh()
	var r: Dictionary = _rows.get(_focused_skill, _rows["blades"])
	UIFocus.grab_deferred(r["plus"] as Button)

func _bind() -> void:
	var st := SkillUI.player_stats(get_tree()) if is_inside_tree() else null
	if st == _stats:
		return
	_stats = st
	if _stats == null:
		return
	for sig in ["skills_changed", "leveled_up", "modifiers_changed"]:
		if _stats.has_signal(sig) and not _stats.is_connected(sig, _on_stats_changed):
			_stats.connect(sig, _on_stats_changed)

func _on_stats_changed(..._args: Array) -> void:
	if is_visible_in_tree():
		refresh.call_deferred()

# --- Ações ---------------------------------------------------------------------

## Gasta 1 ponto na skill. "" = deu certo; senão o motivo (vira toast).
func spend(skill_id: String) -> String:
	_bind()
	var reason := SkillUI.spend(_stats, skill_id)
	if reason.is_empty():
		EventBus.toast_requested.emit("%s: nível %d" % [SkillUI.skill_name(skill_id), SkillUI.level(_stats, skill_id)])
	else:
		EventBus.toast_requested.emit(reason)
	refresh()
	return reason

func _show_detail(skill_id: String) -> void:
	_focused_skill = skill_id
	_refresh_detail()

# --- Montagem ----------------------------------------------------------------

func _build() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	add_child(head)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "Skills"
	head.add_child(title)
	_summary = Label.new()
	_summary.theme_type_variation = &"MutedLabel"
	_summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_summary)
	_points_label = Label.new()
	_points_label.name = "Points"
	_points_label.theme_type_variation = &"HeaderLabel"
	_points_label.add_theme_font_size_override("font_size", 30)
	_points_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_points_label)

	_api_warning = Label.new()
	_api_warning.theme_type_variation = &"MutedLabel"
	_api_warning.text = "Sistema de skills ainda não disponível neste save."
	_api_warning.visible = false
	add_child(_api_warning)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(body)

	var left := PanelContainer.new()
	left.theme_type_variation = &"InsetPanel"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var list := VBoxContainer.new()
	list.name = "List"
	list.add_theme_constant_override("separation", 2)
	left.add_child(list)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 8)
	list.add_child(cols)
	for spec in [["Skill", 214.0, false], ["O que afeta", 0.0, true], ["Nível", 92.0, false], ["", 110.0, false], ["Bônus", 70.0, false], ["", 44.0, false]]:
		var l := Label.new()
		l.text = spec[0]
		l.theme_type_variation = &"MutedLabel"
		l.custom_minimum_size = Vector2(spec[1], 0)
		if spec[2]:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(l)
	var prev_plus: Button = null
	for id in SkillUI.SKILL_IDS:
		list.add_child(_build_row(id))
		var plus: Button = _rows[id]["plus"]
		if prev_plus:
			prev_plus.focus_neighbor_bottom = prev_plus.get_path_to(plus)
			plus.focus_neighbor_top = plus.get_path_to(prev_plus)
		prev_plus = plus

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(RIGHT_W, 0)
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)
	var arch := PanelContainer.new()
	arch.name = "Archetype"
	arch.theme_type_variation = &"InsetPanel"
	arch.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(arch)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 2)
	arch.add_child(av)
	var at := Label.new()
	at.theme_type_variation = &"MutedLabel"
	at.text = "Seu arquétipo (só informativo)"
	av.add_child(at)
	_arch_name = Label.new()
	_arch_name.name = "ArchetypeName"
	_arch_name.theme_type_variation = &"TitleLabel"
	_arch_name.clip_text = true
	_arch_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	av.add_child(_arch_name)
	_arch_body = RichTextLabel.new()
	_arch_body.bbcode_enabled = true
	_arch_body.scroll_active = true
	_arch_body.focus_mode = Control.FOCUS_NONE
	_arch_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_arch_body.custom_minimum_size = Vector2(RIGHT_W - 30, 120)
	av.add_child(_arch_body)

	var det := PanelContainer.new()
	det.theme_type_variation = &"InsetPanel"
	right.add_child(det)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 2)
	det.add_child(dv)
	_detail_title = Label.new()
	_detail_title.theme_type_variation = &"HeaderLabel"
	dv.add_child(_detail_title)
	_detail_body = RichTextLabel.new()
	_detail_body.bbcode_enabled = true
	_detail_body.fit_content = true
	_detail_body.scroll_active = false
	_detail_body.focus_mode = Control.FOCUS_NONE
	_detail_body.custom_minimum_size = Vector2(RIGHT_W - 30, 0)
	dv.add_child(_detail_body)

	var foot := PanelContainer.new()
	foot.theme_type_variation = &"InsetPanel"
	add_child(foot)
	_footer = RichTextLabel.new()
	_footer.bbcode_enabled = true
	_footer.fit_content = true
	_footer.scroll_active = false
	_footer.focus_mode = Control.FOCUS_NONE
	foot.add_child(_footer)

func _build_row(id: String) -> Control:
	var row := HBoxContainer.new()
	row.name = "Row_" + id
	row.custom_minimum_size = Vector2(0, ROW_H)
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.mouse_entered.connect(_show_detail.bind(id))
	row.tooltip_text = "%s\n%s" % [SkillUI.skill_name(id), SkillUI.affects(id)]
	var strip := ColorRect.new()
	strip.color = SkillUI.color(id)
	strip.custom_minimum_size = Vector2(6, 0)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(strip)
	var icon := TextureRect.new()
	icon.texture = SkillUI.icon(id)
	icon.custom_minimum_size = Vector2(32, 32)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var name_l := Label.new()
	name_l.theme_type_variation = &"HeaderLabel"
	name_l.text = SkillUI.skill_name(id)
	name_l.custom_minimum_size = Vector2(160, 0)
	name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_l)
	var aff := Label.new()
	aff.text = SkillUI.affects(id)
	aff.theme_type_variation = &"MutedLabel"
	aff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aff.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	aff.clip_text = true
	aff.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	aff.custom_minimum_size = Vector2(60, 0)
	aff.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(aff)
	var lv := Label.new()
	lv.custom_minimum_size = Vector2(92, 0)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lv)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(110, 14)
	bar.show_percentage = false
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = SkillUI.color(id)
	fill.set_corner_radius_all(2)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.16, 0.11, 0.07, 0.85)
	bg.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", bg)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)
	var mult := Label.new()
	mult.custom_minimum_size = Vector2(70, 0)
	mult.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mult.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mult.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mult)
	var plus := Button.new()
	plus.name = "Plus"
	plus.text = "+"
	plus.custom_minimum_size = Vector2(44, 34)
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plus.tooltip_text = "Gastar 1 ponto em %s" % SkillUI.skill_name(id)
	plus.pressed.connect(func(): spend(id))
	plus.focus_entered.connect(_show_detail.bind(id))
	plus.mouse_entered.connect(_show_detail.bind(id))
	row.add_child(plus)
	_rows[id] = {"row": row, "level": lv, "bar": bar, "mult": mult, "plus": plus, "affects": aff}
	return row

# --- Redesenho ---------------------------------------------------------------

func refresh() -> void:
	_bind()
	var st := _stats
	var api := SkillUI.has_api(st)
	_api_warning.visible = not api
	var pts := SkillUI.points(st)
	_points_label.text = "Pontos de skill: %d" % pts
	_points_label.add_theme_color_override("font_color", Color(INK_GREEN) if pts > 0 else Color(INK_MUTED))
	if st:
		var lvl = st.get("level")
		_summary.text = "Nível %d · +1 ponto de skill e +1 de talento por nível" % int(lvl if lvl != null else 1)
	else:
		_summary.text = ""
	for id in SkillUI.SKILL_IDS:
		var r: Dictionary = _rows[id]
		var cap := SkillUI.cap(st, id)
		var lv := SkillUI.level(st, id)
		(r["level"] as Label).text = ("%d / %d" % [lv, cap]) if api else "—"
		var bar: ProgressBar = r["bar"]
		bar.max_value = maxi(1, cap)
		bar.value = lv
		(r["mult"] as Label).text = SkillUI.fmt_mult(SkillUI.mult(st, id)) if api else "—"
		var plus: Button = r["plus"]
		var can := api and pts > 0 and lv < cap
		plus.modulate = Color(0.55, 1.0, 0.55) if can else Color(0.6, 0.6, 0.62)
		plus.tooltip_text = ("Gastar 1 ponto em %s" % SkillUI.skill_name(id)) if can else ("Sem pontos de skill." if pts <= 0 else ("No teto." if lv >= cap else "Indisponível."))
	_refresh_archetype()
	_refresh_detail()
	_footer.text = "[center]A cada nível você ganha [b]1 ponto de skill[/b] e [b]2 pontos de talento[/b]. As skills [b]não sobem com o uso[/b] — só com pontos. Cada ponto aumenta o dano/efeito do que a skill afeta (o [b]bônus[/b] é o multiplicador atual) e o crescimento de vida/mana/vigor segue as skills mais altas.[/center]"

## Dados do arquétipo atual (o mesmo que a aba mostra).
func archetype_info() -> Dictionary:
	return SkillUI.archetype(_stats, archetypes_override)

func _refresh_archetype() -> void:
	var a := archetype_info()
	if a.is_empty():
		_arch_name.text = "Aventureiro"
		_arch_body.text = "[color=%s]Distribua pontos de skill para descobrir com que classe seu estilo se parece.[/color]" % INK_MUTED
		return
	_arch_name.text = String(a.get("name", a.get("id", "?")))
	var lines: Array[String] = []
	var desc := String(a.get("description", ""))
	if not desc.is_empty():
		lines.append(desc)
	var top := SkillUI.top_skills(_stats, 3)
	if not top.is_empty():
		var parts: Array[String] = []
		for t in top:
			parts.append("[color=%s][b]%s %d[/b][/color]" % [SkillUI.color(t[0]).darkened(0.45).to_html(false), SkillUI.skill_name(t[0]), int(t[1])])
		lines.append("")
		lines.append("[b]Por quê:[/b] suas skills mais altas são " + ", ".join(parts) + ".")
	var score := float(a.get("score", -1.0))
	if score >= 0.0:
		lines.append("[color=%s]Semelhança: %d%%[/color]" % [INK_MUTED, int(round(score * 100.0))])
	var ranking: Array = a.get("ranking", [])
	var others: Array[String] = []
	for e in ranking:
		if String(e.get("id", "")) == String(a.get("id", "")):
			continue
		others.append("%s (%d%%)" % [e.get("name", e.get("id")), int(round(float(e.get("score", 0)) * 100.0))])
		if others.size() >= 3:
			break
	if not others.is_empty():
		lines.append("[b]Também lembra:[/b] " + ", ".join(others))
	lines.append("")
	lines.append("[color=%s]O arquétipo não muda nada no jogo: qualquer equipamento e qualquer talento continuam liberados.[/color]" % INK_MUTED)
	_arch_body.text = "\n".join(lines)

func _refresh_detail() -> void:
	var id := _focused_skill
	var st := _stats
	_detail_title.text = SkillUI.skill_name(id)
	_detail_title.add_theme_color_override("font_color", SkillUI.color(id).darkened(0.45))
	if not SkillUI.has_api(st):
		_detail_body.text = SkillUI.affects(id)
		return
	_detail_body.text = "[b]Afeta:[/b] %s\n[b]Nível:[/b] %d de %d   [b]Bônus atual:[/b] [color=%s]%s[/color]" % [
		SkillUI.affects(id), SkillUI.level(st, id), SkillUI.cap(st, id), INK_GREEN, SkillUI.fmt_mult(SkillUI.mult(st, id))]
	# QA v9: Defesa e curas escalam diferente do dano (Stats.defense_mult /
	# heal_mult) — mostra o número certo.
	if id == "defense" and st.has_method("defense_mult"):
		_detail_body.text += "\n[b]Armadura do equipamento:[/b] [color=%s]%s[/color]" % [INK_GREEN, SkillUI.fmt_mult(float(st.call("defense_mult")))]
	if id == "holy" and st.has_method("heal_mult"):
		_detail_body.text += "\n[b]Curas:[/b] [color=%s]%s[/color]" % [INK_GREEN, SkillUI.fmt_mult(float(st.call("heal_mult", id)))]
