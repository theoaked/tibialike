extends "res://tools/check_menu_v8.gd"
## Godot --headless --path . --script res://tools/check_rings.gd -- --save-path=<pasta temporária>/

func _choose(id: String, button := JOY_BUTTON_A) -> void:
	var row := _row_for(_inv_panel(), id)
	_check(row != null, "linha de " + id)
	if row:
		row.grab_focus()
		await _wait(3)
		await _pad(button)
		await _wait(4)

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
	_g("GameAudio").stop_all()
	var db := _g("ItemDB")
	var inv := _player().get_node("Inventory")
	var eq := _player().get_node("Equipment")
	var stats := _player().get_node("Stats")
	var spells := _player().get_node("SpellCaster")
	var perks := _g("PerkSystem")
	var original: Dictionary = eq.serialize()
	original.slots.erase("ring")
	original.slots.erase("ring2")
	eq.deserialize(original)
	_check(eq.get_item("ring") == "" and eq.get_item("ring2") == "", "save anterior com nove slots")
	var sources := {}
	for shop in _g("ShopDB")._shops.keys():
		for row in _g("ShopDB").get_shop(shop).stock:
			sources[row.item_id] = true
	var chests: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/chests.json"))
	for chest in chests.values():
		for row in chest.get("items", []):
			sources[row.item_id] = true
	var drops: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/loot_tiers.json"))
	var pools := {}
	for tier in drops.tiers.values():
		for row in tier.items:
			if row.weight > 0:
				pools[row.item_id] = true
	var total := 0
	var actives := 0
	for id in db.all_ids():
		if db.get_item(id).get("type") != "ring":
			continue
		total += 1
		var icon := load("res://assets/sprites/items/%s.png" % id) as Texture2D
		_check(icon and icon.get_size() == Vector2(32,32), "ícone: " + id)
		_check(sources.has(id) and pools.has(id), "origem garantida e drop: " + id)
		_check(eq.can_equip(id) and not db.get_item(id).stack, "anel equipável: " + id)
		_check(not db.get_effects(id).is_empty() and db.get_effects(id)[0].type == "passive", "bônus: " + id)
		for spell in db.get_equip(id).get("grants_spells", []):
			actives += 1
			_check(_g("SpellDB").has_spell(spell) and db.describe(id).contains(_g("SpellDB").get_spell(spell).name), "ativa: " + id)
	_check(total >= 16 and actives == 2, "variedade e raridade das ativas")
	_check(db.describe("ring_void").contains("3,5%") and db.describe("ring_elm").contains("0,35/s"), "precisão dos bônus")
	var hp: int = stats.max_hp
	var mana: float = stats.max_mana
	var def: int = stats.defense
	for id in ["ring_clay", "ring_ice", "ring_oasis", "ring_void", "ring_ash", "ring_lotus", "ring_comet"]:
		inv.add_item(id, 1)
	var panel := _inv_panel()
	_menu().open_tab("inventory")
	await _wait(5)
	await _choose("ring_clay")
	await _choose("ring_ice")
	_check(eq.get_item("ring") == "ring_clay" and eq.get_item("ring2") == "ring_ice", "A usa os espaços livres em ordem")
	_check(stats.max_hp == hp + 16 and stats.max_mana == mana + 16 and stats.defense == def, "passivos dos dois anéis")
	_check(spells.knows_spell("frost_nova") and perks.known_spells().has("frost_nova"), "ativa disponível na barra")
	_check(panel._equip_buttons.ring.icon and panel._equip_buttons.ring2.icon, "ícones equipados")
	_row_for(panel, "ring_oasis").grab_focus()
	await _wait(5)
	var text: String = db.compare_bbcode("ring_oasis", eq)
	_check(text.contains("Anel 1") and text.contains("Anel 2"), "comparação com os dois anéis")
	await _shot("rings.png")
	await _choose("ring_oasis", JOY_BUTTON_RIGHT_STICK)
	_check(eq.get_item("ring") == "ring_clay" and eq.get_item("ring2") == "ring_oasis" and inv.has_item("ring_ice"), "R3 substitui o segundo anel")
	_check(not spells.knows_spell("frost_nova") and spells.knows_spell("renew"), "troca da ativa")
	panel._equip_buttons.ring.grab_focus()
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check(panel._equip_buttons.ring2.has_focus(), "direcional alterna os anéis")
	await _pad(JOY_BUTTON_A)
	_check(eq.get_item("ring2").is_empty() and not perks.known_spells().has("renew"), "A desequipa e remove a ativa")
	await _choose("ring_ice")
	_menu().close()
	await _wait(3)
	_check(saves.save_game() and saves.load_game(), "salva e carrega os anéis")
	await _wait(4)
	_check(eq.get_item("ring") == "ring_clay" and eq.get_item("ring2") == "ring_ice", "dois anéis no save")
	_check(stats.max_hp == hp + 16 and stats.max_mana == mana + 16, "passivos não duplicam no load")
	_check(spells.knows_spell("frost_nova"), "ativa persiste no save")
	stats.mana = stats.max_mana
	var slot: int = spells.loadout.find("frost_nova")
	_check(slot >= 0 and spells.cast(slot) and spells.get_cooldown(slot) > 0.0, "lança magia concedida pelo anel")
	await _wait(70)
	var before: float = stats.get_mod("cooldown_reduction_pct")
	for i in inv.slots.size():
		if inv.slots[i].get("item_id") == "ring_void":
			_check(eq.equip_from_inventory(i), "troca do primeiro anel")
			break
	_check(is_equal_approx(stats.get_mod("cooldown_reduction_pct"), before + .035), "passivo de recarga")
	_check(eq.get_item("ring2") == "ring_ice" and inv.has_item("ring_clay"), "troca preserva o segundo anel")
	_check(inv.add_item("ring_ice", 1) == 0, "outra cópia do anel ativo")
	for i in inv.slots.size():
		if inv.slots[i].get("item_id") == "ring_ice":
			_check(eq.equip_from_inventory(i), "dois anéis do mesmo tipo")
			break
	_check(stats.max_mana == mana + 32 and eq.granted_spells().count("frost_nova") == 1, "passivos somam, ativa não duplica")
	_check(eq.unequip("ring") and spells.knows_spell("frost_nova"), "mantém a magia do anel remanescente")
	eq.deserialize(original)
	_check(stats.max_hp == hp and stats.max_mana == mana and eq.granted_spells().is_empty(), "save antigo sem passivos residuais")
	saves.delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_rings: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)
