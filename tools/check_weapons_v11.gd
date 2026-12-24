extends SceneTree
## Checagem da v11 — classes de armas (docs/roadmap_v11.md, Agente W):
##  - dados: data/weapon_types.json, `equip.weapon_type` em toda arma/mão
##    oposta, reclassificação dos itens antigos, os 25 itens novos (ids da
##    tabela do roadmap), focos com magias existentes, lojas/baús/loot;
##  - ordem pedida: faca < espada < espada longa no dano por golpe e o
##    inverso na velocidade (idem machado < machado de batalha/martelo);
##    katana = menos dano, mais crítico e mais rápida que a espada; pesado
##    = mais lento e deixa o personagem mais lento;
##  - simulação de DPS por família (ver `_sim_dps`): ALERTA se o DPS de um
##    tipo fugir mais de 15% da média da família;
##  - regras em jogo: 2 mãos devolve a oposta (e vice-versa), recusa sem
##    espaço, faca na oposta só com faca na principal, dual wield alterna
##    as mãos (recarga ×0,8, golpe da oposta com o ataque dela), lança
##    acerta 2 tiles em linha, martelo atordoa, crítico por arma, focos dão
##    magias (entram/saem da barra), peso no Stats sem acumular, save
##    (formato novo e antigo), kit inicial, UI (rótulo "Mão oposta", botão
##    e atalhos da faca, tooltip) e loja.
##
## Uso (nunca no save real):
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_weapons_v11.gd -- --save-path=<tmp>/

const NEW_ITEMS := {
	"rusty_dagger": ["dagger", 1], "iron_dagger": ["dagger", 2], "shadow_fang": ["dagger", 3],
	"ashigaru_katana": ["katana", 2], "moonlit_katana": ["katana", 3],
	"hunting_spear": ["spear", 1], "iron_spear": ["spear", 2], "dragoon_spear": ["spear", 3],
	"hatchet": ["axe", 1], "bearded_axe": ["axe", 2], "runic_axe": ["axe", 3],
	"apprentice_wand": ["wand", 1], "ember_wand": ["wand", 2], "void_wand": ["wand", 3],
	"knight_longsword": ["longsword", 2],
	"war_maul": ["warhammer", 1], "iron_warhammer": ["warhammer", 2], "thunder_hammer": ["warhammer", 3],
	"tower_shield": ["heavy_shield", 2], "bastion_shield": ["heavy_shield", 3],
	"apprentice_tome": ["focus", 1], "frost_orb": ["focus", 2], "ember_stone": ["focus", 2],
	"necro_tome": ["focus", 3], "sun_relic": ["focus", 3],
}
const RECLASS := {
	"rusty_sword": "sword", "iron_sword": "sword", "crypt_blade": "sword",
	"legend_thornfang": "sword", "legend_sunscorch": "sword",
	"obsidian_greatsword": "longsword", "legend_starfall": "longsword",
	"battle_axe": "greataxe", "legend_frostbite": "greataxe",
}
## Tolerância do DPS dentro da família (fração da média).
const DPS_TOLERANCE := 0.15
## Golpe base do personagem (`melee_damage` da base `adventurer` em
## classes.json; o player recebe no apply_class).
const BASE_HIT := 16

## Scripts carregados em runtime (não pelo class_name): em `--script` as
## classes que usam autoloads não compilam antes deles existirem.
var EQ: Script
var ST: Script
var IE: Script

var _fails: Array[String] = []
var _alerts: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 200000:
		printerr("check_weapons_v11: tempo esgotado")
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

func _alert(msg: String) -> void:
	_alerts.append(msg)
	printerr("ALERTA: ", msg)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_weapons_v11: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	EQ = load("res://scripts/inventory/equipment.gd")
	ST = load("res://scripts/combat/stats.gd")
	IE = load("res://scripts/combat/item_effects.gd")
	_check_types_data()
	_check_items_data()
	_check_order()
	_sim_dps()
	_check_distribution()
	await _new_game()
	await _go_clear_spot()
	await _check_two_hands()
	await _check_dual_wield()
	await _check_spear_hammer_crit()
	await _check_focus()
	await _check_weight_and_save()
	await _check_ui()
	await _check_shop()
	await _check_kit()
	_g("SaveSystem").delete_save()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_weapons_v11: %d ok, %d falha(s), %d alerta(s)" % [_oks, _fails.size(), _alerts.size()])
	quit(0 if _fails.is_empty() and _alerts.is_empty() else 1)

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

func _map() -> Node2D:
	return _g("WorldManager").get_current_map()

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

## Esvazia mochila e equipamento (estado conhecido para cada teste).
func _reset_gear() -> void:
	_eq().clear()
	var inv := _inv()
	for i in inv.slots.size():
		inv.slots[i] = {}
	inv.changed.emit()

## Põe o item na mochila e devolve o índice do slot.
func _give(item_id: String) -> int:
	_inv().add_item(item_id, 1)
	for i in _inv().slots.size():
		var s: Dictionary = _inv().slots[i]
		if not s.is_empty() and String(s["item_id"]) == item_id:
			return i
	return -1

func _equip(item_id: String, off := false) -> bool:
	var i := _give(item_id)
	return _eq().equip_from_inventory(i, off) if i >= 0 else false

func _has(item_id: String) -> bool:
	return _inv().has_item(item_id)

func _full() -> void:
	var s := _stats()
	s.hp = s.max_hp
	s.mana = s.max_mana
	s.stamina = s.max_stamina

func _dummy(cell: Vector2i) -> Node2D:
	var e: Node2D = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
	e.set("enemy_id", "rat")
	e.position = _map().to_local(_g("Grid").cell_to_world(cell))
	_map().add_child(e)
	e.set_physics_process(false)
	e.set_process(false)
	await _wait(2)
	var st := e.get_node("Stats")
	st.max_hp = 100000
	st.hp = 100000
	st.defense = 0
	return e

## Dano por golpe estimado (sem skill/crítico) do item com `attack`.
func _hit(item_id: String) -> float:
	var atk := int(_g("ItemDB").get_equip(item_id).get("attack", 0))
	return (BASE_HIT + atk) * WeaponTypes.hit_mult(item_id)

# --- dados -------------------------------------------------------------------------

func _check_types_data() -> void:
	print("=== weapon_types.json")
	var ids := WeaponTypes.all_ids()
	for t in ["dagger", "katana", "sword", "wand", "spear", "axe", "longsword", "staff",
			"greataxe", "warhammer", "bow", "shield", "heavy_shield", "focus"]:
		_check(ids.has(t), "tipo %s existe" % t)
	for t in ids:
		var d := WeaponTypes.get_type(t)
		var slot := String(d.get("slot", ""))
		_check(slot == "weapon" or slot == "shield", "%s: slot válido (%s)" % [t, slot])
		_check(not String(d.get("name", "")).is_empty(), "%s: nome" % t)
		if slot == "weapon" and bool(d.get("melee", true)):
			_check(float(d.get("cooldown", 0.0)) > 0.0 and float(d.get("dps_mult", 0.0)) > 0.0, "%s: cooldown e dps_mult" % t)
		_check(ST.SKILL_INFO.has(String(d.get("skill", ""))), "%s: skill padrão válida" % t)
	_check(is_equal_approx(WeaponTypes.reference_cooldown(), 0.6), "recarga de referência 0,6 s (= player.attack_cooldown)")
	_check(is_equal_approx(WeaponTypes.dual_wield_mult(), 0.8), "dual wield ×0,8")
	for t in ["longsword", "staff", "greataxe", "warhammer", "bow"]:
		_check(int(WeaponTypes.get_type(t).get("hands", 1)) == 2, "%s é de 2 mãos" % t)
	for t in ["dagger", "katana", "sword", "wand", "spear", "axe"]:
		_check(int(WeaponTypes.get_type(t).get("hands", 1)) == 1, "%s é de 1 mão" % t)
	_check(bool(WeaponTypes.get_type("dagger").get("offhand", false)), "faca vai na mão oposta")

func _check_items_data() -> void:
	print("=== items.json")
	var db := _g("ItemDB")
	var all_ok := true
	for id in db.all_ids():
		var eq: Dictionary = db.get_equip(String(id))
		var slot := String(eq.get("slot", ""))
		if slot != "weapon" and slot != "shield":
			continue
		var wt := String(eq.get("weapon_type", ""))
		if not WeaponTypes.has_type(wt) or String(WeaponTypes.get_type(wt).get("slot", "")) != slot:
			all_ok = false
			printerr("  sem weapon_type válido: ", id, " (", wt, ")")
	_check(all_ok, "toda arma/mão oposta tem equip.weapon_type válido e do slot certo")
	for id in RECLASS:
		_check(WeaponTypes.of_item(id) == RECLASS[id], "%s → %s" % [id, RECLASS[id]])
	for id in db.all_ids():
		var eq: Dictionary = db.get_equip(String(id))
		if String(eq.get("slot", "")) != "weapon" or RECLASS.has(id) or NEW_ITEMS.has(id):
			continue
		# v12 (I): itens de variedade têm `rarity` e `weapon_type` explícitos
		# (conferidos em tools/check_v12_items.gd); a dedução arco/cajado é
		# só para os itens antigos.
		var rar := String(db.get_item(String(id)).get("rarity", ""))
		if not rar.is_empty() and rar != "legendary":
			continue
		var want := "bow" if bool(eq.get("ranged", false)) else "staff"
		_check(WeaponTypes.of_item(String(id)) == want, "%s → %s" % [id, want])
	for id in ["wooden_shield", "iron_shield", "legend_dawn_aegis"]:
		_check(WeaponTypes.of_item(id) == "shield", "%s → shield" % id)
	for id in NEW_ITEMS:
		var it: Dictionary = db.get_item(id) if db.has_item(id) else {}
		_check(not it.is_empty(), "item novo %s existe" % id)
		if it.is_empty():
			continue
		_check(WeaponTypes.of_item(id) == String(NEW_ITEMS[id][0]), "%s é %s" % [id, NEW_ITEMS[id][0]])
		_check(not String(it.get("name", "")).is_empty() and String(it.get("description", "")).length() > 20, "%s: nome e descrição" % id)
		_check(int(it.get("value", 0)) > 0 and not bool(it.get("stack", true)), "%s: valor e não empilha" % id)
		_check(ST.SKILL_INFO.has(EQ.item_skill(id)), "%s: skill válida" % id)
	for id in ["ashigaru_katana", "moonlit_katana"]:
		var tier: String = db.tier(id)
		_check(tier == "rare" or tier == "epic", "%s é rara (%s)" % [id, tier])
	# Focos: magias existentes e não básicas.
	for id in NEW_ITEMS:
		if String(NEW_ITEMS[id][0]) != "focus":
			continue
		var spells := WeaponTypes.granted_spells(id)
		_check(not spells.is_empty(), "%s dá magias" % id)
		for sid in spells:
			_check(_g("SpellDB").has_spell(sid), "%s: magia %s existe" % [id, sid])
		_check(int(db.get_equip(id).get("magic_power", 0)) > 0, "%s: poder mágico" % id)
	# Ataque cresce com o tier dentro do tipo.
	for t in ["dagger", "spear", "axe", "wand", "warhammer"]:
		var prev := -1
		var grows := true
		for tier in [1, 2, 3]:
			for id in NEW_ITEMS:
				if NEW_ITEMS[id][0] == t and int(NEW_ITEMS[id][1]) == tier:
					var key := "magic_power" if t == "wand" else "attack"
					var v := int(db.get_equip(id).get(key, 0))
					grows = grows and v > prev
					prev = v
		_check(grows, "%s: força cresce com o tier" % t)

# --- ordem pedida --------------------------------------------------------------------

func _check_order() -> void:
	print("=== ordem: dano por golpe x velocidade")
	# Mesmo `attack` (tier 2 ≈ 7-8) para comparar só o tipo.
	var per_hit := func(t: String) -> float:
		var d := WeaponTypes.get_type(t)
		return (BASE_HIT + 8) * float(d["cooldown"]) / WeaponTypes.reference_cooldown() * float(d["dps_mult"])
	var cd := func(t: String) -> float: return float(WeaponTypes.get_type(t)["cooldown"])
	for chain in [["dagger", "sword", "longsword"], ["katana", "sword"], ["axe", "greataxe"], ["axe", "warhammer"], ["sword", "axe"]]:
		for i in range(chain.size() - 1):
			var a: String = chain[i]
			var b: String = chain[i + 1]
			_check(per_hit.call(a) < per_hit.call(b), "%s dá menos dano por golpe que %s (%.1f < %.1f)" % [a, b, per_hit.call(a), per_hit.call(b)])
			_check(cd.call(a) < cd.call(b), "%s é mais rápida que %s (%.2f s < %.2f s)" % [a, b, cd.call(a), cd.call(b)])
	_check(cd.call("dagger") < cd.call("katana"), "faca mais rápida que katana")
	var k := WeaponTypes.get_type("katana")
	var s := WeaponTypes.get_type("sword")
	_check(float(k["crit_chance"]) > float(s["crit_chance"]) and float(k.get("crit_mult", 0.0)) > ST.CRIT_MULTIPLIER, "katana: mais crítico e crítico maior que a espada")
	# Itens reais: faca < espada < espada longa (tier 2) e katana < espada.
	_check(_hit("iron_dagger") < _hit("iron_sword") and _hit("iron_sword") < _hit("knight_longsword"), "Adaga de Ferro < Espada de Ferro < Espada Longa no golpe")
	_check(_hit("ashigaru_katana") < _hit("iron_sword"), "Katana do Andarilho bate menos que a Espada de Ferro")
	_check(_hit("bearded_axe") < _hit("battle_axe") and _hit("bearded_axe") < _hit("iron_warhammer"), "Machado Barbado < Machado de Batalha / Martelo de Guerra no golpe")
	# Pesado = mais lento e deixa o personagem mais lento.
	for t in ["longsword", "greataxe", "warhammer", "heavy_shield"]:
		var ms := float(WeaponTypes.get_type(t).get("mods", {}).get("move_speed_pct", 0.0))
		_check(ms < 0.0, "%s deixa o personagem mais lento (%d%%)" % [t, int(round(ms * 100))])
	var w_ls := float(WeaponTypes.get_type("longsword")["mods"]["move_speed_pct"])
	var w_ga := float(WeaponTypes.get_type("greataxe")["mods"]["move_speed_pct"])
	var w_wh := float(WeaponTypes.get_type("warhammer")["mods"]["move_speed_pct"])
	_check(w_wh < w_ga and w_ga < w_ls, "martelo mais pesado que machado de batalha, que é mais pesado que espada longa")
	_check(float(WeaponTypes.get_type("heavy_shield").get("cooldown_mult", 1.0)) > 1.0, "escudo pesado deixa o golpe mais lento")
	for t in ["dagger", "katana", "sword", "spear", "axe", "wand", "shield", "focus"]:
		_check(float(WeaponTypes.get_type(t).get("mods", {}).get("move_speed_pct", 0.0)) == 0.0, "%s não pesa no passo" % t)

## Simulação de DPS (dano esperado por segundo, sem defesa do alvo e com
## defesa média de 6 por golpe): (golpe base + ataque) × fator do tipo ×
## (1 + crítico × (mult − 1)) / recarga. Família = blades (faca, katana,
## espada, espada longa), heavy (machado, machado de batalha, martelo).
## Faca também em dual wield (recarga ×0,8). Lança, varinha e cajado ficam
## comparados à espada (lança e varinha) — só alertam se fugirem muito.
func _sim_dps() -> void:
	print("=== simulação de DPS (ataque 8, skill 10, sem/ com defesa 6)")
	var skill: float = 1.0 + 10 * float(ST.SKILL_DAMAGE_PER_POINT)
	var dps := func(t: String, atk: int, def: int, dual: bool) -> float:
		var d := WeaponTypes.get_type(t)
		var cdv := float(d["cooldown"]) * (WeaponTypes.dual_wield_mult() if dual else 1.0)
		var hit := (BASE_HIT + atk) * float(d["cooldown"]) / WeaponTypes.reference_cooldown() * float(d["dps_mult"]) * skill
		hit = maxf(1.0, hit - def * ST.DEFENSE_REDUCTION_PER_POINT)
		var cm := float(d.get("crit_mult", ST.CRIT_MULTIPLIER))
		var crit := float(d.get("crit_chance", 0.0))
		return hit * (1.0 + crit * (cm - 1.0)) / cdv
	var sword0: float = dps.call("sword", 8, 0, false)
	for def in [0, 6]:
		var fam := {"blades": ["dagger", "katana", "sword", "longsword"], "heavy": ["axe", "greataxe", "warhammer"]}
		var all_vals := {}
		for f in fam:
			var vals := {}
			var sum := 0.0
			for t in fam[f]:
				vals[t] = dps.call(t, 8, def, false)
				sum += float(vals[t])
			var mean := sum / float(vals.size())
			for t in vals:
				var dev := float(vals[t]) / mean - 1.0
				print("  def %d  %-10s %-9s DPS %5.1f (%+.0f%% da média da família; golpe/s %.2f)" % [
					def, f, t, float(vals[t]), dev * 100.0, 1.0 / float(WeaponTypes.get_type(t)["cooldown"])])
				if absf(dev) > DPS_TOLERANCE:
					_alert("DPS de %s foge %.0f%% da família %s (defesa %d)" % [t, dev * 100.0, f, def])
				all_vals[t] = vals[t]
		var dual: float = dps.call("dagger", 8, def, true)
		var sw: float = dps.call("sword", 8, def, false)
		print("  def %d  dual wield faca DPS %5.1f (%.2f× espada)" % [def, dual, dual / sw])
		if dual / sw > 1.3 or dual / sw < 0.95:
			_alert("dual wield fora da faixa 0,95–1,3× espada (%.2f×, defesa %d)" % [dual / sw, def])
		for t in ["spear", "wand"]:
			var v: float = dps.call(t, 8, def, false)
			if absf(v / sw - 1.0) > 0.2:
				_alert("%s fora de ±20%% da espada (%.2f×, defesa %d)" % [t, v / sw, def])
		# 2 mãos: um pouco acima da espada (sem a mão oposta), nunca muito.
		for t in ["longsword", "greataxe", "warhammer"]:
			var r: float = float(all_vals[t]) / sw
			if r > 1.25:
				_alert("%s passa de 1,25× a espada (%.2f×, defesa %d)" % [t, r, def])
	# Vigor por segundo igual em toda arma (custo do golpe ∝ recarga).
	var stam := func(t: String) -> float:
		var c := float(WeaponTypes.get_type(t)["cooldown"])
		return 15.0 * c / WeaponTypes.reference_cooldown() / c
	_check(is_equal_approx(stam.call("dagger"), stam.call("warhammer")), "vigor por segundo igual (faca = martelo)")
	_check(sword0 > 0.0, "simulação rodou")
	_check(int(_g("PlayerClassDB").base_def().get("melee_damage", 0)) == BASE_HIT, "golpe base da simulação = melee_damage da base (%d)" % BASE_HIT)

func _check_distribution() -> void:
	print("=== lojas, baús e loot")
	var shops: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/shops.json"))
	var chests: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/chests.json"))
	var loot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/loot_tiers.json"))
	var where := {}
	var bad := []
	for sid in shops:
		for e in shops[sid].get("stock", []):
			var id := String(e["item_id"])
			if not _g("ItemDB").has_item(id):
				bad.append(id)
			where[id] = String(where.get(id, "")) + " loja:" + String(sid)
	for cid in chests:
		for cls in chests[cid].get("by_class", {}):
			for e in chests[cid]["by_class"][cls]:
				if not _g("ItemDB").has_item(String(e["item_id"])):
					bad.append(String(e["item_id"]))
				where[String(e["item_id"])] = String(where.get(String(e["item_id"]), "")) + " baú"
	for t in loot.get("tiers", {}):
		for e in loot["tiers"][t].get("items", []):
			if not _g("ItemDB").has_item(String(e["item_id"])):
				bad.append(String(e["item_id"]))
			where[String(e["item_id"])] = String(where.get(String(e["item_id"]), "")) + " loot" + String(t)
	_check(bad.is_empty(), "lojas/baús/loot só com itens que existem %s" % str(bad))
	for id in NEW_ITEMS:
		_check(where.has(id), "%s aparece em loja/baú/loot (%s)" % [id, String(where.get(id, "nenhum"))])
		_check(String(where.get(id, "")).contains("loot"), "%s cai no loot de região" % id)
	var forge: Array = shops["blacksmith_shop"]["stock"].map(func(e): return String(e["item_id"]))
	# A cidade inicial continua restrita a equipamentos comuns.
	for id in ["rusty_dagger", "hunting_spear", "hatchet", "war_maul"]:
		_check(forge.has(id), "ferreiro vende %s" % id)
	for id in ["knight_longsword", "tower_shield"]:
		_check(not forge.has(id), "ferreiro não vende %s (não é comum)" % id)
	var magic: Array = shops["mage_shop"]["stock"].map(func(e): return String(e["item_id"]))
	for id in ["apprentice_wand", "apprentice_tome"]:
		_check(magic.has(id), "Torre Arcana vende %s" % id)
	for id in ["ember_wand", "frost_orb", "ember_stone"]:
		_check(not magic.has(id), "Torre Arcana não vende %s (não é comum)" % id)
	var late_magic: Array = shops["solmorto_alquimia"]["stock"].map(func(e): return String(e["item_id"]))
	_check(not late_magic.has("necro_tome") and not late_magic.has("void_wand"), "loja de magia tardia não vende focos/varinhas tier 3")
	var special_stock := {"rare": 0, "uncommon": 0}
	for sid in shops:
		for e in _g("ShopDB").get_shop(String(sid)).get("stock", []):
			var id := String(e["item_id"])
			if not _g("ItemDB").is_equipable(id):
				continue
			var tier: String = _g("ItemDB").tier(id)
			if tier != "common":
				_check(sid not in ["general_store", "blacksmith_shop", "mage_shop", "healer_shop"], id + " fora de Bastião")
				_check(tier in special_stock, id + " de raridade permitida")
				special_stock[tier] += 1
	_check(special_stock.rare > 0 and special_stock.uncommon > 0, "estoques regionais aparecem no jogo")
	_check(not _g("ShopDB").sells("knight_longsword") and _g("ShopDB").sells("rusty_sword") and _g("ShopDB").sells("mana_potion"), "ShopDB.sells: comum/consumível sim, incomum não")
	var mk := true
	for sid in shops:
		for e in shops[sid].get("stock", []):
			mk = mk and String(e["item_id"]) != "moonlit_katana"
	_check(mk, "Katana do Luar (rara) não é vendida em loja")
	var loot1: Array = loot["tiers"]["1"]["items"].map(func(e): return String(e["item_id"]))
	_check(not loot1.has("ashigaru_katana") and not loot1.has("moonlit_katana"), "katanas não caem no tier 1")

# --- regras em jogo ------------------------------------------------------------------

func _check_two_hands() -> void:
	print("=== 2 mãos")
	_reset_gear()
	_check(_equip("iron_sword") and _equip("iron_shield"), "espada + escudo")
	_check(_equip("battle_axe"), "equipa machado de batalha")
	_check(_eq().get_item("weapon") == "battle_axe" and _eq().get_item("shield") == "", "2 mãos esvazia a mão oposta")
	_check(_has("iron_shield") and _has("iron_sword"), "escudo e espada voltaram à mochila")
	_check(_equip("frost_orb"), "equipa foco com arma de 2 mãos")
	_check(_eq().get_item("shield") == "frost_orb" and _eq().get_item("weapon") == "", "foco na oposta devolve a arma de 2 mãos")
	_check(_has("battle_axe"), "machado voltou à mochila")
	# Sem espaço: espada + escudo equipados, mochila cheia, tenta 2 mãos.
	_reset_gear()
	_equip("iron_sword")
	_equip("iron_shield")
	var idx := _give("knight_longsword")
	var filler := 0
	while _inv().add_item("rusty_sword", 1) == 0:
		filler += 1
	_check(not _eq().equip_from_inventory(idx), "recusa 2 mãos sem espaço para espada + escudo")
	_check(_eq().get_item("weapon") == "iron_sword" and _eq().get_item("shield") == "iron_shield" and _has("knight_longsword"), "nada mudou após a recusa")
	# Liberando 1 espaço, cabe (o slot da espada longa + 1 livre = 2).
	_inv().remove_item("rusty_sword", 1)
	_check(_eq().equip_from_inventory(idx), "com 1 espaço livre equipa a espada longa")
	_check(_eq().get_item("shield") == "" and _has("iron_shield") and _has("iron_sword"), "espada e escudo guardados")
	# equip_direct (kit): 2 mãos manda o escudo pra mochila.
	_reset_gear()
	_eq().equip_direct("wooden_shield")
	_eq().equip_direct("battle_axe")
	_check(_eq().get_item("shield") == "" and _has("wooden_shield"), "equip_direct de 2 mãos guarda o escudo")
	_eq().equip_direct("iron_shield")
	_check(_eq().get_item("shield") == "" and _has("iron_shield") and _eq().get_item("weapon") == "battle_axe", "equip_direct de escudo com 2 mãos vai para a mochila")

func _check_dual_wield() -> void:
	print("=== dual wield")
	_reset_gear()
	_equip("iron_sword")
	var di := _give("rusty_dagger")
	_check(not _eq().equip_from_inventory(di, true), "faca na oposta recusada com espada na principal")
	_check(_eq().offhand_block_reason("rusty_dagger") != "", "motivo da recusa para a UI")
	_check(not _eq().offhand_block_reason("iron_sword").is_empty(), "espada nunca vai na mão oposta")
	_reset_gear()
	_check(_equip("iron_dagger"), "adaga na principal")
	_check(_equip("rusty_dagger", true), "faca na oposta com faca na principal")
	_check(_eq().get_item("shield") == "rusty_dagger" and _eq().is_dual_wielding(), "dual wield ligado (faca fica no slot shield)")
	var prof: Dictionary = _eq().melee_profile()
	_check(is_equal_approx(float(prof["cooldown"]), 0.38 * 0.8), "recarga ×0,8 (%.3f s)" % float(prof["cooldown"]))
	_check(_eq().get_attack("melee") == 7 and _eq().get_attack("melee", "off") == 3, "ataque principal 7, oposta 3 (não somam)")
	var pl := _player()
	_check(int(pl.call("melee_base_damage", "main")) > int(pl.call("melee_base_damage", "off")), "golpe da oposta usa o ataque dela")
	# Golpes alternam.
	_full()
	pl.set("_attack_cd", 0.0)
	pl.call("_try_attack")
	var h1 := String(pl.get("last_attack_hand"))
	_full()
	pl.call("_try_attack")
	var h2 := String(pl.get("last_attack_hand"))
	_full()
	pl.call("_try_attack")
	var h3 := String(pl.get("last_attack_hand"))
	_check(h1 != h2 and h1 == h3, "golpes alternam as mãos (%s, %s, %s)" % [h1, h2, h3])
	_check(absf(float(pl.get("_attack_cd")) - 0.38 * 0.8) <= 1.0 / 30.0, "player usa a recarga do dual wield (%.3f; tolera 1-2 tiques de física)" % float(pl.get("_attack_cd")))
	# Sword na principal devolve a faca da oposta.
	_check(_equip("iron_sword"), "troca a principal por espada")
	_check(_eq().get_item("shield") == "" and _has("rusty_dagger") and _has("iron_dagger"), "faca da oposta volta à mochila")
	# Tirar a faca principal passa a da oposta para a principal.
	_reset_gear()
	_equip("iron_dagger")
	_equip("shadow_fang", true)
	_check(_eq().unequip("weapon"), "tira a faca principal")
	_check(_eq().get_item("weapon") == "shadow_fang" and _eq().get_item("shield") == "", "faca da oposta passa para a principal")
	# Escudo na oposta tira a faca.
	_equip("iron_dagger", true)
	_check(_eq().is_dual_wielding(), "dual de novo")
	_check(_equip("wooden_shield"), "escudo na oposta")
	_check(_eq().get_item("shield") == "wooden_shield" and _has("iron_dagger"), "faca da oposta volta à mochila")

func _check_spear_hammer_crit() -> void:
	print("=== lança, martelo, crítico, recarga")
	var pl := _player()
	_reset_gear()
	_equip("iron_spear")
	var c: Vector2i = pl.call("get_cell")
	var cells: Array = pl.call("melee_cells", Vector2.RIGHT)
	var line_ok: bool = cells.size() >= 1 and cells[0] == c + Vector2i(1, 0)
	if _g("Grid").is_walkable(c + Vector2i(1, 0)):
		line_ok = line_ok and cells.size() == 2 and cells[1] == c + Vector2i(2, 0)
	_check(line_ok, "lança: 2 tiles em linha %s" % str(cells))
	var far := await _dummy(c + Vector2i(2, 0))
	var fst := far.get_node("Stats")
	_check(_g("Grid").cell_of(far) == c + Vector2i(2, 0), "alvo parado a 2 tiles")
	# Mira à direita sem depender do mouse: trava a mira no alvo.
	pl.call("_set_lock_target", far)
	_full()
	var before: int = fst.hp
	pl.call("_try_attack")
	await _wait(1)
	_check(fst.hp < before, "lança acerta o inimigo a 2 tiles")
	_reset_gear()
	_equip("iron_sword")
	before = fst.hp
	_full()
	pl.call("_try_attack")
	await _wait(1)
	_check(fst.hp == before, "espada não alcança 2 tiles")
	pl.call("release_target_lock")
	far.queue_free()
	await _wait(2)
	# Martelo: atordoa (procs forçados).
	_reset_gear()
	_equip("iron_warhammer")
	var near := await _dummy(c + Vector2i(1, 0))
	pl.call("_set_lock_target", near)
	IE.force_procs = true
	_full()
	pl.call("_try_attack")
	# Lido já: depois do await um tique de física pode ter descontado 1/60 s.
	var hammer_cd := float(pl.get("_attack_cd"))
	IE.force_procs = false
	await _wait(1)
	_check(float(near.get("_slow_factor")) <= 0.06 and float(near.get("_slow_time")) > 0.0, "martelo atordoa (lentidão %.2f por %.2f s)" % [float(near.get("_slow_factor")), float(near.get("_slow_time"))])
	_check(is_equal_approx(hammer_cd, 1.1), "martelo: recarga 1,1 s (%.3f)" % hammer_cd)
	pl.call("release_target_lock")
	near.queue_free()
	await _wait(2)
	# Escudo pesado: recarga +10%.
	_reset_gear()
	_equip("iron_sword")
	_equip("tower_shield")
	_check(is_equal_approx(float(_eq().melee_profile()["cooldown"]), 0.55 * 1.1), "escudo pesado: golpe 10% mais lento")
	# Arco: golpe vira soco (recarga e fator de referência).
	_reset_gear()
	_equip("short_bow")
	var bp: Dictionary = _eq().melee_profile()
	_check(is_equal_approx(float(bp["cooldown"]), 0.6) and is_equal_approx(float(bp["hit_mult"]), 1.0) and _eq().melee_skill() == "unarmed", "arco: golpe = soco de antes")
	# Sem arma = como antes (0,6 s, fator 1, +3).
	_reset_gear()
	_check(is_equal_approx(float(_eq().melee_profile()["cooldown"]), 0.6) and int(pl.call("melee_base_damage")) == int(pl.get("melee_damage")) + 3,
		"sem arma: 0,6 s e golpe base + 3 (%.2f s, %d)" % [float(_eq().melee_profile()["cooldown"]), int(pl.call("melee_base_damage"))])
	# Crítico por arma (katana).
	_equip("moonlit_katana")
	var kp: Dictionary = _eq().melee_profile()
	_check(is_equal_approx(float(kp["crit_chance"]), 0.2) and is_equal_approx(float(kp["crit_mult"]), 2.25), "katana: +20% crítico ×2,25")
	var st := _stats()
	var plain: int = st.compute_damage(100, "melee", false, "blades")
	var critd: int = st.compute_damage(100, "melee", true, "blades", 2.0, 2.25)
	_check(st.last_hit_crit and absi(critd - int(round(plain * 2.25))) <= 1, "crítico da katana multiplica ×2,25 (%d → %d)" % [plain, critd])
	var critn: int = st.compute_damage(100, "melee", true, "blades", 2.0, 0.0)
	_check(absi(critn - int(round(plain * float(ST.CRIT_MULTIPLIER)))) <= 1, "sem crit_mult usa o padrão ×1,5 (%d → %d)" % [plain, critn])
	# Vigor do golpe ∝ recarga.
	_reset_gear()
	_equip("iron_warhammer")
	_full()
	var s0: float = st.stamina
	pl.set("_attack_cd", 0.0)
	pl.call("_try_attack")
	var cost: float = s0 - st.stamina
	var want: float = float(pl.get("attack_stamina_cost")) * 1.1 / 0.6 * float(st.cost_multiplier())
	_check(absf(cost - want) < 0.01, "vigor do martelo ∝ recarga (%.2f, esperado %.2f)" % [cost, want])

func _check_focus() -> void:
	print("=== focos")
	var ps := _g("PerkSystem")
	_reset_gear()
	var lo: Array[String] = ["heal_self", "", "", "", ""]
	_caster().set_loadout(lo)
	_check(not ps.known_spells().has("ice_lance"), "sem foco não conhece Lança de Gelo")
	_check(_equip("frost_orb"), "equipa Orbe de Gelo")
	var known: Array = ps.known_spells()
	_check(known.has("ice_lance") and known.has("frost_nova"), "foco: magias entram em known_spells")
	_check(_caster().loadout.has("ice_lance") and _caster().loadout.has("frost_nova"), "foco: magias foram para a barra (slots livres)")
	_check(_caster().primary_options().has("ice_lance"), "magia do foco pode ser ataque padrão")
	_check(_caster().set_primary("ice_lance"), "ataque padrão = Lança de Gelo")
	_full()
	var slot: int = _caster().loadout.find("ice_lance")
	_check(_caster().cast(slot), "lança a magia do foco")
	_check(_eq().unequip("shield"), "tira o foco")
	_check(not ps.known_spells().has("ice_lance") and not _caster().loadout.has("ice_lance") and not _caster().loadout.has("frost_nova"), "magias saem da barra ao tirar o foco")
	_check(_caster().get_primary() != "ice_lance", "ataque padrão volta ao padrão")
	_check(_caster().loadout[0] == "heal_self", "magias da base continuam na barra")
	# Foco com arma de 1 mão (varinha) — ambos valem.
	_equip("ember_wand")
	_equip("necro_tome")
	_check(_eq().get_item("weapon") == "ember_wand" and ps.known_spells().has("life_drain"), "varinha + tomo: magia do tomo conhecida")
	_check(_eq().get_magic_power() == 5 + 6, "poder mágico soma varinha + foco")

func _check_weight_and_save() -> void:
	print("=== peso e save")
	var st := _stats()
	_reset_gear()
	await _wait(1)
	var base: float = st.get_mod("move_speed_pct")
	_equip("battle_axe")
	await _wait(1)
	_check(is_equal_approx(st.get_mod("move_speed_pct") - base, -0.07), "machado de batalha: −7% de velocidade")
	var spd := float(_player().call("get_move_speed"))
	_eq().unequip("weapon")
	_equip("battle_axe")
	_eq().unequip("weapon")
	_equip("battle_axe")
	await _wait(1)
	_check(is_equal_approx(st.get_mod("move_speed_pct") - base, -0.07), "reequipar não acumula")
	_check(is_equal_approx(float(_player().call("get_move_speed")), spd), "velocidade de andar igual após reequipar")
	_eq().unequip("weapon")
	_equip("iron_sword")
	_equip("bastion_shield")
	await _wait(1)
	_check(is_equal_approx(st.get_mod("move_speed_pct") - base, -0.06) and st.get_mod("damage_reduction_pct") >= 0.05 - 0.0001, "escudo pesado: −6% e bloqueio 5%")
	_eq().unequip("shield")
	await _wait(1)
	_check(is_equal_approx(st.get_mod("move_speed_pct"), base), "sem peso volta ao normal")
	# Save novo: dual wield + peso; carrega igual, sem acumular.
	_reset_gear()
	_equip("iron_dagger")
	_equip("rusty_dagger", true)
	var data: Dictionary = _player().call("serialize")
	_check(String(data["equipment"]["slots"]["shield"]) == "rusty_dagger", "save: faca da oposta fica no slot shield")
	_player().call("deserialize", data)
	_player().call("deserialize", data)
	await _wait(1)
	_check(_eq().is_dual_wielding() and _eq().get_item("weapon") == "iron_dagger", "load: dual wield de volta")
	_eq().unequip("shield")
	_eq().unequip("weapon")
	_equip("iron_warhammer")
	data = _player().call("serialize")
	_player().call("deserialize", data)
	_player().call("deserialize", data)
	await _wait(1)
	_check(is_equal_approx(st.get_mod("move_speed_pct") - base, -0.09), "load 2× do save com martelo: −9% (sem acumular)")
	# Save antigo (v10): Machado de Batalha + escudo; e foco no save.
	_reset_gear()
	var old: Dictionary = _player().call("serialize")
	old["equipment"] = {"slots": {"weapon": "battle_axe", "armor": "leather_armor", "helmet": "", "shield": "iron_shield"}}
	_player().call("deserialize", old)
	await _wait(1)
	_check(_eq().get_item("weapon") == "battle_axe" and _eq().get_item("shield") == "" and _has("iron_shield"), "save antigo: escudo com arma de 2 mãos vai para a mochila")
	_check(_eq().get_item("armor") == "leather_armor", "save antigo: resto do equipamento carregado")
	_reset_gear()
	_equip("sun_relic")
	var lo: Array[String] = ["great_heal", "blessing", "", "", ""]
	_caster().set_loadout(lo)
	data = _player().call("serialize")
	_player().call("deserialize", data)
	await _wait(1)
	_check(_caster().loadout[0] == "great_heal" and _caster().loadout[1] == "blessing", "load: magias do foco continuam na barra")

func _check_ui() -> void:
	print("=== UI")
	_check(EQ.SLOT_NAMES["shield"] == "Mão oposta", "slot shield = \"Mão oposta\"")
	var ip: Node = _main.get_node("InventoryPanel")
	var m: Node = get_first_node_in_group("character_menu")
	_reset_gear()
	_equip("iron_dagger")
	var di := _give("rusty_dagger")
	m.open_tab("inventory")
	await _wait(3)
	var cap_ok := false
	for l in ip.get_tab_content().find_children("*", "Label", true, false):
		if (l as Label).text == "Mão oposta":
			cap_ok = true
	_check(cap_ok, "boneco mostra o rótulo \"Mão oposta\"")
	var row: Button = null
	for b in ip._list.get_children():
		if b is Button and String(b.get("item_id")) == "rusty_dagger":
			row = b
	_check(row != null, "linha da faca na mochila")
	var summary: Dictionary = ip.item_summary("rusty_dagger")
	_check(String(summary["text"]).begins_with("Faca · 1 mão"), "resumo da linha com tipo e mãos (%s)" % summary["text"])
	_check(String(ip.item_summary("battle_axe")["text"]).contains("2 mãos"), "resumo do machado de batalha diz 2 mãos")
	ip.call("_select_bag", di, String(row.get_meta("focus_key", "")) if row else "")
	await _wait(1)
	var btn: Button = ip.get("_offhand_btn")
	_check(btn != null and btn.visible and not btn.disabled, "botão \"Mão oposta\" aparece e habilitado")
	_check(btn != null and btn.focus_mode != Control.FOCUS_NONE, "botão focável (teclado/controle)")
	btn.pressed.emit()
	await _wait(2)
	_check(_eq().get_item("shield") == "rusty_dagger", "botão equipa a faca na mão oposta")
	# Atalho R (teclado) e R3 (controle).
	_eq().unequip("shield")
	await _wait(2)
	var idx := -1
	for i in _inv().slots.size():
		if not (_inv().slots[i] as Dictionary).is_empty() and String(_inv().slots[i]["item_id"]) == "rusty_dagger":
			idx = i
	var key := ""
	for b in ip._list.get_children():
		if b is Button and String(b.get("item_id")) == "rusty_dagger":
			key = String(b.get_meta("focus_key", ""))
	ip.call("_select_bag", idx, key)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_R
	ev.keycode = KEY_R
	ev.pressed = true
	_check(ip.tab_input(ev), "tecla R tratada")
	_check(_eq().get_item("shield") == "rusty_dagger", "R equipa a faca na mão oposta")
	_eq().unequip("shield")
	await _wait(2)
	for i in _inv().slots.size():
		if not (_inv().slots[i] as Dictionary).is_empty() and String(_inv().slots[i]["item_id"]) == "rusty_dagger":
			idx = i
	for b in ip._list.get_children():
		if b is Button and String(b.get("item_id")) == "rusty_dagger":
			key = String(b.get_meta("focus_key", ""))
	ip.call("_select_bag", idx, key)
	var jev := InputEventJoypadButton.new()
	jev.button_index = JOY_BUTTON_RIGHT_STICK
	jev.pressed = true
	_check(ip.tab_input(jev), "R3 tratado")
	_check(_eq().get_item("shield") == "rusty_dagger", "R3 equipa a faca na mão oposta")
	# Com espada na principal, botão desabilitado com motivo.
	_eq().unequip("shield")
	_equip("iron_sword")
	await _wait(2)
	for i in _inv().slots.size():
		if not (_inv().slots[i] as Dictionary).is_empty() and String(_inv().slots[i]["item_id"]) == "rusty_dagger":
			idx = i
	for b in ip._list.get_children():
		if b is Button and String(b.get("item_id")) == "rusty_dagger":
			key = String(b.get_meta("focus_key", ""))
	ip.call("_select_bag", idx, key)
	_check(btn.visible and btn.disabled and not btn.tooltip_text.is_empty(), "sem faca na principal: botão desabilitado com motivo")
	# Item que não é faca: sem botão.
	var si := _give("iron_shield")
	ip.call("_select_bag", si, "x")
	_check(not btn.visible, "escudo não mostra o botão de faca")
	m.close()
	await _wait(2)
	# Tooltip.
	var db := _g("ItemDB")
	var t_dag: String = db.describe("iron_dagger")
	_check(t_dag.contains("Faca") and t_dag.contains("1 mão") and t_dag.contains("Velocidade") and t_dag.contains("mão oposta"), "tooltip da faca: tipo, mãos, velocidade, mão oposta")
	var t_ax: String = db.describe("battle_axe")
	_check(t_ax.contains("2 mãos") and t_ax.contains("Pesado") and t_ax.contains("7%"), "tooltip do machado de batalha: 2 mãos e peso")
	var t_k: String = db.describe("moonlit_katana")
	_check(t_k.contains("Crítico") and t_k.contains("2,25"), "tooltip da katana: crítico")
	_check(String(db.describe("iron_spear")).contains("2 tiles"), "tooltip da lança: alcance")
	_check(String(db.describe("iron_warhammer")).contains("atordoar"), "tooltip do martelo: atordoar")
	var t_f: String = db.describe("frost_orb")
	_check(t_f.contains("Habilidades") and t_f.contains("Lança de Gelo") and t_f.contains("mão oposta"), "tooltip do foco: habilidades")
	_check(String(db.describe("tower_shield")).contains("Bloqueia"), "tooltip do escudo pesado: bloqueio")

func _check_shop() -> void:
	print("=== loja")
	var sp: Node = _main.find_child("ShopPanel", true, false)
	_check(sp != null, "ShopPanel existe")
	if sp == null:
		return
	_reset_gear()
	_inv().gold = 5000
	_g("EventBus").shop_requested.emit("blacksmith_shop")
	await _wait(3)
	var found := false
	for b in sp.find_children("*", "Button", true, false):
		if String(b.get_meta("focus_key", "")) == "buy:rusty_dagger":
			found = true
	_check(found, "ferreiro lista a Faca Enferrujada")
	sp.call("_on_buy_pressed", "rusty_dagger", 30)
	_check(_has("rusty_dagger") and _inv().gold == 5000 - 30, "compra a Faca Enferrujada")
	sp.call("_sell", "rusty_dagger", 7)
	_check(not _has("rusty_dagger"), "vende a Faca Enferrujada")
	sp.call("_close")
	await _wait(2)

func _check_kit() -> void:
	print("=== kit inicial")
	# Armas Pesadas + Defesa: Machado de Batalha (2 mãos) + escudo do kit.
	var pl := _player()
	_reset_gear()
	_stats().set_skills({"heavy": 5, "defense": 5}, 0)
	pl.call("grant_starting_inventory")
	await _wait(1)
	_check(_eq().get_item("weapon") == "battle_axe", "kit: machado de batalha na mão")
	_check(_eq().get_item("shield") == "" and _has("wooden_shield"), "kit: escudo foi para a mochila (2 mãos)")
