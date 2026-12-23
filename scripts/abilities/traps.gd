extends RefCounted
## v9 (T1) — Armadilhas no chão (Arqueiro, Ladrão).
##
## Põe uma armadilha no tile andável mais perto do ponto mirado (≤ `range`).
## O primeiro inimigo que pisar no tile (ou a ≤ 14 px do centro) dispara:
## dano × poder da skill × (1 + passivo `trap_power_pct`) em quem estiver no
## raio `radius` (0 = só quem pisou) + extras: `stun` (s, laço/raiz),
## `slow` {factor, duration}, `poison` {dps, duration}, `bleed` {dps, duration}.
## Dura `lifetime` s; no máximo `max` armadilhas (+ passivo `trap_max`) por
## dono — a mais antiga some. Some na troca de mapa (grupo `vfx`).
## `kind` (snare | caltrops | explosive) só muda o desenho/efeito.

const U := preload("res://scripts/abilities/ability_util.gd")
const GROUP := "v9_trap"
const TRIGGER_DIST := 14.0

static func cast(caster: Node, spell: Dictionary, stats: Stats, _dir: Vector2, target: Vector2) -> void:
	var origin := (caster as Node2D).global_position
	var aim := origin + (target - origin).limit_length(float(spell.get("range", 160.0)))
	var cell := Grid.world_to_cell(aim)
	if not Grid.is_walkable(cell):
		cell = Grid.nearest_free(cell, null, 2)
	var maxn := int(spell.get("max", 2)) + int(U.mod(stats, "trap_max"))
	var mine: Array = []
	for t in caster.get_tree().get_nodes_in_group(GROUP):
		if t.get("owner_node") == caster and not t.is_queued_for_deletion():
			mine.append(t)
	mine.sort_custom(func(a, b): return float(a.get("born")) < float(b.get("born")))
	while mine.size() >= maxn and not mine.is_empty():
		(mine.pop_front() as Node).queue_free()
	var trap := Trap.new()
	trap.owner_node = caster
	trap.spell = spell
	trap.stats = stats
	trap.kind = String(spell.get("kind", "snare"))
	trap.left = float(spell.get("lifetime", 30.0))
	trap.born = Time.get_ticks_msec()
	trap.position = Grid.cell_to_world(cell)
	trap.add_to_group(GROUP)
	trap.add_to_group("vfx")
	# No chão do mapa (por baixo dos personagens), como os efeitos "ground".
	var layer: Node = VFX.call("_layer", "ground")
	if layer == null:
		layer = caster.get_parent()
	layer.add_child(trap)
	VFX.place_on_ground(trap)
	trap.global_position = Grid.cell_to_world(cell)
	VFX.spawn("puff_small", trap.global_position)
	U.toast(spell)

class Trap extends Node2D:
	var owner_node: Node = null
	var spell: Dictionary = {}
	var stats: Stats = null
	var kind: String = "snare"
	var left: float = 30.0
	var born: int = 0
	var armed_in: float = 0.3
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		left -= delta
		if left <= 0.0 or not is_instance_valid(owner_node) or not is_instance_valid(stats):
			queue_free()
			return
		queue_redraw()
		if armed_in > 0.0:
			armed_in -= delta
			return
		var victim: Node2D = null
		for e in get_tree().get_nodes_in_group("enemy"):
			if e is Node2D and e.has_node("Stats") and not (e.get_node("Stats") as Stats).is_dead \
					and (e as Node2D).global_position.distance_to(global_position) <= TRIGGER_DIST:
				victim = e
				break
		if victim:
			trigger(victim)

	func trigger(victim: Node2D) -> void:
		var bonus := 1.0 + U.mod(stats, "trap_power_pct")
		var p := U.power(stats, spell) * bonus
		var radius := float(spell.get("radius", 0.0))
		var targets: Array[Node2D] = [victim]
		if radius > 0.0:
			targets = U.enemies_in_radius(get_tree(), global_position, radius)
		for e in targets:
			U.hit(owner_node, stats, e, U.damage(owner_node, spell, stats, bonus))
			U.stun(e, float(spell.get("stun", 0.0)))
			var sl: Dictionary = spell.get("slow", {})
			if not sl.is_empty():
				U.slow(e, float(sl.get("factor", 0.5)), float(sl.get("duration", 2.0)))
			var po: Dictionary = spell.get("poison", {})
			if not po.is_empty():
				ItemEffects.apply_burn(e, "poison", float(po.get("dps", 4)) * p, float(po.get("duration", 5.0)))
			var bl: Dictionary = spell.get("bleed", {})
			if not bl.is_empty():
				U.bleed(e, float(bl.get("dps", 4)) * p, float(bl.get("duration", 5.0)))
		var fx := String(spell.get("vfx_trigger", "trap_snap"))
		VFX.spawn(fx, global_position, {"radius": maxf(radius, 24.0)})
		queue_free()

	func _draw() -> void:
		var pulse := 0.6 + 0.4 * sin(_t * 4.0)
		match kind:
			"caltrops":
				var c := Color(0.55, 0.95, 0.3, 0.85)
				for i in 5:
					var a := TAU * i / 5.0 + 0.4
					var p := Vector2(cos(a), sin(a) * 0.6) * 7.0
					draw_line(p - Vector2(2, 0), p + Vector2(2, 0), Color(0.25, 0.25, 0.28), 1.5)
					draw_line(p - Vector2(0, 2), p + Vector2(0, 2), Color(0.25, 0.25, 0.28), 1.5)
				draw_arc(Vector2.ZERO, 10.0, 0, TAU, 20, Color(c, 0.35 * pulse), 1.0)
			"explosive":
				draw_circle(Vector2.ZERO, 5.0, Color(0.35, 0.2, 0.12))
				draw_circle(Vector2(0, -1), 2.0, Color(1.0, 0.5, 0.15, pulse))
				draw_arc(Vector2.ZERO, 9.0, 0, TAU, 20, Color(1.0, 0.45, 0.15, 0.5 * pulse), 1.0)
			_:
				var rope := Color(0.72, 0.56, 0.34)
				draw_arc(Vector2.ZERO, 8.0, 0, TAU, 20, rope, 2.0)
				draw_arc(Vector2.ZERO, 5.0, 0, TAU, 16, Color(0.4, 0.3, 0.2), 1.0)
				for i in 6:
					var a := TAU * i / 6.0
					draw_line(Vector2(cos(a), sin(a)) * 5.0, Vector2(cos(a), sin(a)) * 9.0, Color(0.8, 0.82, 0.86), 1.0)
				draw_arc(Vector2.ZERO, 11.0, 0, TAU, 20, Color(1, 0.9, 0.6, 0.25 * pulse), 1.0)
