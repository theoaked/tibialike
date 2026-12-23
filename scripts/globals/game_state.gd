extends Node
## Singleton com o estado global da partida que NÃO está nos componentes
## (classe, aparência do personagem, flags de quest). Estado de combate (level,
## xp, hp) e inventário moram nos próprios componentes Stats/Inventory e
## são salvos pelo SaveSystem via serialize().

## Vazio = personagem ainda não criado → main.gd mostra a criação.
## v9: é o ARQUÉTIPO informativo (id de data/archetypes.json, ex. "warrior",
## "druid"), a "classe" mais parecida com as skills — recalculado pelo
## Player a cada mudança de skill (`set_archetype`). Não trava nada e não
## muda stats; o nome legível vem de PlayerClassDB.archetype_name().
var player_class: String = ""
var quest_flags: Dictionary = {}
## Aparência do criador de personagem (v6): {"skin", "hair", "outfit"} com
## ids de data/character_options.json. Sempre completa (padrão no início e
## em save antigo). Mude por `set_appearance` (avisa o Visual do player).
var appearance: Dictionary = LpcAppearance.default_appearance()

signal appearance_changed(appearance: Dictionary)
## v9: o arquétipo (player_class) mudou.
signal archetype_changed(archetype_id: String)

## Troca o arquétipo informativo; emite `archetype_changed` se mudou.
func set_archetype(archetype_id: String) -> void:
	if archetype_id == player_class:
		return
	player_class = archetype_id
	archetype_changed.emit(archetype_id)

## Troca a aparência (completa/corrige ids inválidos) e avisa quem escuta
## (CharacterVisual do player recolore na hora).
func set_appearance(app: Variant) -> void:
	appearance = LpcAppearance.normalize_appearance(app)
	appearance_changed.emit(appearance.duplicate())

func set_flag(key: String, value: Variant) -> void:
	quest_flags[key] = value
	EventBus.flag_changed.emit(key, value)

func get_flag(key: String, default_value: Variant = null) -> Variant:
	return quest_flags.get(key, default_value)
