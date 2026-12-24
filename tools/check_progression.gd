extends "res://tools/check_menu_v8.gd"
## Godot --headless --path . --script res://tools/check_progression.gd -- --save-path=<pasta temporária>/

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
	var inv := _player().get_node("Inventory")
	var log := _g("QuestLog")
	var reg := _g("LegendaryRegistry")
	var herb := _main.get_node("World/HerbPickup1")
	_check(herb.visible and log.start_quest("herbal_remedy"), "erva disponível antes da entrega")
	var corpse = load("res://scenes/combat/corpse.tscn").instantiate()
	corpse.mob_id = "slime"
	corpse.loot = [{"item_id":"healing_herb","count":1},{"item_id":"bone","count":1}]
	_main.get_node("World").add_child(corpse)
	inv.add_item("healing_herb", 7)
	_check(log.complete_quest("herbal_remedy"), "entrega com excedente")
	herb._respawn()
	_check(not herb.visible and not inv.has_item("healing_herb"), "sem sobras ou respawn")
	_check(corpse.loot.size() == 1 and corpse.loot[0].item_id == "bone", "limpa apenas a erva no corpo antigo")
	var enemy = load("res://scripts/enemies/enemy.gd").new()
	for mob in ["slime", "blighted_treant"]:
		enemy.enemy_id = mob
		var dropped := false
		for i in 100:
			for entry in enemy.roll_loot():
				dropped = dropped or entry.item_id == "healing_herb"
		_check(not dropped, "sem ervas em " + mob)
	enemy.free()
	# Simula um save antigo com ervas sobrando.
	inv.add_item("healing_herb", 3)
	_check(saves.save_game() and saves.load_game(), "carrega partida antiga")
	await _wait(3)
	_check(not inv.has_item("healing_herb") and not _main.get_node("World/HerbPickup1").visible, "limpeza após carregar")
	inv.deserialize({})
	_check(inv.slots.size() == 20 and not inv.expand_bag(), "sem ouro mantém capacidade inicial")
	inv.add_item("gold_coin", 15000)
	inv.add_item("legend_thornfang", 1)
	_menu().open_tab("inventory")
	await _wait(4)
	var button: Button = _inv_panel()._expand_btn
	button.grab_focus()
	await _pad(JOY_BUTTON_A)
	_check(inv.slots.size() == 20 and inv.gold == 15000, "aguarda confirmação")
	await _pad(JOY_BUTTON_A)
	await _wait(3)
	_check(inv.slots.size() == 30 and inv.gold == 14500, "compra pelo menu")
	await _shot("mochila.png")
	_menu().close()
	for i in 3:
		_check(inv.expand_bag(), "expansão %d" % (i+2))
	_check(inv.slots.size() == 60 and inv.gold == 2000 and not inv.expand_bag(), "capacidade máxima e preços")
	_check(inv.add_item("iron_sword", 59) == 0 and inv.slots[59].item_id == "iron_sword", "último espaço utilizável")
	var chest := _main.get_node("World/ow_valgelo")
	_check(chest.open().is_empty() and not chest.is_opened() and inv.gold == 2000, "mochila cheia mantém tesouro intacto")
	_check(inv.take_from_slot(59) and inv.take_from_slot(58), "libera dois espaços extras")
	var items: Array = chest.open()
	var found := reg.found_ids() as Array
	_check(items.size() == 3 and found.size() == 1 and inv.has_item(found[0]), "lendário de exploração registrado")
	_check(chest.open().is_empty(), "baú único")
	_check(saves.save_game() and saves.load_game(), "salva e carrega mochila e baú")
	await _wait(4)
	_check(inv.slots.size() == 60 and inv.slots[59].has("item_id"), "capacidade e último slot preservados")
	_check(_main.get_node("World/ow_valgelo").is_opened() and reg.found_ids() == found, "tesouro não se repete após carregar")
	for id in ["ow_meteoro", "ow_nucleo"]:
		inv.remove_item("iron_sword", 2)
		_main.get_node("World/" + id).open()
	_check(reg.found_ids().size() == 3 and reg.available("cataclysm").size() == 1, "dois baús dão lendários distintos")
	inv.remove_item("iron_sword", 1)
	var before: int = inv.gold
	_g("EventBus").shop_requested.emit("altarrubra_forja")
	await _wait(3)
	var shop := _main.get_node("ShopPanel")
	for button_node in shop.buy_list.find_children("*", "ItemButton", true, false):
		if button_node.item_id == "altar_blade":
			button_node.grab_focus()
			await _shot("loja.png")
			await _pad(JOY_BUTTON_A)
			break
	_check(inv.has_item("altar_blade") and inv.gold == before - 1695, "compra rara na forja pelo controle")
	shop._close()
	_main.queue_free()
	await _wait(4)
	print("check_progression: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)
