extends SceneTree
## Checagem headless dos itens lendários (v7, Agente L):
##  - esquema dos 15 lendários (rarity/biome/effects, 3 por bioma, sem level
##    requerido, stats acima dos melhores itens comuns, cataclismo no topo);
##  - ícone 32x32 e camada do paper doll (`pl` com sheet) de cada um;
##  - equipa cada um e acerta um mob: dano elemental extra, cor do número de
##    dano / do golpe melee / do projétil, queimadura, lentidão, roubo de vida,
##    corrente e passivos (regen, velocidade, resistência...);
##  - LegendaryRegistry: único por save + save/load (save antigo = nenhum).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_legendaries_v7.gd -- --save-path=<tmp>/
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

const BIOMES := ["forest", "desert", "plains", "snow", "cataclysm"]
const EFFECT_TYPES := ["elemental", "on_hit", "passive"]
const ON_HIT_KINDS := ["burn", "slow", "lifesteal", "chain", "crit"]

const SLOTS := ["weapon", "armor", "helmet", "shield"]
## Scripts com class_name que usam autoloads: carregados em runtime (no
## --script o arquivo compila antes dos autoloads existirem).
var IE: Script
var ST: Script

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 100000:
		printerr("check_legendaries_v7: tempo esgotado")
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

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_legendaries_v7: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	IE = load("res://scripts/combat/item_effects.gd")
	ST = load("res://scripts/combat/stats.gd")
	var items: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	var ids := _check_schema(items)
	_check_assets(ids)
	await _new_game("knight")
	await _check_combat(ids)
	await _check_registry()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_legendaries_v7: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- Esquema -------------------------------------------------------------------

## Valor de comparação de um equipável: armas = ataque (ou poder mágico, se
## cajado); armadura/elmo/escudo = defesa + poder mágico.
func _power(eq: Dictionary) -> int:
	if String(eq.get("slot", "")) == "weapon":
		return maxi(int(eq.get("attack", 0)), int(eq.get("magic_power", 0)))
	return int(eq.get("defense", 0)) + int(eq.get("magic_power", 0))

func _kind(eq: Dictionary) -> String:
	# v11: mão oposta compara dentro do tipo (escudo pesado e foco têm faixas
	# próprias — o Escudo Bastião defende mais que a Égide, mas é pesado).
	if String(eq.get("slot", "")) == "shield":
		return String(eq.get("weapon_type", "shield"))
	if String(eq.get("slot", "")) != "weapon":
		return String(eq.get("slot", ""))
	if eq.get("ranged", false):
		return "bow"
	return "staff" if int(eq.get("magic_power", 0)) > int(eq.get("attack", 0)) else "melee"

func _check_schema(items: Dictionary) -> Array:
	print("=== esquema")
	var itemdb: Node = _g("ItemDB")
	var ids: Array = itemdb.legendaries("")
	_check(ids.size() == 15, "15 lendários (veio %d)" % ids.size())
	for b in BIOMES:
		_check(itemdb.legendaries(b).size() == 3, "3 lendários em %s (veio %d)" % [b, itemdb.legendaries(b).size()])
	# melhor item comum por (tipo de arma/slot, classe)
	var best := {}
	for id in items:
		var eq: Variant = items[id].get("equip")
		if not eq is Dictionary or items[id].get("rarity", "") == "legendary":
			continue
		var classes: Array = eq.get("classes", ["knight", "paladin", "mage"])
		for c in classes:
			var k: String = _kind(eq) + "/" + String(c)
			best[k] = maxi(int(best.get(k, 0)), _power(eq))
	var classes_seen := {}
	var slots_seen := {}
	var top_by_kind := {}
	for id: String in ids:
		var it: Dictionary = items[id]
		_check(it.get("rarity") == "legendary" and BIOMES.has(it.get("biome")), "%s: rarity/biome" % id)
		_check(not String(it.get("name", "")).is_empty() and not String(it.get("description", "")).is_empty(), "%s: nome e descrição" % id)
		_check(not it.has("level") and not it.has("required_level") and not it.get("equip", {}).has("level"), "%s: sem level requerido" % id)
		_check(itemdb.tier(id) == "legendary" and itemdb.tier_color(id) == "#c25400", "%s: tier lendário laranja" % id)
		var eq: Dictionary = it.get("equip", {})
		_check(SLOTS.has(String(eq.get("slot", ""))), "%s: slot válido" % id)
		slots_seen[eq.get("slot")] = true
		var effects: Array = it.get("effects", [])
		_check(not effects.is_empty(), "%s: tem efeitos" % id)
		for e: Dictionary in effects:
			var t := String(e.get("type", ""))
			_check(EFFECT_TYPES.has(t), "%s: tipo de efeito %s" % [id, t])
			if e.has("element"):
				_check(IE.ELEMENTS.has(String(e["element"])), "%s: elemento %s" % [id, e["element"]])
			if t == "elemental":
				_check(float(e.get("pct", 0)) > 0.0, "%s: pct elemental" % id)
			if t == "on_hit":
				_check(ON_HIT_KINDS.has(String(e.get("kind", ""))), "%s: on_hit %s" % [id, e.get("kind")])
			if t == "passive":
				for k in e.get("mods", {}):
					_check(ST.MODIFIER_KEYS.has(k), "%s: modificador %s" % [id, k])
		var classes: Array = eq.get("classes", ["knight", "paladin", "mage"])
		for c in classes:
			classes_seen[c] = true
			var k: String = _kind(eq) + "/" + String(c)
			_check(_power(eq) > int(best.get(k, 0)), "%s: acima do melhor comum em %s (%d vs %d)" % [id, k, _power(eq), best.get(k, 0)])
			var tk := k
			if it["biome"] == "cataclysm":
				top_by_kind[tk] = _power(eq)
		_check(not itemdb.describe(id, "knight").is_empty() and itemdb.describe(id).contains("Lendário"), "%s: tooltip" % id)
	for c in ["knight", "paladin", "mage"]:
		_check(classes_seen.has(c), "alguma lendária para %s" % c)
	for s in SLOTS:
		_check(slots_seen.has(s), "lendário no slot %s" % s)
	# cataclismo no topo do seu tipo/classe
	for id: String in ids:
		var it: Dictionary = items[id]
		var eq: Dictionary = it["equip"]
		for c in eq.get("classes", ["knight", "paladin", "mage"]):
			var k: String = _kind(eq) + "/" + String(c)
			if top_by_kind.has(k) and it["biome"] != "cataclysm":
				_check(_power(eq) < int(top_by_kind[k]), "%s: abaixo do cataclismo em %s" % [id, k])
	return ids

func _check_assets(ids: Array) -> void:
	print("=== ícones e paper doll")
	var lookup: Script = load("res://scripts/globals/sprite_lookup.gd")
	var app: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/appearance.json"))
	for id: String in ids:
		var t: Texture2D = lookup.for_item(id)
		_check(t != null and t.get_size() == Vector2(32, 32), "%s: ícone 32x32" % id)
		var pl: Array = app["items"].get(id, {}).get("pl", [])
		_check(pl == ["plb_" + id], "%s: pl = plb_%s (%s)" % [id, id, pl])
		for p in pl:
			_check(FileAccess.file_exists("res://assets/chars/%s.json" % p), "%s: sheet %s" % [id, p])
			_check(ResourceLoader.exists("res://assets/chars/%s.png" % p), "%s: textura %s" % [id, p])

# --- Combate --------------------------------------------------------------------

func _new_game(cls: String) -> void:
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	_g("LegendaryRegistry").reset()
	paused = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("class_chosen"):
			c._on_chosen(cls)
	await _wait(3)
	paused = false

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _spawn_dummy(offset: Vector2) -> Node2D:
	var p := _player()
	var map: Node2D = _g("WorldManager").get_current_map()
	var e: Node2D = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
	e.set("enemy_id", "rat")
	e.position = map.to_local(p.global_position + offset)
	map.add_child(e)
	return e

func _prep_dummy(e: Node2D) -> Node:
	e.set_physics_process(false)
	var st: Node = e.get_node("Stats")
	st.max_hp = 100000
	st.hp = 100000
	st.defense = 0
	return st

## Último número de dano (ignora o +N verde do roubo de vida).
func _last_number() -> Node:
	var last: Node = null
	for n in get_nodes_in_group("vfx"):
		if n.get_script() == preload("res://scripts/vfx/damage_number.gd") and not n.is_queued_for_deletion() and n.kind != "heal":
			last = n
	return last

func _check_combat(ids: Array) -> void:
	print("=== combate")
	var p := _player()
	var eq: Node = p.get_node("Equipment")
	var pst: Node = p.get_node("Stats")
	var e1 := _spawn_dummy(Vector2(32 * 4, 32 * 4))
	var e2 := _spawn_dummy(Vector2(32 * 5, 32 * 4))
	var e3 := _spawn_dummy(Vector2(32 * 4, 32 * 5))
	await _wait(3)
	var s1 := _prep_dummy(e1)
	var s2 := _prep_dummy(e2)
	var s3 := _prep_dummy(e3)
	IE.force_procs = true
	var items: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	for id: String in ids:
		eq.clear()
		eq.equip_direct(id)
		await _wait(1)
		_check(eq.get_item(String(items[id]["equip"]["slot"])) == id, "%s: equipado" % id)
		var effects: Array = items[id]["effects"]
		var el: Dictionary = IE.elemental(effects)
		var element := String(el["element"])
		# passivos no Stats
		var mods: Dictionary = IE.passive_mods_of(effects)
		# v11: o peso do tipo (espada longa/machado de batalha) entra no mesmo canal.
		var tm: Dictionary = WeaponTypes.item_mods(id)
		for k in tm:
			mods[k] = float(mods.get(k, 0.0)) + float(tm[k])
		var mods_ok := true
		for k in mods:
			mods_ok = mods_ok and is_equal_approx(pst.get_equip_modifiers().get(k, 0.0), float(mods[k]))
		_check(mods_ok and pst.get_equip_modifiers().size() == mods.size(), "%s: passivos no Stats %s (esperado %s)" % [id, pst.get_equip_modifiers(), mods])
		# acerto direto
		for s: Node in [s1, s2, s3]:
			s.hp = 100000
		for e in [e1, e2, e3]:
			var b: Node = e.get_node_or_null("ItemBurn")
			if b:
				b.free()
			e._slow_factor = 1.0
		pst.hp = maxi(1, pst.max_hp / 2)
		var hp_player: int = pst.hp
		var base := 40
		var dealt: int = IE.deal_hit(p, e1, base)
		var expect = s1.mitigate(base + int(round(base * float(el["pct"]))))
		_check(dealt == expect, "%s: dano com elemental %d (esperado %d)" % [id, dealt, expect])
		var num := _last_number()
		if not element.is_empty():
			_check(num != null and num.color == IE.element_color(element), "%s: número na cor de %s" % [id, element])
			# cor do golpe melee
			var fx: Node = p.get_node("MeleeFX")
			fx.play(Vector2.RIGHT)
			var c: Color = fx.arc_color
			var ec: Color = IE.element_color(element)
			_check(is_equal_approx(c.r, ec.r) and is_equal_approx(c.g, ec.g) and is_equal_approx(c.b, ec.b), "%s: arco melee na cor do elemento" % id)
			# projétil do player tingido + efeitos no acerto
			var proj: Node = (load("res://scenes/combat/projectile.tscn") as PackedScene).instantiate()
			proj.setup(Vector2.RIGHT, 10, 0.0, 999.0, p, Color.WHITE)
			_main.add_child(proj)
			await _wait(1)
			_check(proj.modulate != Color.WHITE and proj.has_node("ElementGlow"), "%s: projétil tingido" % id)
			var before = s1.hp
			proj._on_body_entered(e1)
			_check(s1.hp < before, "%s: projétil acerta com efeitos" % id)
		else:
			_check(num != null and num.color.a == 0.0, "%s: sem elemento, número padrão" % id)
		for ef: Dictionary in effects:
			if ef.get("type") != "on_hit":
				continue
			match String(ef["kind"]):
				"burn":
					var b: Node = e1.get_node_or_null("ItemBurn")
					_check(b != null, "%s: queimadura aplicada" % id)
					if b:
						var h = s1.hp
						b.tick(s1)
						_check(s1.hp == h - int(round(float(ef["dps"]))), "%s: tique de queimadura %d" % [id, h - s1.hp])
				"slow":
					_check(e1._slow_factor < 1.0, "%s: lentidão aplicada" % id)
				"lifesteal":
					_check(pst.hp > hp_player, "%s: roubo de vida (%d -> %d)" % [id, hp_player, pst.hp])
				"chain":
					_check(s2.hp < 100000 or s3.hp < 100000, "%s: corrente atingiu vizinhos" % id)
		print("ok: ", id)
	# passivos saem ao desequipar
	eq.clear()
	eq.equip_direct("iron_sword")
	await _wait(1)
	_check(pst.get_equip_modifiers().is_empty(), "passivos zerados sem lendário")
	# resistência reduz dano recebido
	eq.equip_direct("legend_crater_heart")
	await _wait(1)
	_check(pst.get_mod("damage_reduction_pct") > 0.1 and pst.mitigate(100) < 100 - int(pst.get_total_defense() / 2), "resistência reduz dano")
	IE.force_procs = false
	for e in [e1, e2, e3]:
		e.queue_free()
	await _wait(2)

# --- Registro único + save ------------------------------------------------------------

func _check_registry() -> void:
	print("=== registro")
	var reg: Node = _g("LegendaryRegistry")
	var itemdb: Node = _g("ItemDB")
	reg.reset()
	_check(reg.available("snow").size() == 3, "3 disponíveis na neve")
	reg.mark_found("legend_frostbite")
	reg.mark_found("legend_frostbite")
	reg.mark_found("iron_sword")  # não-lendário: ignorado
	_check(reg.is_found("legend_frostbite") and not reg.is_found("iron_sword"), "mark_found/is_found")
	_check(reg.available("snow").size() == 2 and not reg.available("snow").has("legend_frostbite"), "encontrado sai da lista")
	# pegar um lendário marca
	var p := _player()
	p.get_node("Inventory").add_item("legend_void_eye", 1)
	_g("EventBus").item_picked_up.emit("legend_void_eye", 1)
	_check(reg.is_found("legend_void_eye"), "pegar lendário marca como encontrado")
	_check(_g("SaveSystem").save_game(), "salva")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_g("SaveSystem").save_path))
	_check(data.get("legendaries", []).has("legend_frostbite"), "save tem `legendaries`")
	reg.reset()
	_check(_g("SaveSystem").load_game(), "carrega")
	await _wait(2)
	_check(reg.is_found("legend_frostbite") and reg.is_found("legend_void_eye") and reg.found_ids().size() == 2, "registro restaurado %s" % [reg.found_ids()])
	# save antigo (sem o campo) = nenhum
	data.erase("legendaries")
	var f := FileAccess.open(_g("SaveSystem").save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	_check(_g("SaveSystem").load_game(), "carrega save antigo")
	await _wait(2)
	_check(reg.found_ids().is_empty(), "save antigo = nenhum lendário encontrado")
	_check(itemdb.legendaries("cataclysm").size() == 3, "ItemDB.legendaries(cataclysm)")
	_g("SaveSystem").delete_save()
