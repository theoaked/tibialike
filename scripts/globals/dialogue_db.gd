extends Node
## Carrega data/dialogues.json no boot. Cada entrada é uma "página" de
## diálogo com `lines` (array de strings) e `choices` (array de
## `{label, action, next?, shop_id?}`). Actions suportadas pelo
## DialoguePanel: `close`, `goto` (usa `next`), `open_shop` (usa `shop_id`).

const DIALOGUES_PATH := "res://data/dialogues.json"

var _dialogues: Dictionary = {}

func _ready() -> void:
	var f := FileAccess.open(DIALOGUES_PATH, FileAccess.READ)
	if f == null:
		push_error("DialogueDB: não consegui abrir %s" % DIALOGUES_PATH)
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DialogueDB: %s não é um JSON object válido" % DIALOGUES_PATH)
		return
	_dialogues = parsed

func get_dialogue(id: String) -> Dictionary:
	if not _dialogues.has(id):
		push_warning("DialogueDB: dialogue_id desconhecido: %s" % id)
		return {}
	return _dialogues[id]

func has_dialogue(id: String) -> bool:
	return _dialogues.has(id)
