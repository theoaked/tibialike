extends RefCounted
## v10 — DASH e ROLAMENTO. Deslocamento animado pela grade (player.gd →
## `start_dash`) na direção em que o jogador está ANDANDO (parado: para
## onde está virado) — não na direção da mira.
##
## spells/physical.json → `"mode"`:
##  - "dash": `tiles` tiles bem rápido (`speed`, tiles/s). Só mobilidade.
##  - "roll": rolamento; INVENCÍVEL enquanto a animação dura (o visual gira).
## Opcionais: `self_buff` {mods} + `buff_duration` (s) + `buff_vfx`, como
## nas habilidades de movement.gd. Bloqueado logo no 1º tile = custo devolvido.

const U := preload("res://scripts/abilities/ability_util.gd")
const ARC := preload("res://scripts/abilities/arcane_util.gd")

static func cast(caster: Node, spell: Dictionary, stats: Stats, _dir: Vector2, _target: Vector2) -> void:
	if not caster.has_method("start_dash"):
		return
	var roll := String(spell.get("mode", "dash")) == "roll"
	var tiles := int(spell.get("tiles", 3))
	var speed := float(spell.get("speed", 12.0 if roll else 18.0))
	if not bool(caster.call("start_dash", tiles, speed, roll)):
		ARC.refund(caster, stats, spell)
		ARC.toast("Sem espaço para %s." % ("rolar" if roll else "avançar"))
		return
	VFX.spawn("dash_dust", (caster as Node2D).global_position)
	var buff: Dictionary = spell.get("self_buff", {})
	if not buff.is_empty():
		var bd := float(spell.get("buff_duration", 1.5))
		stats.add_timed_modifier(buff, bd)
		VFX.spawn(String(spell.get("buff_vfx", "")), (caster as Node2D).global_position,
			{"target": caster, "duration": bd, "mods": buff})
