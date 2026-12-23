extends HBoxContainer
## Barra de ação na parte inferior do HUD (v13: estilo barra de MMO). Lê o
## loadout do `SpellCaster` do player e desenha uma moldura contínua com os
## slots quadrados encostados. Cada slot mostra:
##   - o ícone da magia (TextureRect "Icon");
##   - a TECLA no canto de cima à direita e o BOTÃO DO CONTROLE num selo
##     colorido no canto de baixo à esquerda (lidos do Input Map por
##     `InputHints`, então acompanham um remapeamento);
##   - a recarga como varredura escura no sentido horário + segundos no meio;
##   - ícone azulado quando falta mana/vigor para lançar;
##   - um brilho rápido quando a magia é lançada (EventBus.spell_cast).
## Nome, custo e teclas também vão no tooltip.
##
## v8: o PRIMEIRO slot é o ATAQUE PADRÃO (clique esquerdo / RT —
## `SpellCaster.get_primary()`), com moldura dourada e separado dos outros.
## Clicar nele abre o AttackPicker. No gamepad o seletor abre pelo botão
## "Ataque padrão" da árvore de talentos.
##
## v12: magia com `requires_weapon` sem a arma (arco) aparece como slot
## vazio — o id continua no loadout (meta `hidden_spell`) e ela volta ao
## reequipar o arco.

const SLOT_SIZE := Vector2(46, 46)
const ICON_SIZE := Vector2(38, 38)
const PRIMARY_BORDER := Color(0.95, 0.78, 0.35)
const SLOT_BORDER := Color(0.42, 0.36, 0.27)
const FRAME_BG := Color(0.07, 0.06, 0.05, 0.88)
const FRAME_BORDER := Color(0.36, 0.29, 0.18)
const FRAME_PAD := 5.0
## Espaço entre o ataque padrão e os slots numerados.
const PRIMARY_GAP := 10.0
const NO_RESOURCE_TINT := Color(0.45, 0.55, 1.0)
const FLASH_TIME := 0.25
## Cor do selo de cada botão do controle (o resto usa PAD_DEFAULT).
const PAD_COLORS := {
	"A": Color(0.25, 0.62, 0.3), "B": Color(0.78, 0.24, 0.2),
	"X": Color(0.2, 0.44, 0.78), "Y": Color(0.83, 0.65, 0.12),
}
const PAD_DEFAULT := Color(0.3, 0.3, 0.32)

var _caster: SpellCaster
var _inventory: Inventory
var _slot_panels: Array = []
## v13: slots das poções rápidas (depois dos de magia).
var _potion_panels: Array = []
var _primary_panel: PanelContainer
## slot (PanelContainer) -> {"sweep", "cd_label", "icon", "spell", "max", "flash"}
var _parts: Dictionary = {}

func _ready() -> void:
	add_theme_constant_override("separation", 2)
	# A barra cresce pros dois lados (fica centralizada) e pra cima (colada
	# no rodapé, sem sair da tela).
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	alignment = BoxContainer.ALIGNMENT_CENTER
	EventBus.class_applied.connect(_on_class_applied)
	# Magia ganha por perk, barra reorganizada (PerkTree), ataque padrão
	# trocado ou save carregado.
	EventBus.loadout_changed.connect(_rebuild_slots)
	# v14 U: rank novo de uma ativa muda o tooltip (poder/recarga).
	EventBus.perk_purchased.connect(func(_id, _r): _rebuild_slots())
	EventBus.spell_cast.connect(_on_spell_cast)
	resized.connect(queue_redraw)
	sort_children.connect(queue_redraw)
	_try_bind_caster()
	if _caster != null:
		_build_slots()

func _try_bind_caster() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	_caster = player.get_node_or_null("SpellCaster") as SpellCaster
	_inventory = player.get_node_or_null("Inventory") as Inventory

func _on_class_applied(_class_id: String) -> void:
	_rebuild_slots()

func _rebuild_slots() -> void:
	# remove_child antes do queue_free: os slots novos entram já na ordem
	# certa (o do ataque padrão é sempre o 1º filho, com o nome PrimarySlot).
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_primary_panel = null
	_slot_panels.clear()
	_potion_panels.clear()
	_parts.clear()
	if _caster == null:
		_try_bind_caster()
	if _caster != null:
		_build_slots()
	queue_redraw()

func _build_slots() -> void:
	_build_primary_slot()
	if _primary_panel != null:
		var gap := Control.new()
		gap.name = "Gap"
		gap.custom_minimum_size = Vector2(PRIMARY_GAP, 0)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(gap)
	for i in _caster.loadout.size():
		var spell_id: String = _caster.loadout[i]
		var hidden_id := ""
		if not spell_id.is_empty() and not _caster.is_spell_available(spell_id):
			hidden_id = spell_id
			spell_id = ""
		var action := "cast_%d" % (i + 1)
		var panel := _make_slot(spell_id, InputHints.key(action), InputHints.pad(action))
		panel.name = "Slot%d" % (i + 1)
		if not hidden_id.is_empty():
			panel.set_meta("hidden_spell", hidden_id)
			panel.tooltip_text += "
(magia guardada: %s; %s)" % [String(SpellDB.get_spell(hidden_id).get("name", hidden_id)),
				_caster.weapon_block_reason(hidden_id).to_lower()]
		add_child(panel)
		_slot_panels.append(panel)
	_build_potion_slots()

## v13: 2 atalhos de poção (Inventory.use_quick), separados dos de magia.
## Ícone e quantidade se atualizam no _process; clique bebe.
func _build_potion_slots() -> void:
	if _inventory == null:
		return
	var gap := Control.new()
	gap.name = "PotionGap"
	gap.custom_minimum_size = Vector2(PRIMARY_GAP, 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gap)
	for i in Inventory.QUICK_COUNT:
		var action := "potion_%d" % (i + 1)
		var panel := _make_slot("", InputHints.key(action), InputHints.pad(action))
		panel.name = "Potion%d" % (i + 1)
		panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		panel.gui_input.connect(_on_potion_gui_input.bind(i))
		var count := _label("", 11)
		count.name = "Count"
		count.set_anchors_preset(Control.PRESET_FULL_RECT)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		count.offset_right = -1
		count.offset_bottom = 2
		panel.get_node("Face").add_child(count)
		var d: Dictionary = _parts[panel]
		d["potion"] = i
		d["count_label"] = count
		d["shown"] = "?"
		add_child(panel)
		_potion_panels.append(panel)

func _on_potion_gui_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _inventory:
			_inventory.use_quick(i)
			accept_event()

## Ícone, quantidade, tooltip e recarga de um atalho de poção.
func _update_potion(panel: PanelContainer, delta: float) -> void:
	var d: Dictionary = _parts[panel]
	var i := int(d["potion"])
	var id := _inventory.quick_item(i)
	var n := _inventory.quick_count(i)
	var key := "%s|%d" % [id, n]
	if String(d["shown"]) != key:
		d["shown"] = key
		var icon_id := id if not id.is_empty() else String(Inventory.QUICK_DEFAULT_ICON[i])
		(d["icon"] as TextureRect).texture = SpriteLookup.for_item(icon_id)
		(d["count_label"] as Label).text = str(n) if not id.is_empty() else ""
		panel.self_modulate = Color.WHITE if n > 0 else Color(0.55, 0.55, 0.55)
		var nm := String(ItemDB.get_item(id).get("name", id)) if not id.is_empty() else "Nenhuma poção"
		panel.tooltip_text = "Poção rápida %d: %s%s\nTecla: %s\nDefina no inventário: selecione a poção e escolha o atalho." % [
			i + 1, nm, (" (%d)" % n) if not id.is_empty() else "", InputHints.hint("potion_%d" % (i + 1))]
	(d["icon"] as TextureRect).modulate = Color.WHITE if n > 0 else Color(0.5, 0.5, 0.5)
	_update_cooldown(d, _inventory.quick_cooldown())

## Slot do ataque padrão (v8): primeiro da barra, moldura dourada, clicável.
func _build_primary_slot() -> void:
	if GameState.player_class.is_empty():
		return
	var spell_id := _caster.get_primary()
	_primary_panel = _make_slot(spell_id, InputHints.key("attack"), InputHints.pad("attack"), true)
	_primary_panel.name = "PrimarySlot"
	_primary_panel.tooltip_text = "Ataque padrão: " + _primary_panel.tooltip_text + "
(clique para trocar)"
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

## Monta um slot quadrado (ver topo). `key_text` = tecla, `pad_text` = botão.
func _make_slot(spell_id: String, key_text: String, pad_text: String, primary := false) -> PanelContainer:
	var is_empty := spell_id.is_empty()
	var spell: Dictionary = SpellDB.get_spell(spell_id) if not is_empty else {}
	var spell_name := "—" if is_empty else String(spell.get("name", spell_id))
	var panel := PanelContainer.new()
	panel.custom_minimum_size = SLOT_SIZE
	# Sem isto o HBox estica o slot na altura do rect do .tscn.
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", _slot_style(PRIMARY_BORDER if primary else SLOT_BORDER, primary))
	panel.tooltip_text = spell_name if is_empty else "%s
%s" % [spell_name, _cost_text(spell)]
	var key_parts: Array[String] = []
	for s in [key_text, pad_text]:
		if not String(s).is_empty():
			key_parts.append(String(s))
	var keys := " · ".join(key_parts)
	if not keys.is_empty():
		panel.tooltip_text += "
Tecla: %s" % keys
	# v14 U: rank da ativa (talento) — poder e recarga reais do rank.
	var srank := PerkSystem.spell_rank(spell_id) if not is_empty else 0
	if srank > 0:
		var rm := PerkSystem.rank_mods(spell_id)
		panel.tooltip_text += "
Rank %d: poder %d%%, recarga %s s" % [srank, int(round(float(rm["power"]) * 100.0)),
			("%.1f" % (float(spell.get("cooldown", 0.0)) * float(rm["cooldown"]))).replace(".", ",")]
	var face := Control.new()
	face.name = "Face"
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.custom_minimum_size = ICON_SIZE
	panel.add_child(face)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = SpriteLookup.for_spell(spell_id) if not is_empty else null
	face.add_child(icon)
	if icon.texture == null and not is_empty:
		# Sem arte: o nome ocupa o lugar do ícone.
		var name_label := _label(spell_name, 9)
		name_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		face.add_child(name_label)
	var sweep := CooldownSweep.new()
	sweep.name = "Cooldown"
	sweep.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.add_child(sweep)
	var cd_label := _label("", 14)
	cd_label.name = "CooldownText"
	cd_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cd_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cd_label.add_theme_color_override("font_color", Color(1, 0.95, 0.8))
	face.add_child(cd_label)
	if not key_text.is_empty():
		var key_label := _label(key_text, 10 if key_text.length() <= 2 else 8)
		key_label.name = "Key"
		key_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		key_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		key_label.offset_top = -4
		key_label.offset_right = -1
		key_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
		face.add_child(key_label)
	if not pad_text.is_empty():
		face.add_child(_pad_badge(pad_text))
	_parts[panel] = {"sweep": sweep, "cd_label": cd_label, "icon": icon, "spell": spell, "max": 0.0, "flash": 0.0,
		"empty": is_empty, "primary": primary}
	if is_empty:
		panel.self_modulate = Color(0.55, 0.55, 0.55)
	return panel

## Selo redondo do botão do controle (canto de baixo à esquerda).
func _pad_badge(text: String) -> Control:
	var b := PadBadge.new()
	b.name = "Pad"
	b.text = text
	b.color = PAD_COLORS.get(text, PAD_DEFAULT)
	var w := maxf(13.0, b.text_width() + 6.0)
	b.size = Vector2(w, 12)
	b.position = Vector2(0, ICON_SIZE.y - 12)
	return b

static func _label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_constant_override("outline_size", 3)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Moldura do slot: fundo escuro e borda com leve relevo.
static func _slot_style(border: Color, primary: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.035, 0.03, 0.95)
	sb.border_color = border
	sb.set_border_width_all(2 if primary else 1)
	sb.border_width_bottom = 3 if primary else 2
	sb.set_corner_radius_all(2)
	sb.set_content_margin_all(3 if primary else 4)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 1
	return sb

## Moldura contínua por trás de todos os slots (a "barra").
func _draw() -> void:
	# Justa nos slots (o rect do HBox pode ser mais alto que eles).
	var r := Rect2()
	var first := true
	for c in get_children():
		if c is PanelContainer:
			var cr := (c as Control).get_rect()
			r = cr if first else r.merge(cr)
			first = false
	if first:
		return
	r = r.grow(FRAME_PAD)
	var sb := StyleBoxFlat.new()
	sb.bg_color = FRAME_BG
	sb.border_color = FRAME_BORDER
	sb.set_border_width_all(2)
	sb.border_width_top = 1
	sb.set_corner_radius_all(4)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 3
	draw_style_box(sb, r)
	# Filete dourado no topo.
	draw_line(r.position + Vector2(6, 1), Vector2(r.end.x - 6, r.position.y + 1), Color(0.75, 0.6, 0.3, 0.6), 1.0)

func _cost_text(spell: Dictionary) -> String:
	if String(spell.get("type", "")) == "melee":
		return "vigor"
	var cost := int(spell.get("cost", 0))
	if cost <= 0:
		return "grátis"
	return "%s %d" % [{"mana": "mana", "stamina": "vigor"}.get(String(spell.get("resource", "")), "?"), cost]

## Brilho no slot da magia lançada.
func _on_spell_cast(spell_id: String, caster: Node) -> void:
	if _caster == null or caster != _caster.get_parent():
		return
	for p in _parts:
		var d: Dictionary = _parts[p]
		if String((d["spell"] as Dictionary).get("name", "")) == String(SpellDB.get_spell(spell_id).get("name", "?")):
			d["flash"] = FLASH_TIME

func _process(delta: float) -> void:
	if _caster == null:
		return
	var stats := _caster.get_parent().get_node_or_null("Stats") as Stats
	for i in _slot_panels.size():
		_update_slot(_slot_panels[i], _caster.get_cooldown(i), stats, delta)
	if _primary_panel != null and is_instance_valid(_primary_panel):
		_update_slot(_primary_panel, _caster.get_primary_cooldown(), stats, delta)
	if _inventory != null:
		for p in _potion_panels:
			_update_potion(p, delta)

func _update_slot(panel: PanelContainer, cd: float, stats: Stats, delta: float) -> void:
	if not _parts.has(panel):
		return
	var d: Dictionary = _parts[panel]
	_update_cooldown(d, cd)
	var icon: TextureRect = d["icon"]
	var col := Color.WHITE
	var spell: Dictionary = d["spell"]
	if not bool(d["empty"]) and stats != null and String(spell.get("type", "")) != "melee":
		var cost := _caster.effective_cost(spell)
		var have := float(stats.mana) if String(spell.get("resource", "mana")) == "mana" else float(stats.stamina)
		if cost > have:
			col = NO_RESOURCE_TINT
	if float(d["flash"]) > 0.0:
		d["flash"] = maxf(0.0, float(d["flash"]) - delta)
		col = col.lerp(Color(1.6, 1.5, 1.2), float(d["flash"]) / FLASH_TIME)
	icon.modulate = col

## Selo do botão do controle: pílula colorida com o nome do botão.
class PadBadge extends Control:
	const FONT_SIZE := 9
	var text := ""
	var color := Color.GRAY

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func text_width() -> float:
		return get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color
		sb.border_color = Color(0, 0, 0, 0.9)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var font := get_theme_default_font()
		var asc := font.get_ascent(FONT_SIZE)
		var desc := font.get_descent(FONT_SIZE)
		var y := (size.y + asc - desc) / 2.0
		draw_string_outline(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, 2, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, Color(1, 1, 1))

## Varredura e segundos da recarga. A recarga máxima é a do momento em que
## ela começou (vale pro golpe, cuja recarga depende da arma).
func _update_cooldown(d: Dictionary, cd: float) -> void:
	if cd > float(d["max"]) or cd <= 0.0:
		d["max"] = cd
	var frac := cd / float(d["max"]) if float(d["max"]) > 0.0 else 0.0
	var sweep: CooldownSweep = d["sweep"]
	if not is_equal_approx(sweep.fraction, frac):
		sweep.fraction = frac
		sweep.queue_redraw()
	var lbl: Label = d["cd_label"]
	lbl.text = "" if cd < 0.95 else str(int(ceil(cd))) if cd >= 3.0 else "%.1f" % cd

## Varredura da recarga: setor escuro que encolhe no sentido horário a
## partir do topo (fraction 1 = recarga cheia, 0 = pronta).
class CooldownSweep extends Control:
	var fraction := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if fraction <= 0.0:
			return
		var c := size / 2.0
		var r := size.length()  # passa dos cantos; recortado no quadrado abaixo
		var pts := PackedVector2Array([c])
		var start := -PI / 2.0 + TAU * (1.0 - fraction)
		var steps := maxi(2, int(ceil(fraction * 32.0)))
		for i in steps + 1:
			var a := start + TAU * fraction * float(i) / float(steps)
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		var box := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
		for poly in Geometry2D.intersect_polygons(pts, box):
			draw_colored_polygon(poly, Color(0, 0, 0, 0.62))
		# Borda clara da varredura (a "agulha"), até a borda do quadrado.
		var dir := Vector2(cos(start), sin(start))
		var t := minf(c.x / maxf(absf(dir.x), 0.001), c.y / maxf(absf(dir.y), 0.001))
		draw_line(c, c + dir * t, Color(1, 0.9, 0.6, 0.5), 1.0)
