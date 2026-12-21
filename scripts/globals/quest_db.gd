extends Node
## Carrega data/quests.json no boot. Cada quest tem `name`, `description`,
## `giver_npc_id`, `objective` (`type` kill/collect/talk, `target`, `count`,
## e no talk `item`/`target_name`) e `reward` (`gold`, `xp`, `items`).
## Opcionais: `requires` (quest_id ou array) e `on_start.give_items`. A
## lógica de estado fica no QuestLog.

const QUESTS_PATH := "res://data/quests.json"

var _quests: Dictionary = {}

func _ready() -> void:
	var f := FileAccess.open(QUESTS_PATH, FileAccess.READ)
	if f == null:
		push_error("QuestDB: não consegui abrir %s" % QUESTS_PATH)
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("QuestDB: %s não é um JSON object válido" % QUESTS_PATH)
		return
	_quests = parsed

func get_quest(quest_id: String) -> Dictionary:
	if not _quests.has(quest_id):
		push_warning("QuestDB: quest_id desconhecido: %s" % quest_id)
		return {}
	return _quests[quest_id]

func has_quest(quest_id: String) -> bool:
	return _quests.has(quest_id)

func all_ids() -> Array:
	return _quests.keys()
