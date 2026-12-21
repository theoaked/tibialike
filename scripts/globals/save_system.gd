extends Node
## Save/load em JSON. Orquestra: pede serialize() ao player e ao QuestLog,
## junta com flags do GameState e o estado do mundo (WorldManager: map_id,
## baús abertos, chefes derrotados) e escreve em `user://save_slot_1.json`.
## No load faz o caminho inverso.
##
## No Windows, `user://` é `%APPDATA%\Godot\app_userdata\TibiaLikeRPG\`.

const SAVE_PATH := "user://save_slot_1.json"
const SAVE_VERSION := 1

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

func save_game() -> bool:
	var player := _get_player()
	if player == null:
		push_error("SaveSystem.save_game: player não encontrado.")
		return false
	var data := {
		"version": SAVE_VERSION,
		"class": GameState.player_class,
		"player": player.serialize(),
		"quests": QuestLog.serialize(),
		"flags": GameState.quest_flags.duplicate(true),
		# Mapa atual + baús abertos + chefes derrotados (WorldManager).
		"world": WorldManager.serialize(),
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem.save_game: não consegui abrir %s para escrita." % SAVE_PATH)
		return false
	f.store_string(JSON.stringify(data, "\t"))
	return true

func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		push_error("SaveSystem.load_game: não consegui abrir %s." % SAVE_PATH)
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("SaveSystem.load_game: JSON inválido em %s." % SAVE_PATH)
		return false
	var data: Dictionary = parsed
	if int(data.get("version", 0)) != SAVE_VERSION:
		push_warning("SaveSystem.load_game: versão diferente (%s vs %s) — tentando carregar mesmo assim." % [data.get("version"), SAVE_VERSION])
	var player := _get_player()
	if player == null:
		push_error("SaveSystem.load_game: player não encontrado.")
		return false
	# Mapa primeiro (troca o World sem fade): o player.deserialize abaixo
	# restaura a posição DENTRO desse mapa. Save antigo sem `world` = town.
	WorldManager.deserialize(data.get("world", {}))
	# Aplicar classe ANTES de deserialize do player: apply_class enche HP/
	# mana/stamina cheios e ajusta max_*; em seguida deserialize sobrescreve
	# os valores correntes (hp, mana etc) com o que foi salvo. A ordem
	# importa porque max_hp precisa estar correto quando hp é restaurado.
	if data.has("class"):
		GameState.player_class = String(data["class"])
		if not GameState.player_class.is_empty() and player.has_method("apply_class"):
			player.apply_class(GameState.player_class)
	if data.has("player"):
		player.deserialize(data["player"])
	if data.has("quests"):
		QuestLog.deserialize(data["quests"])
	GameState.quest_flags = data.get("flags", {}).duplicate(true)
	return true

func _get_player() -> Node:
	return get_tree().get_first_node_in_group("player")
