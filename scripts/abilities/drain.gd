extends RefCounted
## Habilidade: DRENO (vida/mana) (v9, Agente T2). Magia `"type": "ability"`,
## `"script": "res://scripts/abilities/drain.gd"`, bloco `drain`:
##
##   "drain": {"damage": 22, "heal_pct": 0.5, "mana_pct": 0.0, "mana_flat": 0,
##             "element": "shadow", "color": [r,g,b]}
##
## Feixe instantâneo no alvo (mira travada / perto da mira, até `range`):
## dano mágico (U.magic_damage) e devolve `heal_pct` do dano causado em vida
## e `mana_pct` do dano + `mana_flat` em mana ao conjurador (+ mod
## `drain_power` nas duas porcentagens). Sem alvo: devolve a mana.

const U := preload("res://scripts/abilities/ability_util.gd")

static func cast(caster: Node, spell: Dictionary, stats: Node, _dir: Vector2, target: Vector2) -> void:
	var d: Dictionary = spell.get("drain", {})
	if d.is_empty() or not (caster is Node2D):
		return
	var t := U.pick_target(caster as Node2D, target, float(spell.get("range", 240.0)))
	if t == null:
		U.refund(caster, stats, spell)
		U.toast("Nenhum alvo ao alcance.")
		return
	var col := U.color_of(d.get("color", []), Color(0.6, 0.2, 0.8))
	var me := (caster as Node2D).global_position
	U.bolt(me, t.global_position, col)
	U.bolt(t.global_position, me, col.lightened(0.3))
	var dealt := U.hit(caster, t, U.magic_damage(caster, stats, spell, float(d.get("damage", 20.0))), String(d.get("element", "shadow")))
	var bonus := float(stats.call("get_mod", "drain_power"))
	var heal_pct := float(d.get("heal_pct", 0.0))
	if heal_pct > 0.0 and dealt > 0:
		stats.call("heal", maxi(1, int(round(dealt * (heal_pct + bonus)))))
	var mana := float(d.get("mana_flat", 0.0))
	if float(d.get("mana_pct", 0.0)) > 0.0:
		mana += dealt * (float(d.get("mana_pct", 0.0)) + bonus)
	if mana > 0.0:
		stats.call("gain_mana", mana)
	U.spawn_fx(String(d.get("fx", "drain_glow")), me, {"target": caster})
