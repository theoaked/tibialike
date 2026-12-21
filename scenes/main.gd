extends Node2D
## Cena raiz. Concentra:
##  - boot: load do save (se existir) ou tela de seleção de classe (partida nova)
##  - hotkeys de save/load (F5/F9)
##
## A árvore de cena é montada via `main.tscn` (World, Player, HUD, painéis).
## `World` é o mapa atual — o autoload WorldManager troca esse nó ao passar
## por uma escada (MapExit), mantendo Player/HUD/painéis.
## Aqui só ficam comportamentos globais que não cabem em nenhum nó específico.

const CLASS_SELECT_SCENE := preload("res://scenes/ui/class_select.tscn")

func _ready() -> void:
	# Mapa inicial (World = world_town). O WorldManager troca este nó por
	# outro mapa (crypt/cave) via MapExit ou no load do save.
	WorldManager.attach_initial_map.call_deferred()
	# Adiado: precisa do Player/Stats/Inventory/HUD já no _ready deles
	# antes de aplicar classe / estado salvo.
	if SaveSystem.has_save():
		call_deferred("_auto_load")
	else:
		call_deferred("_show_class_select")

func _auto_load() -> void:
	if SaveSystem.load_game():
		EventBus.game_loaded.emit()

func _show_class_select() -> void:
	var panel := CLASS_SELECT_SCENE.instantiate()
	panel.class_chosen.connect(_on_class_chosen)
	add_child(panel)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_class_chosen(class_id: String) -> void:
	GameState.player_class = class_id
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("apply_class"):
		player.apply_class(class_id)
		player.grant_starting_inventory(class_id)
	get_tree().paused = false
	# Devolve ao crosshair customizado (Crosshair node esconde o cursor de
	# novo no próximo _process).
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("save_game"):
		if SaveSystem.save_game():
			EventBus.game_saved.emit()
	elif event.is_action_pressed("load_game"):
		if SaveSystem.load_game():
			EventBus.game_loaded.emit()
