extends CanvasLayer
## Painel de diálogo. Escuta `EventBus.dialogue_requested(npc)` e abre. Mostra
## todas as `lines` da entrada do dialogue + botões de `choices` filtrados
## por `condition`. Pausa o jogo enquanto aberto (UIPause).
##
## Choice fields:
##  - label  (str)  texto do botão
##  - action (str)  "close" | "goto" | "open_shop" | "start_quest" | "turn_in_quest"
##                  | "talk_quest_target" | "reset_perks" | "travel_menu"
##  - next   (str)  id da próxima entrada (para `goto`/após `start_quest`/
##                  após `turn_in_quest`/após `talk_quest_target`)
##  - shop_id (str) usado por `open_shop`
##  - quest_id (str) usado por `start_quest` / `turn_in_quest` /
##                  `talk_quest_target` (este avisa o QuestLog que o player
##                  falou com ESTE NPC — objetivo `talk`)
##  - condition (str ou array de str — array = todas precisam bater):
##      "quest_status:<id>:<status>"  status: not_started | active | completable | completed
##      "quest_available:<id>"        not_started E requisitos (`requires`) cumpridos
##      "quest_locked:<id>"           not_started mas requisitos NÃO cumpridos
##      "has_item:<item_id>[:<n>]"    player tem pelo menos n (default 1)
##      "perks_spent"                 player tem algum talento comprado
##  - `reset_perks` (Mestre Arcano): cobra PerkSystem.reset_cost() em ouro e
##    devolve todos os pontos da árvore; sucesso segue pra `next`, falha
##    (sem ouro/sem talentos) fecha com toast.
##  - Placeholders no `label` e nas `lines`: {reset_cost}, {perk_points}.
##  - `travel_menu` (v7 parte 5, cocheiros/barqueiros): troca a página por
##    uma lista de destinos montada por `Travel.options()` com a rede e a
##    parada do NPC (metadados `travel_net`/`travel_stop`). Destino não
##    visitado aparece desabilitado; escolher um destino chama `Travel.go()`
##    (cobra, fade e teleporte) e fecha o diálogo.
##
## Navegação por foco: o primeiro botão recebe foco (gamepad: d-pad + A).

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
	if data.has("quest"):
		data = _request_page(dialogue_id, data)
	var lines: Array = data.get("lines", [])
	lines_label.text = _format("\n\n".join(lines))
	_clear_choices()
	var choices: Array = data.get("choices", [])
	for c in choices:
		if not _check_condition(c.get("condition", "")):
			continue
		var btn := _make_choice(_format(String(c.get("label", "..."))))
		btn.pressed.connect(_on_choice_pressed.bind(c))
		choices_box.add_child(btn)
	# Garantia: se nenhuma choice passou pelo filtro, oferece um "Tchau".
	if choices_box.get_child_count() == 0:
		var btn := _make_choice("Tchau.")
		btn.pressed.connect(_close)
		choices_box.add_child(btn)
	show()
	UIPause.acquire(self)
	UIFocus.focus_first(choices_box)

## Pedido simples de um morador. Mantém as falas e opções originais
## intactas no banco de diálogos para a próxima conversa.
func _request_page(dialogue_id: String, data: Dictionary) -> Dictionary:
	var id := String(data.quest)
	var q := QuestDB.get_quest(id)
	var status := QuestLog.get_status_string(id)
	if status == "completed":
		return {"lines": [data.thanks], "choices": [{"label": "Até logo.", "action": "close"}]}
	var lines: Array = data.lines.duplicate()
	var choices: Array = data.choices.duplicate()
	var task := "[b]%s[/b]\n%s" % [q.name, q.description]
	var reward := QuestDB.reward_text(id)
	if status == "completable":
		lines = [task, "Recompensa de " + reward]
		var label := "Entregar os materiais" if q.objective.type == "collect" else "Informar a vitória"
		choices.push_front({"label": label, "action": "turn_in_quest", "quest_id": id, "next": dialogue_id})
	elif status == "active":
		lines = [task, QuestLog.describe_progress(id)]
	elif QuestLog.is_available(id):
		lines.append(task)
		choices.push_front({"label": "Aceitar missão · " + reward, "action": "start_quest", "quest_id": id})
	return {"lines": lines, "choices": choices}

## Botão de escolha: texto alinhado à esquerda e quebrando linha (escolhas
## longas não alargam o painel).
func _make_choice(text: String) -> Button:
	var btn := Button.new()
	btn.text = "› " + text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return btn

## Substitui placeholders dinâmicos nos textos do diálogo.
func _format(text: String) -> String:
	if not text.contains("{"):
		return text
	return text.replace("{reset_cost}", str(PerkSystem.reset_cost())).replace("{perk_points}", str(PerkSystem.points))

func _check_condition(cond: Variant) -> bool:
	# Array = AND de várias condições.
	if cond is Array:
		for c in cond:
			if not _check_condition(c):
				return false
		return true
	var text := String(cond)
	if text.is_empty():
		return true
	var parts := text.split(":")
	match parts[0]:
		"quest_status":
			if parts.size() == 3:
				return QuestLog.get_status_string(parts[1]) == parts[2]
		"quest_available":
			if parts.size() == 2:
				return QuestLog.is_available(parts[1])
		"quest_locked":
			if parts.size() == 2:
				return QuestLog.get_status(parts[1]) == QuestLog.Status.NOT_STARTED and not QuestLog.requirements_met(parts[1])
		"has_item":
			if parts.size() >= 2:
				var inv := _player_inventory()
				var n := int(parts[2]) if parts.size() >= 3 else 1
				return inv != null and inv.has_item(parts[1], n)
		"perks_spent":
			return not PerkSystem.ranks.is_empty()
	push_warning("DialoguePanel: condition desconhecida: %s" % text)
	return true

func _player_inventory() -> Inventory:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return null
	return player.get_node_or_null("Inventory") as Inventory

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
			if not quest_id.is_empty() and not QuestLog.complete_quest(quest_id):
				# Ex: vendeu os itens de uma quest collect no meio do caminho.
				_close()
				return
			_advance_or_close(choice)
		"talk_quest_target":
			var quest_id := String(choice.get("quest_id", ""))
			var npc_id := _current_npc.npc_id if _current_npc else ""
			if not QuestLog.talk_to(npc_id, quest_id):
				_close()
				return
			_advance_or_close(choice)
		"reset_perks":
			if not PerkSystem.reset_with_gold():
				_close()
				return
			_advance_or_close(choice)
		"travel_menu":
			_show_travel_menu()
		_:
			push_warning("DialoguePanel: action desconhecida: %s" % action)
			_close()

## Página de destinos da viagem (carroça/barco) do NPC atual.
func _show_travel_menu() -> void:
	if _current_npc == null or not _current_npc.has_meta("travel_net"):
		_close()
		return
	var net_id := String(_current_npc.get_meta("travel_net"))
	var from_id := String(_current_npc.get_meta("travel_stop", ""))
	var inv := _player_inventory()
	var gold := inv.gold if inv else 0
	lines_label.text = "%s — para onde?  (você tem %d de ouro)\nSó levo a lugares que você já conhece." % [Travel.net_name(net_id), gold]
	_clear_choices()
	for opt: Dictionary in Travel.options(get_tree(), net_id, from_id):
		var btn: Button
		if not bool(opt["open"]):
			btn = _make_choice("%s — ainda não visitado" % opt["name"])
			btn.disabled = true
		else:
			var cost := int(opt["price"])
			btn = _make_choice("%s — %d de ouro" % [opt["name"], cost])
			btn.disabled = gold < cost
			btn.pressed.connect(_on_travel_pressed.bind(net_id, from_id, String(opt["id"])))
		btn.set_meta("travel_to", String(opt["id"]))
		choices_box.add_child(btn)
	var back := _make_choice("Fica pra outra hora.")
	back.pressed.connect(_close)
	choices_box.add_child(back)
	UIFocus.focus_first(choices_box)

func _on_travel_pressed(net_id: String, from_id: String, to_id: String) -> void:
	_close()
	Travel.go(get_tree(), net_id, from_id, to_id)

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
	get_viewport().gui_release_focus()
	UIPause.release(self)
	EventBus.dialogue_closed.emit()

## Esc / botão B do gamepad fecham o diálogo.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()

func _clear_choices() -> void:
	for child in choices_box.get_children():
		# Remove já (não só no fim do frame) pra o foco ir pros botões novos.
		choices_box.remove_child(child)
		child.queue_free()
