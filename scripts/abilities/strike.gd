extends RefCounted
## v9 (T1) — Golpes corpo a corpo especiais (dano × poder da skill).
##
## spells/physical.json → `"mode"`:
##  - "front" (padrão): arco frontal de 3 tiles (como o golpe), 1 vez.
##  - "spin": giro — os 8 tiles em volta, `ticks` vezes (+ passivo
##    `whirl_ticks`) a cada `interval` s.
##  - "flurry": rajada — arco frontal `hits` vezes a cada `interval` s,
##    cada golpe com `hit_mult` do dano.
##  - "aim_area": martelo no ponto mirado (≤ `range`), raio `radius`.
## Extras (qualquer modo):
##  `stun` (s), `slow` {factor, duration}, `bleed` {dps, duration} (dps ×
##  poder × (1 + bleed_pct)), `poison` {dps, duration},
##  `execute` {threshold, mult} (alvo com HP ≤ threshold leva × mult),
##  `backstab_mult` (× se o dono está invisível, acabou de usar Passo
##  Sombrio — meta v9_backstab — ou o alvo está lento/atordoado; + passivo
##  `backstab_pct`), `defense_scale` (soma defesa total × k na base — Golpe
##  de Escudo), `heal_pct` (cura o dono em % do dano causado),
##  `bonus_vs_tag` {mob_ids: [...], mult} (ex.: sagrado vs mortos-vivos),
##  `steal_gold` {min, per_level} (Furto: 1 vez por mob), `vfx_hit`.

const U := preload("res://scripts/abilities/ability_util.gd")
const Invis := preload("res://scripts/abilities/invisibility.gd")

static func cast(caster: Node, spell: Dictionary, stats: Stats, dir: Vector2, target: Vector2) -> void:
	var body := caster as Node2D
	var mode := String(spell.get("mode", "front"))
	match mode:
		"spin":
			var ticks := int(spell.get("ticks", 3)) + int(U.mod(stats, "whirl_ticks"))
			var interval := float(spell.get("interval", 0.3))
			_spin_tick(caster, spell, stats)
			for i in range(1, ticks):
				var t := caster.get_tree().create_timer(interval * i, false)
				t.timeout.connect(_spin_tick.bind(caster, spell, stats, VFX.map_serial()))
		"flurry":
			var hits := int(spell.get("hits", 5))
			var interval := float(spell.get("interval", 0.12))
			_flurry_tick(caster, spell, stats, dir)
			for i in range(1, hits):
				var t := caster.get_tree().create_timer(interval * i, false)
				t.timeout.connect(_flurry_tick.bind(caster, spell, stats, dir, VFX.map_serial()))
		"aim_area":
			var origin := body.global_position
			var center := origin + (target - origin).limit_length(float(spell.get("range", 160.0)))
			var radius := float(spell.get("radius", 48.0))
			for e in U.enemies_in_radius(caster.get_tree(), center, radius):
				_apply(caster, spell, stats, e, 1.0)
			VFX.spawn(String(spell.get("vfx_area", "holy_impact")), center, {"radius": radius})
			U.play(caster, "play_attack", dir)
		_:
			var cells := U.front_cells(body, dir, true)
			var vfx := String(spell.get("vfx_swing", "heavy_swing"))
			VFX.spawn(vfx, body.global_position + Vector2(Grid.dir8(dir)) * 20.0, {"dir": dir})
			U.play(caster, "play_attack", dir)
			for e in U.enemies_in_cells(caster.get_tree(), cells):
				_apply(caster, spell, stats, e, 1.0)

static func _alive(caster: Node, serial: int) -> bool:
	if not is_instance_valid(caster) or not caster.is_inside_tree():
		return false
	if serial >= 0 and serial != VFX.map_serial():
		return false
	var st := caster.get_node_or_null("Stats") as Stats
	return st != null and not st.is_dead

static func _spin_tick(caster: Node, spell: Dictionary, stats: Stats, serial: int = -1) -> void:
	if not _alive(caster, serial):
		return
	var body := caster as Node2D
	VFX.spawn("whirlwind", body.global_position, {"radius": 44.0})
	U.play(caster, "play_attack", Vector2.RIGHT.rotated(randf() * TAU))
	for e in U.enemies_in_cells(caster.get_tree(), U.ring_cells(body)):
		_apply(caster, spell, stats, e, 1.0)

static func _flurry_tick(caster: Node, spell: Dictionary, stats: Stats, dir: Vector2, serial: int = -1) -> void:
	if not _alive(caster, serial):
		return
	var body := caster as Node2D
	var jitter := dir.rotated(randf_range(-0.35, 0.35))
	VFX.spawn("fist_hit", body.global_position + jitter * 22.0, {"dir": jitter})
	U.play(caster, "play_attack", dir)
	for e in U.enemies_in_cells(caster.get_tree(), U.front_cells(body, dir, true)):
		_apply(caster, spell, stats, e, float(spell.get("hit_mult", 0.4)))

## Aplica o golpe num alvo: dano com todos os extras do spell.
static func _apply(caster: Node, spell: Dictionary, stats: Stats, enemy: Node2D, mult: float) -> void:
	if not is_instance_valid(enemy) or not enemy.has_node("Stats"):
		return
	var est := enemy.get_node("Stats") as Stats
	if est.is_dead:
		return
	var m := mult
	var exe: Dictionary = spell.get("execute", {})
	if not exe.is_empty() and float(est.hp) <= float(est.max_hp) * float(exe.get("threshold", 0.3)):
		m *= float(exe.get("mult", 2.0))
	var bs := float(spell.get("backstab_mult", 0.0))
	if bs > 0.0 and _is_backstab(caster, enemy):
		m *= bs + U.mod(stats, "backstab_pct")
		VFX.spawn("ambush_strike", enemy.global_position)
	var bv: Dictionary = spell.get("bonus_vs_tag", {})
	if not bv.is_empty() and "enemy_id" in enemy and (bv.get("mob_ids", []) as Array).has(String(enemy.get("enemy_id"))):
		m *= float(bv.get("mult", 1.5))
	var base := -1
	var ds := float(spell.get("defense_scale", 0.0))
	if ds > 0.0:
		base = int(spell.get("damage", 0)) + int(round(stats.get_total_defense() * ds))
	var dmg := U.damage(caster, spell, stats, m, base)
	var dealt := U.hit(caster, stats, enemy, dmg)
	var vh := String(spell.get("vfx_hit", ""))
	if not vh.is_empty():
		VFX.spawn(vh, enemy.global_position, {"dir": enemy.global_position - (caster as Node2D).global_position})
	var p := U.power(stats, spell)
	if est.is_dead:
		_steal(caster, spell, enemy)
		return
	U.stun(enemy, float(spell.get("stun", 0.0)))
	var sl: Dictionary = spell.get("slow", {})
	if not sl.is_empty():
		U.slow(enemy, float(sl.get("factor", 0.5)), float(sl.get("duration", 2.0)))
	var bl: Dictionary = spell.get("bleed", {})
	if not bl.is_empty():
		U.bleed(enemy, float(bl.get("dps", 4)) * p * (1.0 + U.mod(stats, "bleed_pct")), float(bl.get("duration", 5.0)))
	var po: Dictionary = spell.get("poison", {})
	if not po.is_empty():
		ItemEffects.apply_burn(enemy, "poison", float(po.get("dps", 4)) * p, float(po.get("duration", 5.0)))
	var hp := float(spell.get("heal_pct", 0.0))
	if hp > 0.0 and dealt > 0:
		stats.heal(maxi(1, int(round(dealt * hp))))
	_steal(caster, spell, enemy)

static func _is_backstab(caster: Node, enemy: Node) -> bool:
	if Invis.is_invisible(caster) or caster.has_meta("v9_backstab"):
		return true
	return "_slow_factor" in enemy and float(enemy.get("_slow_factor")) < 0.99

## Furto: ouro do mob (uma vez por mob), `min + per_level × level`.
static func _steal(caster: Node, spell: Dictionary, enemy: Node) -> void:
	var sg: Dictionary = spell.get("steal_gold", {})
	if sg.is_empty() or not is_instance_valid(enemy) or enemy.has_meta("v9_robbed"):
		return
	enemy.set_meta("v9_robbed", true)
	var lv := int(enemy.get("level")) if "level" in enemy else 1
	var amount := int(sg.get("min", 3)) + int(round(float(sg.get("per_level", 1.0)) * lv))
	var inv := caster.get_node_or_null("Inventory")
	if inv and inv.has_method("add_item"):
		inv.call("add_item", "gold_coin", amount)
		EventBus.toast_requested.emit("Furto: +%d de ouro" % amount)
		VFX.spawn("steal_coins", (enemy as Node2D).global_position)
