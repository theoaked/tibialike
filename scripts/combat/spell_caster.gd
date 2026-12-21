extends Node
class_name SpellCaster
## Componente que lança magias/ranged do dono. Filho de uma entidade que
## tenha um `Stats` irmão. Mantém cooldowns por slot e despacha pelo
## `type` da spell (`projectile` | `self_heal` | `area`).
##
## Slots e tecla são configurados via `loadout` (array de spell_id, ordem).
## O dono lê o input e chama `cast(slot)`. A direção do projétil sai do
## próprio dono em direção ao mouse.
##
## O loadout também é a lista de magias CONHECIDAS: aprender (pergaminho ou
## level-up) ocupa o primeiro slot vazio. Por isso ele vai no save.
##
## Se o dono tiver um `Equipment` irmão, os bônus entram no dano/cura:
## `magic_power` soma em magias da trilha magic (dano e cura); `attack`
## soma nas trilhas melee/ranged (ver Equipment.get_attack).

const PROJECTILE_SCENE := preload("res://scenes/combat/projectile.tscn")
## Quantidade de slots da barra (teclas 1..MAX_SLOTS no Input Map).
const MAX_SLOTS := 5

@export var loadout: Array[String] = ["magic_bolt", "arrow_shot", "heal_self", "", ""]

# Cooldown atual por slot (segundos restantes).
var _cooldowns: Array[float] = []

func _ready() -> void:
	set_loadout(loadout)

## Substitui o loadout em runtime (ex: aplicação de classe) e zera todos os
## cooldowns. Slots com string vazia ficam reservados mas não disparam.
## Sempre normaliza pra MAX_SLOTS entradas (completa com "" ou corta).
func set_loadout(new_loadout: Array[String]) -> void:
	var normalized: Array[String] = []
	for i in MAX_SLOTS:
		normalized.append(new_loadout[i] if i < new_loadout.size() else "")
	loadout = normalized
	_cooldowns.resize(loadout.size())
	for i in loadout.size():
		_cooldowns[i] = 0.0

func knows_spell(spell_id: String) -> bool:
	return loadout.has(spell_id)

## Aprende uma magia: coloca no primeiro slot vazio. Retorna false (e avisa
## via toast, a menos que `silent`) se a magia não existe, a classe não
## pode aprendê-la, já é conhecida ou a barra está cheia.
func learn_spell(spell_id: String, silent: bool = false) -> bool:
	if not SpellDB.has_spell(spell_id):
		push_warning("SpellCaster.learn_spell: spell_id desconhecido: %s" % spell_id)
		return false
	var spell_name := String(SpellDB.get_spell(spell_id).get("name", spell_id))
	if knows_spell(spell_id):
		if not silent:
			EventBus.toast_requested.emit("Você já conhece %s." % spell_name)
		return false
	if not SpellDB.class_can_learn(spell_id, GameState.player_class):
		if not silent:
			EventBus.toast_requested.emit("Sua classe não pode aprender %s." % spell_name)
		return false
	var slot := loadout.find("")
	if slot == -1:
		if not silent:
			EventBus.toast_requested.emit("Barra de magias cheia.")
		return false
	loadout[slot] = spell_id
	_cooldowns[slot] = 0.0
	EventBus.toast_requested.emit("Nova magia: %s (tecla %d)" % [spell_name, slot + 1])
	EventBus.spell_learned.emit(spell_id)
	EventBus.loadout_changed.emit()
	return true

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
		"area":
			_cast_area(spell, owner_node, stats)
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
	var damage := _spell_damage(spell, stats)
	var proj := PROJECTILE_SCENE.instantiate() as Projectile
	proj.global_position = origin
	proj.setup(direction, damage, float(spell.get("speed", 300)), float(spell.get("range", 300)), owner_node, color)
	# Efeitos extras opcionais (ice_lance / holy_arrow).
	var slow: Dictionary = spell.get("slow", {})
	if not slow.is_empty():
		proj.slow_factor = float(slow.get("factor", 1.0))
		proj.slow_duration = float(slow.get("duration", 0.0))
	proj.bonus_vs = spell.get("bonus_vs", {})
	owner_node.get_tree().current_scene.add_child(proj)

func _cast_self_heal(spell: Dictionary, stats: Stats) -> void:
	# Poder mágico do equipamento também fortalece curas.
	stats.heal(int(spell.get("amount", 0)) + _magic_power())

## Dano em área ao redor do dono (whirlwind). Acerta todos os inimigos do
## grupo "enemy" dentro de `radius` — por distância, sem física, igual o
## player faz pra achar NPCs.
func _cast_area(spell: Dictionary, owner_node: Node, stats: Stats) -> void:
	var origin: Vector2 = (owner_node as Node2D).global_position
	var radius := float(spell.get("radius", 64))
	var damage := _spell_damage(spell, stats)
	for enemy in owner_node.get_tree().get_nodes_in_group("enemy"):
		if not (enemy is Node2D) or not enemy.has_node("Stats"):
			continue
		if (enemy as Node2D).global_position.distance_to(origin) <= radius:
			(enemy.get_node("Stats") as Stats).take_damage(damage, owner_node)
	var color_arr: Array = spell.get("color", [1.0, 1.0, 1.0])
	var fx := AreaFX.new()
	fx.global_position = origin
	fx.radius = radius
	fx.color = Color(color_arr[0], color_arr[1], color_arr[2])
	owner_node.get_tree().current_scene.add_child(fx)

## Dano final de uma spell: base + bônus do equipamento da trilha, depois
## multiplicado pelo skill (Stats.compute_damage).
func _spell_damage(spell: Dictionary, stats: Stats) -> int:
	var track := String(spell.get("skill_track", "magic"))
	var base := int(spell.get("damage", 0))
	var equipment := get_parent().get_node_or_null("Equipment") as Equipment
	if equipment:
		if track == "magic":
			base += equipment.get_magic_power()
		else:
			base += equipment.get_attack(track)
	return stats.compute_damage(base, track)

func _magic_power() -> int:
	var equipment := get_parent().get_node_or_null("Equipment") as Equipment
	return equipment.get_magic_power() if equipment else 0

func serialize() -> Dictionary:
	return {"loadout": loadout.duplicate()}

func deserialize(data: Dictionary) -> void:
	if not data.has("loadout"):
		return
	var restored: Array[String] = []
	for s in data["loadout"]:
		var spell_id := String(s)
		# Spell removida do spells.json desde o save vira slot vazio.
		restored.append(spell_id if SpellDB.has_spell(spell_id) else "")
	set_loadout(restored)
	EventBus.loadout_changed.emit()
