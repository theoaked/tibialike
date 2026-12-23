extends RefCounted
## v9 (T1) — Invisibilidade (Sumir, do Ladrão).
##
## Por `duration` s (+ passivo `stealth_duration`) o dono fica com a meta
## `v9_invisible`: os inimigos perdem o aggro e não o enxergam (hook no
## `Enemy._think`; mob provocado ainda persegue). O dono fica translúcido e
## anda `speed_pct` (+ `stealth_speed_pct`) mais rápido.
## Quebra quando: o tempo acaba, o dono lança outra magia/habilidade (exceto
## as com `"keeps_stealth": true`) ou causa dano. O PRIMEIRO acerto que
## quebra leva um golpe extra de `bonus_pct` (+ `stealth_bonus_pct`) do dano
## × poder da skill (número de crítico).
##
## Outras habilidades podem perguntar `is_invisible(node)` (Golpe pelas
## Costas usa).

const U := preload("res://scripts/abilities/ability_util.gd")
const NODE_NAME := "V9Stealth"
const META := "v9_invisible"

static func is_invisible(node: Node) -> bool:
	return is_instance_valid(node) and node.has_meta(META)

static func cast(caster: Node, spell: Dictionary, stats: Stats, _dir: Vector2, _target: Vector2) -> void:
	var duration := float(spell.get("duration", 6.0)) + U.mod(stats, "stealth_duration")
	var speed_pct := float(spell.get("speed_pct", 0.15)) + U.mod(stats, "stealth_speed_pct")
	var bonus := (float(spell.get("bonus_pct", 0.6)) + U.mod(stats, "stealth_bonus_pct")) * U.power(stats, spell)
	var old := caster.get_node_or_null(NODE_NAME)
	if old:
		old.call("end", false)
		caster.remove_child(old)
	var node := Stealth.new()
	node.name = NODE_NAME
	node.left = duration
	node.speed_pct = speed_pct
	node.bonus_pct = bonus
	node.spell_id = String(spell.get("id", ""))
	caster.add_child(node)
	VFX.spawn("vanish_puff", (caster as Node2D).global_position)
	U.toast(spell, duration)

## Quebra a invisibilidade do nó (se houver) sem bônus.
static func reveal(node: Node) -> void:
	var s := node.get_node_or_null(NODE_NAME) if is_instance_valid(node) else null
	if s:
		s.call("end", true)

class Stealth extends Node:
	var left: float = 0.0
	var speed_pct: float = 0.0
	var bonus_pct: float = 0.0
	var spell_id: String = ""
	var _ended := false
	var _old_speed := -1.0
	var _old_alpha := 1.0
	var _armed := false
	var _connected: Array = []

	func _ready() -> void:
		var owner_node := get_parent()
		owner_node.set_meta(META, true)
		if "speed" in owner_node:
			_old_speed = float(owner_node.get("speed"))
			owner_node.set("speed", _old_speed * (1.0 + speed_pct))
		var v := owner_node.get_node_or_null("Visual") as CanvasItem
		if v:
			_old_alpha = v.modulate.a
			v.modulate.a = 0.35
		# O spell_cast desta própria conjuração chega logo depois: só arma
		# a quebra-por-magia no próximo frame.
		EventBus.spell_cast.connect(_on_spell_cast)
		for e in get_tree().get_nodes_in_group("enemy"):
			var st := e.get_node_or_null("Stats") as Stats
			if st:
				var c := _on_enemy_damaged.bind(e)
				st.damaged.connect(c)
				_connected.append([st, c])
		_arm.call_deferred()

	func _arm() -> void:
		_armed = true

	func _process(delta: float) -> void:
		left -= delta
		var v := get_parent().get_node_or_null("Visual") as CanvasItem
		if v and v.modulate.a > 0.4:
			v.modulate.a = 0.35  # flash de dano/tint repõe o alfa
		if left <= 0.0:
			end(true)

	func _on_spell_cast(id: String, who: Node) -> void:
		if not _armed or who != get_parent():
			return
		if SpellDB.has_spell(id) and bool(SpellDB.get_spell(id).get("keeps_stealth", false)):
			return
		end(true)

	func _on_enemy_damaged(amount: int, source: Node, enemy: Node) -> void:
		if _ended or source != get_parent() or amount <= 0:
			return
		var owner_node := get_parent()
		end(true)
		# Golpe das sombras: bônus no primeiro acerto.
		var extra := maxi(1, int(round(amount * bonus_pct)))
		if is_instance_valid(enemy) and enemy.has_node("Stats"):
			VFX.mark_hit_crit(enemy, true)
			(enemy.get_node("Stats") as Stats).take_damage(extra, owner_node)
			VFX.spawn("ambush_strike", (enemy as Node2D).global_position)

	func end(fx: bool) -> void:
		if _ended:
			return
		_ended = true
		var owner_node := get_parent()
		if owner_node:
			if owner_node.has_meta(META):
				owner_node.remove_meta(META)
			if _old_speed >= 0.0:
				owner_node.set("speed", _old_speed)
			var v := owner_node.get_node_or_null("Visual") as CanvasItem
			if v:
				v.modulate.a = _old_alpha
			if fx and owner_node is Node2D:
				VFX.spawn("vanish_puff", (owner_node as Node2D).global_position)
		if EventBus.spell_cast.is_connected(_on_spell_cast):
			EventBus.spell_cast.disconnect(_on_spell_cast)
		for pair in _connected:
			if is_instance_valid(pair[0]) and (pair[0] as Stats).damaged.is_connected(pair[1]):
				(pair[0] as Stats).damaged.disconnect(pair[1])
		_connected.clear()
		queue_free()

	func _exit_tree() -> void:
		end(false)
