extends RefCounted
## Habilidade: CURA EM ÁREA / AO LONGO DO TEMPO (v9, Agente T2). Magia
## `"type": "ability"`, `"script": "res://scripts/abilities/heal_area.gd"`,
## bloco `heal`:
##
##   "heal": {"amount": 40, "radius": 96, "hot": 4.0, "hot_duration": 10,
##            "fx": "heal_circle"}
##
## Cura o player e os aliados invocados a até `radius` do conjurador.
## cura = (amount + poder mágico) × heal_mult(skill) × (1 + `heal_power`);
## `hot` = vida por segundo por `hot_duration` s (buff `hp_regen` no Stats de
## cada um), também × heal_mult × (1 + heal_power). (QA v9: heal_mult =
## Stats.heal_mult, metade da escala de dano; sem a API, skill_mult.)

const U := preload("res://scripts/abilities/arcane_util.gd")

static func cast(caster: Node, spell: Dictionary, stats: Node, _dir: Vector2, _target: Vector2) -> void:
	var h: Dictionary = spell.get("heal", {})
	if h.is_empty() or not (caster is Node2D):
		return
	var center := (caster as Node2D).global_position
	var radius := float(h.get("radius", 96.0))
	var power := 1.0 + float(stats.call("get_mod", "heal_power"))
	var hm := heal_mult(stats, U.spell_skill(spell))
	var amount := int(round((float(h.get("amount", 0.0)) + U.magic_power(caster)) * hm * power)) if float(h.get("amount", 0.0)) > 0.0 else 0
	var hot := float(h.get("hot", 0.0)) * hm * power
	var hot_d := float(h.get("hot_duration", 0.0))
	U.spawn_fx(String(h.get("fx", "heal_circle")), center, {"radius": radius})
	for n in targets(caster, radius):
		var st := (n as Node).get_node_or_null("Stats")
		if amount > 0:
			st.call("heal", amount)
		if hot > 0.0 and hot_d > 0.0:
			st.call("add_timed_modifier", {"hp_regen": hot}, hot_d)
			U.spawn_fx("renew_aura", (n as Node2D).global_position, {"target": n, "duration": hot_d, "mods": {"hp_regen": hot}})

## Multiplicador de cura da skill (Stats.heal_mult; sem a API, skill_mult).
static func heal_mult(stats: Node, skill: String) -> float:
	if stats and not skill.is_empty() and stats.has_method("heal_mult"):
		return float(stats.call("heal_mult", skill))
	return U.skill_mult(stats, skill)

## Player + aliados vivos no raio.
static func targets(caster: Node, radius: float) -> Array:
	var out: Array = []
	var center := (caster as Node2D).global_position
	for n in [caster] + caster.get_tree().get_nodes_in_group("ally"):
		if not (n is Node2D) or not is_instance_valid(n):
			continue
		var st := (n as Node).get_node_or_null("Stats")
		if st == null or bool(st.get("is_dead")):
			continue
		if (n as Node2D).global_position.distance_to(center) <= radius:
			out.append(n)
	return out
