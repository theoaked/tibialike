extends Node
## Habilidade: MALDIÇÃO em área (v9, Agente T2). Magia `"type": "ability"`,
## `"script": "res://scripts/abilities/curse.gd"`, bloco `curse`:
##
##   "curse": {"name": "Fraqueza", "radius": 80, "duration": 8,
##             "weaken_pct": 0.3,            # dano do mob −30%
##             "slow": 0.5,                  # velocidade ×0,5 (apply_slow)
##             "defense": -3,                # defesa do mob (buff do Stats dele)
##             "dps": 4, "element": "shadow", # dano por segundo (ItemEffects.Burn)
##             "tint": [r,g,b,a]}
##
## Centro no ponto mirado (`range`). Cada inimigo atingido ganha um nó
## "ArcaneCurse" (este script) que baixa `attack_damage` e devolve no fim
## (renova em vez de empilhar). Duração × (1 + mod `curse_power`); `dps`
## escala com skill_mult (magic_damage).

const U := preload("res://scripts/abilities/ability_util.gd")
const SELF_PATH := "res://scripts/abilities/curse.gd"

var time_left := 0.0
var weaken := 0.0
var _removed_damage := 0
var _tint_fx: Node

static func cast(caster: Node, spell: Dictionary, stats: Node, _dir: Vector2, target: Vector2) -> void:
	var c: Dictionary = spell.get("curse", {})
	if c.is_empty():
		return
	var radius := float(c.get("radius", 80.0))
	var duration := float(c.get("duration", 8.0)) * (1.0 + float(stats.call("get_mod", "curse_power")))
	U.spawn_fx(String(c.get("fx", "curse_area")), target, {"radius": radius})
	var dps := 0.0
	if float(c.get("dps", 0.0)) > 0.0:
		dps = float(U.magic_damage(caster, stats, spell, float(c.get("dps", 0.0))))
	for e in U.enemies_near(caster.get_tree(), target, radius):
		apply_to(e, c, duration, dps)

## Amaldiçoa um inimigo (público para testes).
static func apply_to(enemy: Node, c: Dictionary, duration: float, dps := 0.0) -> void:
	var node: Node = enemy.get_node_or_null("ArcaneCurse")
	if node == null:
		node = load(SELF_PATH).new()
		node.name = "ArcaneCurse"
		enemy.add_child(node)
	node.call("renew", c, duration)
	var slow := float(c.get("slow", 1.0))
	if slow < 1.0 and enemy.has_method("apply_slow"):
		enemy.call("apply_slow", slow, duration)
	var est := enemy.get_node_or_null("Stats")
	var def := float(c.get("defense", 0.0))
	if def != 0.0 and est:
		est.call("add_timed_modifier", {"defense": def}, duration)
	if dps > 0.0:
		var ie: Script = load("res://scripts/combat/item_effects.gd")
		ie.call("apply_burn", enemy, String(c.get("element", "shadow")), dps, duration)
	if enemy is Node2D:
		U.spawn_fx(String(c.get("status", "curse_status")), (enemy as Node2D).global_position,
			{"target": enemy, "duration": duration})

func renew(c: Dictionary, duration: float) -> void:
	time_left = maxf(time_left, duration)
	var w := clampf(float(c.get("weaken_pct", 0.0)), 0.0, 0.8)
	if w > weaken:
		_restore()
		weaken = w
		var p := get_parent()
		if p and p.get("attack_damage") != null:
			var cur := int(p.get("attack_damage"))
			_removed_damage = mini(cur - 1, int(round(cur * weaken)))
			p.set("attack_damage", cur - _removed_damage)

func _process(delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		queue_free()

func _exit_tree() -> void:
	_restore()

func _restore() -> void:
	var p := get_parent()
	if _removed_damage > 0 and p and p.get("attack_damage") != null:
		p.set("attack_damage", int(p.get("attack_damage")) + _removed_damage)
	_removed_damage = 0
