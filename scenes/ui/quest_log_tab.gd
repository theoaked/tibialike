extends HBoxContainer
## Aba "quests" (Missões) do menu de personagem (v8): diário de missões.
## À esquerda, a lista — em andamento (na cor do marcador do minimapa, como
## no tracker do HUD) e concluídas; à direita, os detalhes da missão em
## foco: descrição, progresso (`QuestLog.describe_progress`), quem deu e a
## recompensa. Só lê o QuestLog/QuestDB (nenhuma regra de missão aqui).
## Teclado/gamepad: d-pad/setas navegam a lista; mouse: clique/hover.

const TAB_ID := "quests"
const INK_GREEN := "#2e7d1f"
const INK_MUTED := "#6e5638"
const INK_GOLD := "#8a5a00"

var _list: VBoxContainer
var _title: Label
var _body: RichTextLabel
var _selected := ""

func _init() -> void:
	name = "QuestsTab"
	add_theme_constant_override("separation", 14)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(420, 0)
	add_child(left)
	var lt := Label.new()
	lt.theme_type_variation = &"TitleLabel"
	lt.text = "Diário de missões"
	left.add_child(lt)
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"InsetPanel"
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(frame)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	frame.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)
	var right := PanelContainer.new()
	right.theme_type_variation = &"InsetPanel"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right.add_child(rv)
	_title = Label.new()
	_title.theme_type_variation = &"HeaderLabel"
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(_title)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.focus_mode = Control.FOCUS_NONE
	rv.add_child(_body)

func get_tab_content() -> Control:
	return self

func on_tab_shown() -> void:
	refresh()
	var first := UIFocus.find_first(_list)
	if first:
		UIFocus.grab_deferred(first)

## Ids na ordem da lista: em andamento (ordem de início) e concluídas.
func quest_ids() -> Array[String]:
	var out: Array[String] = QuestLog.get_active_ids()
	for id in QuestDB.all_ids():
		if QuestLog.get_status_string(String(id)) == "completed":
			out.append(String(id))
	return out

func refresh() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var active := QuestLog.get_active_ids()
	var ids := quest_ids()
	if ids.is_empty():
		var l := Label.new()
		l.theme_type_variation = &"MutedLabel"
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.text = "Nenhuma missão ainda. Fale com os moradores das cidades (\"!\" em cima da cabeça)."
		_list.add_child(l)
	var header_done := false
	for i in ids.size():
		var id := ids[i]
		var done := not active.has(id)
		if done and not header_done:
			header_done = true
			var h := Label.new()
			h.theme_type_variation = &"HeaderLabel"
			h.text = "Concluídas"
			_list.add_child(h)
		elif i == 0:
			var h := Label.new()
			h.theme_type_variation = &"HeaderLabel"
			h.text = "Em andamento"
			_list.add_child(h)
		var b := Button.new()
		b.theme_type_variation = &"SlotButton"
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var qname := String(QuestDB.get_quest(id).get("name", id))
		b.text = ("✓ " if done else "") + qname
		if not done:
			var col := QuestTarget.color_for_index(i)
			for k in ["font_color", "font_hover_color", "font_focus_color"]:
				b.add_theme_color_override(k, col.lightened(0.25))
		else:
			b.add_theme_color_override("font_color", Color(0.75, 0.7, 0.6))
		b.focus_entered.connect(_show.bind(id))
		b.mouse_entered.connect(_show.bind(id))
		b.pressed.connect(_show.bind(id))
		_list.add_child(b)
	if _selected.is_empty() or not ids.has(_selected):
		_selected = ids[0] if not ids.is_empty() else ""
	_show(_selected)

func _show(quest_id: String) -> void:
	_selected = quest_id
	if quest_id.is_empty():
		_title.text = "Missões"
		_body.text = "[color=%s]As missões aceitas aparecem aqui, com o objetivo, o progresso e a recompensa.[/color]" % INK_MUTED
		return
	var q := QuestDB.get_quest(quest_id)
	_title.text = String(q.get("name", quest_id))
	var lines: Array[String] = []
	lines.append(String(q.get("description", "")))
	lines.append("")
	var status := QuestLog.get_status_string(quest_id)
	match status:
		"completed":
			lines.append("[color=%s][b]Concluída.[/b][/color]" % INK_GREEN)
		"completable":
			lines.append("[color=%s][b]Objetivo cumprido — volte para entregar![/b][/color]" % INK_GOLD)
		_:
			lines.append("[b]Progresso:[/b] " + QuestLog.describe_progress(quest_id))
	var giver := _npc_name(String(q.get("giver_npc_id", "")))
	if not giver.is_empty():
		lines.append("[b]Quem pediu:[/b] " + giver)
	var reward: Dictionary = q.get("reward", {})
	var parts: Array[String] = []
	if int(reward.get("gold", 0)) > 0:
		parts.append("%d de ouro" % int(reward["gold"]))
	if int(reward.get("xp", 0)) > 0:
		var amount := int(reward["xp"]) * GameOptions.xp_multiplier
		parts.append(String.num(amount, 2).replace(".", ",") + " XP")
	for it in reward.get("items", []):
		var iid := String((it as Dictionary).get("item_id", ""))
		parts.append("%s x%d" % [ItemDB.get_item(iid).get("name", iid), int((it as Dictionary).get("count", 1))])
	if not parts.is_empty():
		lines.append("[b]Recompensa:[/b] " + ", ".join(parts))
	_body.text = "\n".join(lines)

func _npc_name(npc_id: String) -> String:
	if npc_id.is_empty() or not is_inside_tree():
		return ""
	for n in get_tree().get_nodes_in_group("npc"):
		if String(n.get("npc_id")) == npc_id:
			return String(n.get("npc_name"))
	return ""
