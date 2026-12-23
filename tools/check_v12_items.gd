extends SceneTree
## Checagem da v12, parte I (variedade de itens; docs/roadmap_v12.md,
## Agente I). Itens "de variedade" = equipáveis com `rarity` comum/incomum/
## raro/épico e `biome` (gerados por tools/build_items_v12.py):
##  - dados: ids e nomes únicos (no items.json inteiro), raridade válida,
##    slot/type/weapon_type coerentes, skill válida, focos com magias que
##    existem, atributos dentro das faixas por tier (tier = tier do loot em
##    que o item cai) e abaixo dos lendários do mesmo tipo, efeitos leves
##    (elemental/on_hit só em raro/épico, sem rivalizar com os lendários);
##  - arte: ícone 32x32 e `pl` (sheets existentes) no appearance.json, faca
##    com `pl_off` para o dual wield;
##  - origem: todo item em pelo menos uma loja, baú ou loot; loot com o
##    bioma do item; épico nunca em loja; katana nunca comum nem no tier 1;
##    preço da loja ≥ valor;
##  - regras em jogo: o sorteio do loot de região respeita o bioma
##    (WorldRegions.roll_tier_loot com/sem bioma), tooltip mostra raridade e
##    bioma, equipar um conjunto épico soma os passivos no Stats;
##  - imprime o resumo por slot/tipo, bioma, raridade e tier.
##
## Uso (nunca no save real):
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_v12_items.gd -- --save-path=<tmp>/

const RARITIES := ["common", "uncommon", "rare", "epic"]
const BIOMES := ["forest", "plains", "desert", "snow", "cataclysm"]
const SLOTS := ["weapon", "shield", "armor", "helmet", "legs", "boots", "gloves", "shoulders", "belt"]
const BIOME_TIERS := {"forest": [1, 3], "plains": [2, 3], "desert": [3, 4], "snow": [4, 4], "cataclysm": [5, 5]}
## Máximos por tier (índice 0 = tier 1).
const MAX_MELEE := [6, 10, 14, 16, 17]
const MIN_MELEE := [3, 6, 8, 10, 12]
const MAX_BOW := [6, 10, 12, 14, 14]
const MAX_MAGIC := [6, 10, 13, 16, 16]
const MAX_FOCUS := [4, 6, 8, 9, 9]
const MAX_ARMOR := [5, 8, 11, 13, 14]
const MAX_MINOR := [3, 4, 5, 6, 7]
## Tetos dos efeitos (os lendários vão de 0,15 a 0,30 no elemental).
const MAX_ELEMENTAL := 0.12
const MAX_ON_HIT_CHANCE := 0.2
const MAX_LIFESTEAL := 0.03
const MAX_MODS := {
	"move_speed_pct": 0.09, "crit_chance": 0.05, "damage_reduction_pct": 0.05, "max_hp": 45,
	"max_mana": 25, "max_stamina": 20, "hp_regen": 1.0, "mana_regen": 1.0, "stamina_regen": 1.5,
	"melee_damage_pct": 0.06, "ranged_damage_pct": 0.06, "magic_damage_pct": 0.06, "cost_reduction_pct": 0.05,
}
const MIN_NEW := 150

var WT: Script
var IE: Script
var ST: Script
var EQ: Script

var _fails: Array[String] = []
var _alerts: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _items: Dictionary = {}
var _new: Array[String] = []
var _where: Dictionary = {}

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 200000:
		printerr("check_v12_items: tempo esgotado")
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

func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_v12_items: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	WT = load("res://scripts/inventory/weapon_types.gd")
	IE = load("res://scripts/combat/item_effects.gd")
	ST = load("res://scripts/combat/stats.gd")
	EQ = load("res://scripts/inventory/equipment.gd")
	_items = _json("res://data/items.json")
	for id: String in _items:
		var it: Dictionary = _items[id]
		if it.has("equip") and RARITIES.has(String(it.get("rarity", ""))) and it.has("biome"):
			_new.append(id)
	print("=== itens de variedade: %d" % _new.size())
	_check(_new.size() >= MIN_NEW, "pelo menos %d itens novos (%d)" % [MIN_NEW, _new.size()])
	_check_unique()
	_check_data()
	_check_art()
	_check_origin()
	_summary()
	await _check_runtime()
	if is_instance_valid(_main):
		_main.queue_free()
	_g("SaveSystem").delete_save()
	await _wait(3)
	for a in _alerts:
		print("ALERTA: ", a)
	print("check_v12_items: %d ok, %d falha(s), %d alerta(s)" % [_oks, _fails.size(), _alerts.size()])
	quit(0 if _fails.is_empty() else 1)

# --- dados -------------------------------------------------------------------------

func _check_unique() -> void:
	print("=== ids e nomes")
	var text := FileAccess.get_file_as_string("res://data/items.json")
	var dup_ids := []
	for id: String in _items:
		if text.count("\n\t\"%s\": {" % id) > 1:
			dup_ids.append(id)
	_check(dup_ids.is_empty(), "ids únicos no items.json %s" % [dup_ids])
	var names := {}
	var dup_names := []
	for id: String in _items:
		var n := String(_items[id].get("name", ""))
		if names.has(n):
			dup_names.append(n)
		names[n] = true
	_check(dup_names.is_empty(), "nomes únicos no items.json %s" % [dup_names])

func _tier_of(id: String) -> int:
	var loot: Dictionary = _json("res://data/loot_tiers.json")
	for t in loot["tiers"]:
		for e: Dictionary in loot["tiers"][t]["items"]:
			if String(e["item_id"]) == id:
				return int(t)
	return 0

## Valor de comparação (mesma conta do check_legendaries_v7).
func _power(eq: Dictionary) -> int:
	if String(eq.get("slot", "")) == "weapon":
		return maxi(int(eq.get("attack", 0)), int(eq.get("magic_power", 0)))
	return int(eq.get("defense", 0)) + int(eq.get("magic_power", 0))

func _kind(eq: Dictionary) -> String:
	if String(eq.get("slot", "")) == "shield":
		return String(eq.get("weapon_type", "shield"))
	if String(eq.get("slot", "")) != "weapon":
		return String(eq.get("slot", ""))
	if eq.get("ranged", false):
		return "bow"
	return "staff" if int(eq.get("magic_power", 0)) > int(eq.get("attack", 0)) else "melee"

func _check_data() -> void:
	print("=== atributos e efeitos")
	var db := _g("ItemDB")
	var spells := _g("SpellDB")
	var tiers := {}
	var loot: Dictionary = _json("res://data/loot_tiers.json")
	for t in loot["tiers"]:
		for e: Dictionary in loot["tiers"][t]["items"]:
			tiers[String(e["item_id"])] = int(t)
	# menor poder lendário por tipo
	var leg_min := {}
	for id: String in db.legendaries(""):
		var k := _kind(db.get_equip(id))
		leg_min[k] = mini(int(leg_min.get(k, 999)), _power(db.get_equip(id)))
	for id: String in _new:
		var it: Dictionary = _items[id]
		var eq: Dictionary = it["equip"]
		var slot := String(eq.get("slot", ""))
		var rar := String(it["rarity"])
		var biome := String(it["biome"])
		var t := int(tiers.get(id, 0))
		_check(SLOTS.has(slot), "%s: slot válido (%s)" % [id, slot])
		_check(BIOMES.has(biome), "%s: bioma válido (%s)" % [id, biome])
		_check(t >= 1 and t <= 5, "%s: tem tier de loot (%d)" % [id, t])
		if t < 1:
			continue
		var bt: Array = BIOME_TIERS.get(biome, [1, 5])
		_check(t >= int(bt[0]) and t <= int(bt[1]), "%s: tier %d coerente com %s" % [id, t, biome])
		_check(db.tier(id) == rar, "%s: ItemDB.tier = rarity (%s)" % [id, db.tier(id)])
		_check(not String(it.get("name", "")).is_empty() and String(it.get("description", "")).length() >= 20, "%s: nome e descrição" % id)
		_check(int(it.get("value", 0)) > 0 and not bool(it.get("stack", true)), "%s: valor e não empilha" % id)
		_check(ST.SKILL_INFO.has(EQ.item_skill(id)), "%s: skill válida (%s)" % [id, EQ.item_skill(id)])
		var typ := String(it.get("type", ""))
		var i := t - 1
		var wt := String(eq.get("weapon_type", ""))
		if slot == "weapon" or slot == "shield":
			_check(WT.has_type(wt) and String(WT.get_type(wt).get("slot", "")) == slot, "%s: weapon_type %s no slot %s" % [id, wt, slot])
		else:
			_check(wt.is_empty() and typ == slot, "%s: type = slot e sem weapon_type" % id)
		var atk := int(eq.get("attack", 0))
		var mp := int(eq.get("magic_power", 0))
		var df := int(eq.get("defense", 0))
		match slot:
			"weapon":
				_check(typ == "weapon", "%s: type weapon" % id)
				if wt == "bow":
					_check(bool(eq.get("ranged", false)) and atk <= MAX_BOW[i] and atk >= MIN_MELEE[i], "%s: arco tier %d com ataque %d" % [id, t, atk])
				elif wt == "staff" or wt == "wand":
					_check(mp <= MAX_MAGIC[i] and mp >= MIN_MELEE[i] - 1 and atk <= 3, "%s: %s tier %d com poder %d" % [id, wt, t, mp])
				else:
					_check(atk <= MAX_MELEE[i] and atk >= MIN_MELEE[i], "%s: %s tier %d com ataque %d" % [id, wt, t, atk])
				if wt == "katana":
					_check(rar == "rare" or rar == "epic", "%s: katana é rara" % id)
					_check(t >= 2, "%s: katana fora do tier 1" % id)
			"shield":
				if wt == "focus":
					_check(typ == "focus" and mp > 0 and mp <= MAX_FOCUS[i], "%s: foco com poder %d" % [id, mp])
					var gs: Array = eq.get("grants_spells", [])
					_check(not gs.is_empty(), "%s: foco dá magias" % id)
					for s in gs:
						_check(spells.has_spell(String(s)), "%s: magia %s existe" % [id, s])
						var sd: Dictionary = spells.get_spell(String(s))
						_check(not bool(sd.get("basic", false)) and not sd.has("requires_weapon"), "%s: magia %s não é básica nem de arco" % [id, s])
				elif wt == "heavy_shield":
					_check(df >= 7 and df <= 14, "%s: escudo pesado defesa %d" % [id, df])
				else:
					_check(df >= 1 and df <= 7, "%s: escudo defesa %d" % [id, df])
			"armor":
				_check(df + mp <= MAX_ARMOR[i] and df >= 1, "%s: armadura tier %d soma %d" % [id, t, df + mp])
			"helmet":
				_check(df + mp <= 5 and df >= 1, "%s: elmo soma %d" % [id, df + mp])
			_:
				_check(df <= MAX_MINOR[i] and mp <= MAX_MINOR[i], "%s: %s tier %d defesa %d / poder %d" % [id, slot, t, df, mp])
		var k := _kind(eq)
		if leg_min.has(k):
			_check(_power(eq) < int(leg_min[k]), "%s: abaixo do lendário mais fraco em %s (%d < %d)" % [id, k, _power(eq), leg_min[k]])
		# efeitos
		var mods: Dictionary = IE.passive_mods_of(it.get("effects", []))
		for mk in mods:
			_check(ST.MODIFIER_KEYS.has(mk), "%s: modificador %s existe" % [id, mk])
			_check(float(mods[mk]) > 0.0 and float(mods[mk]) <= float(MAX_MODS.get(mk, 0.0)) + 0.0001, "%s: %s = %s dentro do teto" % [id, mk, mods[mk]])
		for e: Dictionary in it.get("effects", []):
			var et := String(e.get("type", ""))
			_check(["passive", "elemental", "on_hit"].has(et), "%s: tipo de efeito %s" % [id, et])
			if et != "passive":
				_check(rar == "rare" or rar == "epic", "%s: efeito %s só em raro/épico" % [id, et])
			if e.has("element"):
				_check(IE.ELEMENTS.has(String(e["element"])), "%s: elemento %s" % [id, e["element"]])
			if et == "elemental":
				_check(float(e.get("pct", 0)) > 0.0 and float(e["pct"]) <= MAX_ELEMENTAL, "%s: elemental %s ≤ %s" % [id, e["pct"], MAX_ELEMENTAL])
			if et == "on_hit":
				var kind := String(e.get("kind", ""))
				_check(["burn", "slow", "lifesteal", "chain"].has(kind), "%s: on_hit %s" % [id, kind])
				if e.has("chance"):
					_check(float(e["chance"]) <= MAX_ON_HIT_CHANCE, "%s: chance %s ≤ %s" % [id, e["chance"], MAX_ON_HIT_CHANCE])
				if kind == "lifesteal":
					_check(float(e.get("pct", 0)) <= MAX_LIFESTEAL, "%s: roubo de vida leve" % id)
				if kind == "burn":
					_check(int(e.get("dps", 0)) <= 4, "%s: queimadura leve" % id)
				if kind == "chain":
					_check(int(e.get("jumps", 0)) <= 1, "%s: corrente curta" % id)
		if slot == "boots":
			_check(float(mods.get("move_speed_pct", 0.0)) > 0.0, "%s: botas dão velocidade" % id)
		if slot == "gloves":
			_check(float(mods.get("crit_chance", 0.0)) > 0.0, "%s: luvas dão crítico" % id)
		if slot == "belt":
			_check(float(mods.get("max_hp", 0.0)) > 0.0, "%s: cinto dá vida máxima" % id)
	# lendários continuam 15 e só eles têm `legendary`
	_check(db.legendaries("").size() == 15, "continuam 15 lendários")

# --- arte -----------------------------------------------------------------------------

func _check_art() -> void:
	print("=== ícones e boneco")
	var LA: Script = load("res://scripts/visual/lpc_appearance.gd")
	var app: Dictionary = _json("res://data/appearance.json")["items"]
	for id: String in _new:
		var icon := "res://assets/sprites/items/%s.png" % id
		var ok_icon := ResourceLoader.exists(icon)
		if ok_icon:
			var tex: Texture2D = load(icon)
			ok_icon = tex.get_width() == 32 and tex.get_height() == 32 and tex.get_image().get_used_rect().size.x > 8
		_check(ok_icon, "%s: ícone 32x32" % id)
		var e: Dictionary = app.get(id, {})
		var pl: Array = e.get("pl", [])
		_check(pl == ["plb_" + id], "%s: pl = plb_%s (%s)" % [id, id, pl])
		for p in pl + e.get("pl_off", []):
			_check(FileAccess.file_exists("res://assets/chars/%s.json" % p), "%s: sheet %s" % [id, p])
		var slot := String(_items[id]["equip"]["slot"])
		_check(LA.native_slot_layers(id, slot, {}) == pl, "%s: boneco usa o pl no slot %s" % [id, slot])
		if String(_items[id]["equip"].get("weapon_type", "")) == "dagger":
			_check(e.get("pl_off", []) == ["plb_%s_off" % id], "%s: faca com pl_off (dual wield)" % id)

# --- origem ---------------------------------------------------------------------------

func _check_origin() -> void:
	print("=== lojas, baús e loot")
	var db := _g("ItemDB")
	var shops: Dictionary = _json("res://data/shops.json")
	var chests: Dictionary = _json("res://data/chests.json")
	var loot: Dictionary = _json("res://data/loot_tiers.json")
	var bad := []
	for sid in shops:
		for e: Dictionary in shops[sid].get("stock", []):
			var id := String(e["item_id"])
			if not db.has_item(id):
				bad.append(id)
			_where[id] = String(_where.get(id, "")) + " loja:" + String(sid)
			if _new.has(id):
				_check(int(e.get("price", 0)) >= int(_items[id]["value"]), "%s: preço em %s ≥ valor" % [id, sid])
				_check(String(_items[id]["rarity"]) != "epic", "%s (épico) não é vendido em %s" % [id, sid])
	for cid in chests:
		var lists: Array = [chests[cid].get("items", [])]
		for cls in chests[cid].get("by_class", {}):
			lists.append(chests[cid]["by_class"][cls])
		for l: Array in lists:
			for e: Dictionary in l:
				var id := String(e["item_id"])
				if not db.has_item(id):
					bad.append(id)
				_where[id] = String(_where.get(id, "")) + " baú:" + String(cid)
	for t in loot["tiers"]:
		for e: Dictionary in loot["tiers"][t]["items"]:
			var id := String(e["item_id"])
			if not db.has_item(id):
				bad.append(id)
			_where[id] = String(_where.get(id, "")) + " loot" + String(t)
			if e.has("biome"):
				_check(BIOMES.has(String(e["biome"])), "loot %s: bioma %s válido" % [id, e["biome"]])
				_check(String(_items[id].get("biome", "")) == String(e["biome"]), "loot %s: bioma igual ao do item" % id)
			if _new.has(id):
				_check(e.has("biome"), "loot %s: item de bioma só cai no bioma" % id)
	_check(bad.is_empty(), "lojas/baús/loot só com itens que existem %s" % [bad])
	var no_origin := []
	for id: String in _new:
		if not _where.has(id):
			no_origin.append(id)
	_check(no_origin.is_empty(), "todo item novo tem origem %s" % [no_origin])
	# katanas e épicos raros no loot
	var loot1: Array = loot["tiers"]["1"]["items"].map(func(e): return String(e["item_id"]))
	for id in loot1:
		if _items.has(id) and String(_items[id].get("equip", {}).get("weapon_type", "")) == "katana":
			_check(false, "katana %s no tier 1" % id)

# --- resumo ---------------------------------------------------------------------------

func _summary() -> void:
	var by_slot := {}
	var by_wt := {}
	var by_biome := {}
	var by_rar := {}
	var by_tier := {}
	var tiers := {}
	var loot: Dictionary = _json("res://data/loot_tiers.json")
	for t in loot["tiers"]:
		for e: Dictionary in loot["tiers"][t]["items"]:
			tiers[String(e["item_id"])] = String(t)
	var biome_slot := {}
	for id: String in _new:
		var eq: Dictionary = _items[id]["equip"]
		var slot := String(eq["slot"])
		by_slot[slot] = int(by_slot.get(slot, 0)) + 1
		if eq.has("weapon_type"):
			by_wt[eq["weapon_type"]] = int(by_wt.get(eq["weapon_type"], 0)) + 1
		var b := String(_items[id]["biome"])
		by_biome[b] = int(by_biome.get(b, 0)) + 1
		by_rar[_items[id]["rarity"]] = int(by_rar.get(_items[id]["rarity"], 0)) + 1
		by_tier[tiers.get(id, "?")] = int(by_tier.get(tiers.get(id, "?"), 0)) + 1
		biome_slot[b + "/" + slot] = true
	print("=== resumo (%d itens novos)" % _new.size())
	print("  por slot: ", by_slot)
	print("  por tipo (arma/mão oposta): ", by_wt)
	print("  por bioma: ", by_biome)
	print("  por raridade: ", by_rar)
	print("  por tier: ", by_tier)
	for s in SLOTS:
		_check(int(by_slot.get(s, 0)) >= 8, "slot %s com variedade (%d)" % [s, int(by_slot.get(s, 0))])
	for t in WT.all_ids():
		_check(int(by_wt.get(t, 0)) >= 3, "tipo %s com pelo menos 3 itens novos (%d)" % [t, int(by_wt.get(t, 0))])
	for b in BIOMES:
		_check(int(by_biome.get(b, 0)) >= 20, "bioma %s com variedade (%d)" % [b, int(by_biome.get(b, 0))])
		for s in SLOTS:
			_check(biome_slot.has(b + "/" + s), "bioma %s tem item no slot %s" % [b, s])
	for r in RARITIES:
		_check(int(by_rar.get(r, 0)) > 0, "há itens %s" % r)

# --- em jogo --------------------------------------------------------------------------

func _check_runtime() -> void:
	print("=== em jogo")
	var wr := _g("WorldRegions")
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var seen_snow := 0
	var other := []
	var old_new := 0
	for i in 3000:
		for e: Dictionary in wr.roll_tier_loot(4, "boss", 70, 40, rng, "snow"):
			var id := String(e["item_id"])
			if _new.has(id):
				if String(_items[id]["biome"]) == "snow":
					seen_snow += 1
				else:
					other.append(id)
		for e: Dictionary in wr.roll_tier_loot(4, "boss", 70, 40, rng):
			if _new.has(String(e["item_id"])):
				old_new += 1
	_check(seen_snow > 0, "loot de região na neve sorteia itens da neve (%d)" % seen_snow)
	_check(other.is_empty(), "loot da neve não traz itens de outro bioma %s" % [other])
	_check(old_new == 0, "sorteio sem bioma ignora os itens de bioma (tabela antiga)")
	var desc: String = _g("ItemDB").describe("rime_katana", "knight")
	_check(desc.contains("Épico") and desc.contains("Neve"), "tooltip mostra raridade e bioma")
	_check(_g("ItemDB").tier_color("rime_katana") == "#6b2a8a", "cor do épico")
	# equipar um conjunto épico do cataclismo soma os passivos
	await _new_game()
	var eqn: Node = _player().get_node("Equipment")
	var st: Node = _player().get_node("Stats")
	var set_ids := ["magma_greataxe", "magma_plate", "star_circlet", "magma_greaves", "blazing_cinder_boots",
		"magma_gauntlets", "magma_pauldrons", "star_belt"]
	var want := {}
	for id in set_ids:
		_check(_equip(id), "equipa %s" % id)
		var m: Dictionary = IE.passive_mods_of(_g("ItemDB").get_effects(id))
		for k in m:
			want[k] = float(want.get(k, 0.0)) + float(m[k])
	await _wait(2)
	var got: Dictionary = st.get_equip_modifiers()
	var ok := true
	for k in want:
		var extra := 0.0
		for id in set_ids:
			extra += float(WT.item_mods(id).get(k, 0.0))
		ok = ok and is_equal_approx(float(got.get(k, 0.0)), float(want[k]) + extra)
	_check(ok, "passivos do conjunto no Stats %s (esperado %s)" % [got, want])
	var def_sum := 0
	for id in set_ids:
		def_sum += int(_g("ItemDB").get_equip(id).get("defense", 0))
	_check(eqn.get_defense() == def_sum, "defesa soma o conjunto (%d)" % eqn.get_defense())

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
	_player().get_node("Equipment").clear()

func _player() -> Node2D:
	return get_first_node_in_group("player") as Node2D

func _equip(item_id: String) -> bool:
	var inv: Node = _player().get_node("Inventory")
	inv.add_item(item_id, 1)
	for i in inv.slots.size():
		var s: Dictionary = inv.slots[i]
		if not s.is_empty() and String(s["item_id"]) == item_id:
			return _player().get_node("Equipment").equip_from_inventory(i)
	return false
