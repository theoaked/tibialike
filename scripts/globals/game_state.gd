extends Node
## Singleton com o estado global da partida (player stats, flags de quest, etc).
## Acessível de qualquer script como `GameState.<algo>`.

var player_class: String = "knight"
var player_level: int = 1
var player_xp: int = 0

var quest_flags: Dictionary = {}

func set_flag(key: String, value: Variant) -> void:
	quest_flags[key] = value
	EventBus.flag_changed.emit(key, value)

func get_flag(key: String, default_value: Variant = null) -> Variant:
	return quest_flags.get(key, default_value)
