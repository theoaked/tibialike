extends Node2D
## Um selo permanece no mapa no qual foi conjurado. Cada pulso consulta as
## criaturas ainda dentro do círculo, inclusive aliados recém-invocados.

const U := preload("res://scripts/abilities/arcane_util.gd")
const INTERVAL := 0.85

var source: Node2D
var stats: Stats
var spell: Dictionary
var remaining: int
var clock := 0.0
var radius: float
var tint: Color
var serial: int

static func cast(caster: Node2D, definition: Dictionary, attributes: Stats, _dir: Vector2, target: Vector2) -> void:
	var seal := new()
	seal.source = caster
	seal.stats = attributes
	seal.spell = definition
	seal.serial = VFX.map_serial()
	seal.radius = float(definition.radius)
	seal.remaining = int(definition.pulses)
	seal.tint = U.color_of(definition.color)
	seal.z_index = -1
	U.world_parent(caster.get_tree()).add_child(seal)
	seal.global_position = caster.global_position
	if not definition.get("centered", false):
		seal.global_position += (target - caster.global_position).limit_length(float(definition.range))
	seal._pulse()

func _process(delta: float) -> void:
	if not is_instance_valid(source) or not is_instance_valid(stats) or stats.is_dead or serial != VFX.map_serial():
		queue_free()
		return
	clock += delta
	if clock >= INTERVAL:
		if remaining <= 0:
			queue_free()
			return
		clock -= INTERVAL
		_pulse()
	queue_redraw()

func _pulse() -> void:
	remaining -= 1
	if spell.has("heal"):
		var amount := U.scaled_amount(source, stats, spell, float(spell.heal), .16)
		amount = maxi(1, roundi(amount * (1.0 + stats.get_mod("heal_power"))))
		for ally in [source] + get_tree().get_nodes_in_group("ally"):
			if ally is Node2D and global_position.distance_to(ally.global_position) <= radius:
				var life := ally.get_node_or_null("Stats") as Stats
				if life and not life.is_dead:
					life.heal(amount)
	if float(spell.damage) <= 0.0:
		return
	var base := float(spell.damage) + U.magic_power(source) * float(spell.gear_scale)
	base += stats.get_total_defense() * float(spell.get("defense_scale", 0.0))
	var drained := 0
	for enemy in U.enemies_near(get_tree(), global_position, radius):
		var dmg := stats.compute_damage(roundi(base), "magic", true, spell.skill)
		VFX.mark_hit_crit(enemy, stats.last_hit_crit)
		drained += U.hit(source, enemy, dmg)
		if spell.has("slow") and is_instance_valid(enemy) and enemy.has_method("apply_slow"):
			enemy.apply_slow(float(spell.slow), INTERVAL + .3)
	if drained > 0 and spell.has("drain"):
		stats.heal(maxi(1, roundi(drained * float(spell.drain) * (1.0 + stats.get_mod("drain_power")))))

func _draw() -> void:
	var t := clock / INTERVAL
	var fade := 1.0 - t if remaining == 0 else 1.0
	var edge := Color(tint, (.52 + .4 * (1.0 - t)) * fade)
	draw_circle(Vector2.ZERO, radius, Color(tint, (.07 + .12 * (1.0 - t)) * fade))
	draw_arc(Vector2.ZERO, radius * t, 0, TAU, 36, Color(tint, (1.0 - t) * .8), 2)
	for i in 8:
		var a := i * TAU / 8
		var d := Vector2.from_angle(a)
		draw_arc(Vector2.ZERO, radius, a + .08, a + TAU / 8 - .08, 8, edge, 2)
		var p := d * radius
		var side := d.orthogonal() * 3
		draw_colored_polygon(PackedVector2Array([p + d * 4, p + side, p - d * 8, p - side]), edge)
		draw_line(d * (radius - 10), d.rotated(TAU * 3 / 8) * (radius - 10), Color(edge, .24 * fade))
