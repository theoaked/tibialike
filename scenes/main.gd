extends Node2D
## Cena raiz. Concentra:
##  - hotkeys de save/load (F5/F9)
##  - auto-load no boot se existir save
##
## A árvore de cena é montada via `main.tscn` (World, Player, HUD, painéis).
## Aqui só ficam comportamentos globais que não cabem em nenhum nó específico.

func _ready() -> void:
	# Auto-load adiado: precisa do Player/Stats/Inventory/HUD já no _ready
	# deles antes de aplicar o estado salvo.
	if SaveSystem.has_save():
		call_deferred("_auto_load")

func _auto_load() -> void:
	if SaveSystem.load_game():
		EventBus.game_loaded.emit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("save_game"):
		if SaveSystem.save_game():
			EventBus.game_saved.emit()
	elif event.is_action_pressed("load_game"):
		if SaveSystem.load_game():
			EventBus.game_loaded.emit()
