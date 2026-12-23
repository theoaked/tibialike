extends RefCounted
## v9 (T1) — Contra-ataque / aparar.
##
## Postura por `duration` s: cada golpe recebido de um inimigo é revidado
## (dano do spell × `counter_mult` (+ passivo `counter_pct`) × poder da
## skill, no atacante, até `max_counters` revides). `reduce` = resistência a
## dano durante a postura (`damage_reduction_pct`, teto 60% do Stats).
## `stun` opcional no atacante revidado. Revide só corpo a corpo: o
## atacante precisa estar a ≤ 1,5 tile; projéteis só são reduzidos.

const U := preload("res://scripts/abilities/ability_util.gd")
const NODE_NAME := "V9Counter"

static func cast(caster: Node, spell: Dictionary, stats: Stats, _dir: Vector2, _target: Vector2) -> void:
	var duration := float(spell.get("duration", 4.0))
	var old := caster.get_node_or_null(NODE_NAME)
	if old:
		caster.remove_child(old)
		old.queue_free()
	var reduce := float(spell.get("reduce", 0.0))
	var mods := {}
	if reduce > 0.0:
		mods["damage_reduction_pct"] = reduce
		stats.add_timed_modifier(mods, duration)
	var node := Stance.new()
	node.name = NODE_NAME
	node.spell = spell
	node.stats = stats
	node.left = duration
	node.counters = int(spell.get("max_counters", 99))
	caster.add_child(node)
	VFX.spawn(String(spell.get("aura_vfx", "parry_stance")), (caster as Node2D).global_position,
		{"target": caster, "duration": duration})
	U.toast(spell, duration)

class Stance extends Node:
	var spell: Dictionary = {}
	var stats: Stats = null
	var left: float = 0.0
	var counters: int = 99

	func _ready() -> void:
		stats.damaged.connect(_on_damaged)

	func _process(delta: float) -> void:
		left -= delta
		if left <= 0.0 or counters <= 0:
			queue_free()

	func _exit_tree() -> void:
		if is_instance_valid(stats) and stats.damaged.is_connected(_on_damaged):
			stats.damaged.disconnect(_on_damaged)

	func _on_damaged(_amount: int, source: Node) -> void:
		if counters <= 0 or not is_instance_valid(source) or not source.is_in_group("enemy"):
			return
		var owner_node := get_parent()
		if not (source is Node2D) or (source as Node2D).global_position.distance_to((owner_node as Node2D).global_position) > 48.0:
			return
		var est := source.get_node_or_null("Stats") as Stats
		if est == null or est.is_dead:
			return
		counters -= 1
		var mult := float(spell.get("counter_mult", 1.0)) + U.mod(stats, "counter_pct")
		var dmg := U.damage(owner_node, spell, stats, mult)
		VFX.spawn("parry_flash", (owner_node as Node2D).global_position.lerp((source as Node2D).global_position, 0.5))
		U.play(owner_node, "play_attack", (source as Node2D).global_position - (owner_node as Node2D).global_position)
		# Diferido: não causar dano dentro do take_damage de quem nos bateu.
		_riposte.call_deferred(source, dmg)

	func _riposte(source: Node, dmg: int) -> void:
		if not is_instance_valid(source) or not is_instance_valid(stats):
			return
		U.hit(get_parent(), stats, source, dmg)
		U.stun(source, float(spell.get("stun", 0.0)))
