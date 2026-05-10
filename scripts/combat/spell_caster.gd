extends Node
class_name SpellCaster
## Componente que lança magias/ranged do dono. Filho de uma entidade que
## tenha um `Stats` irmão. Mantém cooldowns por slot e despacha pelo
## `type` da spell (`projectile` | `self_heal`).
##
## Slots e tecla são configurados via `loadout` (array de spell_id, ordem).
## O dono lê o input e chama `cast(slot)`. A direção do projétil sai do
## próprio dono em direção ao mouse.

const PROJECTILE_SCENE := preload("res://scenes/combat/projectile.tscn")

@export var loadout: Array[String] = ["magic_bolt", "arrow_shot", "heal_self"]

# Cooldown atual por slot (segundos restantes).
var _cooldowns: Array[float] = []

func _ready() -> void:
	_cooldowns.resize(loadout.size())
	for i in loadout.size():
		_cooldowns[i] = 0.0

## Substitui o loadout em runtime (ex: aplicação de classe) e zera todos os
## cooldowns. Slots com string vazia ficam reservados mas não disparam.
func set_loadout(new_loadout: Array[String]) -> void:
	loadout = new_loadout
	_cooldowns.resize(loadout.size())
	for i in loadout.size():
		_cooldowns[i] = 0.0

func _process(delta: float) -> void:
	for i in _cooldowns.size():
		if _cooldowns[i] > 0.0:
			_cooldowns[i] = maxf(0.0, _cooldowns[i] - delta)

func get_cooldown(slot: int) -> float:
	if slot < 0 or slot >= _cooldowns.size():
		return 0.0
	return _cooldowns[slot]

func get_spell_id(slot: int) -> String:
	if slot < 0 or slot >= loadout.size():
		return ""
	return loadout[slot]

## Tenta lançar a spell do slot. Retorna false se em cooldown ou recurso
## insuficiente. A direção é o vetor do dono ao mouse global.
func cast(slot: int) -> bool:
	if slot < 0 or slot >= loadout.size():
		return false
	if _cooldowns[slot] > 0.0:
		return false
	var spell_id := loadout[slot]
	if spell_id.is_empty():
		return false
	var spell := SpellDB.get_spell(spell_id)
	if spell.is_empty():
		return false
	var owner_node := get_parent()
	var stats: Stats = owner_node.get_node_or_null("Stats") as Stats
	if stats == null:
		push_warning("SpellCaster: dono sem Stats irmão.")
		return false
	if not _spend_resource(stats, String(spell.get("resource", "mana")), float(spell.get("cost", 0))):
		return false
	_cooldowns[slot] = float(spell.get("cooldown", 0.5))
	var track := String(spell.get("skill_track", "magic"))
	stats.register_skill_use(track)
	match String(spell.get("type", "")):
		"projectile":
			_cast_projectile(spell, owner_node, stats)
		"self_heal":
			_cast_self_heal(spell, stats)
		_:
			push_warning("SpellCaster: type desconhecido em %s" % spell_id)
	EventBus.spell_cast.emit(spell_id, owner_node)
	return true

func _spend_resource(stats: Stats, resource: String, cost: float) -> bool:
	match resource:
		"mana": return stats.spend_mana(cost)
		"stamina": return stats.spend_stamina(cost)
	return false

func _cast_projectile(spell: Dictionary, owner_node: Node, stats: Stats) -> void:
	var origin: Vector2 = (owner_node as Node2D).global_position
	var mouse_pos: Vector2 = owner_node.get_global_mouse_position()
	var direction := (mouse_pos - origin)
	if direction.length() < 1.0:
		direction = Vector2.RIGHT
	var color_arr: Array = spell.get("color", [1.0, 1.0, 1.0])
	var color := Color(color_arr[0], color_arr[1], color_arr[2])
	var base_damage := int(spell.get("damage", 0))
	var damage := stats.compute_damage(base_damage, String(spell.get("skill_track", "magic")))
	var proj := PROJECTILE_SCENE.instantiate() as Projectile
	proj.global_position = origin
	proj.setup(direction, damage, float(spell.get("speed", 300)), float(spell.get("range", 300)), owner_node, color)
	owner_node.get_tree().current_scene.add_child(proj)

func _cast_self_heal(spell: Dictionary, stats: Stats) -> void:
	stats.heal(int(spell.get("amount", 0)))
