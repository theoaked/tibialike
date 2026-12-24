extends Node2D
## Cena raiz. Concentra:
##  - entrada pelo menu inicial ou execução direta da cena
##  - hotkeys de save/load (F5/F9)
##
## A árvore de cena é montada via `main.tscn` (World, Player, HUD, painéis).
## `World` é o mapa atual — o autoload WorldManager troca esse nó ao passar
## por uma escada (MapExit), mantendo Player/HUD/painéis.
## Aqui só ficam comportamentos globais que não cabem em nenhum nó específico.

const CLASS_SELECT_SCENE := preload("res://scenes/ui/class_select.tscn")
const SAVE_MENU := preload("res://scenes/ui/save_menu.gd")

# -1 mantém a execução direta da cena no editor e nas ferramentas.
var start_slot := -1
var initial_save := {}
var _menu := SAVE_MENU.new()

func _enter_tree() -> void:
	if start_slot < 0:
		return
	# Os autoloads sobrevivem à troca de cena. Limpar antes de criar os
	# filhos evita carregar o progresso da última partida no mundo novo.
	SaveSystem.active_slot = 0
	GameState.player_class = ""
	GameState.quest_flags.clear()
	GameState.set_appearance({})
	PerkSystem.reset_state()
	QuestLog.deserialize({})
	WorldManager.clear_progress()
	LegendaryRegistry.reset()
	MapFog.reset()

func _ready() -> void:
	# Mapa inicial (World = world_overworld). O WorldManager troca este nó por
	# outro mapa (crypt/cave) via MapExit ou no load do save.
	EventBus.map_changed.connect(_sync_depth_order)
	WorldManager.attach_initial_map.call_deferred()
	# Adiado: precisa do Player/Stats/Inventory/HUD já no _ready deles
	# antes de aplicar classe / estado salvo.
	_menu.name = "SaveMenu"
	add_child(_menu)
	if start_slot > 0 or (start_slot < 0 and SaveSystem.has_save()):
		call_deferred("_auto_load")
	else:
		call_deferred("_show_class_select")

func _sync_depth_order(_map_id: String) -> void:
	# Player e World são irmãos. Só o pai comum pode ordenar o jogador
	# entre as fileiras de árvores, construções e NPCs do mapa atual.
	y_sort_enabled = $World.y_sort_enabled

func _auto_load() -> void:
	var ok := SaveSystem.restore_game(initial_save, start_slot) if start_slot > 0 else SaveSystem.load_game()
	initial_save = {}
	if ok:
		get_tree().paused = false
		EventBus.game_loaded.emit()
	else:
		get_tree().change_scene_to_file("res://scenes/ui/start_menu.tscn")

func _show_class_select() -> void:
	SaveSystem.active_slot = 0
	var panel := CLASS_SELECT_SCENE.instantiate()
	panel.character_created.connect(_on_character_created)
	add_child(panel)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## v9: personagem criado com a distribuição `skills` ({skill_id: pontos}).
## O Player aplica a base, as skills, o arquétipo e o kit inicial.
func _on_character_created(skills: Dictionary) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("start_new_character"):
		player.start_new_character(skills)
	get_tree().paused = false

func _unhandled_input(event: InputEvent) -> void:
	if WorldManager.is_changing():
		return
	if event is InputEventKey and event.is_action_pressed("ui_cancel"):
		_menu.open_pause()
	elif event.is_action_pressed("save_game"):
		if SaveSystem.active_slot == 0:
			_menu.open_slots(true)
		elif SaveSystem.save_game(SaveSystem.active_slot):
			EventBus.game_saved.emit()
		else:
			EventBus.toast_requested.emit("Não foi possível salvar o jogo.")
	elif event.is_action_pressed("load_game"):
		if SaveSystem.active_slot == 0:
			_menu.open_slots(false)
		elif SaveSystem.load_game(SaveSystem.active_slot):
			EventBus.game_loaded.emit()
		else:
			EventBus.toast_requested.emit("Não foi possível carregar a partida.")
	elif event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_F10:
		var dbg := DebugMode.config()
		var player := get_tree().get_first_node_in_group("player")
		if dbg.get("enabled", false) and player:
			var gold := int(dbg.get("f10_gold", 0))
			var points := int(dbg.get("f10_perk_points", 0))
			debug_grant(player, gold, points)
			EventBus.toast_requested.emit("Modo de teste: +%d ouro, +%d pontos de talento" % [gold, points])
	elif event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_F11:
		var dbg := DebugMode.config()
		var player := get_tree().get_first_node_in_group("player")
		if dbg.get("enabled", false) and player:
			debug_add_levels(player, int(dbg.get("f11_levels", 0)))
	elif event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_F8:
		var player := get_tree().get_first_node_in_group("player")
		if DebugMode.enabled() and player:
			debug_grant_legendaries(player)
	elif event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_F12:
		if DebugMode.enabled():
			DebugMode.toggle_godmode()
			EventBus.toast_requested.emit("Godmode %s" % ("LIGADO: imortal e mata com 1 golpe" if DebugMode.godmode else "desligado"))

# --- Modo de teste (data/debug.json) ------------------------------------------

func debug_grant(player: Node, gold: int, perk_points: int, skill_points := 0) -> void:
	if gold > 0 and "inventory" in player:
		player.inventory.add_item("gold_coin", gold)
	if perk_points > 0:
		PerkSystem.points += perk_points
		PerkSystem.points_changed.emit(PerkSystem.points)
	if skill_points > 0:
		var stats := player.get_node("Stats") as Stats
		stats.skill_points += skill_points
		stats.skills_changed.emit()

## F8 (v7 parte 5): põe na mochila os lendários que o player ainda não tem
## (inventário ou equipados) e marca todos como encontrados. Apertar de
## novo não duplica. Retorna quantos foram entregues.
func debug_grant_legendaries(player: Node) -> int:
	var inv := player.get_node_or_null("Inventory") as Inventory
	var eq := player.get_node_or_null("Equipment")
	if inv == null:
		return 0
	var given := 0
	var full := false
	for id in ItemDB.legendaries():
		var owned := inv.has_item(id)
		if not owned and eq:
			for slot in Equipment.SLOTS:
				if String(eq.get_item(slot)) == id:
					owned = true
		if not owned:
			if inv.add_item(id, 1) > 0:
				full = true
				continue
			given += 1
		LegendaryRegistry.mark_found(id)
	var msg := "Modo de teste: +%d lendários na mochila" % given if given > 0 else "Modo de teste: você já tem todos os lendários"
	EventBus.toast_requested.emit(msg + (" (mochila cheia: faltou espaço)" if full else ""))
	return given

## F11 (v7): sobe `n` níveis do player dando exatamente o XP que falta —
## mesmo caminho de quem upa caçando, independente do multiplicador.
func debug_add_levels(player: Node, n: int) -> int:
	var stats := player.get_node_or_null("Stats") as Stats
	if stats == null or n <= 0:
		return stats.level if stats else 0
	var need := stats.xp_to_next_level() - stats.xp
	for i in range(1, n):
		need += Stats.xp_for_level(stats.level + i)
	stats.add_xp(need)
	EventBus.toast_requested.emit("Modo de teste: +%d níveis — agora você é nível %d" % [n, stats.level])
	return stats.level
