extends SceneTree
## Checagem da v14 (Agente G) — Soco, base do monge, martelo de uma mão e
## paladino de martelo e escudo:
##  - Soco (`punch`): básico, Punhos, mais rápido que o Golpe, ícone; está
##    no seletor com e sem arma (inclusive arco) e em save antigo;
##  - dano dos punhos: ignora a arma, soma as luvas, escala com Punhos;
##    `punch_damage_pct` / `punch_speed_pct` funcionam e estão no texto dos
##    talentos; o soco de verdade acerta o mob da frente com a recarga certa;
##  - monge: Rajada / Palma usam o dano do Soco; Punhos do Trovão soma
##    raio fixo pela fração do Soco; kit `unarmed` começa com o Soco;
##  - martelo de uma mão (`mace`): tipo, item inicial, variações (ícone,
##    camada, appearance, loja/loot), martelo + escudo juntos;
##  - preset Paladino: martelo + escudo + Golpe, sem arco; os outros
##    arquétipos seguem o kit da skill (arqueiro com arco, monge com soco).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_v14_punch.gd -- --save-path=<tmp>/

## Scripts carregados em _run (as classes dependem dos autoloads).
var Punch: GDScript
var U: GDScript
var WT: GDScript
var EQ: GDScript
var ST: GDScript
var IE: GDScript
const MACES := ["grove_mace", "bronze_mace", "templar_mace", "sun_mace", "rune_mace", "obsidian_mace", "dawn_mace"]

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 100000:
		printerr("check_v14_punch: tempo esgotado")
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

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _stats() -> Node:
	return _player().get_node("Stats")

func _caster() -> Node:
	return _player().get_node("SpellCaster")

func _eq() -> Node:
	return _player().get_node("Equipment")

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_v14_punch: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	Punch = load("res://scripts/combat/punch.gd")
	U = load("res://scripts/abilities/ability_util.gd")
	WT = load("res://scripts/inventory/weapon_types.gd")
	EQ = load("res://scripts/inventory/equipment.gd")
	ST = load("res://scripts/combat/stats.gd")
	IE = load("res://scripts/combat/item_effects.gd")
	_check_data()
	_check_mace_data()
	_check_kits()
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	# Criação pelo preset Paladino (mesmo caminho do botão da tela).
	for c in _main.get_children():
		if c.has_signal("class_chosen") and c.has_method("_on_chosen"):
			c._on_chosen("paladin")
	await _wait(3)
	paused = false
	_check_paladin_game()
	await _check_picker()
	_check_damage()
	_check_mods()
	await _check_live_punch()
	await _check_monk()
	await _check_old_save()
	_check_mace_equip()
	await _check_monk_game()
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_v14_punch: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- dados ---------------------------------------------------------------------

func _check_data() -> void:
	print("=== Soco: dados")
	var sdb := _g("SpellDB")
	_check(sdb.has_spell("punch"), "spell punch existe")
	var sp: Dictionary = sdb.get_spell("punch")
	_check(String(sp.get("name", "")) == "Soco", "nome Soco")
	_check(bool(sp.get("basic", false)) and String(sp.get("type", "")) == "melee", "básico e corpo a corpo")
	_check(String(sp.get("resource", "")) == "stamina" and int(sp.get("cost", -1)) == 0, "vigor, custo 0")
	_check(String(sp.get("skill", "")) == "unarmed", "skill Punhos")
	_check(not sp.has("requires_weapon"), "não exige arma")
	var golpe: Dictionary = sdb.get_spell("melee_strike")
	_check(float(sp["cooldown"]) < float(golpe["cooldown"]), "mais rápido que o Golpe (%s < %s)" % [sp["cooldown"], golpe["cooldown"]])
	_check(Punch.base_cooldown() < WT.get_type("sword").get("cooldown", 0.55), "mais rápido que o golpe de espada")
	_check(FileAccess.file_exists("res://assets/sprites/spells/punch.png"), "ícone do Soco")
	_check(load("res://assets/sprites/spells/punch.png") is Texture2D, "ícone do Soco carrega")
	print("=== monge: dados")
	for sid in ["monk_flurry", "monk_counter_palm"]:
		var m: Dictionary = sdb.get_spell(sid)
		_check(bool(m.get("punch_base", false)), "%s usa o dano do Soco" % sid)
		_check(String(m.get("description", "")).contains("Soco"), "%s: descrição cita o Soco" % sid)
		_check(not String(m.get("description", "")).contains("+ arma"), "%s: descrição sem '+ arma'" % sid)
	var tf: Dictionary = sdb.get_spell("monk_thunder_fists")
	_check(float(tf.get("punch_pct", 0.0)) > 0.0 and String(tf.get("description", "")).contains("Soco"), "Punhos do Trovão: fração do Soco")
	var ps := _g("PerkSystem")
	_check(String(ps.describe_effects({"punch_damage_pct": 0.05})).contains("Soco"), "talento: texto de punch_damage_pct (%s)" % ps.describe_effects({"punch_damage_pct": 0.05}))
	_check(String(ps.describe_effects({"punch_speed_pct": 0.1})).contains("+10%"), "talento: texto de punch_speed_pct (%s)" % ps.describe_effects({"punch_speed_pct": 0.1}))
	_check(ST.MODIFIER_KEYS.has("punch_damage_pct") and ST.MODIFIER_KEYS.has("punch_speed_pct"), "chaves no Stats.MODIFIER_KEYS")

func _check_mace_data() -> void:
	print("=== martelo de uma mão: dados")
	var t: Dictionary = WT.get_type("mace")
	_check(not t.is_empty() and String(t.get("name", "")) == "Martelo", "tipo mace = Martelo")
	_check(int(t.get("hands", 0)) == 1 and String(t.get("slot", "")) == "weapon", "uma mão")
	_check(String(t.get("skill", "")) == "heavy" and String(t.get("family", "")) == "heavy", "família/skill heavy")
	var cd := float(t.get("cooldown", 0.0))
	_check(cd > float(WT.get_type("axe")["cooldown"]) and cd < float(WT.get_type("longsword")["cooldown"]), "recarga entre machado e espada longa (%s)" % cd)
	_check(float(t.get("stun_chance", 0.0)) > 0.0 and float(t.get("stun_chance", 1.0)) <= 0.12, "chance pequena de atordoar")
	_check((t.get("mods", {}) as Dictionary).is_empty(), "sem penalidade de movimento")
	var idb := _g("ItemDB")
	_check(WT.of_item("iron_mace") == "mace" and not WT.is_two_handed("iron_mace"), "iron_mace é martelo de uma mão")
	_check(String(idb.get_item("iron_mace").get("name", "")) == "Martelo de Ferro", "Martelo de Ferro")
	_check(EQ.item_skill("iron_mace") == "heavy", "iron_mace escala com Armas Pesadas")
	var app: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/appearance.json")) as Dictionary).get("items", {})
	var loot := FileAccess.get_file_as_string("res://data/loot_tiers.json")
	var shops := FileAccess.get_file_as_string("res://data/shops.json")
	for id in ["iron_mace"] + MACES:
		_check(idb.has_item(id), "%s existe" % id)
		_check(WT.of_item(id) == "mace", "%s é mace" % id)
		_check(FileAccess.file_exists("res://assets/sprites/items/%s.png" % id), "%s: ícone" % id)
		_check(FileAccess.file_exists("res://assets/chars/plb_%s.png" % id) and app.has(id), "%s: camada na mão" % id)
		_check(loot.contains('"%s"' % id) or shops.contains('"%s"' % id), "%s: distribuído (loja/loot)" % id)
	_check(shops.contains('"iron_mace"') and loot.contains('"iron_mace"'), "iron_mace em loja e no loot")
	_check(int(idb.get_equip("chitin_claws").get("attack", 0)) > 0, "Garras de Quitina somam ataque (soco)")

func _check_kits() -> void:
	print("=== kits por arquétipo")
	var db := _g("PlayerClassDB")
	var kits: Dictionary = db.base_def().get("skill_kits", {})
	_check(String(kits["unarmed"]["main"]["primary"]) == "punch", "kit unarmed: Soco como ataque padrão")
	var pal: Dictionary = db.starting_kit(db.archetype_profile("paladin"))
	_check(String(pal["equipment"].get("weapon", "")) == "iron_mace", "paladino: martelo de uma mão (%s)" % pal["equipment"].get("weapon", ""))
	_check(WT.of_item(String(pal["equipment"].get("shield", ""))) == "shield", "paladino: escudo")
	_check(String(pal["primary"]) == "melee_strike", "paladino: Golpe")
	var prof: Dictionary = db.get_archetype("paladin")["profile"]
	_check(int(prof.get("holy", 0)) > 0 and int(prof.get("archery", 0)) == 0, "perfil do paladino: luz, sem arco")
	_check(not String(db.archetype_description("paladin")).contains("arco"), "descrição do paladino sem arco")
	for id in db.archetype_ids():
		if id == "paladin":
			continue
		var skills: Dictionary = db.archetype_profile(id)
		var k: Dictionary = db.starting_kit(skills)
		var top: String = db.top_skills(skills, 1)[0]
		var main: Dictionary = kits[top]["main"]
		var want_w := String(main.get("weapon", ""))
		_check(String(k["equipment"].get("weapon", "")) == want_w and String(k["primary"]) == String(main["primary"]),
			"%s: kit da skill %s (%s / %s)" % [id, top, want_w, main["primary"]])
	var arc: Dictionary = db.starting_kit(db.archetype_profile("archer"))
	_check(WT.of_item(String(arc["equipment"].get("weapon", ""))) == "bow" and String(arc["primary"]) == "arrow_basic", "arqueiro continua com arco")
	var monk: Dictionary = db.starting_kit(db.archetype_profile("monk"))
	_check(not (monk["equipment"] as Dictionary).has("weapon") and String(monk["primary"]) == "punch", "monge: sem arma, Soco")

# --- jogo -----------------------------------------------------------------------

func _check_paladin_game() -> void:
	print("=== partida nova: preset Paladino")
	_check(String(_g("GameState").player_class) == "paladin", "arquétipo paladino (%s)" % _g("GameState").player_class)
	_check(_eq().get_item("weapon") == "iron_mace", "começa com o martelo de uma mão")
	_check(WT.of_item(_eq().get_item("shield")) == "shield", "começa com escudo (%s)" % _eq().get_item("shield"))
	_check(_caster().get_primary() == "melee_strike", "ataque padrão Golpe")
	var bow := false
	var inv: Node = _player().get_node("Inventory")
	for s in inv.slots:
		if not (s as Dictionary).is_empty() and WT.of_item(String(s["item_id"])) == "bow":
			bow = true
	_check(not bow and WT.of_item(_eq().get_item("weapon")) != "bow", "sem arco")
	_check(_caster().primary_options().has("punch"), "paladino também tem o Soco no seletor")

func _check_picker() -> void:
	print("=== seletor de ataque")
	var c := _caster()
	var eq := _eq()
	for w in ["", "iron_sword", "short_bow", "iron_mace"]:
		eq.slots["weapon"] = w
		eq.slots["shield"] = ""
		_check(c.primary_options().has("punch"), "Soco no seletor com arma '%s'" % w)
	eq.slots["weapon"] = "short_bow"
	_check(c.set_primary("punch") and c.get_primary() == "punch" and c.primary_is_melee(), "Soco escolhido com arco na mão")
	var picker := get_first_node_in_group("attack_picker")
	picker.open_picker()
	await _wait(2)
	var found := false
	for b in picker.get("_list").get_children():
		if b.has_meta("spell_id") and String(b.get_meta("spell_id")) == "punch":
			found = true
	_check(found, "AttackPicker lista o Soco")
	picker.close()
	eq.slots["weapon"] = ""
	_check(c.primary_options().has("punch"), "sem arma: Soco no seletor")

func _check_damage() -> void:
	print("=== dano do Soco")
	var p := _player()
	var st := _stats()
	var eq := _eq()
	for s in EQ.SLOTS:
		eq.slots[s] = ""
	st.set_skills({"heavy": 5, "defense": 5}, 0)
	st.set_modifiers({})
	var raw: int = int(p.get("melee_damage")) + int(Punch.UNARMED_BONUS) + int(Punch.level_attack(p))
	var want := int(round(raw * Punch.hit_mult()))
	_check(Punch.base_damage(p) == want, "punhos sem nada: %d (= (%d) × %.3f)" % [Punch.base_damage(p), raw, Punch.hit_mult()])
	eq.slots["weapon"] = "thunder_hammer"
	_check(Punch.base_damage(p) == want, "arma não muda o Soco (Martelo do Trovão: %d)" % Punch.base_damage(p))
	_check(int(p.call("melee_base_damage")) > Punch.base_damage(p), "o Golpe com arma bate mais que o soco")
	eq.slots["weapon"] = "iron_dagger"
	eq.slots["shield"] = "iron_dagger"
	_check(Punch.base_damage(p) == want, "faca na mão oposta também não entra")
	eq.slots["shield"] = ""
	eq.slots["gloves"] = "chitin_claws"
	var ga := int(_g("ItemDB").get_equip("chitin_claws")["attack"])
	_check(Punch.gloves_attack(p) == ga, "ataque das luvas lido (%d)" % ga)
	_check(Punch.base_damage(p) == int(round((raw + ga) * Punch.hit_mult())), "luvas somam no Soco (%d)" % Punch.base_damage(p))
	eq.slots["gloves"] = ""
	eq.slots["weapon"] = ""
	var d0: int = Punch.damage(p, st, false)
	st.set_skills({"unarmed": 5, "defense": 5}, 0)
	var d5: int = Punch.damage(p, st, false)
	_check(d5 > d0 and d5 == int(round(want * st.skill_mult("unarmed"))), "escala com Punhos (%d → %d)" % [d0, d5])
	st.set_skills({"heavy": 5, "defense": 5}, 0)
	_check(Punch.damage(p, st, false) == d0, "Armas Pesadas não muda o Soco")
	# Os punhos endurecem com o nível (o Soco não usa a arma).
	var lv: int = st.level
	st.level = 41
	_check(int(Punch.level_attack(p)) == 10, "nível 41: +10 de ataque dos punhos")
	_check(Punch.base_damage(p) == int(round((int(p.get("melee_damage")) + int(Punch.UNARMED_BONUS) + 10) * Punch.hit_mult())), "nível sobe o Soco (%d)" % Punch.base_damage(p))
	st.level = lv

func _check_mods() -> void:
	print("=== modificadores do Soco")
	var p := _player()
	var st := _stats()
	st.set_skills({"heavy": 5, "defense": 5}, 0)
	st.set_modifiers({})
	var d0: int = Punch.damage(p, st, false)
	var g0: int = st.compute_damage(int(p.call("melee_base_damage")), "melee", false, "heavy")
	st.set_modifiers({"punch_damage_pct": 0.5})
	var d1: int = Punch.damage(p, st, false)
	_check(d1 == int(round(Punch.base_damage(p) * 1.5)), "punch_damage_pct +50%% (%d → %d)" % [d0, d1])
	_check(st.compute_damage(int(p.call("melee_base_damage")), "melee", false, "heavy") == g0, "punch_damage_pct não mexe no Golpe")
	st.set_modifiers({"punch_speed_pct": 0.5})
	_check(is_equal_approx(Punch.cooldown(st), Punch.base_cooldown() / 1.5), "punch_speed_pct: recarga %.3f" % Punch.cooldown(st))
	st.set_modifiers({"punch_speed_pct": 10.0})
	_check(Punch.cooldown(st) >= Punch.MIN_COOLDOWN, "recarga tem piso")
	st.set_modifiers({})
	_check(is_equal_approx(Punch.cooldown(st), Punch.base_cooldown()), "sem modificador: recarga base")
	# Pelo PerkSystem (passivo com a chave nova).
	var mods: Dictionary = {"punch_damage_pct": 0.1}
	st.set_modifiers(mods)
	_check(is_equal_approx(st.get_mod("punch_damage_pct"), 0.1), "ST.get_mod lê punch_damage_pct")
	st.set_modifiers({})

func _spawn_mob(offset: Vector2) -> Node2D:
	var e: Node2D = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
	e.set("enemy_id", "rat")
	var map: Node2D = _g("WorldManager").get_current_map()
	e.position = map.to_local(_player().global_position + offset)
	map.add_child(e)
	await _wait(2)
	for i in 3:
		await physics_frame
	e.set_physics_process(false)
	var s: Node = e.get_node("Stats")
	s.max_hp = 100000
	s.hp = 100000
	s.defense = 0
	return e

func _check_live_punch() -> void:
	print("=== soco de verdade")
	var p := _player()
	var st := _stats()
	var c := _caster()
	var eq := _eq()
	for s in EQ.SLOTS:
		eq.slots[s] = ""
	eq.slots["weapon"] = "iron_sword"
	st.set_skills({"unarmed": 5, "defense": 5}, 0)
	st.set_modifiers({})
	_check(c.set_primary("punch"), "escolhe o Soco")
	var mob := await _spawn_mob(Vector2(32, 0))
	p.call("_set_lock_target", mob)
	st.stamina = st.max_stamina
	p.set("_attack_cd", 0.0)
	var s0: float = st.stamina
	p.call("_primary_attack")
	var hit := 100000 - int(mob.get_node("Stats").hp)
	var want: int = Punch.damage(p, st, false)
	_check(hit > 0, "o Soco acerta o mob da frente (%d)" % hit)
	_check(hit == want or hit == int(round(want * ST.CRIT_MULTIPLIER)) or hit >= want, "dano do soco ≈ punhos (%d, esperado %d)" % [hit, want])
	_check(hit < st.compute_damage(int(p.call("melee_base_damage")), "melee", false, "blades") * 2, "soco não usa a espada")
	_check(is_equal_approx(float(p.get("_attack_cd")), Punch.cooldown(st)), "recarga do Soco (%.2f)" % float(p.get("_attack_cd")))
	_check(st.stamina < s0, "gasta vigor")
	st.set_modifiers({"punch_speed_pct": 0.25})
	p.set("_attack_cd", 0.0)
	p.call("_primary_attack")
	_check(is_equal_approx(float(p.get("_attack_cd")), Punch.base_cooldown() / 1.25), "punch_speed_pct na recarga real")
	st.set_modifiers({})
	# Golpe com a espada: recarga da espada (o Soco é mais rápido).
	c.set_primary("melee_strike")
	p.set("_attack_cd", 0.0)
	p.call("_primary_attack")
	_check(float(p.get("_attack_cd")) > Punch.cooldown(st), "Golpe de espada mais lento que o Soco")
	p.call("release_target_lock")
	mob.queue_free()
	await _wait(2)

func _check_monk() -> void:
	print("=== base do monge")
	var p := _player()
	var st := _stats()
	var c := _caster()
	var eq := _eq()
	for s in EQ.SLOTS:
		eq.slots[s] = ""
	st.set_skills({"unarmed": 5, "defense": 5}, 0)
	st.set_modifiers({})
	var sdb := _g("SpellDB")
	var fl: Dictionary = sdb.get_spell("monk_flurry")
	var hm := float(fl["hit_mult"])
	var exp0 := int(round(Punch.damage(p, st, false) * hm))
	var d: int = U.damage(p, fl, st, hm)
	_check(d == exp0 or st.last_hit_crit, "Rajada: %.0f%% do Soco (%d, esperado %d)" % [hm * 100, d, exp0])
	eq.slots["weapon"] = "thunder_hammer"
	d = U.damage(p, fl, st, hm)
	_check(d == exp0 or st.last_hit_crit, "Rajada ignora a arma (%d)" % d)
	eq.slots["weapon"] = ""
	st.set_modifiers({"punch_damage_pct": 0.5})
	var exp1 := int(round(Punch.damage(p, st, false) * hm))
	_check(exp1 > exp0, "punch_damage_pct sobe a Rajada (%d → %d)" % [exp0, exp1])
	st.set_modifiers({})
	var cp: Dictionary = sdb.get_spell("monk_counter_palm")
	var cm := float(cp["counter_mult"])
	var dc: int = U.damage(p, cp, st, cm)
	var expc := int(round(Punch.damage(p, st, false) * cm))
	_check(dc == expc or st.last_hit_crit, "Palma Refletora: %.0f%% do Soco (%d)" % [cm * 100, dc])
	# Punhos do Trovão: raio fixo = punch_pct × Soco.
	st.mana = 9999.0
	st.stamina = 9999.0
	c.set_loadout(["monk_thunder_fists", "", "", "", ""] as Array[String])
	_check(c.cast(0), "Punhos do Trovão lança")
	await _wait(2)
	var ench := p.get_node_or_null("V9WeaponEnchant")
	_check(ench != null, "encantamento ativo")
	if ench:
		var el: Dictionary = (ench.get("effects") as Array)[0]
		var want := int(round(float(sdb.get_spell("monk_thunder_fists")["punch_pct"]) * Punch.damage(p, st, false)))
		_check(int(el.get("flat", 0)) == maxi(1, want) and String(el.get("element", "")) == "lightning", "raio fixo = fração do Soco (%d)" % int(el.get("flat", 0)))
		var info: Dictionary = IE.elemental(IE.equipped_effects(p))
		_check(int(info["flat"]) == int(el.get("flat", 0)), "ItemEffects soma o raio fixo")
		var mob := await _spawn_mob(Vector2(-64, 0))
		var dealt: int = IE.deal_hit(p, mob, 10)
		_check(dealt == 10 + int(el.get("flat", 0)), "acerto com raio fixo (%d)" % dealt)
		mob.queue_free()
		p.remove_child(ench)
		ench.queue_free()
	c.set_loadout(["heal_self", "", "", "", ""] as Array[String])
	await _wait(2)

func _check_old_save() -> void:
	print("=== save antigo")
	var p := _player()
	var c := _caster()
	var old: Dictionary = p.call("serialize")
	old["spells"] = {"loadout": ["heal_self", "", "", "", ""], "primary": "melee_strike"}
	p.call("deserialize", old)
	await _wait(2)
	_check(c.primary_options().has("punch"), "save antigo: Soco no seletor")
	_check(c.set_primary("punch"), "save antigo: dá para escolher o Soco")
	_check(_g("SaveSystem").save_game(), "save_game")
	c.set_primary("melee_strike")
	_check(_g("SaveSystem").load_game(), "load_game")
	await _wait(3)
	_check(_caster().get_primary() == "punch", "Soco volta do save como ataque padrão")

func _check_mace_equip() -> void:
	print("=== martelo + escudo")
	var eq := _eq()
	for s in EQ.SLOTS:
		eq.slots[s] = ""
	_check(eq.equip_direct("iron_mace"), "equipa o martelo")
	_check(eq.equip_direct("iron_shield"), "equipa o escudo junto")
	_check(eq.get_item("weapon") == "iron_mace" and eq.get_item("shield") == "iron_shield", "martelo e escudo ficam juntos")
	var prof: Dictionary = eq.melee_profile()
	_check(String(prof["type"]) == "mace" and float(prof["stun_chance"]) > 0.0, "perfil do golpe: martelo com atordoar")
	_check(is_equal_approx(float(prof["cooldown"]), float(WT.get_type("mace")["cooldown"])), "recarga do martelo com escudo comum")
	_check(eq.melee_skill() == "heavy", "golpe do martelo escala com Armas Pesadas")
	_check(not eq.type_mods().has("move_speed_pct"), "martelo não deixa lento")
	eq.equip_direct("iron_warhammer")
	_check(eq.get_item("shield") == "", "martelo de DUAS mãos ainda tira o escudo")

func _check_monk_game() -> void:
	print("=== partida nova: monge e arqueiro")
	var p := _player()
	p.call("start_new_character", _g("PlayerClassDB").archetype_profile("monk"))
	await _wait(2)
	_check(_eq().get_item("weapon") == "", "monge sem arma")
	_check(_caster().get_primary() == "punch", "monge: Soco é o ataque padrão")
	p.call("start_new_character", _g("PlayerClassDB").archetype_profile("archer"))
	await _wait(2)
	_check(WT.of_item(_eq().get_item("weapon")) == "bow" and _caster().get_primary() == "arrow_basic", "arqueiro: arco e Flecha Simples")
	_check(_caster().primary_options().has("punch"), "arqueiro também tem o Soco")
	p.call("start_new_character", _g("PlayerClassDB").archetype_profile("knight"))
	await _wait(2)
	_check(_eq().get_item("weapon") == "rusty_sword" and _caster().get_primary() == "melee_strike", "cavaleiro: espada e Golpe (inalterado)")
