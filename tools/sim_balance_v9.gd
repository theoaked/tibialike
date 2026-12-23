extends SceneTree
## Simulação de balanceamento da v9 (personagem sem classe + árvore livre).
## Não é checagem de regressão "exata": modela builds do sistema novo e
## imprime, por pool de mobs (data/world_layout.json → biome_mobs) e pelos
## chefes das dungeons, quanto tempo cada build leva para matar e para
## morrer (1 contra 1). Sai 1 se alguma build ficar inútil ou trivial (ver
## LIMITES no fim).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/sim_balance_v9.gd -- --save-path=<tmp>/
##   (--verbose imprime cada luta)
##
## BUILDS: perfil do arquétipo na criação (10 pontos, data/archetypes.json) +
## 1 ponto de skill por nível nas skills `levels` da build (proporção) +
## pontos de árvore (v14: PerkSystem.earned_points = 2 por nível) comprados
## nos ramos `branches` (respeita requires/min_level/max_rank/portões; ver
## `_buy_tree`). Habilidades usadas = os ativos comprados que estão em
## `rotation` (até 5, como a barra), com o rank deles aplicado (`_spell`).
##
## Modelo por segundo (números saem das MESMAS fórmulas do jogo: Stats real
## com skills e passivos; dano = compute_damage × skill_mult como em
## ability_util/arcane_util/spell_caster; invocações = summon.gd build_def):
##  - cada habilidade tem dano/cura/invocação por uso e custo; uso a cada
##    `cooldown` (+ CAST_TIME), limitado pelo recurso (regen + máximo / FIGHT_SPAN);
##  - o ataque básico preenche o tempo livre, também limitado pelo recurso;
##  - crítico entra como média (1 + chance × 0,5);
##  - encantamento/buff/forma = bônus × fração do tempo ativo (duração/recarga);
##  - invocações: DPS próprio e vida que absorve golpes (metade da vida
##    viva conta como vida extra do player);
##  - curas/drenos/regeneração reduzem o DPS recebido; provocação/maldição
##    de fraqueza reduzem o dano do mob × tempo ativo; esquiva/escudo de
##    mana/redução viram fator no golpe.
##  - margem = t_morrer / t_matar (>1 vence sem poção; muito alta = trivial).

const CAST_TIME := 0.35
const FIGHT_SPAN := 60.0
const MELEE_CD := 0.6
## Equipamento típico por level mínimo: [level, ataque (arma), poder mágico, defesa].
const GEAR := {
	"heavy": [[1, 3, 0, 6], [10, 7, 0, 14], [25, 12, 0, 18], [45, 16, 0, 22], [70, 22, 0, 28]],
	"light": [[1, 3, 0, 3], [10, 7, 0, 8], [25, 12, 0, 11], [45, 16, 0, 14], [70, 22, 0, 18]],
	"caster": [[1, 0, 4, 1], [10, 0, 14, 3], [25, 0, 17, 3], [45, 0, 25, 6], [70, 0, 34, 10]],
	"hybrid": [[1, 3, 4, 3], [10, 7, 10, 8], [25, 12, 14, 11], [45, 16, 20, 14], [70, 22, 28, 18]],
}
## basic: id da magia do ataque básico ("melee" = golpe da arma; v14:
## "punch" = Soco, punhos sem a arma — ver _punch).
const BUILDS := {
	"barbaro": {"arch": "barbarian", "levels": {"heavy": 3, "defense": 1}, "gear": "heavy", "basic": "melee", "weapon_skill": "heavy",
		"branches": ["barbarian", "warrior", "knight"],
		"rotation": ["barbarian_whirl", "barbarian_leap", "warrior_execution", "barbarian_war_cry", "barbarian_blood_rage"]},
	"cavaleiro": {"arch": "knight", "levels": {"defense": 1, "blades": 1}, "gear": "heavy", "basic": "melee", "weapon_skill": "blades",
		"branches": ["knight", "warrior", "paladin"],
		"rotation": ["knight_shield_bash", "knight_taunt", "warrior_execution", "warrior_riposte", "knight_shield_wall"]},
	"assassino": {"arch": "assassin", "levels": {"blades": 1, "stealth": 1}, "gear": "light", "basic": "melee", "weapon_skill": "blades",
		"branches": ["assassin", "thief"],
		"rotation": ["assassin_backstab", "assassin_hemorrhage", "assassin_shadow_blade", "thief_poison_blade", "thief_vanish"]},
	"monge": {"arch": "monk", "levels": {"unarmed": 3, "defense": 1}, "gear": "light", "basic": "punch", "weapon_skill": "unarmed",
		"branches": ["monk", "warrior"],
		"rotation": ["monk_flurry", "monk_thunder_fists", "monk_counter_palm", "warrior_charge"]},
	"arqueiro": {"arch": "archer", "levels": {"archery": 1}, "gear": "light", "basic": "arrow_basic", "weapon_skill": "archery",
		"branches": ["archer", "thief"],
		"rotation": ["archer_multishot", "archer_arrow_rain", "archer_frost_arrows", "archer_snare_trap"]},
	"mago": {"arch": "mage", "levels": {"elemental": 1}, "gear": "caster", "basic": "wind_spark",
		"branches": ["mage", "sorcerer", "battlemage"],
		"rotation": ["fire_bolt", "meteor", "chain_lightning", "cataclysm", "mana_shield"]},
	"necromante": {"arch": "necromancer", "levels": {"shadow": 1}, "gear": "caster", "basic": "wind_spark",
		"branches": ["necromancer", "warlock"],
		"rotation": ["raise_skeleton", "summon_spectre", "life_drain", "weakness_curse", "mana_theft"]},
	"druida": {"arch": "druid", "levels": {"nature": 1}, "gear": "caster", "basic": "wind_spark",
		"branches": ["druid", "shaman"],
		"rotation": ["summon_wolf", "summon_bear", "lightning_call", "storm_totem", "spirit_crows"]},
	"curandeiro": {"arch": "healer", "levels": {"holy": 1}, "gear": "caster", "basic": "wind_spark",
		"branches": ["healer", "paladin"],
		"rotation": ["paladin_hammer", "healing_circle", "renew", "guardian_aura", "paladin_consecrate"]},
}
const LEVELS := [5, 15, 30, 50, 70, 90]
## Limites (sanidade): margem média das lutas de mesmo nível (fora do
## cataclismo): 1×1 abaixo de MIN = build inútil; contra bando de 3 acima de
## MAX3 = a build não morre nem para 3 mobs de uma vez (trivializa).
const MIN_AVG_MARGIN := 1.0
const MAX_AVG_MARGIN3 := 20.0

var _started := false
var _E: Script
var _S: Script
## v14: scripts/combat/punch.gd (Soco e "base do monge").
var _P: GDScript
var _summon: Script
var _fake_eq: GDScript
var _layout: Dictionary
var _spells: Node
var _perks: Node
var _db: Node
var _mobdb: Node
var _verbose := false
var _fails: Array[String] = []

func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run.call_deferred()
	return false

func _g(n: String) -> Node:
	return root.get_node("/root/" + n)

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("sim_balance_v9: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	_verbose = OS.get_cmdline_user_args().has("--verbose")
	_E = load("res://scripts/enemies/enemy.gd")
	_S = load("res://scripts/combat/stats.gd")
	_P = load("res://scripts/combat/punch.gd")
	_summon = load("res://scripts/abilities/summon.gd")
	# Equipment falso só com o poder mágico (summon.gd lê get_magic_power).
	_fake_eq = GDScript.new()
	_fake_eq.source_code = "extends Node\nvar mp := 0\nfunc get_magic_power() -> int:\n\treturn mp\n"
	_fake_eq.reload()
	_spells = _g("SpellDB")
	_perks = _g("PerkSystem")
	_db = _g("PlayerClassDB")
	_mobdb = _g("MobDB")
	_layout = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	# 1) Retrato de cada build por nível (sem mob).
	print("| build | nv | skills principais | HP | mana | vigor | DPS (hab+básico+invoc) | cura/s | habilidades |")
	for b: String in BUILDS:
		for lv in LEVELS:
			var p := _make(b, lv)
			var o := _offense(b, p, lv, {"hp": 1000000, "defense": 0})
			print("| %s | %d | %s | %d | %d | %d | %.0f (%.0f+%.0f+%.0f) | %.1f | %s |" % [b, lv, _skill_str(p["st"]), p["st"].max_hp, int(p["st"].max_mana), int(p["st"].max_stamina),
				o["dps"], o["ab_dps"], o["basic_dps"], o["summon_dps"], o["hps"], ",".join(p["active"])])
			p["st"].free()
	# 2) Mobs por pool (mesmo nível, meio da faixa).
	var by_build := {}
	var by_build3 := {}
	print("\n(margem 1x1 / margem contra bando de 3; teto 50)")
	print("| pool | nv | %s |" % " | ".join(BUILDS.keys()))
	for pool: String in _layout["biome_mobs"]:
		var lv := _pool_level(pool)
		var row: Array[String] = []
		for b: String in BUILDS:
			var avg := 0.0
			var avg3 := 0.0
			var n := 0
			for e: Dictionary in _layout["biome_mobs"][pool]:
				var mob_id := String(e["mob_id"])
				var r := _duel(b, lv, mob_id, lv)
				avg += minf(50.0, float(r["margin"]))
				avg3 += minf(50.0, float(r["margin3"]))
				n += 1
				if _verbose:
					print("   %s %s nv%d: t_matar %.1f t_morrer %.1f margem %.2f | %s" % [b, mob_id, lv, r["t_kill"], r["t_die"], r["margin"], r["info"]])
			avg /= maxf(1.0, n)
			avg3 /= maxf(1.0, n)
			row.append("%.1f / %.1f" % [avg, avg3])
			if not pool.begins_with("cataclysm"):
				by_build.get_or_add(b, []).append(avg)
				by_build3.get_or_add(b, []).append(avg3)
		print("| %s | %d | %s |" % [pool, lv, " | ".join(row)])
	# 3) Chefes das dungeons (player no nível do chefe).
	print("\n| chefe | nv | %s |" % " | ".join(BUILDS.keys()))
	for d: Dictionary in _layout["dungeons"]:
		var boss := String(d["boss"])
		var blv := int(d["boss_level"])
		var row: Array[String] = []
		for b: String in BUILDS:
			var r := _duel(b, blv, boss, blv)
			row.append("%.2f (%.0fs)" % [r["margin"], r["t_kill"]])
		print("| %s | %d | %s |" % [boss, blv, " | ".join(row)])
	# 4) Resumo + limites.
	print("\n| build | margem média 1x1 (fora do cataclismo) | pior | melhor | média vs bando de 3 | pior vs 3 |")
	for b: String in by_build:
		var arr: Array = by_build[b]
		var arr3: Array = by_build3[b]
		var s := 0.0
		var s3 := 0.0
		for v in arr:
			s += float(v)
		for v in arr3:
			s3 += float(v)
		var avg := s / arr.size()
		var avg3 := s3 / arr3.size()
		print("| %s | %.2f | %.2f | %.2f | %.2f | %.2f |" % [b, avg, arr.min(), arr.max(), avg3, arr3.min()])
		if avg < MIN_AVG_MARGIN:
			_fails.append("%s: margem média %.2f < %.2f (build fraca demais)" % [b, avg, MIN_AVG_MARGIN])
		if avg3 > MAX_AVG_MARGIN3:
			_fails.append("%s: margem média contra bando de 3 %.2f > %.2f (trivializa)" % [b, avg3, MAX_AVG_MARGIN3])
	for f in _fails:
		printerr("FALHOU: ", f)
	print("sim_balance_v9: %d alerta(s)" % _fails.size())
	quit(1 if not _fails.is_empty() else 0)

# --- Build -----------------------------------------------------------------------

func _gear(kind: String, lv: int) -> Array:
	var out: Array = GEAR[kind][0]
	for g: Array in GEAR[kind]:
		if lv >= int(g[0]):
			out = g
	return out

## Monta o Stats da build no nível `lv`: {st, active, ranks, gear}.
func _make(b: String, lv: int) -> Dictionary:
	var def: Dictionary = BUILDS[b]
	var skills: Dictionary = _db.archetype_profile(String(def["arch"])).duplicate()
	var weights: Dictionary = def["levels"]
	var wsum := 0
	for k in weights:
		wsum += int(weights[k])
	# Distribui (lv − 1) pontos na proporção (arredonda pelo maior resto).
	var pts := lv - 1
	var given := 0
	var keys := weights.keys()
	for i in keys.size():
		var k: String = keys[i]
		var share := int(floor(pts * float(weights[k]) / wsum)) if i < keys.size() - 1 else pts - given
		skills[k] = mini(int(_S.SKILL_CAP), int(skills.get(k, 0)) + share)
		given += share
	var st: Node = _S.new()
	var base: Dictionary = _db.base_def()
	st.level = lv
	st.set_skills(skills, 0)
	# Árvore: compra em sequência nos ramos da build. v14: 2 pontos por nível
	# (PerkSystem.earned_points), portões por ramo e ativas até rank 5.
	var ranks := _buy_tree(def["branches"], _perks.earned_points(lv), lv)
	var mods := {}
	for pid: String in ranks:
		var eff: Dictionary = _perks.get_perk(pid).get("effects", {})
		for k in eff:
			mods[k] = float(mods.get(k, 0.0)) + float(eff[k]) * int(ranks[pid])
	st.set_modifiers(mods)
	st.apply_class_stats(base["stats"], base.get("stats_per_level", {}))
	var g := _gear(String(def["gear"]), lv)
	st.defense = int(g[3])
	var active: Array[String] = []
	for pid: String in ranks:
		var sp := String(_perks.get_perk(pid).get("spell", ""))
		if not sp.is_empty() and (def["rotation"] as Array).has(sp) and active.size() < 5:
			active.append(sp)
	return {"st": st, "active": active, "ranks": ranks, "atk": int(g[1]), "mp": int(g[2])}

## v14: um rank por ramo por volta (como um jogador que alterna ramos). Em
## cada ramo: primeiro abre um nó novo (o de menor linha — avança no tronco
## e nas folhas); sem nó novo comprável (portão/requisito), aprofunda o nó de
## menor rank relativo (rank/max). Respeita requires, min_level, max_rank,
## custo por rank e os portões (pontos gastos no ramo).
func _buy_tree(branches: Array, points: int, lv: int) -> Dictionary:
	var ranks := {}
	var spent := {}
	var left := points
	var progress := true
	# O 1º ramo é o principal: com N ramos, ele recebe N ranks por volta, o
	# 2º N−1… (com 2 pontos por nível e portões, espalhar igual entre 3
	# ramos deixa todos rasos — um jogador de verdade foca o principal).
	var order: Array[String] = []
	for i in branches.size():
		for k in branches.size() - i:
			order.append(String(branches[i]))
	while left > 0 and progress:
		progress = false
		for tree: String in order:
			var best := ""
			var best_key := 1e9
			for pid: String in _perks.get_nodes(tree):
				var n: Dictionary = _perks.get_perk(pid)
				var r := int(ranks.get(pid, 0))
				var mr := int(n.get("max_rank", 1))
				if r >= mr or lv < int(n.get("min_level", 0)):
					continue
				var ok := true
				for req in n.get("requires", []):
					if int(ranks.get(String(req), 0)) < 1:
						ok = false
				var cost := int(n.get("cost", 1))
				var gate: Dictionary = _perks.gate_for_row(tree, int(n.get("row", 0))) if _perks.has_method("gate_for_row") else {}
				if int(spent.get(tree, 0)) < int(gate.get("points", 0)):
					ok = false
				if not ok or cost > left:
					continue
				# Folhas (bordas, col 0/4) ficam para depois do tronco próximo.
				var row := float(int(n.get("row", 0))) + (4.0 if int(n.get("col", 2)) in [0, 4] else 0.0)
				var key := row if r == 0 else 1000.0 + float(r) / mr * 100.0 + row * 0.01
				if key < best_key:
					best_key = key
					best = pid
			if not best.is_empty():
				var c := int(_perks.get_perk(best).get("cost", 1))
				ranks[best] = int(ranks.get(best, 0)) + 1
				spent[tree] = int(spent.get(tree, 0)) + c
				left -= c
				progress = true
			if left <= 0:
				break
	return ranks

## v14: a magia como a build a lança — com o rank da ativa que a concede
## (PerkSystem.scale_spell/rank_mods_for, as mesmas do SpellCaster).
func _spell(p: Dictionary, sid: String) -> Dictionary:
	var sp: Dictionary = _spells.get_spell(sid)
	if not _perks.has_method("rank_mods_for"):
		return sp
	for pid: String in p["ranks"]:
		var n: Dictionary = _perks.get_perk(pid)
		if String(n.get("spell", "")) == sid and String(n.get("type", "")) == "active":
			return _perks.scale_spell(sp, _perks.rank_mods_for(pid, int(p["ranks"][pid])))
	return sp

func _skill_str(st: Node) -> String:
	var parts: Array[String] = []
	var sk: Dictionary = st.get_skills()
	var ids := sk.keys()
	ids.sort_custom(func(a, c): return int(sk[a]) > int(sk[c]))
	for i in mini(3, ids.size()):
		if int(sk[ids[i]]) > 0:
			parts.append("%s %d" % [String(ids[i]).substr(0, 4), int(sk[ids[i]])])
	return " ".join(parts)

# --- Ofensiva / defesa ------------------------------------------------------------

## Escala de cura (Stats.heal_mult; versões sem a API usam skill_mult).
func _heal_mult(st: Node, id: String) -> float:
	return float(st.heal_mult(id)) if st.has_method("heal_mult") else float(st.skill_mult(id))

func _crit_factor(st: Node) -> float:
	return 1.0 + clampf(st.get_mod("crit_chance"), 0.0, 1.0) * (_S.CRIT_MULTIPLIER - 1.0)

## v14: dano de um Soco sem crítico (Punch.damage com o golpe base da
## classe e o nível do Stats; sem luvas — o GEAR da simulação é arma).
func _punch(st: Node) -> float:
	var raw := int(_db.base_def().get("melee_damage", 16)) + int(_P.UNARMED_BONUS) + int(floor(float(st.level) * float(_P.LEVEL_FIST)))
	var base := int(round(raw * float(_P.hit_mult())))
	return float(st.compute_damage(base, "melee", false, "unarmed", 0.0, 0.0, st.get_mod("punch_damage_pct")))

## Dano de habilidade física (ability_util.damage) sem crítico.
## v14: `punch_base` (ativas de monge) = dano do Soco × mult.
func _phys(st: Node, sp: Dictionary, atk: int, mult := 1.0, base_override := -1) -> float:
	if bool(sp.get("punch_base", false)) and base_override < 0:
		return _punch(st) * mult * float(sp.get("rank_power", 1.0))
	var track := String(sp.get("skill_track", "melee"))
	var base := (int(sp.get("damage", 0)) if base_override < 0 else base_override) + int(round(atk * float(sp.get("gear_scale", 1.0))))
	return float(st.compute_damage(base, track, false)) * st.skill_mult(String(sp.get("skill", ""))) * mult

## Dano mágico (arcane_util.magic_damage) sem crítico.
func _arc(st: Node, sp: Dictionary, base: float, mp: int) -> float:
	return float(st.compute_damage(int(round(base)) + mp, "magic", false)) * st.skill_mult(String(sp.get("skill", "")))

## Magia "clássica" (spell_caster._spell_damage) sem crítico.
func _classic(st: Node, sp: Dictionary, atk: int, mp: int) -> float:
	var track := String(sp.get("skill_track", "magic"))
	var gear := mp if track == "magic" else atk
	var base := int(sp.get("damage", 0)) + int(round(gear * float(sp.get("gear_scale", 1.0))))
	var sk: Variant = sp.get("skill", "")
	return float(st.compute_damage(base, track, false, sk))

## Valor de um uso: {dmg, heal, summon_dps, summon_hp, uptime_mods, weaken, dr, enchant}
func _ability_value(b: String, p: Dictionary, sid: String, mob: Dictionary) -> Dictionary:
	var st: Node = p["st"]
	var sp: Dictionary = _spell(p, sid)
	var atk: int = p["atk"]
	var mp: int = p["mp"]
	var v := {"dmg": 0.0, "heal": 0.0, "summon_dps": 0.0, "summon_hp": 0.0, "mods": {}, "dur": 0.0, "weaken": 0.0, "enchant": 0.0}
	var pw: float = st.skill_mult(String(sp.get("skill", "")))
	var script := String(sp.get("script", "")).get_file().get_basename()
	# Acerta vários (conta no bando de 3): áreas, chuva/leque, giro, correntes...
	v["aoe"] = String(sp.get("type", "")) == "area" or script in ["chain", "volley", "curse", "traps"] 		or String(sp.get("mode", "")) in ["spin", "aim_area", "leap"]
	match String(sp.get("type", "")):
		"projectile", "area":
			v["dmg"] = _classic(st, sp, atk, mp)
		"self_heal":
			v["heal"] = (int(sp.get("amount", 0)) + mp) * _heal_mult(st, st.resolve_skill(sp.get("skill", ""), "holy"))
		"buff":
			v["mods"] = sp.get("buff", {})
			v["dur"] = float(sp.get("buff", {}).get("duration", 0.0))
	if String(sp.get("type", "")) != "ability":
		return v
	match script:
		"strike":
			var mode := String(sp.get("mode", "front"))
			var d: float = _phys(st, sp, atk)
			if mode == "spin":
				d *= int(sp.get("ticks", 1)) + int(st.get_mod("whirl_ticks"))
			elif mode == "flurry":
				d = _phys(st, sp, atk, float(sp.get("hit_mult", 0.4))) * int(sp.get("hits", 1))
			if sp.has("backstab_mult"):
				d *= 1.0 + (float(sp["backstab_mult"]) + st.get_mod("backstab_pct") - 1.0) * 0.5
			if sp.has("execute"):
				var ex: Dictionary = sp["execute"]
				d *= 1.0 + (float(ex.get("mult", 1.0)) - 1.0) * float(ex.get("threshold", 0.0))
			if sp.has("defense_scale"):
				d += st.get_total_defense() * float(sp["defense_scale"]) * pw
			if sp.has("bleed"):
				d += float(sp["bleed"].get("dps", 0)) * float(sp["bleed"].get("duration", 0)) * pw * (1.0 + st.get_mod("bleed_pct"))
			if sp.has("heal_pct"):
				v["heal"] = d * float(sp["heal_pct"])
			v["dmg"] = d
		"movement":
			if int(sp.get("damage", 0)) > 0:
				v["dmg"] = _phys(st, sp, atk)
			if sp.has("self_buff"):
				v["mods"] = sp["self_buff"]
				v["dur"] = float(sp.get("buff_duration", sp.get("duration", 2.0)))
		"volley":
			if String(sp.get("mode", "")) == "rain":
				v["dmg"] = _phys(st, sp, atk) * (int(sp.get("waves", 1)) + int(st.get_mod("rain_waves")))
			else:
				# Leque: num alvo só, ~2 flechas acertam.
				v["dmg"] = _phys(st, sp, atk) * 2.0
		"traps":
			var tp: float = 1.0 + st.get_mod("trap_power_pct")
			var d2: float = _phys(st, sp, atk) * tp
			if sp.has("poison"):
				d2 += float(sp["poison"].get("dps", 0)) * float(sp["poison"].get("duration", 0)) * pw * tp
			v["dmg"] = d2
		"weapon_enchant":
			v["enchant"] = float(sp.get("pct", 0.0)) * pw * (1.0 + st.get_mod("enchant_power_pct"))
			if sp.has("punch_pct"):
				# v14: raio fixo = punch_pct × Soco ≈ +punch_pct num soco.
				v["enchant"] = float(sp["punch_pct"]) * (1.0 + st.get_mod("enchant_power_pct"))
			v["dur"] = float(sp.get("duration", 0.0)) + st.get_mod("enchant_duration")
			v["mods"] = sp.get("self_buff", {})
			var oh: Variant = sp.get("on_hit", {})
			for h in (oh if oh is Array else [oh]):
				if String(h.get("kind", "")) == "lifesteal":
					v["lifesteal"] = float(h.get("pct", 0.0))
		"counter":
			var hits: float = float(sp.get("duration", 1.0)) / float(mob.get("cd", 1.4))
			v["dmg"] = _phys(st, sp, atk, float(sp.get("counter_mult", 1.0)) * (1.0 + st.get_mod("counter_pct"))) * hits
			v["mods"] = {"damage_reduction_pct": float(sp.get("reduce", 0.0))}
			v["dur"] = float(sp.get("duration", 1.0))
		"shout":
			var ap: float = 1.0 + st.get_mod("aura_power_pct")
			var m := {}
			for src in ["self_buff", "party_buff"]:
				for k in sp.get(src, {}):
					m[k] = float(m.get(k, 0.0)) + float(sp[src][k]) * (ap if src == "party_buff" else 1.0)
			v["mods"] = m
			v["dur"] = float(sp.get("duration", 0.0))
			if sp.has("taunt"):
				v["weaken"] = float(sp["taunt"].get("weaken", 0.0)) + st.get_mod("taunt_weaken_pct")
				v["dur"] = float(sp["taunt"].get("duration", 0.0)) + st.get_mod("taunt_duration")
			if sp.has("heal"):
				v["heal"] = float(sp["heal"].get("flat", 0)) + float(sp["heal"].get("pct", 0.0)) * st.max_hp
		"invisibility":
			v["enchant_once"] = float(sp.get("bonus_pct", 0.0)) + st.get_mod("stealth_bonus_pct")
		"arcane_strike":
			var s: Dictionary = sp.get("strike", {})
			v["dmg"] = _arc(st, sp, float(s.get("damage", 0)) + atk * float(s.get("melee_scale", 0.0)), mp)
		"chain":
			var c: Dictionary = sp.get("chain", {})
			v["dmg"] = _arc(st, sp, float(c.get("damage", 0)), mp)
		"drain":
			var dr: Dictionary = sp.get("drain", {})
			var dd: float = _arc(st, sp, float(dr.get("damage", 0)), mp)
			v["dmg"] = dd
			# drain.gd: drain_power soma na fração curada (só se a magia cura).
			if float(dr.get("heal_pct", 0.0)) > 0.0:
				v["heal"] = dd * (float(dr.get("heal_pct", 0.0)) + st.get_mod("drain_power"))
		"curse":
			var cu: Dictionary = sp.get("curse", {})
			var cp: float = 1.0 + st.get_mod("curse_power")
			# curse.gd: curse_power alonga a duração (o enfraquecimento é fixo).
			v["weaken"] = float(cu.get("weaken_pct", 0.0))
			v["dur"] = float(cu.get("duration", 0.0)) * cp
			v["dmg"] = float(cu.get("dps", 0.0)) * float(cu.get("duration", 0.0)) * pw * cp
		"heal_area":
			var h: Dictionary = sp.get("heal", {})
			var hp: float = 1.0 + st.get_mod("heal_power")
			var hm := _heal_mult(st, String(sp.get("skill", "")))
			v["heal"] = (float(h.get("amount", 0)) + mp) * hm * hp + float(h.get("hot", 0.0)) * float(h.get("hot_duration", 0.0)) * hm * hp
		"summon":
			var fake := Node2D.new()
			var eq := Node.new()
			eq.set_script(_fake_eq)
			eq.name = "Equipment"
			eq.set("mp", mp)
			fake.add_child(eq)
			var bd: Dictionary = _summon.build_def(fake, sp, st)
			fake.free()
			var sd: Dictionary = sp.get("summon", {})
			var count := int(sd.get("count", 1))
			var limit := int(sd.get("limit", count)) + int(st.get_mod("summon_limit"))
			var alive := mini(limit, maxi(count, int(ceil(float(bd["duration"]) / float(sp.get("cooldown", 10.0))))))
			# Teto geral de aliados (summon.gd MAX_ALLIES), somado entre as magias.
			alive = mini(alive, maxi(0, int(_summon.MAX_ALLIES) - int(p.get("allies", 0))))
			p["allies"] = int(p.get("allies", 0)) + alive
			var every := float(sd.get("attack_cooldown", sd.get("pulse", {}).get("every", 1.2)))
			var mob_def := int(mob.get("defense", 0))
			var per_hit := maxf(1.0, float(bd["damage"]) - floor(mob_def * 0.5))
			v["summon_dps"] = per_hit / every * alive
			v["summon_hp"] = float(bd["hp"]) * alive
			v["persistent"] = true
		"transmutation":
			var f: Dictionary = sp.get("form", {})
			v["mods"] = f.get("mods", {})
			v["dur"] = float(f.get("duration", 0.0)) * (1.0 + st.get_mod("form_duration_pct"))
			if f.has("attack"):
				var a: Dictionary = f["attack"]
				v["form_dps"] = _arc(st, sp, float(a.get("damage", 0)), mp) / float(a.get("every", 1.0))
	return v

## Ofensiva/sustento da build contra `mob` {hp, defense, cd}.
func _offense(b: String, p: Dictionary, lv: int, mob: Dictionary) -> Dictionary:
	var st: Node = p["st"]
	var def: Dictionary = BUILDS[b]
	var cm: float = st.cost_multiplier()
	var budget := {"mana": st.mana_regen_per_sec + st.max_mana / FIGHT_SPAN, "stamina": st.stamina_regen_per_sec + st.max_stamina / FIGHT_SPAN}
	var mdef := int(mob.get("defense", 0))
	var ab_dps := 0.0
	var aoe_dps := 0.0
	var hps := float(st.get_mod("hp_regen"))
	var summon_dps := 0.0
	var summon_hp := 0.0
	var enchant := 0.0
	var weaken := 0.0
	var lifesteal := 0.0
	var time_frac := 0.0
	var dr_extra := 0.0
	var uptime_mods := {}
	var crit: float = _crit_factor(st)
	for sid in p["active"]:
		var sp: Dictionary = _spell(p, sid)
		var v := _ability_value(b, p, sid, mob)
		var cd := float(sp.get("cooldown", 1.0)) + CAST_TIME
		var rate := 1.0 / cd
		var res := String(sp.get("resource", "mana"))
		var cost := float(sp.get("cost", sp.get("mana_cost", 0))) * cm
		if v.get("persistent", false):
			# Invocação: recast só para manter/limite — conta 1 uso por duração.
			var sd: Dictionary = sp.get("summon", {})
			rate = 1.0 / maxf(cd, float(sd.get("duration", 60.0)) / maxf(1.0, int(sd.get("limit", sd.get("count", 1)))))
		var need := cost * rate
		if need > budget[res]:
			rate *= budget[res] / need
			need = budget[res]
		budget[res] -= need
		time_frac += rate * CAST_TIME
		var dmg := float(v["dmg"])
		if dmg > 0.0:
			dmg = maxf(1.0, dmg * crit - floor(mdef * 0.5))
		ab_dps += dmg * rate
		if v.get("aoe", false):
			aoe_dps += dmg * rate
		hps += float(v["heal"]) * rate
		var up := clampf(float(v.get("dur", 0.0)) * rate, 0.0, 1.0)
		if v.get("persistent", false):
			up = 1.0
			summon_dps += float(v["summon_dps"])
			summon_hp += float(v["summon_hp"])
		enchant += float(v["enchant"]) * up
		enchant += float(v.get("enchant_once", 0.0)) * rate * MELEE_CD
		lifesteal += float(v.get("lifesteal", 0.0)) * up
		weaken = 1.0 - (1.0 - weaken) * (1.0 - float(v["weaken"]) * up)
		ab_dps += float(v.get("form_dps", 0.0)) * up
		var mods: Dictionary = v["mods"]
		for k in mods:
			uptime_mods[k] = float(uptime_mods.get(k, 0.0)) + float(mods[k]) * up
	# Modificadores médios dos buffs/formas: aplica de verdade no Stats.
	var saved: Dictionary = st.get_modifiers().duplicate()
	var with_buffs := saved.duplicate()
	for k in uptime_mods:
		if k == "duration":
			continue
		with_buffs[k] = float(with_buffs.get(k, 0.0)) + float(uptime_mods[k])
	st.set_modifiers(with_buffs)
	# Ataque básico.
	var basic := String(def["basic"])
	var bdmg := 0.0
	var bcd := MELEE_CD
	var bcost := 0.0
	var bres := "stamina"
	if basic == "punch":
		bdmg = _punch(st)
		bcd = float(_P.cooldown(st))
		bcost = float(_db.base_def().get("attack_stamina_cost", 14.0)) * bcd / MELEE_CD * st.cost_multiplier()
	elif basic == "melee":
		var base_def: Dictionary = _db.base_def()
		var unarmed := 0 if String(def.get("weapon_skill", "")) != "unarmed" else 4
		bdmg = float(st.compute_damage(int(base_def.get("melee_damage", 16)) + int(p["atk"]) + unarmed, "melee", false, String(def.get("weapon_skill", "blades"))))
		bcost = float(base_def.get("attack_stamina_cost", 14.0)) * st.cost_multiplier()
	else:
		var bsp: Dictionary = _spells.get_spell(basic)
		bdmg = _classic(st, bsp, int(p["atk"]), int(p["mp"]))
		bcd = float(bsp.get("cooldown", 0.6))
		bcost = float(bsp.get("cost", 0)) * st.cost_multiplier()
		bres = String(bsp.get("resource", "mana"))
	bdmg *= _crit_factor(st) * (1.0 + enchant)
	bdmg = maxf(1.0, bdmg - floor(mdef * 0.5))
	var brate := (1.0 - clampf(time_frac, 0.0, 0.9)) / bcd
	if bcost > 0.0:
		brate = minf(brate, maxf(0.0, budget[bres]) / bcost)
	var basic_dps := bdmg * brate
	hps += basic_dps * lifesteal
	var out := {"dps": ab_dps + basic_dps + summon_dps, "ab_dps": ab_dps, "basic_dps": basic_dps, "summon_dps": summon_dps,
		"summon_hp": summon_hp, "hps": hps, "aoe_dps": aoe_dps, "weaken": weaken, "with_buffs": with_buffs}
	st.set_modifiers(saved)
	return out

func _duel(b: String, plv: int, mob_id: String, mlv: int) -> Dictionary:
	var s: Dictionary = _E.stats_at_level(mob_id, mlv)
	var mob: Dictionary = _mobdb.get_mob(mob_id)
	var cd := float(mob.get("attack_cooldown", 1.4))
	var p := _make(b, plv)
	var st: Node = p["st"]
	var o := _offense(b, p, plv, {"hp": s["hp"], "defense": s["defense"], "cd": cd})
	# Golpe recebido com os buffs médios ativos.
	var saved: Dictionary = st.get_modifiers().duplicate()
	st.set_modifiers(o["with_buffs"])
	var hit := float(st.mitigate(int(round(float(s["damage"]) * (1.0 - float(o["weaken"]))))))
	hit *= 1.0 - clampf(st.get_mod("dodge_chance"), 0.0, 0.75)
	hit *= 1.0 - clampf(st.get_mod("mana_shield_pct"), 0.0, 0.9) * 0.5
	var php := float(st.max_hp)
	st.set_modifiers(saved)
	var in_dps := hit / cd
	var ehp := php + float(o["summon_hp"]) * 0.5
	var net := in_dps - float(o["hps"])
	var t_die := 999.0 if net <= 0.01 else minf(999.0, ehp / net)
	var t_kill := float(s["hp"]) / maxf(0.01, float(o["dps"]))
	# Bando de 3 (mata um por vez: em média 2 batendo; invocações dividem os golpes).
	var net3 := in_dps * 2.0 - float(o["hps"])
	var t_die3 := 999.0 if net3 <= 0.01 else minf(999.0, ehp / net3)
	# Área acerta em média 2 do bando: o DPS de área conta 2×.
	var t_kill3 := float(s["hp"]) * 3.0 / maxf(0.01, float(o["dps"]) + float(o["aoe_dps"]))
	st.free()
	return {"t_kill": t_kill, "t_die": t_die, "margin": t_die / maxf(0.01, t_kill), "margin3": t_die3 / maxf(0.01, t_kill3),
		"info": "mob hp %d dano %d def %d | golpe %.0f/%.1fs vs HP %.0f(+%.0f invoc) cura %.1f/s | dps %.0f" % [s["hp"], s["damage"], s["defense"], hit, cd, php, float(o["summon_hp"]), float(o["hps"]), float(o["dps"])]}

func _pool_level(pool: String) -> int:
	var r := _pool_range(pool)
	return int(round((r.x + r.y) / 2.0))

func _pool_range(pool: String) -> Vector2i:
	if pool.ends_with("_tribe"):
		for cp: Dictionary in _layout["camps"]:
			if String(cp.get("mob_pool", "")) == pool:
				return Vector2i(int(cp["level"][0]), int(cp["level"][1]))
	if pool == "snow_ruin":
		return Vector2i(58, 68)
	var bb := pool.get_slice("_", 0)
	var band := pool.get_slice("_", 1)
	var lv: Array = _layout["biomes"][bb]["bands"][band]["level"]
	return Vector2i(int(lv[0]), int(lv[1]))
