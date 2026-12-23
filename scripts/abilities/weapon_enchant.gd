extends RefCounted
## v9 (T1) — Encantamento de arma (fogo, gelo, raio, veneno, sangue, sagrado,
## sombra). Buff temporário que vira efeitos de acerto do sistema dos
## lendários (ItemEffects): os golpes, flechas e magias de área do dono
## ganham `elemental` (dano extra + cor do elemento) e o `on_hit` do elemento.
## Só um encantamento por vez (lançar outro substitui).
##
## spells/physical.json:
##   "element": "fire", "pct": 0.25, "duration": 20,
##   "on_hit": {kind: burn|slow|chain|lifesteal, ...} ou lista deles (formato do item;
##             `dps` e `pct` escalam com o poder da skill)
##   "self_buff": {mods}  (opcional, enquanto durar)
## Escala: pct e dps × poder da skill × (1 + enchant_power_pct);
## duração + enchant_duration (passivos).
## v14 — "base do monge": com `"punch_pct": 0.35` (Punhos do Trovão) o
## elemental vira dano FIXO por acerto = punch_pct × dano do Soco (sem
## crítico, já com Punhos e punch_damage_pct) × (1 + enchant_power_pct),
## calculado ao lançar (`flat` no bloco elemental — ItemEffects soma).

const U := preload("res://scripts/abilities/ability_util.gd")
const AE := preload("res://scripts/abilities/ability_effects.gd")
const Punch := preload("res://scripts/combat/punch.gd")

static func cast(caster: Node, spell: Dictionary, stats: Stats, _dir: Vector2, _target: Vector2) -> void:
	var p := U.power(stats, spell) * (1.0 + U.mod(stats, "enchant_power_pct"))
	var duration := float(spell.get("duration", 20.0)) + U.mod(stats, "enchant_duration")
	var element := String(spell.get("element", "fire"))
	var effects: Array = [{"type": "elemental", "element": element, "pct": float(spell.get("pct", 0.2)) * p}]
	if spell.has("punch_pct"):
		var flat := float(spell["punch_pct"]) * Punch.damage(caster, stats, false) * (1.0 + U.mod(stats, "enchant_power_pct"))
		effects[0] = {"type": "elemental", "element": element, "pct": 0.0, "flat": maxi(1, int(round(flat)))}
	var raw: Variant = spell.get("on_hit", [])
	var list: Array = raw if raw is Array else [raw]
	for entry in list:
		if not (entry is Dictionary) or (entry as Dictionary).is_empty():
			continue
		var oh: Dictionary = (entry as Dictionary).duplicate()
		oh["type"] = "on_hit"
		if oh.has("dps"):
			oh["dps"] = float(oh["dps"]) * p
		if String(oh.get("kind", "")) in ["lifesteal", "chain"] and oh.has("pct"):
			oh["pct"] = float(oh["pct"]) * p
		if not oh.has("element") and String(oh.get("kind", "")) == "burn":
			oh["element"] = element
		effects.append(oh)
	var old := caster.get_node_or_null(AE.ENCHANT_NODE)
	if old:
		old.call("finish")
		caster.remove_child(old)
	var node := Enchant.new()
	node.name = AE.ENCHANT_NODE
	node.element = element
	node.effects = effects
	node.left = duration
	caster.add_child(node)
	node.aura = VFX.spawn("enchant_" + element, (caster as Node2D).global_position, {"target": caster, "duration": duration})
	var buff: Dictionary = spell.get("self_buff", {})
	if not buff.is_empty():
		stats.add_timed_modifier(buff, duration)
	VFX.spawn("hit_" + element, (caster as Node2D).global_position, {"dir": Vector2.UP})
	U.toast(spell, duration)

class Enchant extends Node:
	var element: String = ""
	var effects: Array = []
	var left: float = 0.0
	var aura: Node = null

	func _process(delta: float) -> void:
		left -= delta
		if left <= 0.0:
			finish()

	func finish() -> void:
		if is_instance_valid(aura):
			# Renomeia antes de liberar: o VFX renovaria a aura antiga pelo nome.
			aura.name = String(aura.name) + "_old"
			aura.queue_free()
		aura = null
		queue_free()
