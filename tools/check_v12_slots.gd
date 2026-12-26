extends SceneTree
## Checagem da v12, parte R (docs/roadmap_v12.md, Agente R):
##  - ARCO: magias com `requires_weapon: ["bow"]` (lista exata abaixo) só
##    ficam disponíveis com arco na mão principal — somem da barra (o slot
##    é lembrado e a magia volta ao reequipar), do seletor de ataque padrão
##    e de "fora da barra" na árvore; `cast`/`cast_primary` recusam; o
##    ataque padrão de arco cai no Golpe e volta com o arco; save/load;
##  - SLOTS NOVOS (legs, boots, gloves, shoulders, belt): rótulos, equipar e
##    desequipar, somatórios (defesa, poder mágico, passivos de velocidade,
##    crítico, vida e vigor), skill `defense`, comparação/tooltip, save novo
##    e save antigo (4 slots), boneco da UI com 11 slots, sem arte não quebra;
##  - os 15 ITENS BASE (ids do roadmap): slot, tier crescente, bônus pedidos
##    por tipo e presença em loja, baú ou loot de região.
##
## Uso (nunca no save real):
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_v12_slots.gd -- --save-path=<tmp>/

const NEW_SLOTS := ["legs", "boots", "gloves", "shoulders", "belt"]
const SLOT_LABELS := {"legs": "Calças", "boots": "Botas", "gloves": "Luvas", "shoulders": "Ombros", "belt": "Cinto"}
## id -> [slot, tier]
const BASE_ITEMS := {
	"cloth_pants": ["legs", 1], "leather_pants": ["legs", 2], "plate_greaves": ["legs", 3],
	"leather_boots": ["boots", 1], "iron_boots": ["boots", 2], "swift_boots": ["boots", 3],
	"leather_gloves": ["gloves", 1], "iron_gauntlets": ["gloves", 2], "silk_gloves": ["gloves", 3],
	"leather_pauldrons": ["shoulders", 1], "iron_pauldrons": ["shoulders", 2], "arcane_mantle": ["shoulders", 3],
	"rope_belt": ["belt", 1], "leather_belt": ["belt", 2], "warlord_belt": ["belt", 3],
}
## Itens de tecido mágico: precisam de `magic_power`.
const MAGIC_CLOTH := ["silk_gloves", "arcane_mantle"]
## Magias que disparam flechas (ou encantam as flechas) — exigem arco.
const BOW_SPELLS := ["arrow_basic", "arrow_shot", "holy_arrow", "triple_shot", "arrow_rain",
	"archer_multishot", "archer_arrow_rain", "archer_frost_arrows", "winter_fan"]

## Scripts carregados em runtime (não pelo class_name): em `--script` as
## classes que usam autoloads não compilam antes deles existirem.
var EQ: Script
var SC: Script
var WT: Script

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 200000:
		printerr("check_v12_slots: tempo esgotado")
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
		printerr("check_v12_slots: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	EQ = load("res://scripts/inventory/equipment.gd")
	SC = load("res://scripts/combat/spell_caster.gd")
	WT = load("res://scripts/inventory/weapon_types.gd")
	_check_slot_consts()
	_check_items_data()
	_check_distribution()
	_check_spells_data()
	await _new_game()
	await _go_clear_spot()
	await _check_equip_and_sums()
	await _check_bow_rules()
	await _check_bow_ui()
	await _check_save()
	await _check_ui()
	_g("SaveSystem").delete_save()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_v12_slots: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- util ------------------------------------------------------------------------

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

func _eq() -> Node:
	return _player().get_node("Equipment")

func _inv() -> Node:
	return _player().get_node("Inventory")

func _stats() -> Node:
	return _player().get_node("Stats")

func _caster() -> Node:
	return _player().get_node("SpellCaster")

const SPOT := Vector2(12 * 32 + 16, 42 * 32 + 16)

func _go_clear_spot() -> void:
	if _g("WorldManager").current_map_id != "overworld":
		_g("WorldManager").load_map_now("overworld")
		await _wait(8)
	paused = false
	_player().get("_mover").teleport(SPOT)
	await _wait(2)
	for e in get_nodes_in_group("enemy"):
		if e.global_position.distance_to(_player().global_position) < 1200:
			e.queue_free()
	await _wait(3)

func _reset_gear() -> void:
	_eq().clear()
	var inv := _inv()
	for i in inv.slots.size():
		inv.slots[i] = {}
	inv.changed.emit()

func _give(item_id: String) -> int:
	_inv().add_item(item_id, 1)
	for i in _inv().slots.size():
		var s: Dictionary = _inv().slots[i]
		if not s.is_empty() and String(s["item_id"]) == item_id:
			return i
	return -1

func _equip(item_id: String) -> bool:
	var i := _give(item_id)
	return _eq().equip_from_inventory(i) if i >= 0 else false

func _full() -> void:
	var s := _stats()
	s.hp = s.max_hp
	s.mana = s.max_mana
	s.stamina = s.max_stamina

func _passive(item_id: String) -> Dictionary:
	var out := {}
	for e in _g("ItemDB").get_effects(item_id):
		if e is Dictionary and String(e.get("type", "")) == "passive":
			var m: Dictionary = e.get("mods", {})
			for k in m:
				out[k] = float(out.get(k, 0.0)) + float(m[k])
	return out

func _projectiles() -> int:
	var n := 0
	for c in current_scene.get_children():
		if c is Node2D and c.has_method("setup") and "slow_factor" in c:
			n += 1
	return n

# --- dados -----------------------------------------------------------------------

func _check_slot_consts() -> void:
	print("=== slots")
	var slots: Array = EQ.SLOTS
	_check(slots.size() == 11, "EQ.SLOTS tem 11 slots (%d)" % slots.size())
	_check(slots.slice(0, 4) == ["weapon", "armor", "helmet", "shield"], "os 4 slots antigos continuam primeiro (ordem do save)")
	for s in NEW_SLOTS:
		_check(slots.has(s), "slot %s existe" % s)
		_check(String(EQ.SLOT_NAMES.get(s, "")) == SLOT_LABELS[s], "rótulo de %s = %s" % [s, SLOT_LABELS[s]])

func _check_items_data() -> void:
	print("=== 15 itens base")
	var db := _g("ItemDB")
	var by_slot := {}
	for id: String in BASE_ITEMS:
		var slot := String(BASE_ITEMS[id][0])
		_check(db.has_item(id), "%s existe" % id)
		if not db.has_item(id):
			continue
		var item: Dictionary = db.get_item(id)
		var eq: Dictionary = db.get_equip(id)
		_check(String(eq.get("slot", "")) == slot, "%s vai no slot %s" % [id, slot])
		_check(String(item.get("type", "")) == slot, "%s tem type %s" % [id, slot])
		_check(not String(item.get("name", "")).is_empty() and not String(item.get("description", "")).is_empty(), "%s tem nome e descrição" % id)
		_check(EQ.item_skill(id) == "defense", "%s escala com Defesa" % id)
		_check(WT.of_item(id) == "", "%s não tem tipo de arma" % id)
		_check(not bool(item.get("stack", true)), "%s não empilha" % id)
		_check(int(eq.get("defense", 0)) <= 6, "%s: defesa modesta (%d)" % [id, int(eq.get("defense", 0))])
		_check(not eq.has("move_speed_pct"), "%s: velocidade vem dos passivos (sem dobrar no equip)" % id)
		var mods := _passive(id)
		match slot:
			"boots":
				_check(float(mods.get("move_speed_pct", 0.0)) > 0.0, "%s dá velocidade" % id)
			"gloves":
				_check(float(mods.get("crit_chance", 0.0)) > 0.0, "%s dá crítico" % id)
			"belt":
				_check(float(mods.get("max_hp", 0.0)) > 0.0 or float(mods.get("max_stamina", 0.0)) > 0.0, "%s dá vida/vigor máximo" % id)
		if MAGIC_CLOTH.has(id):
			_check(int(eq.get("magic_power", 0)) > 0, "%s (tecido mágico) dá poder mágico" % id)
		if not by_slot.has(slot):
			by_slot[slot] = {}
		by_slot[slot][int(BASE_ITEMS[id][1])] = id
	# Tier crescente dentro do slot: valor sobe e o "poder" não cai.
	for slot: String in by_slot:
		var tiers: Dictionary = by_slot[slot]
		for t in [2, 3]:
			if not tiers.has(t) or not tiers.has(t - 1):
				continue
			var a := String(tiers[t - 1])
			var b := String(tiers[t])
			_check(int(db.get_item(b).get("value", 0)) > int(db.get_item(a).get("value", 0)), "%s: %s vale mais que %s" % [slot, b, a])
			_check(_power(b) >= _power(a), "%s: %s não é mais fraco que %s" % [slot, b, a])

## Soma grosseira do valor dos atributos (defesa, poder mágico e passivos).
func _power(id: String) -> float:
	var eq: Dictionary = _g("ItemDB").get_equip(id)
	var p := float(eq.get("defense", 0)) + float(eq.get("magic_power", 0))
	var m := _passive(id)
	p += float(m.get("move_speed_pct", 0.0)) * 50.0 + float(m.get("crit_chance", 0.0)) * 100.0
	p += float(m.get("max_hp", 0.0)) / 10.0 + float(m.get("max_stamina", 0.0)) / 10.0
	return p

func _check_distribution() -> void:
	print("=== lojas, baús e loot")
	var where := {}
	var shops: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/shops.json"))
	for sid: String in shops:
		if not (shops[sid] is Dictionary):
			continue
		for e: Dictionary in shops[sid].get("stock", []):
			var id := String(e.get("item_id", ""))
			if BASE_ITEMS.has(id):
				where[id] = int(where.get(id, 0)) + 1
				_check(int(e.get("price", 0)) >= int(_g("ItemDB").get_item(id).get("value", 0)), "%s: preço em %s ≥ valor" % [id, sid])
	# v14: só os comuns são vendidos; os outros vêm de baú/loot.
	for id: String in BASE_ITEMS:
		if _g("ItemDB").tier(id) == "common":
			_check(int(where.get(id, 0)) > 0, "%s (comum) está em alguma loja" % id)
		else:
			_check(int(where.get(id, 0)) == 0, "%s (não comum) não é vendido" % id)
	var tiers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/loot_tiers.json"))["tiers"]
	var in_loot := {}
	for t: String in tiers:
		for e: Dictionary in tiers[t].get("items", []):
			var id := String(e.get("item_id", ""))
			if BASE_ITEMS.has(id):
				in_loot[id] = true
				_check(abs(int(t) - _loot_tier_of(id)) <= 2, "%s no loot do tier %s (tier do item %d)" % [id, t, _loot_tier_of(id)])
	for id: String in BASE_ITEMS:
		_check(in_loot.has(id), "%s cai no loot de região" % id)
	var chests: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/chests.json"))
	var in_chest := 0
	for cid: String in chests:
		if not (chests[cid] is Dictionary):
			continue
		for e: Dictionary in chests[cid].get("items", []):
			if BASE_ITEMS.has(String(e.get("item_id", ""))):
				in_chest += 1
	_check(in_chest >= 10, "itens base em baús de masmorra (%d)" % in_chest)
	# Lojas por tipo: seda/arcano na loja de magia; tier 1 na loja geral.
	var mage: Array = []
	for e: Dictionary in shops["mage_shop"]["stock"]:
		mage.append(String(e["item_id"]))
	_check(not mage.has("silk_gloves") and not mage.has("arcane_mantle"), "Torre Arcana não vende os de seda/arcanos (não comuns)")
	var general: Array = []
	for e: Dictionary in shops["general_store"]["stock"]:
		general.append(String(e["item_id"]))
	_check(general.has("cloth_pants") and general.has("rope_belt"), "Loja Geral vende calças de pano e cinto de corda")

## Tier de loot "natural" do item (tier 1 → região 1, tier 2 → 2, tier 3 → 4).
func _loot_tier_of(id: String) -> int:
	return [0, 1, 2, 4][int(BASE_ITEMS[id][1])]

func _check_spells_data() -> void:
	print("=== requires_weapon")
	var db := _g("SpellDB")
	var with_req: Array[String] = []
	for sid in db.all_ids():
		var req: Variant = db.get_spell(String(sid)).get("requires_weapon", null)
		if req == null:
			continue
		with_req.append(String(sid))
		_check(req is Array and not (req as Array).is_empty(), "%s: requires_weapon é lista" % sid)
		if req is Array:
			for t in req:
				_check(WT.has_type(String(t)), "%s: tipo %s existe em weapon_types.json" % [sid, t])
	for sid in BOW_SPELLS:
		_check(db.has_spell(sid), "magia %s existe" % sid)
		var req: Array = SC.required_weapons(sid)
		_check(req.size() == 1 and String(req[0]) == "bow", "%s exige arco" % sid)
	for sid in with_req:
		_check(BOW_SPELLS.has(sid), "%s com requires_weapon está na lista esperada" % sid)
	# Nenhuma magia fora da lista dispara flecha (fx/vfx de flecha).
	for sid in db.all_ids():
		var sp: Dictionary = db.get_spell(String(sid))
		var fx := String(sp.get("fx", "")) + JSON.stringify(sp.get("vfx", {}))
		if fx.contains("arrow") and not BOW_SPELLS.has(String(sid)):
			_check(false, "%s usa visual de flecha mas não exige arco" % sid)

# --- jogo -------------------------------------------------------------------------

func _check_equip_and_sums() -> void:
	print("=== equipar e somatórios")
	_reset_gear()
	await _wait(1)
	var st := _stats()
	var eq := _eq()
	var def0: int = eq.get_defense()
	var mp0: int = eq.get_magic_power()
	var spd0: float = st.get_mod("move_speed_pct")
	var crit0: float = st.get_mod("crit_chance")
	var hp0: int = st.max_hp
	var stam0: int = st.max_stamina
	var set := ["plate_greaves", "swift_boots", "silk_gloves", "arcane_mantle", "warlord_belt"]
	var exp_def := 0
	var exp_mp := 0
	var exp := {}
	for id in set:
		_check(_equip(id), "equipa %s" % id)
		var e: Dictionary = _g("ItemDB").get_equip(id)
		exp_def += int(e.get("defense", 0))
		exp_mp += int(e.get("magic_power", 0))
		var m := _passive(id)
		for k in m:
			exp[k] = float(exp.get(k, 0.0)) + float(m[k])
	await _wait(1)
	for id in set:
		_check(eq.get_item(String(_g("ItemDB").get_equip(id)["slot"])) == id, "%s no slot certo" % id)
		_check(not _inv().has_item(id), "%s saiu da mochila" % id)
	_check(eq.get_defense() == def0 + exp_def, "defesa soma os slots novos (%d)" % eq.get_defense())
	_check(st.defense == eq.get_defense(), "Stats.defense = defesa do equipamento")
	_check(eq.get_magic_power() == mp0 + exp_mp, "poder mágico soma luvas de seda + manto arcano")
	_check(is_equal_approx(st.get_mod("move_speed_pct") - spd0, float(exp.get("move_speed_pct", 0.0))), "velocidade das botas no Stats")
	_check(is_equal_approx(st.get_mod("crit_chance") - crit0, float(exp.get("crit_chance", 0.0))), "crítico das luvas no Stats")
	_check(st.max_hp == hp0 + int(exp.get("max_hp", 0)), "vida máxima do cinto (%d → %d)" % [hp0, st.max_hp])
	_check(st.max_stamina == stam0 + int(exp.get("max_stamina", 0)), "vigor máximo do cinto")
	# Trocar por outro do mesmo slot devolve o antigo à mochila.
	_check(_equip("leather_boots"), "troca as botas")
	_check(eq.get_item("boots") == "leather_boots" and _inv().has_item("swift_boots"), "botas antigas voltam à mochila")
	# Reequipar não acumula passivos.
	_equip("swift_boots")
	await _wait(1)
	_check(is_equal_approx(st.get_mod("move_speed_pct") - spd0, float(exp.get("move_speed_pct", 0.0))), "reequipar botas não acumula velocidade")
	# Comparação com o equipado (tooltip).
	_give("iron_boots")
	var cmp: String = _g("ItemDB").compare_bbcode("iron_boots", eq)
	_check(cmp.contains("Botas Ligeiras") and cmp.contains("Defesa"), "comparação das botas com as equipadas")
	_check(cmp.contains("-6% Velocidade"), "comparação mostra a diferença de velocidade (passivo)")
	var cmp_empty: String = _g("ItemDB").compare_bbcode("iron_pauldrons", null)
	_check(cmp_empty.is_empty(), "comparação sem Equipment = vazia")
	var desc: String = _g("ItemDB").describe("warlord_belt")
	_check(desc.contains("Vida máxima") and desc.contains("Defesa") and desc.contains("Cinto"), "tooltip do cinto mostra tipo, defesa e vida")
	_check(_g("ItemDB").describe("swift_boots").contains("Velocidade"), "tooltip das botas mostra a velocidade")
	# Desequipar tudo: volta ao normal.
	for s in NEW_SLOTS:
		_check(eq.unequip(s), "desequipa %s" % s)
	await _wait(1)
	_check(eq.get_defense() == def0 and eq.get_magic_power() == mp0, "sem slots novos: defesa e poder mágico voltam")
	_check(is_equal_approx(st.get_mod("move_speed_pct"), spd0) and is_equal_approx(st.get_mod("crit_chance"), crit0), "sem slots novos: passivos voltam")
	_check(st.max_hp == hp0 and st.max_stamina == stam0, "sem cinto: vida e vigor máximos voltam")
	# Item de slot novo não vai em outro slot nem na mão oposta.
	_check(eq.target_slot_for("iron_gauntlets", true) == "", "luvas não vão na mão oposta")

func _check_bow_rules() -> void:
	print("=== arco")
	_reset_gear()
	var c := _caster()
	_check(_equip("short_bow"), "equipa o arco curto")
	var lo: Array[String] = ["heal_self", "arrow_shot", "", "", ""]
	c.set_loadout(lo)
	_check(c.set_primary("arrow_basic"), "Flecha Simples vira ataque padrão com arco")
	_check(c.primary_options().has("arrow_basic") and c.primary_options().has("arrow_shot"), "com arco: magias de flecha no seletor")
	_check(c.is_spell_available("arrow_shot"), "com arco: Disparo disponível")
	_full()
	var n0 := _projectiles()
	_check(c.cast(1), "com arco: Disparo é lançado")
	await _wait(1)
	_check(_projectiles() > n0, "com arco: projétil criado")
	_check(_eq().unequip("weapon"), "tira o arco")
	await _wait(1)
	_check(c.loadout[1] == "arrow_shot", "sem arco: slot da barra lembra o Disparo")
	_check(not c.is_spell_available("arrow_shot"), "sem arco: Disparo indisponível")
	_check(c.weapon_block_reason("arrow_shot").contains("arco"), "motivo cita o arco (%s)" % c.weapon_block_reason("arrow_shot"))
	for sid in BOW_SPELLS:
		_check(not c.primary_options().has(sid), "sem arco: %s fora do seletor" % sid)
	_check(c.get_primary() == "melee_strike", "sem arco: ataque padrão cai no Golpe")
	_check(c.chosen_primary() == "arrow_basic", "sem arco: a escolha (Flecha Simples) fica lembrada")
	_check(c.primary_is_melee(), "sem arco: ataque padrão é corpo a corpo")
	_full()
	var stam: float = _stats().stamina
	await _wait(1)
	n0 = _projectiles()
	c._cooldowns[1] = 0.0
	_check(not c.cast(1), "sem arco: cast do slot recusado")
	_check(c._cast_spell("arrow_rain") < 0.0, "sem arco: Chuva de Flechas recusada direto")
	_check(not c.cast_primary(), "sem arco: cast_primary não lança flecha")
	await _wait(1)
	_check(_projectiles() == n0, "sem arco: nenhum projétil")
	_check(is_equal_approx(_stats().stamina, stam), "sem arco: nada de vigor gasto")
	# Espada não é arco.
	_equip("iron_sword")
	await _wait(1)
	_check(not c.is_spell_available("arrow_shot") and c.get_primary() == "melee_strike", "com espada: magias de arco continuam fora")
	# Outro arco: tudo volta para o mesmo lugar.
	_check(_equip("elven_bow"), "equipa o arco élfico")
	await _wait(1)
	_check(c.loadout[1] == "arrow_shot" and c.is_spell_available("arrow_shot"), "com arco de novo: Disparo volta no slot 2")
	_check(c.get_primary() == "arrow_basic", "com arco de novo: Flecha Simples volta a ser o ataque padrão")
	# Magias sem exigência não mudam.
	_eq().unequip("weapon")
	await _wait(1)
	_check(c.is_spell_available("heal_self") and c.loadout[0] == "heal_self", "Cura fica na barra sem arco")
	# Escolher outro ataque sem arco troca de verdade.
	_check(c.set_primary("melee_strike"), "escolhe o Golpe sem arco")
	_equip("short_bow")
	await _wait(1)
	_check(c.get_primary() == "melee_strike", "com arco depois de escolher Golpe: fica o Golpe")
	c.set_primary("arrow_basic")
	_eq().unequip("weapon")
	await _wait(1)

func _check_bow_ui() -> void:
	print("=== arco na UI")
	var c := _caster()
	var bar: Node = _main.get_node("HUD/Root/SpellBar")
	await _wait(2)
	var hidden_slot: Node = null
	var visible_names: Array[String] = []
	for p in bar.get_children():
		if p.has_meta("hidden_spell"):
			hidden_slot = p
		visible_names.append(String(p.tooltip_text))
	_check(hidden_slot != null and String(hidden_slot.get_meta("hidden_spell")) == "arrow_shot", "barra: slot do Disparo aparece vazio (guardado)")
	var shows_arrow := false
	for t in visible_names:
		if t.begins_with("Disparo") or t.begins_with("Ataque padrão: Flecha"):
			shows_arrow = true
	_check(not shows_arrow, "barra: nenhuma magia de flecha visível sem arco")
	var prim: Node = bar.get_node_or_null("PrimarySlot")
	_check(prim != null and String(prim.tooltip_text).begins_with("Ataque padrão: Golpe"), "barra: ataque padrão mostra o Golpe")
	# Seletor de ataque padrão.
	var picker: Node = get_first_node_in_group("attack_picker")
	picker.open_picker()
	await _wait(2)
	var listed: Array[String] = []
	var note := false
	for b in picker._list.get_children():
		if b.has_meta("spell_id"):
			listed.append(String(b.get_meta("spell_id")))
		if String(b.name) == "HiddenPrimary":
			note = String(b.text).contains("Flecha Simples")
	_check(not listed.has("arrow_basic") and listed.has("melee_strike"), "seletor sem arco: sem Flecha Simples, com Golpe")
	_check(note, "seletor avisa que a Flecha Simples volta com arco")
	picker.close()
	await _wait(1)
	# Árvore: "fora da barra" sem as de arco.
	var pt: Node = _main.get_node_or_null("PerkTreePanel")
	_check(pt != null, "PerkTreePanel existe")
	if pt:
		pt.call("_refresh_loadout")
		var extras: Array[String] = []
		for ch in pt.get("_extra_row").get_children():
			extras.append(String(ch.name))
		_check(not extras.has("Extra_arrow_shot") and not extras.has("Extra_arrow_basic"), "árvore: magias de arco fora de \"fora da barra\"")
		var slot_tip := String((pt.get("_slots_row").get_child(1) as Control).tooltip_text)
		_check(slot_tip.contains("guardada"), "árvore: slot 2 mostra a magia guardada (%s)" % slot_tip)
		var known: Array = _g("PerkSystem").known_spells()
		_check(known.has("arrow_shot"), "Disparo continua conhecido (só escondido)")
	# Com arco tudo volta à UI.
	_equip("short_bow")
	await _wait(2)
	var back := false
	for p in bar.get_children():
		if String(p.tooltip_text).begins_with("Disparo"):
			back = true
	_check(back, "barra: Disparo reaparece com arco")
	prim = bar.get_node_or_null("PrimarySlot")
	_check(prim != null and String(prim.tooltip_text).begins_with("Ataque padrão: Flecha Simples"), "barra: ataque padrão volta à Flecha Simples")
	_eq().unequip("weapon")
	await _wait(1)

func _check_save() -> void:
	print("=== save")
	var c := _caster()
	_reset_gear()
	var lo: Array[String] = ["heal_self", "arrow_shot", "", "", ""]
	c.set_loadout(lo)
	_equip("short_bow")
	c.set_primary("arrow_basic")
	_eq().unequip("weapon")
	for id in ["leather_pants", "iron_boots", "iron_gauntlets", "iron_pauldrons", "leather_belt"]:
		_equip(id)
	await _wait(1)
	var def_before: int = _eq().get_defense()
	var hp_before: int = _stats().max_hp
	var data: Dictionary = _player().call("serialize")
	var saved: Dictionary = data["equipment"]["slots"]
	for s in NEW_SLOTS:
		_check(saved.has(s) and not String(saved[s]).is_empty(), "save guarda o slot %s" % s)
	_check(String(data["spells"]["primary"]) == "arrow_basic", "save sem arco guarda a Flecha Simples como ataque padrão")
	_check(String(data["spells"]["loadout"][1]) == "arrow_shot", "save guarda o Disparo no slot 2")
	# Round-trip pelo SaveSystem (arquivo na pasta temporária).
	_check(_g("SaveSystem").save_game(), "save_game")
	_reset_gear()
	var empty: Array[String] = ["", "", "", "", ""]
	c.set_loadout(empty)
	c.set_primary("melee_strike")
	_check(_g("SaveSystem").load_game(), "load_game")
	await _wait(3)
	for id in ["leather_pants", "iron_boots", "iron_gauntlets", "iron_pauldrons", "leather_belt"]:
		_check(_eq().get_item(String(_g("ItemDB").get_equip(id)["slot"])) == id, "load: %s equipado" % id)
	_check(_eq().get_defense() == def_before, "load: defesa igual (%d)" % _eq().get_defense())
	_check(_stats().max_hp == hp_before, "load: vida máxima com o cinto igual (sem acumular)")
	_check(c.loadout[1] == "arrow_shot" and not c.is_spell_available("arrow_shot"), "load sem arco: Disparo guardado e escondido")
	_check(c.get_primary() == "melee_strike" and c.chosen_primary() == "arrow_basic", "load sem arco: Golpe agora, Flecha Simples lembrada")
	_equip("short_bow")
	await _wait(1)
	_check(c.get_primary() == "arrow_basic" and c.is_spell_available("arrow_shot"), "load + arco: tudo de volta")
	# Save antigo (4 slots): slots novos vazios.
	var old: Dictionary = _player().call("serialize")
	old["equipment"] = {"slots": {"weapon": "iron_sword", "armor": "leather_armor", "helmet": "leather_cap", "shield": ""}}
	old["spells"] = {"loadout": ["heal_self", "", "", "", ""], "primary": "melee_strike"}
	_player().call("deserialize", old)
	await _wait(1)
	for s in NEW_SLOTS:
		_check(_eq().get_item(s) == "", "save antigo: %s vazio" % s)
	_check(_eq().get_item("armor") == "leather_armor" and _eq().get_item("weapon") == "iron_sword", "save antigo: resto carregado")
	_check(_eq().get_defense() == 4, "save antigo: defesa = armadura + gorro (%d)" % _eq().get_defense())
	var again: Dictionary = _player().call("serialize")
	_check((again["equipment"]["slots"] as Dictionary).size() == 11, "save novo depois do antigo tem os 11 slots")
	# Item removido do JSON num slot novo vira vazio.
	old["equipment"] = {"slots": {"weapon": "", "armor": "", "helmet": "", "shield": "", "boots": "botas_que_nao_existem"}}
	_player().call("deserialize", old)
	await _wait(1)
	_check(_eq().get_item("boots") == "", "item inexistente num slot novo vira vazio")

func _check_ui() -> void:
	print("=== UI do boneco")
	_reset_gear()
	var ip: Node = _main.get_node("InventoryPanel")
	var m: Node = get_first_node_in_group("character_menu")
	for id in ["cloth_pants", "leather_boots", "leather_gloves", "leather_pauldrons", "rope_belt", "iron_sword", "wooden_shield", "leather_armor", "leather_cap"]:
		_equip(id)
	m.open_tab("inventory")
	await _wait(3)
	var buttons: Dictionary = ip.get("_equip_buttons")
	_check(buttons.size() == 11, "boneco com 11 slots (%d)" % buttons.size())
	var rects: Array[Rect2] = []
	var doll: Control = ip.get_tab_content().find_child("Doll", true, false)
	for s in EQ.SLOTS:
		var b: Control = buttons.get(s)
		_check(b != null, "botão do slot %s" % s)
		if b == null:
			continue
		_check(String(b.get("item_id")) == _eq().get_item(s), "slot %s mostra o item equipado" % s)
		_check(b.focus_mode != Control.FOCUS_NONE, "slot %s focável (teclado/controle)" % s)
		var r := Rect2(b.position, b.size)
		for o in rects:
			_check(not r.intersects(o), "slot %s não sobrepõe outro" % s)
		rects.append(r)
		if doll:
			_check(Rect2(Vector2.ZERO, doll.size).encloses(r), "slot %s dentro do quadro do boneco" % s)
		# Sem ícone: nome no slot (arte ainda não feita) ou ícone.
		var btn := b as Button
		_check(btn.icon != null or not btn.text.is_empty(), "slot %s mostra ícone ou nome" % s)
	# Rótulos.
	var caps := {}
	for l in ip.get_tab_content().find_children("Cap_*", "Label", true, false):
		caps[String((l as Label).text)] = true
	for s in NEW_SLOTS:
		_check(caps.has(SLOT_LABELS[s]), "rótulo %s no boneco" % SLOT_LABELS[s])
	# Posições pedidas: elmo/ombros em cima, calças/botas embaixo.
	var y := func(s: String) -> float: return (buttons[s] as Control).position.y
	_check(y.call("helmet") <= y.call("armor") and y.call("shoulders") < y.call("gloves"), "elmo e ombros em cima")
	_check(y.call("legs") > y.call("belt") and y.call("boots") > y.call("belt"), "calças e botas embaixo")
	# Boneco recebe os slots novos.
	var de: Dictionary = ip.doll_equipment()
	_check(String(de.get("legs", "")) == "cloth_pants" and String(de.get("belt", "")) == "rope_belt", "boneco recebe calças e cinto")
	# Selecionar slot novo e desequipar pela UI.
	ip.call("_select_equip", "gloves")
	await _wait(1)
	_check(ip.selected_item() == "leather_gloves", "seleção do slot luvas")
	ip.call("_unequip", "gloves")
	await _wait(2)
	_check(_eq().get_item("gloves") == "" and _inv().has_item("leather_gloves"), "desequipa luvas pela UI")
	# Resumo da linha da mochila.
	var summary: Dictionary = ip.item_summary("leather_gloves")
	_check(String(summary["text"]).begins_with("Luvas"), "resumo da linha começa com Luvas (%s)" % summary["text"])
	_check(String(summary["text"]).contains("crítico +1%"), "resumo da linha mostra o crítico das luvas")
	# Tooltip rico do slot.
	var tip: Object = (buttons["belt"] as Control).call("_make_custom_tooltip", "")
	_check(tip != null, "tooltip do slot do cinto")
	if tip is Node:
		(tip as Node).queue_free()
	# Cabe na tela lógica (1280×720; 1920×1080 é a mesma tela escalada).
	var view := Rect2(Vector2.ZERO, Vector2(1280, 720))
	var out: Array = []
	_offscreen(ip.get_tab_content(), view, out)
	_check(out.is_empty(), "inventário: nada fora da tela 1280×720 %s" % [out.slice(0, 4)])
	m.close()
	await _wait(2)

## Controles visíveis fora de `view` (não desce em ScrollContainer).
func _offscreen(n: Node, view: Rect2, out: Array) -> void:
	for c in n.get_children():
		if not (c is Control) or not (c as Control).is_visible_in_tree():
			continue
		var r := (c as Control).get_global_rect()
		if not view.grow(1.0).encloses(r):
			out.append("%s %s" % [c.name, r])
		if not (c is ScrollContainer):
			_offscreen(c, view, out)
