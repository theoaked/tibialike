extends SceneTree
## Checagem da v13 — poções rápidas e barra de ação:
##  - ações `potion_1`/`potion_2` (Q/R, D-pad ←/→) e D-pad fora do movimento;
##  - padrão por efeito (atalho 1 = melhor poção de vida, 2 = de mana);
##  - `set_quick` (só consumível; mesma poção não fica nos dois), `use_quick`
##    gasta 1, cura e respeita a recarga compartilhada;
##  - save/load guarda os atalhos; save antigo cai no padrão;
##  - barra do HUD com os slots Potion1/Potion2 (quantidade e tecla);
##  - inventário: linha "Poção rápida" só com consumível selecionado.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_v13_potions.gd -- --save-path=<tmp>/

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 100000:
		printerr("check_v13_potions: tempo esgotado")
		quit(1)
	if not _started:
		_started = true
		_run.call_deferred()
	return false

func _g(n: String) -> Node:
	return root.get_node("/root/" + n)

func _check(cond: bool, msg: String) -> void:
	if cond:
		_oks += 1
		print("  ok: ", msg)
	else:
		_fails.append(msg)
		printerr("FALHOU: ", msg)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_v13_potions: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	_check_input_map()
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("class_chosen") and c.has_method("_on_chosen"):
			c._on_chosen("mage")
	await _wait(3)
	paused = false
	await _check_quick()
	await _check_ui()
	var inv := _inv()
	var st := _stats()
	for name in ["pine", "tide", "sun", "rime", "altar"]:
		var item: String = name + "_elixir"
		var effect: Dictionary = _g("ItemDB").get_item(item).use_effect
		st.hp = 1
		st.stamina = 0
		st.mana = 0
		inv.add_item(item, 1)
		inv._quick_ready_at = 0
		_check(inv.set_quick(0, item) and inv.use_quick(0), "atalho de " + item)
		_check(st.hp == mini(st.max_hp, 1 + int(effect.get("heal", 0))), "cura de " + item)
		_check(st.mana == minf(st.max_mana, effect.get("mana", 0)), "mana de " + item)
		_check(st.stamina == minf(st.max_stamina, effect.get("stamina", 0)), "vigor de " + item)
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_v13_potions: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _check_input_map() -> void:
	print("=== Input Map")
	for a in ["potion_1", "potion_2"]:
		_check(InputMap.has_action(a), "ação %s existe" % a)
	_check(InputHints.hint("potion_1") == "Q · D<", "potion_1 = Q · D< (%s)" % InputHints.hint("potion_1"))
	_check(InputHints.hint("potion_2") == "R · D>", "potion_2 = R · D> (%s)" % InputHints.hint("potion_2"))
	for a in ["move_up", "move_down", "move_left", "move_right"]:
		var dpad := false
		for e in InputMap.action_get_events(a):
			if e is InputEventJoypadButton:
				dpad = true
		_check(not dpad, "%s sem D-pad (o D-pad é das poções)" % a)

func _inv() -> Node:
	return get_first_node_in_group("player").get_node("Inventory")

func _stats() -> Node:
	return get_first_node_in_group("player").get_node("Stats")

func _check_quick() -> void:
	print("=== atalhos")
	var inv := _inv()
	for i in inv.slots.size():
		inv.slots[i] = {}
	inv.quick = ["", ""] as Array[String]
	inv.add_item("small_health_potion", 2)
	inv.add_item("health_potion", 3)
	inv.add_item("small_mana_potion", 4)
	inv.add_item("stamina_potion", 1)
	inv.add_item("iron_sword", 1)
	_check(inv.quick_item(0) == "health_potion", "padrão do atalho 1 = melhor poção de vida (%s)" % inv.quick_item(0))
	_check(inv.quick_item(1) == "small_mana_potion", "padrão do atalho 2 = poção de mana (%s)" % inv.quick_item(1))
	_check(inv.quick_count(0) == 3, "atalho 1 conta 3")
	_check(not inv.set_quick(0, "iron_sword"), "espada não vai no atalho")
	_check(inv.set_quick(1, "stamina_potion") and inv.quick_item(1) == "stamina_potion", "atalho 2 = Poção de Vigor")
	_check(inv.set_quick(0, "stamina_potion") and inv.quick[0] == "stamina_potion" and inv.quick[1] == "", "mesma poção no atalho 1 sai do 2 (troca)")
	inv.set_quick(0, "")
	inv.set_quick(1, "")
	var st := _stats()
	st.hp = 10
	inv._quick_ready_at = 0.0
	_check(inv.use_quick(0), "Q bebe a poção de vida")
	_check(st.hp > 10 and inv.quick_count(0) == 2, "curou e gastou 1 (hp %d, restam %d)" % [st.hp, inv.quick_count(0)])
	_check(not inv.use_quick(0) and inv.quick_count(0) == 2, "recarga compartilhada segura o 2º gole")
	_check(not inv.use_quick(1) and inv.quick_cooldown() > 0.0, "recarga vale para o atalho 2 também")
	# O inventário usa o relógio real, inclusive quando o jogo está pausado
	# ou o teste usa --fixed-fps e avança mais rápido que o relógio.
	var deadline := Time.get_ticks_msec() + 1100
	while inv.quick_cooldown() > 0.0 and Time.get_ticks_msec() < deadline:
		OS.delay_msec(5)
		await process_frame
	_check(inv.use_quick(1) and inv.quick_count(1) == 3, "depois da recarga o atalho 2 bebe")
	# Ação do Input Map chega no player.
	inv._quick_ready_at = 0.0
	var ev := InputEventAction.new()
	ev.action = "potion_1"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(3)
	_check(inv.quick_count(0) == 1, "ação potion_1 bebe pelo player (restam %d)" % inv.quick_count(0))
	# Save / load.
	inv.set_quick(1, "stamina_potion")
	var ss := _g("SaveSystem")
	_check(ss.save_game(), "save ok")
	inv.set_quick(1, "")
	_check(ss.load_game(), "load ok")
	await _wait(3)
	_check(_inv().quick[1] == "stamina_potion", "load restaurou o atalho 2 (%s)" % _inv().quick[1])
	_inv().deserialize({"slots": [], "gold": 0})
	_check(_inv().quick[0] == "" and _inv().quick[1] == "", "save antigo sem atalhos = padrão")

func _check_ui() -> void:
	print("=== HUD e inventário")
	var inv := _inv()
	inv.add_item("health_potion", 2)
	inv.add_item("mana_potion", 1)
	await _wait(3)
	var bar: Node = _main.get_node("HUD/Root/SpellBar")
	var p1: Control = bar.get_node_or_null("Potion1")
	var p2: Control = bar.get_node_or_null("Potion2")
	_check(p1 != null and p2 != null, "barra tem os slots de poção")
	if p1:
		_check((p1.get_node("Face/Count") as Label).text == "2", "slot 1 mostra a quantidade (%s)" % (p1.get_node("Face/Count") as Label).text)
		_check((p1.get_node("Face/Key") as Label).text == "Q", "slot 1 mostra a tecla Q")
		_check(String(p1.tooltip_text).contains("Poção de Cura"), "tooltip do slot 1 nomeia a poção")
	var ip: Node = _main.get_node("InventoryPanel")
	ip.open()
	await _wait(3)
	var row: Control = ip.get("_quick_row")
	for i in inv.slots.size():
		if not inv.slots[i].is_empty() and String(inv.slots[i]["item_id"]) == "mana_potion":
			ip._select_bag(i, "bag:%d" % i)
	await _wait(2)
	_check(row.visible, "linha Poção rápida aparece com poção selecionada")
	ip.set_selected_quick(0)
	_check(inv.quick[0] == "mana_potion", "botão Atalho 1 define a poção")
	var btn: Button = ip.get("_quick_btns")[0]
	_check(btn.text.begins_with("✓"), "botão do atalho em uso aparece marcado (%s)" % btn.text)
	inv.add_item("iron_sword", 1)
	await _wait(2)
	for i in inv.slots.size():
		if not inv.slots[i].is_empty() and String(inv.slots[i]["item_id"]) == "iron_sword":
			ip._select_bag(i, "bag:%d" % i)
	await _wait(2)
	_check(not row.visible, "linha some com equipável selecionado")
	ip.close()
	await _wait(2)
