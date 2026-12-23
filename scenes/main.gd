extends Node2D
## Cena raiz. Concentra:
##  - boot: load do save (se existir) ou criação de personagem (partida nova;
##    v9: distribuir pontos de skill + aparência — scenes/ui/class_select)
##  - hotkeys de save/load (F5/F9)
##
## A árvore de cena é montada via `main.tscn` (World, Player, HUD, painéis).
## `World` é o mapa atual — o autoload WorldManager troca esse nó ao passar
## por uma escada (MapExit), mantendo Player/HUD/painéis.
## Aqui só ficam comportamentos globais que não cabem em nenhum nó específico.

const CLASS_SELECT_SCENE := preload("res://scenes/ui/class_select.tscn")
const DEBUG_PATH := "res://data/debug.json"

func _ready() -> void:
	# Mapa inicial (World = world_overworld). O WorldManager troca este nó por
	# outro mapa (crypt/cave) via MapExit ou no load do save.
	EventBus.map_changed.connect(_sync_depth_order)
	WorldManager.attach_initial_map.call_deferred()
	# Adiado: precisa do Player/Stats/Inventory/HUD já no _ready deles
	# antes de aplicar classe / estado salvo.
	if SaveSystem.has_save():
		call_deferred("_auto_load")
	else:
		call_deferred("_show_class_select")

func _sync_depth_order(_map_id: String) -> void:
	# Player e World são irmãos. Só o pai comum pode ordenar o jogador
	# entre as fileiras de árvores, construções e NPCs do mapa atual.
	y_sort_enabled = $World.y_sort_enabled

func _auto_load() -> void:
	if SaveSystem.load_game():
		EventBus.game_loaded.emit()

func _show_class_select() -> void:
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
		var dbg := _debug_config()
		if dbg.get("enabled", false):
			_grant_debug(player, int(dbg.get("start_gold", 0)), int(dbg.get("start_perk_points", 0)))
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
	elif event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_F10:
		var dbg := _debug_config()
		var player := get_tree().get_first_node_in_group("player")
		if dbg.get("enabled", false) and player:
			_grant_debug(player, int(dbg.get("f10_gold", 0)), int(dbg.get("f10_perk_points", 0)))
	elif event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_F11:
		var dbg := _debug_config()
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
			DebugMode.godmode = not DebugMode.godmode
			EventBus.toast_requested.emit("Godmode %s" % ("LIGADO: imortal e mata com 1 golpe" if DebugMode.godmode else "desligado"))

# --- Modo de teste (data/debug.json) ------------------------------------------

## Lê data/debug.json. Arquivo ausente/inválido = modo de teste desligado.
func _debug_config() -> Dictionary:
	var f := FileAccess.open(DEBUG_PATH, FileAccess.READ)
	if f == null:
		return {}
	var data: Variant = JSON.parse_string(f.get_as_text())
	return data if data is Dictionary else {}

## Dá ouro (via item "gold_coin", como o loot) e pontos de talento ao player.
## (Pontos de skill de teste: F11 sobe níveis, que dão 1 ponto de skill cada.)
func _grant_debug(player: Node, gold: int, perk_points: int) -> void:
	if gold > 0 and "inventory" in player:
		player.inventory.add_item("gold_coin", gold)
	if perk_points > 0:
		PerkSystem.points += perk_points
		PerkSystem.points_changed.emit(PerkSystem.points)
	EventBus.toast_requested.emit("Modo de teste: +%d ouro, +%d pontos de talento" % [gold, perk_points])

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
## mesmo caminho de quem upa caçando (máximos sobem, barras enchem, 1 ponto
## de talento por nível). Retorna o level novo.
func debug_add_levels(player: Node, n: int) -> int:
	var stats := player.get_node_or_null("Stats") as Stats
	if stats == null or n <= 0:
		return stats.level if stats else 0
	var need := stats.xp_to_next_level() - stats.xp
	for i in range(1, n):
		need += (stats.level + i) * 100
	stats.add_xp(need)
	EventBus.toast_requested.emit("Modo de teste: +%d níveis — agora você é nível %d" % [n, stats.level])
	return stats.level
