extends CanvasLayer
## Painel de diálogo. Escuta `EventBus.dialogue_requested(npc)` e abre. Mostra
## todas as `lines` da entrada do dialogue + botões de `choices` filtrados
## por `condition`. Pausa o jogo enquanto aberto.
##
## Choice fields:
##  - label  (str)  texto do botão
##  - action (str)  "close" | "goto" | "open_shop" | "start_quest" | "turn_in_quest"
##  - next   (str)  id da próxima entrada (para `goto`/após `start_quest`/após `turn_in_quest`)
##  - shop_id (str) usado por `open_shop`
##  - quest_id (str) usado por `start_quest` / `turn_in_quest`
##  - condition (str) "quest_status:<id>:<status>" — choice só aparece se bater.
##                    status: not_started | active | completable | completed

@onready var name_label: Label = $Root/Margin/VBox/Name
@onready var lines_label: RichTextLabel = $Root/Margin/VBox/Lines
@onready var choices_box: VBoxContainer = $Root/Margin/VBox/Choices

var _current_npc: NPC = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	EventBus.dialogue_requested.connect(_on_dialogue_requested)

func _on_dialogue_requested(npc: NPC) -> void:
	if not is_instance_valid(npc) or npc.dialogue_id.is_empty():
		return
	_current_npc = npc
	_show_dialogue(npc.dialogue_id)

func _show_dialogue(dialogue_id: String) -> void:
	var data := DialogueDB.get_dialogue(dialogue_id)
	if data.is_empty():
		_close()
		return
	name_label.text = _current_npc.npc_name if _current_npc else ""
	var lines: Array = data.get("lines", [])
	lines_label.text = "\n\n".join(lines)
	_clear_choices()
	var choices: Array = data.get("choices", [])
	for c in choices:
		if not _check_condition(c.get("condition", "")):
			continue
		var btn := Button.new()
		btn.text = c.get("label", "...")
		btn.pressed.connect(_on_choice_pressed.bind(c))
		choices_box.add_child(btn)
	# Garantia: se nenhuma choice passou pelo filtro, oferece um "Tchau".
	if choices_box.get_child_count() == 0:
		var btn := Button.new()
		btn.text = "Tchau."
		btn.pressed.connect(_close)
		choices_box.add_child(btn)
	get_tree().paused = true
	show()

func _check_condition(cond: String) -> bool:
	if cond.is_empty():
		return true
	var parts := cond.split(":")
	if parts.size() == 3 and parts[0] == "quest_status":
		return QuestLog.get_status_string(parts[1]) == parts[2]
	push_warning("DialoguePanel: condition desconhecida: %s" % cond)
	return true

func _on_choice_pressed(choice: Dictionary) -> void:
	var action := String(choice.get("action", "close"))
	match action:
		"close":
			_close()
		"goto":
			var next_id := String(choice.get("next", ""))
			if next_id.is_empty():
				_close()
			else:
				_show_dialogue(next_id)
		"open_shop":
			var shop_id := String(choice.get("shop_id", _current_npc.shop_id if _current_npc else ""))
			_close()
			if shop_id.is_empty():
				push_warning("DialoguePanel: open_shop sem shop_id")
				return
			EventBus.shop_requested.emit(shop_id)
		"start_quest":
			var quest_id := String(choice.get("quest_id", ""))
			if not quest_id.is_empty():
				QuestLog.start_quest(quest_id)
			_advance_or_close(choice)
		"turn_in_quest":
			var quest_id := String(choice.get("quest_id", ""))
			if not quest_id.is_empty():
				QuestLog.complete_quest(quest_id)
			_advance_or_close(choice)
		_:
			push_warning("DialoguePanel: action desconhecida: %s" % action)
			_close()

func _advance_or_close(choice: Dictionary) -> void:
	var next_id := String(choice.get("next", ""))
	if next_id.is_empty():
		_close()
	else:
		_show_dialogue(next_id)

func _close() -> void:
	_current_npc = null
	_clear_choices()
	hide()
	get_tree().paused = false
	EventBus.dialogue_closed.emit()

func _clear_choices() -> void:
	for child in choices_box.get_children():
		child.queue_free()
