extends RefCounted
## v9 (T1) — Gritos, provocação, auras de grupo e posturas.
##
## spells/physical.json (tudo opcional, combinável):
##  - `taunt` {radius, duration, weaken}: inimigos no raio ficam PROVOCADOS
##    (meta `v9_taunted`: perseguem o dono mesmo fora do aggro e mesmo com
##    ele invisível) por duration (+ passivo `taunt_duration`) e causam
##    `weaken` (+ `taunt_weaken_pct`) a menos de dano.
##  - `party_buff` {mods} + `duration` + `radius`: buff no dono e nos
##    aliados (grupos "ally"/"summon" com Stats) no raio. Valores × poder da
##    skill × (1 + passivo `aura_power_pct`). `aura_vfx` = aura de cada um.
##  - `self_buff` {mods} + `duration`: só no dono (× poder).
##  - `enemy_debuff` {radius, slow, slow_duration, weaken, weaken_duration}:
##    intimidação (lentidão/fraqueza) nos inimigos no raio.
##  - `heal` {flat, pct}: cura o dono (flat + pct do HP máx.) × poder.
##  - `vfx_cast`: efeito no dono.

const U := preload("res://scripts/abilities/ability_util.gd")

static func cast(caster: Node, spell: Dictionary, stats: Stats, _dir: Vector2, _target: Vector2) -> void:
	var body := caster as Node2D
	var p := U.power(stats, spell)
	var tree := caster.get_tree()
	var duration := float(spell.get("duration", 8.0))
	var tt: Dictionary = spell.get("taunt", {})
	if not tt.is_empty():
		var td := float(tt.get("duration", 5.0)) + U.mod(stats, "taunt_duration")
		var wk := float(tt.get("weaken", 0.0)) + U.mod(stats, "taunt_weaken_pct")
		for e in U.enemies_in_radius(tree, body.global_position, float(tt.get("radius", 160.0))):
			taunt(e, caster, td)
			U.weaken(e, wk, td)
	var pb: Dictionary = spell.get("party_buff", {})
	if not pb.is_empty():
		var mods := scale_mods(pb, p * (1.0 + U.mod(stats, "aura_power_pct")))
		var radius := float(spell.get("radius", 128.0))
		for who in party(caster, radius):
			var st := who.get_node("Stats") as Stats
			st.add_timed_modifier(mods, duration)
			VFX.spawn(String(spell.get("aura_vfx", "battle_cry_aura")), who.global_position,
				{"target": who, "duration": duration, "mods": mods})
	var sb: Dictionary = spell.get("self_buff", {})
	if not sb.is_empty():
		var mods2 := scale_mods(sb, p)
		stats.add_timed_modifier(mods2, duration)
		VFX.spawn(String(spell.get("aura_vfx", "iron_skin_aura")), body.global_position,
			{"target": caster, "duration": duration, "mods": mods2})
	var ed: Dictionary = spell.get("enemy_debuff", {})
	if not ed.is_empty():
		for e in U.enemies_in_radius(tree, body.global_position, float(ed.get("radius", 128.0))):
			if ed.has("slow"):
				U.slow(e, float(ed["slow"]), float(ed.get("slow_duration", 2.0)))
			if ed.has("weaken"):
				U.weaken(e, float(ed["weaken"]), float(ed.get("weaken_duration", 5.0)))
	var hl: Dictionary = spell.get("heal", {})
	if not hl.is_empty():
		var amount := (float(hl.get("flat", 0)) + float(hl.get("pct", 0.0)) * stats.max_hp) * p
		stats.heal(maxi(1, int(round(amount))))
	VFX.spawn(String(spell.get("vfx_cast", "")), body.global_position, {"radius": float(spell.get("radius", 96.0))})
	U.toast(spell, duration if (not pb.is_empty() or not sb.is_empty()) else 0.0)

## Provoca um inimigo: persegue `who` por `duration` s (meta `v9_taunted`).
static func taunt(enemy: Node, who: Node, duration: float) -> void:
	U.set_flag(enemy, "v9_taunted", duration)
	if "_target" in enemy:
		enemy.set("_target", who)
	if enemy is Node2D:
		VFX.spawn("taunt_mark", (enemy as Node2D).global_position, {"target": enemy, "duration": duration})

## Dono + aliados vivos (grupos "ally"/"summon") a até `radius` px.
static func party(caster: Node, radius: float) -> Array[Node2D]:
	var out: Array[Node2D] = [caster as Node2D]
	var origin := (caster as Node2D).global_position
	for g in ["ally", "summon"]:
		for n in caster.get_tree().get_nodes_in_group(g):
			if n == caster or out.has(n) or not (n is Node2D) or not n.has_node("Stats"):
				continue
			if (n.get_node("Stats") as Stats).is_dead:
				continue
			if (n as Node2D).global_position.distance_to(origin) <= radius:
				out.append(n)
	return out

## Multiplica os valores de um bloco de modificadores (defesa/máximos
## inteiros arredondados).
static func scale_mods(mods: Dictionary, k: float) -> Dictionary:
	var out := {}
	for key in mods:
		var v := float(mods[key]) * k
		if String(key) in ["defense", "max_hp"]:
			v = round(v)
		out[key] = v
	return out
