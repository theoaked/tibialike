extends Node
## Save/load em JSON. Stub inicial — será expandido na etapa 9 do roadmap.

const SAVE_PATH := "user://save_slot_1.json"

func save_game() -> void:
	var data := {
		"player_class": GameState.player_class,
		"player_level": GameState.player_level,
		"player_xp": GameState.player_xp,
		"quest_flags": GameState.quest_flags,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t"))

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	GameState.player_class = data.get("player_class", "knight")
	GameState.player_level = data.get("player_level", 1)
	GameState.player_xp = data.get("player_xp", 0)
	GameState.quest_flags = data.get("quest_flags", {})
	return true
