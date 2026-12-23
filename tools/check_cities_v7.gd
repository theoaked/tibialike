extends SceneTree
## Checagem da rodada v7 / parte 5 (Agente C) — vida nas cidades:
##  - cada cidade/vilarejo do overworld tem os NPCs previstos em
##    data/world_layout.json (`npcs`), num tile andável, dentro da zona
##    segura, com diálogo, aparência (sheet nativa) e loja válidos; a Ruína
##    de Valgelo continua sem NPCs;
##  - cada loja abre, compra e vende; cidades de bioma alto vendem itens
##    melhores;
##  - viagem (scripts/world/travel.gd): carroça e barco cobram por
##    distância, recusam destino não visitado (menos o `always_open` do
##    barco), recusam sem ouro e levam a um tile livre; menu de destinos no
##    DialoguePanel;
##  - venda de lendário pede confirmação (cancelar mantém, confirmar vende);
##  - F8 (modo de teste) põe os 15 lendários na mochila uma vez só.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_cities_v7.gd -- --save-path=<tmp>/
##   (sem --headless, com `--shots=<pasta>`: screenshots de 2 cidades, da loja
##    e do diálogo de viagem)
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

const LAYOUT := "res://data/world_layout.json"
## NPCs previstos por lugar (mínimo): cidades 6 (Porto 7), vilarejos 2–3.
const CITY_MIN := {"altarrubra": 6, "porto_bruma": 7, "solmorto": 6, "fortefrio": 6}

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _shots := ""
var _layout: Dictionary
var _toasts: Array[String] = []
## Scripts com class_name que usam autoloads: load() em runtime.
var _Travel: Script
var _Debug: Script

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 200000:
		printerr("check_cities_v7: tempo esgotado")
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
	else:
		_fails.append(msg)
		printerr("FALHOU: ", msg)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _shot(file: String) -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	await _wait(6)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(_shots.path_join(file))
	print("screenshot: ", _shots.path_join(file))

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_cities_v7: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	_Travel = load("res://scripts/world/travel.gd")
	_Debug = load("res://scripts/globals/debug_mode.gd")
	_layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	_g("EventBus").toast_requested.connect(func(m: String) -> void: _toasts.append(m))
	await _new_game()
	_Debug.godmode = true
	_check_npcs()
	await _check_shops()
	await _check_legendary_confirm()
	await _check_travel()
	await _check_f8()
	await _screens()
	_Debug.godmode = false
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_cities_v7: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# ---------------------------------------------------------------- jogo

func _new_game() -> void:
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	paused = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("class_chosen") and c.has_method("_on_chosen"):
			c._on_chosen("knight")
	await _wait(3)
	paused = false

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _inv() -> Node:
	return _player().get_node("Inventory")

func _world() -> Node:
	return _main.get_node("World")

func _cell(n: Node2D) -> Vector2i:
	return Vector2i(floori(n.global_position.x / 32.0), floori(n.global_position.y / 32.0))

## O tile (chão + objetos) da célula não tem colisão (ignora criaturas/NPCs).
func _tile_free(cell: Vector2i) -> bool:
	var tiles := _world().get_node_or_null("OverworldTiles")
	if tiles == null:
		return false
	var ground := tiles.get_node("Ground") as TileMapLayer
	if ground.get_cell_source_id(cell) < 0:
		return false
	for layer: TileMapLayer in [ground, tiles.get_node("Objects") as TileMapLayer]:
		var td := layer.get_cell_tile_data(cell)
		if td != null and layer.tile_set.get_physics_layers_count() > 0 and td.get_collision_polygons_count(0) > 0:
			return false
	return true

func _clear_inventory() -> void:
	var inv: Node = _inv()
	for i in inv.slots.size():
		inv.slots[i] = {}
	inv.gold = 0
	inv.changed.emit()

func _teleport(cell: Vector2i) -> void:
	_Debug.teleport_player(self, cell)
	await _wait(4)

# ---------------------------------------------------------------- NPCs

func _settlement_rect(s: Dictionary) -> Rect2i:
	var c := Vector2i(int(s["cell"][0]), int(s["cell"][1]))
	if bool(s.get("town_block", false)):
		return Rect2i(Vector2i(-20, -11), Vector2i(40, 22))
	var half := Vector2i(18, 14) if String(s["type"]) in ["city", "port"] else (Vector2i(17, 14) if String(s["type"]) == "ruin" else Vector2i(11, 9))
	return Rect2i(c - half, half * 2 + Vector2i.ONE)

func _check_npcs() -> void:
	var wr: Node = _g("WorldRegions")
	var appearance: Script = load("res://scripts/visual/lpc_appearance.gd")
	var npcs: Dictionary = _layout.get("npcs", {})
	var by_id := {}
	for n in get_nodes_in_group("npc"):
		by_id[String(n.get("npc_id"))] = n
	var total := 0
	for s: Dictionary in _layout["settlements"]:
		var sid := String(s["id"])
		var list: Array = npcs.get(sid, [])
		var rect := _settlement_rect(s)
		var kind := String(s["type"])
		if kind == "ruin":
			_check(list.is_empty(), "%s: ruína sem NPCs no layout" % sid)
			var inside := 0
			for n: Node2D in get_nodes_in_group("npc"):
				if rect.has_point(_cell(n)):
					inside += 1
			_check(inside == 0, "%s: ruína sem NPCs no mapa (%d)" % [sid, inside])
			continue
		if sid == "bastiao":
			_check(list.size() >= 1, "bastiao: cocheiro no layout")
		elif kind == "village":
			_check(list.size() >= 2 and list.size() <= 3, "%s: 2–3 NPCs no vilarejo (%d)" % [sid, list.size()])
		else:
			_check(list.size() >= int(CITY_MIN.get(sid, 6)), "%s: %d NPCs (mínimo %d)" % [sid, list.size(), CITY_MIN.get(sid, 6)])
		var roles := {"shop": 0, "travel": 0}
		for e: Dictionary in list:
			total += 1
			var id := String(e["id"])
			var n := by_id.get(id) as Node2D
			_check(n != null, "%s: NPC %s existe no overworld" % [sid, id])
			if n == null:
				continue
			var cell := _cell(n)
			_check(n.global_position == Vector2(cell * 32) + Vector2(16, 16), "%s: %s no centro do tile" % [sid, id])
			_check(_tile_free(cell), "%s: %s em tile andável (%s)" % [sid, id, cell])
			_check(rect.has_point(cell), "%s: %s dentro do lugar (%s)" % [sid, id, cell])
			_check(wr.is_safe(wr.region_at("overworld", cell)), "%s: %s na zona segura (%s)" % [sid, id, cell])
			var free_n := 0
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if _g("Grid").is_walkable(cell + d):
					free_n += 1
			_check(free_n >= 1, "%s: dá para chegar perto de %s" % [sid, id])
			_check(String(n.get("npc_name")) == String(e["name"]), "%s: nome de %s" % [sid, id])
			_check(_g("DialogueDB").has_dialogue(String(n.get("dialogue_id"))), "%s: diálogo de %s" % [sid, id])
			var ap: Dictionary = appearance.entry("npcs", id)
			var layers: Array = ap.get("layers", [])
			_check(bool(ap.get("native", false)) and layers.size() == 1 and ResourceLoader.exists("res://assets/chars/%s.png" % layers[0]),
				"%s: aparência nativa de %s" % [sid, id])
			var shop := String(n.get("shop_id"))
			if not shop.is_empty():
				roles["shop"] += 1
				_check(_g("ShopDB").has_shop(shop), "%s: loja %s existe" % [sid, shop])
				var d: Dictionary = _g("DialogueDB").get_dialogue(String(n.get("dialogue_id")))
				var opens := false
				for c: Dictionary in d.get("choices", []):
					opens = opens or (String(c.get("action")) == "open_shop" and String(c.get("shop_id", "")) == shop)
				_check(opens, "%s: diálogo de %s abre a loja" % [sid, id])
			if e.has("travel"):
				roles["travel"] += 1
				_check(String(n.get_meta("travel_net", "")) == String(e["travel"]) and String(n.get_meta("travel_stop", "")) == sid,
					"%s: %s é parada de %s" % [sid, id, e["travel"]])
				var a: Vector2i = n.get_meta("arrive_cell", Vector2i(-1, -1))
				_check(_g("Grid").is_walkable(a) and wr.is_safe(wr.region_at("overworld", a)), "%s: chegada de %s andável e segura (%s)" % [sid, id, a])
		if kind in ["city", "port"] and sid != "bastiao":  # Bastião: lojas da v6 no TOWN_NODES
			_check(roles["shop"] >= 2, "%s: ferreiro + poções/magia (%d lojas)" % [sid, roles["shop"]])
			_check(roles["travel"] >= 1, "%s: cocheiro" % sid)
		elif kind == "village":
			_check(roles["shop"] >= 1, "%s: mercador" % sid)
	# Desembarques do barco.
	for l: Dictionary in _layout["travel"]["landings"]:
		var n := by_id.get(String(l["npc"]["id"])) as Node2D
		_check(n != null and String(n.get_meta("travel_stop", "")) == String(l["id"]), "desembarque %s com barqueiro" % l["id"])
		if n:
			_check(_tile_free(_cell(n)), "desembarque %s em tile andável" % l["id"])
	print("  NPCs novos conferidos: %d" % total)

# ---------------------------------------------------------------- lojas

func _shop_panel() -> Node:
	return _main.get_node("ShopPanel")

func _check_shops() -> void:
	var panel := _shop_panel()
	var ids := {}
	for sid: String in _layout["npcs"].keys():
		if sid.begins_with("_"):
			continue
		for e: Dictionary in _layout["npcs"][sid]:
			if e.has("shop"):
				ids[String(e["shop"])] = true
	_check(ids.size() >= 12, "lojas novas: %d (esperado 12)" % ids.size())
	for shop_id: String in ids.keys():
		var data: Dictionary = _g("ShopDB").get_shop(shop_id)
		for st: Dictionary in data.get("stock", []):
			_check(_g("ItemDB").has_item(String(st["item_id"])), "%s: item %s existe" % [shop_id, st["item_id"]])
		_clear_inventory()
		_inv().add_item("gold_coin", 50000)
		_g("EventBus").shop_requested.emit(shop_id)
		await _wait(2)
		_check(panel.visible, "%s: loja abre" % shop_id)
		var stock: Array = data.get("stock", [])
		var item_id := String(stock[-1]["item_id"])
		var price := int(stock[-1]["price"])
		var g0: int = _inv().gold
		panel._on_buy_pressed(item_id, price)
		await _wait(2)
		_check(_inv().gold == g0 - price and _inv().has_item(item_id), "%s: comprou %s por %d" % [shop_id, item_id, price])
		var unit: int = _g("ItemDB").sell_price(item_id, float(data.get("sell_price_ratio", 0.5)))
		var g1: int = _inv().gold
		panel._on_sell_pressed(item_id, unit)
		await _wait(2)
		_check(_inv().gold == g1 + unit and not _inv().has_item(item_id), "%s: vendeu %s por %d" % [shop_id, item_id, unit])
		panel._close()
		await _wait(1)
	# Bioma alto = itens melhores (maior preço de estoque das forjas).
	var mx := func(id: String) -> int:
		var m := 0
		for st: Dictionary in _g("ShopDB").get_shop(id).get("stock", []):
			m = maxi(m, int(st["price"]))
		return m
	_check(mx.call("fortefrio_forja") >= mx.call("solmorto_forja") and mx.call("solmorto_forja") > mx.call("altarrubra_forja")
		and mx.call("altarrubra_forja") > mx.call("vila_floresta"), "forjas: neve ≥ deserto > planícies > vilarejo da floresta")

func _check_legendary_confirm() -> void:
	var panel := _shop_panel()
	_clear_inventory()
	var leg := "legend_thornfang"
	_inv().add_item(leg, 1)
	_g("EventBus").shop_requested.emit("altarrubra_forja")
	await _wait(2)
	var unit: int = _g("ItemDB").sell_price(leg, 0.5)
	panel._on_sell_pressed(leg, unit)
	await _wait(2)
	_check(panel.pending_legendary() == leg, "lendário: pediu confirmação")
	_check(_inv().has_item(leg) and _inv().gold == 0, "lendário: nada vendido antes de confirmar")
	panel.confirm_legendary_sale(false)
	await _wait(2)
	_check(panel.pending_legendary() == "" and _inv().has_item(leg) and _inv().gold == 0, "lendário: cancelar mantém o item")
	panel._on_sell_pressed(leg, unit)
	await _wait(1)
	panel.confirm_legendary_sale(true)
	await _wait(2)
	_check(not _inv().has_item(leg) and _inv().gold == unit, "lendário: confirmar vende por %d" % unit)
	# Item comum vende direto, sem confirmação.
	_inv().add_item("iron_sword", 1)
	await _wait(1)
	panel._on_sell_pressed("iron_sword", 75)
	await _wait(1)
	_check(panel.pending_legendary() == "" and not _inv().has_item("iron_sword"), "item comum vende sem confirmação")
	panel._close()
	await _wait(1)

# ---------------------------------------------------------------- viagem

func _check_travel() -> void:
	var T := _Travel
	var fog: Node = _g("MapFog")
	var tree: SceneTree = self
	fog.reset()
	_clear_inventory()
	# Para a névoa não descobrir as paradas sozinha durante o teste.
	fog.set_process(false)
	var cart_stops: Array = _layout["travel"]["cart"]["stops"]
	for sid in cart_stops:
		_check(T.stop_npc(tree, "cart", String(sid)) != null, "carroça: parada %s tem cocheiro" % sid)
	var p_alt: int = T.price(tree, "cart", "bastiao", "altarrubra")
	var p_porto: int = T.price(tree, "cart", "bastiao", "porto_bruma")
	_check(p_alt > 0 and p_porto > p_alt and p_alt % 5 == 0, "carroça: preço por distância (Altarrubra %d < Porto %d)" % [p_alt, p_porto])
	_check(T.price(tree, "cart", "altarrubra", "bastiao") == p_alt, "carroça: preço simétrico")
	# Vai até o cocheiro de Altarrubra.
	var alt_cell: Vector2i = T.stop_cell(tree, "cart", "altarrubra")
	await _teleport(alt_cell)
	_inv().add_item("gold_coin", 1000)
	_check(not T.is_open(tree, "cart", "bastiao"), "carroça: Bastião ainda não visitado (névoa zerada)")
	_check(T.go(tree, "cart", "altarrubra", "bastiao", true) == "closed", "carroça: recusa destino não visitado")
	_check(_inv().gold == 1000, "carroça: recusa não cobra")
	var bast_cell: Vector2i = T.stop_cell(tree, "cart", "bastiao")
	fog.reveal("overworld", bast_cell, 2)
	_check(T.is_open(tree, "cart", "bastiao"), "carroça: Bastião liberado depois de visitado")
	# Menu de destinos no diálogo do cocheiro.
	var dlg: Node = _main.get_node("DialoguePanel")
	var coach: Node = T.stop_npc(tree, "cart", "altarrubra")
	_g("EventBus").dialogue_requested.emit(coach)
	await _wait(2)
	var travel_btn: Button = null
	for b: Button in dlg.choices_box.get_children():
		if b.text.contains("carroça"):
			travel_btn = b
	_check(travel_btn != null, "cocheiro: opção de viajar no diálogo")
	if travel_btn:
		travel_btn.pressed.emit()
		await _wait(2)
		var seen := {}
		for b: Button in dlg.choices_box.get_children():
			if b.has_meta("travel_to"):
				seen[String(b.get_meta("travel_to"))] = b.disabled
		_check(seen.size() == cart_stops.size() - 1, "menu: %d destinos (esperado %d)" % [seen.size(), cart_stops.size() - 1])
		_check(seen.get("bastiao", true) == false, "menu: Bastião habilitado")
		_check(seen.get("fortefrio", false) == true, "menu: Fortefrio (não visitado) desabilitado")
		await _shot("cities_travel_menu.png")
		dlg._close()
		await _wait(2)
	# Viaja de verdade (com fade) para o Bastião.
	_check(T.go(tree, "cart", "altarrubra", "bastiao") == "", "carroça: viaja Altarrubra → Bastião")
	await create_timer(0.1, true).timeout
	_check(paused, "carroça: jogo pausado durante o fade")
	await create_timer(1.5, true).timeout
	await _wait(2)
	_check(_inv().gold == 1000 - p_alt, "carroça: cobrou %d (ouro %d)" % [p_alt, _inv().gold])
	var pc := _cell(_player())
	_check(_g("Grid").cell_distance(pc, bast_cell) <= 2 and _tile_free(pc), "carroça: chegou num tile livre perto do cocheiro (%s vs %s)" % [pc, bast_cell])
	_check(not paused, "carroça: jogo despausado depois do fade")
	# Sem ouro.
	fog.reveal("overworld", alt_cell, 2)
	_inv().gold = 3
	_check(T.go(tree, "cart", "bastiao", "altarrubra", true) == "gold" and _inv().gold == 3, "carroça: recusa sem ouro")
	_inv().gold = 1000
	# Barco: Enseada sempre aberta; Cabo Gelado só depois de visitado.
	var porto_boat: Vector2i = T.stop_cell(tree, "boat", "porto_bruma")
	fog.reveal("overworld", porto_boat, 2)
	await _teleport(porto_boat)
	_check(T.is_open(tree, "boat", "enseada"), "barco: Enseada aberta desde o começo")
	_check(not T.is_open(tree, "boat", "cabo_gelado"), "barco: Cabo Gelado fechado sem visitar")
	_check(T.go(tree, "boat", "porto_bruma", "cabo_gelado", true) == "closed", "barco: recusa Cabo Gelado não visitado")
	var p_ens: int = T.price(tree, "boat", "porto_bruma", "enseada")
	var g0: int = _inv().gold
	_check(T.go(tree, "boat", "porto_bruma", "enseada", true) == "", "barco: Porto → Enseada")
	await _wait(4)
	var ens: Vector2i = T.stop_cell(tree, "boat", "enseada")
	pc = _cell(_player())
	_check(_inv().gold == g0 - p_ens and _g("Grid").cell_distance(pc, ens) <= 2 and _tile_free(pc), "barco: cobrou %d e chegou na Enseada (%s)" % [p_ens, pc])
	_check(T.go(tree, "boat", "enseada", "porto_bruma", true) == "", "barco: volta da Enseada ao Porto")
	await _wait(4)
	_check(_g("Grid").cell_distance(_cell(_player()), porto_boat) <= 2, "barco: de volta ao cais")
	var cabo: Vector2i = T.stop_cell(tree, "boat", "cabo_gelado")
	fog.reveal("overworld", cabo, 2)
	_check(T.go(tree, "boat", "porto_bruma", "cabo_gelado", true) == "", "barco: Cabo Gelado depois de visitado")
	await _wait(4)
	_check(_g("Grid").cell_distance(_cell(_player()), cabo) <= 2, "barco: chegou no Cabo Gelado")
	_check(T.go(tree, "boat", "cabo_gelado", "altarrubra", true) == "unknown", "barco: não vai a cidade sem cais")
	fog.set_process(true)

# ---------------------------------------------------------------- F8

func _check_f8() -> void:
	_clear_inventory()
	_g("LegendaryRegistry").reset()
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F8
	ev.pressed = true
	_main._unhandled_input(ev)
	await _wait(2)
	var legs: Array = _g("ItemDB").legendaries()
	var have := 0
	var found := 0
	for id in legs:
		if _inv().has_item(id):
			have += 1
		if _g("LegendaryRegistry").is_found(id):
			found += 1
	_check(legs.size() == 15 and have == 15 and found == 15, "F8: 15 lendários na mochila (%d) e marcados (%d)" % [have, found])
	_main._unhandled_input(ev)
	await _wait(2)
	var count := 0
	for s: Dictionary in _inv().slots:
		if s.has("item_id") and _g("ItemDB").is_legendary(String(s["item_id"])):
			count += 1
	_check(count == 15, "F8 de novo não duplica (%d)" % count)

# ---------------------------------------------------------------- screenshots

func _screens() -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	_clear_inventory()
	_inv().add_item("gold_coin", 5000)
	for sid in ["altarrubra", "solmorto"]:
		var s: Dictionary = {}
		for e: Dictionary in _layout["settlements"]:
			if e["id"] == sid:
				s = e
		await _teleport(Vector2i(int(s["cell"][0]), int(s["cell"][1]) + 1))
		await _wait(30)
		await _shot("cities_%s.png" % sid)
	_g("EventBus").shop_requested.emit("solmorto_forja")
	await _wait(5)
	await _shot("cities_shop.png")
	_shop_panel()._close()
	await _wait(2)
