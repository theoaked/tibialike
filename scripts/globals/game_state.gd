extends Node
## Singleton com o estado global da partida que NÃO está nos componentes
## (player_class futura, flags de quest, etc). Estado de combate (level,
## xp, hp) e inventário moram nos próprios componentes Stats/Inventory e
## são salvos pelo SaveSystem via serialize().

## Vazio = nenhuma classe escolhida ainda → main.gd mostra a tela de
## seleção. Após escolha (ou load de save) é preenchido com o id da classe
## (ex: "knight", "mage", "paladin").
var player_class: String = ""
var quest_flags: Dictionary = {}

func set_flag(key: String, value: Variant) -> void:
	quest_flags[key] = value
	EventBus.flag_changed.emit(key, value)

func get_flag(key: String, default_value: Variant = null) -> Variant:
	return quest_flags.get(key, default_value)
