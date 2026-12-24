extends "res://tools/check_menu_v8.gd"
## Godot --headless --path . --script res://tools/check_quests.gd -- --save-path=<pasta temporária>/

func _run() -> void:
	var saves := _g("SaveSystem")
	if saves.is_default_path():
		printerr("Informe --save-path em uma pasta temporária.")
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.trim_prefix("--shots=")
	await _new_game("knight")
	var journal := _g("QuestLog")
	var db := _g("QuestDB")
	var panel := _main.get_node("DialoguePanel")
	var target = load("res://scenes/ui/quest_target.gd")
	var seen := {}
	var bosses := {}
	for npc in get_nodes_in_group("npc"):
		var page: Dictionary = _g("DialogueDB").get_dialogue(npc.dialogue_id)
		_check(not page.is_empty() and not seen.has(npc.npc_id), "NPC com diálogo e id único: " + npc.npc_id)
		seen[npc.npc_id] = true
		if not page.has("quest"):
			continue
		var id: String = page.quest
		var q: Dictionary = db.get_quest(id)
		_check(journal.is_available(id) and q.giver_npc_id == npc.npc_id, "oferta: " + id)
		npc.interact(_player())
		_check(panel.visible and panel.lines_label.text.contains(q.description), "objetivo: " + id)
		if id == "seamstress_thread":
			await _shot("quest_offer.png")
		panel.choices_box.get_child(0).pressed.emit()
		_check(not panel.visible and journal.get_status_string(id) == "active", "aceite: " + id)
		var dest: Dictionary = target.find_target(self, id, npc.global_position)
		if q.has("marker_map"):
			_check(dest.get("kind") == "exit" and dest.node.target_map == q.marker_map, "entrada: " + id)
			bosses[id] = q.marker_map
		else:
			_check(dest.get("kind") == "spawner", "fonte de itens ou inimigos: " + id)
		npc.interact(_player())
		_check(panel.lines_label.text.contains(journal.describe_progress(id)), "progresso: " + id)
		panel._close()
	_check(seen.size() == 100 and journal.get_active_ids().size() == 30 and bosses.size() == 11, "totais")
	await _wait(3)
	_menu().open_tab("quests")
	await _wait(4)
	var tab: Node = _menu().get_provider("quests")
	var selected: String = tab.quest_ids().back()
	tab._list.get_child(-1).grab_focus()
	await _wait(2)
	_pad(JOY_BUTTON_A)
	await _wait(5)
	_check(journal.get_active_id() == selected and tab._selected == selected, "destaque com controle")
	_check(tab._body.text.contains(db.get_quest(selected).return_to), "local de entrega no diário")
	await _shot("quest_journal.png")
	_menu().close()
	await _wait(3)
	_check(saves.save_game() and saves.load_game(), "save e load com 30 missões")
	await _wait(4)
	_check(journal.get_active_id() == selected and journal.get_active_ids().size() == 30, "destaque salvo")
	await _shot("quest_hud.png")
	var wm := _g("WorldManager")
	for id in bosses:
		wm.load_map_now(bosses[id])
		await _wait(2)
		var dest: Dictionary = target.find_target(self, id, _player().global_position)
		_check(dest.get("kind") == "spawner" and dest.node.mob_id == db.get_quest(id).objective.target, "chefe: " + id)
	wm.load_map_now("overworld")
	await _wait(4)
	var inv := _player().get_node("Inventory")
	var stats := _player().get_node("Stats")
	var base_xp := 0
	var enemy = load("res://scripts/enemies/enemy.gd").new()
	for id in journal.get_active_ids():
		var q: Dictionary = db.get_quest(id)
		var obj: Dictionary = q.objective
		var count := int(obj.count)
		if obj.type == "collect":
			inv.add_item(obj.target, count)
			_check(journal.get_status_string(id) == "completable", "coleta: " + id)
			inv.remove_item(obj.target, 1)
			_check(journal.get_status_string(id) == "active", "venda antes da entrega: " + id)
			inv.add_item(obj.target, 2)
		else:
			enemy.enemy_id = obj.target
			for i in count:
				_g("EventBus").enemy_killed.emit(enemy, 0)
		var dest: Dictionary = target.find_target(self, id, _player().global_position)
		_check(dest.get("kind") == "npc" and dest.node.npc_id == q.giver_npc_id, "retorno: " + id)
		if dest.get("kind") != "npc":
			continue
		var gold: int = inv.gold
		dest.node.interact(_player())
		panel.choices_box.get_child(0).pressed.emit()
		_check(journal.get_status_string(id) == "completed" and not journal.complete_quest(id), "entrega única: " + id)
		_check(inv.gold == gold + int(q.reward.gold), "pagamento: " + id)
		base_xp += int(q.reward.xp)
		_check(panel.lines_label.text == _g("DialogueDB").get_dialogue(dest.node.dialogue_id).thanks, "agradecimento: " + id)
		if obj.type == "collect":
			_check(inv.count_item(obj.target) == 1, "excedente preservado: " + id)
		panel._close()
	enemy.free()
	var gained_xp: int = stats.xp
	for level in range(1, stats.level):
		gained_xp += stats.xp_for_level(level)
	_check(gained_xp == floori(base_xp * _g("GameOptions").xp_multiplier), "XP total ajustado pela taxa")
	_check(journal.get_active_ids().is_empty(), "todos os pedidos entregues")
	saves.delete_save()
	_main.queue_free()
	await _wait(4)
	print("check_quests: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)
