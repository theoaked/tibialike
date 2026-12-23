extends RefCounted
## Habilidade: RAIOS E EXPLOSÕES EM CADEIA (v9, Agente T2). Magia
## `"type": "ability"`, `"script": "res://scripts/abilities/chain.gd"`, bloco
## `chain`:
##
##   "chain": {"mode": "chain"|"strike"|"explosion", "damage": 26,
##             "element": "lightning", "jumps": 3, "radius": 120,
##             "falloff": 0.85, "targets": 3, "depth": 2, "pct": 0.6,
##             "sub_radius": 56, "color": [r,g,b]}
##
##  - `chain`: acerta o alvo (mira travada / perto da mira) e salta para até
##    `jumps` inimigos ainda não atingidos a até `radius` do último; cada
##    salto × `falloff` (+ mod `chain_jumps` saltos extras).
##  - `strike`: raios do céu em até `targets` inimigos perto do ponto mirado.
##  - `explosion`: explode no ponto mirado (`radius`); cada inimigo atingido
##    explode de novo (`sub_radius`, `pct` do dano) até `depth` gerações —
##    a cadeia não repete alvos.
## Dano = U.magic_damage (base + poder mágico, skill/crítico, × skill_mult).

const U := preload("res://scripts/abilities/ability_util.gd")

static func cast(caster: Node, spell: Dictionary, stats: Node, _dir: Vector2, target: Vector2) -> void:
	var c: Dictionary = spell.get("chain", {})
	if c.is_empty() or not (caster is Node2D):
		return
	var el := String(c.get("element", "lightning"))
	var col := U.color_of(c.get("color", []), Color(0.7, 0.8, 1.0))
	var base := float(c.get("damage", 20.0))
	match String(c.get("mode", "chain")):
		"chain":
			var first := U.pick_target(caster as Node2D, target, float(spell.get("range", 260.0)))
			if first == null:
				U.spawn_fx("puff_small", target)
				return
			var hit: Array = []
			var prev := (caster as Node2D).global_position
			var cur: Node2D = first
			var mult := 1.0
			var jumps := int(c.get("jumps", 3)) + int(stats.call("get_mod", "chain_jumps"))
			for i in jumps + 1:
				U.bolt(prev, cur.global_position, col)
				U.hit(caster, cur, maxi(1, int(round(U.magic_damage(caster, stats, spell, base) * mult))), el)
				hit.append(cur)
				prev = cur.global_position
				mult *= float(c.get("falloff", 0.85))
				var nxt := U.enemies_near(caster.get_tree(), prev, float(c.get("radius", 120.0)), hit)
				if nxt.is_empty():
					break
				cur = nxt[0]
		"strike":
			var near := U.enemies_near(caster.get_tree(), target, float(c.get("radius", 96.0)))
			U.spawn_fx(String(c.get("fx", "storm_mark")), target, {"radius": float(c.get("radius", 96.0))})
			for i in mini(int(c.get("targets", 3)) + int(stats.call("get_mod", "chain_jumps")), near.size()):
				var e: Node2D = near[i]
				U.bolt(e.global_position + Vector2(randf_range(-10, 10), -140), e.global_position, col)
				U.hit(caster, e, U.magic_damage(caster, stats, spell, base), el)
		"explosion":
			explode(caster, stats, spell, target, float(c.get("radius", 64.0)), base, int(c.get("depth", 2)), [], c)

## Explosão + explosões filhas (ver topo). Público para testes.
static func explode(caster: Node, stats: Node, spell: Dictionary, pos: Vector2, radius: float, base: float, depth: int, already: Array, c: Dictionary) -> void:
	U.spawn_fx(String(c.get("fx", "chain_explosion")), pos, {"radius": radius})
	var victims := U.enemies_near(caster.get_tree(), pos, radius, already)
	for e in victims:
		already.append(e)
	for e in victims:
		var p := (e as Node2D).global_position
		U.hit(caster, e, U.magic_damage(caster, stats, spell, base), String(c.get("element", "fire")))
		if depth > 0:
			explode(caster, stats, spell, p, float(c.get("sub_radius", 56.0)), base * float(c.get("pct", 0.6)), depth - 1, already, c)
