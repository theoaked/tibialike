extends SceneTree
## Jornada headless da rodada v5 (arte PixelLab), uma vez por classe:
## escolher a classe → andar → atacar → magia → trocar equipamento (camadas
## do paper doll mudam) → morrer → salvar/carregar (aparência restaurada) →
## cidade → cripta → caverna: placas de nome sobre a cabeça, mobs mortos
## viram cadáver com textura e são saqueados, chefe com BossBehavior invoca
## lacaios e a barra de chefe aparece. Uma vez: ícones de itens/magias nas
## telas (HUD, inventário, loja, perks, saque), mobs de dungeon herdados por
## convenção de id (`skeleton_archer` → `skeleton`) e custo do Visual.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_journey_v5.gd -- --save-path=<tmp>/
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

const CLASSES := ["knight", "paladin", "mage"]
const MAPS := ["crypt", "cave"]
const KILLS_PER_MAP := 6

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 200000:
		printerr("check_journey_v5: tempo esgotado")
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

func _wait_s(t: float) -> void:
	await create_timer(t, true).timeout

func _parts(v: Node) -> Array:
	var out := []
	for l: Dictionary in v._layers:
		if not out.has(l["part"]):
			out.append(l["part"])
	return out

func _expected_parts(cls: String, eq: Dictionary) -> Array:
	var app: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/appearance.json"))
	var c: Dictionary = app["classes"][cls]
	var out: Array = (c["layers"] as Array).duplicate()
	for slot in ["armor", "helmet", "shield", "weapon"]:
		var it := String(eq.get(slot, ""))
		var pl: Array = app["items"].get(it, {}).get("pl", []) if not it.is_empty() else []
		out.append_array(pl if not pl.is_empty() else c["slot_defaults"].get(slot, []))
	return out

func _same_set(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for x in a:
		if not b.has(x):
			return false
	return true

# ---------------------------------------------------------------------------

func _run() -> void:
	var save: Node = _g("SaveSystem")
	if save.is_default_path():
		printerr("check_journey_v5: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for cls in CLASSES:
		print("=== classe ", cls)
		await _journey(cls)
	await _check_inherited_mobs()
	await _check_ui_icons()
	_check_perf()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_journey_v5: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _new_game() -> void:
	if is_instance_valid(_main):
		_main.queue_free()
		await _wait(3)
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	_g("GameState").quest_flags = {}
	var wm: Node = _g("WorldManager")
	wm.opened_chests.clear()
	wm.bosses_defeated.clear()
	wm.collected_pickups.clear()
	paused = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _journey(cls: String) -> void:
	await _new_game()
	# --- seleção de classe
	_check(paused, "%s: jogo abre pausado na seleção de classe" % cls)
	var panel: Node = null
	for c in _main.get_children():
		if c.has_signal("class_chosen"):
			panel = c
	_check(panel != null, "%s: tela de seleção existe" % cls)
	if panel == null:
		return
	panel._on_chosen(cls)
	await _wait(3)
	_check(not paused, "%s: despausado após escolher" % cls)
	var p := _player()
	var v: Node = p.get_node("Visual")
	var eq: Node = p.get_node("Equipment")
	var stats: Node = p.get_node("Stats")
	_check(v.native and v._has_lpc, "%s: player native com sheets" % cls)
	_check(_same_set(_parts(v), _expected_parts(cls, eq.slots)),
		"%s: camadas iniciais %s (esperado %s)" % [cls, _parts(v), _expected_parts(cls, eq.slots)])
	_check((v._rig as Node2D).scale == Vector2.ONE, "%s: escala 1:1" % cls)

	# --- andar
	var walked := false
	for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		if p._try_step(d):
			for i in 20:
				await physics_frame
				await process_frame
				if v._moving and v._anim == "walk" and v._frame > 0:
					walked = true
			break
	_check(walked, "%s: anda com animação walk" % cls)
	await _wait(20)

	# --- atacar
	p._attack_cd = 0.0
	p._try_attack()
	_check(v._action == "slash", "%s: ataque toca slash (veio '%s')" % [cls, v._action])
	await _wait_s(0.7)
	_check(v._action == "", "%s: volta ao idle depois do ataque" % cls)

	# --- magia
	var sc: Node = p.get_node("SpellCaster")
	for slot in sc.loadout.size():
		var sid := String(sc.loadout[slot])
		if sid.is_empty():
			continue
		var spell: Dictionary = _g("SpellDB").get_spell(sid)
		stats.mana = stats.max_mana
		stats.stamina = stats.max_stamina
		v._action = ""
		var ok: bool = sc.cast(slot)
		_check(ok, "%s: lança %s" % [cls, sid])
		var exp := "spellcast"
		var track := String(spell.get("skill_track", "magic"))
		var type := String(spell.get("type", ""))
		if track == "ranged" and type == "projectile":
			exp = "shoot" if String(eq.get_item("weapon")).contains("bow") else "spellcast"
		elif track == "melee" and type in ["area", "projectile"]:
			exp = "slash"
		_check(not ok or v._action == exp, "%s: %s toca %s (veio '%s')" % [cls, sid, exp, v._action])
		await _wait_s(0.8)

	# --- trocar equipamento
	var swaps := {
		"knight": ["iron_helmet", "plate_armor", "iron_sword", "iron_shield"],
		# v9: o kit do paladino (Arquearia+Defesa) já traz o escudo de madeira.
		# v11: arco é de 2 mãos — escudo não entra junto (check_weapons_v11).
		# v14: o paladino começa com martelo, escudo e o gorro de couro (kit
		# Sagrada): o elmo trocado é o de ferro.
		"paladin": ["iron_helmet", "ranger_mail", "elven_bow"],
		"mage": ["wizard_hat", "mage_robe", "arcane_staff"],
	}
	for it in swaps[cls]:
		var before := _parts(v)
		eq.equip_direct(it)
		await _wait(1)
		_check(_parts(v).has("plb_" + it) and _parts(v) != before, "%s: equipar %s troca a camada" % [cls, it])
	_check(_same_set(_parts(v), _expected_parts(cls, eq.slots)), "%s: camadas após troca batem com o equipamento" % cls)
	_check(not _parts(v).has("plb_hair") and not _parts(v).has("plb_tunic"), "%s: elmo/armadura escondem cabelo/túnica" % cls)
	var saved_slots: Dictionary = eq.slots.duplicate()
	var saved_parts := _parts(v)

	# --- morte do player
	stats.take_damage(999999, null)
	await _wait(3)
	_check(stats.hp == stats.max_hp, "%s: respawna com HP cheio" % cls)
	_check(not v._dead and v._has_lpc and _same_set(_parts(v), saved_parts), "%s: aparência intacta após morrer" % cls)

	# --- salvar / carregar
	_check(_g("SaveSystem").save_game(), "%s: salva" % cls)
	eq.clear()
	await _wait(1)
	_check(_parts(v).has("plb_hair") and _parts(v).has("plb_tunic"), "%s: sem equipamento volta cabelo+túnica" % cls)
	_check(_g("SaveSystem").load_game(), "%s: carrega" % cls)
	await _wait(3)
	p = _player()
	v = p.get_node("Visual")
	_check(eq.slots == saved_slots, "%s: equipamento restaurado %s" % [cls, eq.slots])
	_check(_same_set(_parts(v), saved_parts), "%s: aparência restaurada pelo save (%s vs %s)" % [cls, _parts(v), saved_parts])

	# --- mapas: cidade → cripta → caverna
	# v7 parte 2: a cidade agora fica no overworld (mapa `town` aposentado).
	await _check_map(cls, "overworld", false)
	for m in MAPS:
		_g("WorldManager").load_map_now(m)
		await _wait(6)
		_check(_g("WorldManager").current_map_id == m, "%s: entrou em %s" % [cls, m])
		await _check_map(cls, m, true)

## O modal de level-up (subir de nível matando mobs) pausa o jogo: fecha.
func _unpause() -> void:
	var lu: Node = _main.get_node_or_null("PerkLevelUpPanel")
	if lu:
		lu._pending = false
		lu.close()
	paused = false

func _hud() -> Node:
	return _main.get_node("HUD")

func _check_map(cls: String, map_id: String, kill: bool) -> void:
	_unpause()
	var p := _player()
	var stats: Node = p.get_node("Stats")
	var nameplates: Node = _hud().nameplates
	var enemies := get_nodes_in_group("enemy")
	_check(enemies.size() > 0 or map_id == "overworld", "%s/%s: tem mobs (%d)" % [cls, map_id, enemies.size()])
	for e: Node2D in enemies:
		var id := String(e.enemy_id)
		var ev: Node = e.get_node("Visual")
		_check(ev.native and ev._has_lpc, "%s/%s: %s com sheet native" % [cls, map_id, id])
		_check_plate(nameplates, e, "%s/%s" % [cls, map_id])
	for n in get_nodes_in_group("npc"):
		var nv: Node = n.get_node_or_null("Visual")
		_check(nv != null and nv.native and nv._has_lpc, "%s/%s: NPC %s native" % [cls, map_id, n.get("npc_id")])
		# NameLabel acima da cabeça.
		var lbl := n.get_node_or_null("NameLabel") as Control
		if nv and lbl and nv.native:
			_check(lbl.offset_bottom <= nv.visual_top() + 1.0, "%s: nome do NPC %s acima da cabeça (%.0f vs topo %.0f)" % [cls, n.get("npc_id"), lbl.offset_bottom, nv.visual_top()])
	if not kill:
		return
	# --- chefe e lacaios
	var boss: Node2D = null
	for e: Node2D in enemies:
		if e.has_node("BossBehavior"):
			boss = e
	_check(boss != null, "%s/%s: chefe com BossBehavior" % [cls, map_id])
	if boss:
		var bb: Node = boss.get_node("BossBehavior")
		var bstats: Node = boss.get_node("Stats")
		var before := get_nodes_in_group("enemy").size()
		p.global_position = boss.global_position + Vector2(64, 0)
		p.grid_sync()
		bstats.take_damage(int(bstats.max_hp * 0.6) + int(bstats.get("defense") if bstats.get("defense") != null else 0), p)
		bb._summon_cd = 0.0
		for i in 10:
			await physics_frame
		await _wait(4)
		stats.heal(stats.max_hp)
		_check(bb._enraged, "%s/%s: chefe em fúria abaixo de 50%%" % [cls, map_id])
		var minions: Array = bb._minions.filter(func(m): return is_instance_valid(m) and m.is_inside_tree())
		_check(minions.size() > 0 and get_nodes_in_group("enemy").size() > before - 0, "%s/%s: chefe invocou lacaios (%d)" % [cls, map_id, minions.size()])
		for m: Node in minions:
			var mv: Node = m.get_node("Visual")
			_check(mv.native and mv._has_lpc, "%s/%s: lacaio %s native" % [cls, map_id, m.enemy_id])
			_check_plate(nameplates, m, "%s/%s lacaio" % [cls, map_id])
		await _wait(2)
		var hud := _hud()
		hud._process(0.016)
		_check(hud.boss_bar.visible, "%s/%s: barra do chefe visível" % [cls, map_id])
		var bplate: Node = nameplates.get_plate(boss)
		_check(bplate != null and bplate.is_boss(), "%s/%s: placa de chefe" % [cls, map_id])
	# --- matar mobs, cadáveres e saque
	var victims: Array = []
	var seen := {}
	for e: Node2D in get_nodes_in_group("enemy"):
		var id := String(e.enemy_id)
		if seen.has(id) and e != boss:
			continue
		seen[id] = true
		victims.append(e)
		if victims.size() >= KILLS_PER_MAP:
			break
	if boss and not victims.has(boss):
		victims.append(boss)
	var killed := {}
	for e: Node2D in victims:
		killed[e.get_instance_id()] = [String(e.enemy_id), e.global_position]
		(e.get_node("Stats")).take_damage(9999999, p)
	await _wait_s(2.4)
	_unpause()
	stats.heal(stats.max_hp)
	var corpses := get_nodes_in_group("corpse")
	var inv: Node = p.get_node("Inventory")
	for k in killed:
		var id: String = killed[k][0]
		var pos: Vector2 = killed[k][1]
		var found: Node2D = null
		for c: Node2D in corpses:
			if c.mob_id == id and c.global_position.distance_to(pos) < 40.0:
				found = c
		_check(found != null, "%s/%s: cadáver de %s apareceu" % [cls, map_id, id])
		if found == null:
			continue
		var s: Sprite2D = found.get_node("Sprite")
		_check(s.visible and s.texture != null and s.scale == Vector2.ONE and is_zero_approx(s.rotation),
			"%s/%s: cadáver de %s com textura 1:1 (%s, %s)" % [cls, map_id, id, s.texture.get_size() if s.texture else null, s.scale])
		if s.texture:
			var used := s.texture.get_image().get_used_rect()
			_check(used.size.x > 4 and used.size.y > 4, "%s/%s: cadáver de %s não é transparente (%s)" % [cls, map_id, id, used])
			# Arte do cadáver dentro de ~1,5 tile do centro do tile (não voa longe).
			var top := s.position.y - s.texture.get_size().y / 2.0 + used.position.y
			var bot := top + used.size.y
			_check(bot <= 24.0 and top >= -40.0, "%s/%s: cadáver de %s no tile (y %.0f..%.0f)" % [cls, map_id, id, top, bot])
		var had_loot: bool = not found.is_empty()
		var before := 0
		for sl in inv.slots:
			if sl is Dictionary and not sl.is_empty():
				before += int(sl.get("count", 1))
		found.take_all(inv)
		var after := 0
		for sl in inv.slots:
			if sl is Dictionary and not sl.is_empty():
				after += int(sl.get("count", 1))
		_check(not had_loot or after > before or found.is_empty(), "%s/%s: saque de %s" % [cls, map_id, id])

## Placa de nome logo acima do topo visível da arte (nem no meio do sprite,
## nem flutuando longe).
func _check_plate(nameplates: Node, e: Node2D, ctx: String) -> void:
	var plate: Node = nameplates.attach(e)
	plate._update_head_offset()
	var vt: float = e.get_node("Visual").visual_top()
	var id := String(e.enemy_id)
	_check(not is_nan(vt), "%s: %s mede o topo da arte" % [ctx, id])
	if is_nan(vt):
		return
	var head := -vt
	_check(head > 6.0 and head <= 48.0, "%s: topo de %s em %.0f px (≤ 1,5 tile)" % [ctx, id, head])
	_check(plate._head_offset >= head and plate._head_offset <= head + 8.0,
		"%s: placa de %s em %.0f px, topo da arte em %.0f" % [ctx, id, plate._head_offset, head])

# ---------------------------------------------------------------------------

## Mobs de dungeon sem entrada própria herdam a aparência pelo id; a sheet
## pode não ter a animação de ataque (ex: esqueleto sem shoot/spellcast).
func _check_inherited_mobs() -> void:
	print("=== mobs herdados")
	_unpause()
	var mobdb: Node = _g("MobDB")
	var base_skel: Dictionary = mobdb._mobs["skeleton"].duplicate(true)
	base_skel["ranged"] = mobdb._mobs["goblin_archer"]["ranged"].duplicate(true)
	base_skel["name"] = "Esqueleto Arqueiro"
	mobdb._mobs["skeleton_archer"] = base_skel
	var cs: Dictionary = mobdb._mobs["spider"].duplicate(true)
	cs["name"] = "Aranha da Caverna"
	mobdb._mobs["cave_spider"] = cs
	var gh: Dictionary = mobdb._mobs["bat"].duplicate(true)
	gh["name"] = "Fantasma"
	mobdb._mobs["ghost"] = gh  # sem aparência nem sprite: fallback
	var expect := {"skeleton_archer": "pl_mob_skeleton", "cave_spider": "pl_mob_spider"}
	var p := _player()
	var map: Node2D = _g("WorldManager").get_current_map()
	var spawned := []
	var i := 0
	for id in ["skeleton_archer", "cave_spider", "ghost"]:
		var e: Node2D = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
		e.set("enemy_id", id)
		e.position = map.to_local(p.global_position + Vector2(-96 - 32 * i, 96))
		map.add_child(e)
		spawned.append(e)
		i += 1
	await _wait(4)
	for e: Node2D in spawned:
		var id := String(e.enemy_id)
		var v: Node = e.get_node("Visual")
		if expect.has(id):
			_check(v.native and _parts(v) == [expect[id]], "herdado %s usa %s (%s)" % [id, expect[id], _parts(v)])
			v.play_shoot(Vector2.RIGHT)
			v.play_attack(Vector2.LEFT)
			v.play_cast(Vector2.UP)
			for k in 10:
				v._process(0.05)
			_check(v._action == "", "herdado %s: ação sem animação não trava" % id)
			_check_plate(_hud().nameplates, e, "herdado")
		else:
			_check(not v._has_lpc, "%s sem aparência cai no fallback" % id)
			var plate: Node = _hud().nameplates.attach(e)
			plate._update_head_offset()
			_check(plate._head_offset > 0.0, "%s: placa no fallback" % id)
		e.get_node("Stats").take_damage(9999999, p)
	await _wait_s(2.4)
	for id in ["skeleton_archer", "cave_spider", "ghost"]:
		var found: Node2D = null
		for c: Node2D in get_nodes_in_group("corpse"):
			if c.mob_id == id:
				found = c
		_check(found != null, "herdado %s: cadáver" % id)
		if found:
			var s: Sprite2D = found.get_node("Sprite")
			_check(s.texture != null, "herdado %s: cadáver com textura" % id)
			if expect.has(id):
				_check(s.scale == Vector2.ONE and is_zero_approx(s.rotation), "herdado %s: cadáver native 1:1" % id)
	_check(_lookup().for_corpse("skeleton_archer") != null, "for_corpse(skeleton_archer)")
	for id in ["rat", "spider", "wolf", "skeleton", "troll", "bat", "slime", "goblin", "goblin_archer",
			"orc", "orc_shaman", "cave_troll", "skeleton_warrior", "necromancer"]:
		var t: Texture2D = _lookup().for_corpse(id)
		_check(t != null and t.get_image().get_used_rect().size.x > 4, "for_corpse(%s)" % id)

func _check_ui_icons() -> void:
	print("=== ícones")
	_unpause()
	var items: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	var spells: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/spells.json"))
	for id in items:
		var t: Texture2D = _lookup().for_item(id)
		_check(t != null and t.get_size() == Vector2(32, 32), "ícone do item %s" % id)
	for id in spells:
		var t: Texture2D = _lookup().for_spell(id)
		_check(t != null and t.get_size() == Vector2(32, 32), "ícone da magia %s" % id)
	var p := _player()
	var inv: Node = p.get_node("Inventory")
	for id in ["health_potion", "iron_sword", "chain_mail", "wizard_hat"]:
		if items.has(id):
			inv.add_item(id, 1)
	await _wait(2)
	# HUD / barra de magias
	var bar: Node = _hud().get_node("Root/SpellBar")
	_check(_count_icons(bar) > 0, "barra de magias com ícones (%d)" % _count_icons(bar))
	# Inventário
	var ip: Node = _main.get_node("InventoryPanel")
	ip.open()
	await _wait(2)
	_check(_count_icons(_ui_root(ip)) >= 4, "inventário com ícones (%d)" % _count_icons(_ui_root(ip)))
	ip.close()
	UIPause.release(ip)
	await _wait(2)
	# Loja
	var sp: Node = _main.get_node("ShopPanel")
	var bus: Node = _g("EventBus")
	for shop in ["general_store", "blacksmith_shop", "mage_shop"]:
		bus.shop_requested.emit(shop)
		await _wait(2)
		_check(_count_icons(sp) > 0, "loja %s com ícones (%d)" % [shop, _count_icons(sp)])
		sp._close()
		await _wait(2)
	# Perks
	var pt: Node = _main.get_node_or_null("PerkTreePanel")
	_check(pt != null, "painel de perks existe")
	if pt:
		pt.open("")
		await _wait(2)
		_check(_count_icons(_ui_root(pt)) > 0, "perks com ícones (%d)" % _count_icons(_ui_root(pt)))
		pt.close()
		await _wait(2)
	# Saque
	var c: Node2D = (load("res://scenes/combat/corpse.tscn") as PackedScene).instantiate()
	c.mob_id = "orc"
	c.loot = [{"item_id": "health_potion", "count": 2}, {"item_id": "gold_coin", "count": 5}]
	_g("WorldManager").get_current_map().add_child(c)
	await _wait(1)
	var lp: Node = _main.get_node_or_null("LootPanel")
	if lp:
		lp.open(c)
		await _wait(2)
		_check(_count_icons(lp) > 0, "saque com ícones (%d)" % _count_icons(lp))
		lp.close()
	c.queue_free()
	paused = false
	await _wait(2)

## Scripts com class_name que usam autoloads (Corpse, SpriteLookup...) não
## podem ser citados direto: este script compila antes dos autoloads.
func _lookup() -> Script:
	return load("res://scripts/globals/sprite_lookup.gd")

func _g_has(n: String) -> bool:
	return root.has_node("/root/" + n)

## v8: inventário e talentos viraram abas do menu de personagem
## (HUD/CharacterMenu) — o conteúdo deles mora lá dentro.
func _ui_root(panel: Node) -> Node:
	var m: Node = _main.get_node_or_null("HUD/CharacterMenu")
	return m if m else panel

func _count_icons(n: Node) -> int:
	var k := 0
	for c in n.find_children("*", "", true, false):
		if c is TextureRect and (c as TextureRect).texture != null and c.is_visible_in_tree():
			k += 1
		elif c is Button and (c as Button).icon != null and c.is_visible_in_tree():
			k += 1
	return k

## Até ~9 camadas no player: nada de recarregar textura ou recriar sprite
## a cada frame.
func _check_perf() -> void:
	print("=== desempenho")
	var p := _player()
	var v: Node = p.get_node("Visual")
	var eq: Node = p.get_node("Equipment")
	eq.equip_direct("iron_helmet")
	eq.equip_direct("plate_armor")
	eq.equip_direct("iron_sword")
	eq.equip_direct("iron_shield")
	var sprites: Array = v._rig.get_children()
	_check(sprites.size() == v._layers.size(), "rig sem sprites velhos (%d filhos, %d camadas)" % [sprites.size(), v._layers.size()])
	var tex_ids := []
	for s: Sprite2D in sprites:
		tex_ids.append(s.texture.get_instance_id())
	var t0 := Time.get_ticks_usec()
	v._moving = true
	for i in 2000:
		v._process(0.016)
	var us := float(Time.get_ticks_usec() - t0) / 2000.0
	v._moving = false
	var same: bool = v._rig.get_children() == sprites
	for j in sprites.size():
		same = same and (sprites[j] as Sprite2D).texture.get_instance_id() == tex_ids[j]
	print("player: %d camadas Sprite2D, %.1f us por _process" % [sprites.size(), us])
	_check(sprites.size() <= 12, "player com %d camadas" % sprites.size())
	_check(same, "camadas/texturas não são recriadas por frame")
	_check(us < 200.0, "_process do Visual barato (%.1f us)" % us)
