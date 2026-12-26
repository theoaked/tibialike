extends RefCounted
## v9 (T1) — Arquearia: disparo múltiplo e chuva de flechas.
##
## spells/physical.json → `"mode"`:
##  - "multishot": leque de `count` flechas (+ passivo `multishot_extra`) em
##    `spread_deg`; cada uma com o dano × poder da skill. `speed`, `range`,
##    `fx` (sprite), `vfx` (trail/impact), `slow` opcionais.
##  - "rain": `waves` ondas (+ passivo `rain_waves`) a cada `interval` s no
##    ponto mirado (≤ `range`), raio `radius`; cada onda acerta todos no
##    raio depois de `impact_delay` s (queda das flechas).

const U := preload("res://scripts/abilities/ability_util.gd")
const PROJECTILE_SCENE := preload("res://scenes/combat/projectile.tscn")

static func cast(caster: Node, spell: Dictionary, stats: Stats, dir: Vector2, target: Vector2) -> void:
	U.play(caster, "play_shoot", dir)
	if String(spell.get("mode", "multishot")) == "rain":
		var origin := (caster as Node2D).global_position
		var center := origin + (target - origin).limit_length(float(spell.get("range", 260.0)))
		var waves := int(spell.get("waves", 3)) + int(U.mod(stats, "rain_waves"))
		var interval := float(spell.get("interval", 0.4))
		for i in waves:
			if i == 0:
				_wave(caster, spell, stats, center, VFX.map_serial())
			else:
				var t := caster.get_tree().create_timer(interval * i, false)
				t.timeout.connect(_wave.bind(caster, spell, stats, center, VFX.map_serial()))
		return
	var count := int(spell.get("count", 5)) + int(U.mod(stats, "multishot_extra"))
	var spread := deg_to_rad(float(spell.get("spread_deg", 40.0)))
	var c: Array = spell.get("color", [0.85, 0.7, 0.3])
	for i in count:
		var off := 0.0
		if count > 1:
			off = spread * (float(i) / float(count - 1) - 0.5)
		var proj := PROJECTILE_SCENE.instantiate() as Projectile
		proj.vfx = spell.get("vfx", {})
		proj.fx_id = String(spell.get("fx", "arrow_shot"))
		proj.crit = false
		var dmg := U.damage(caster, spell, stats)
		proj.crit = stats.last_hit_crit
		proj.bow_aim = dir
		proj.global_position = (caster as Node2D).global_position
		proj.setup(dir.rotated(off), dmg, float(spell.get("speed", 380)), float(spell.get("range", 320)), caster,
			Color(float(c[0]), float(c[1]), float(c[2])))
		var sl: Dictionary = spell.get("slow", {})
		if not sl.is_empty():
			proj.slow_factor = float(sl.get("factor", 1.0))
			proj.slow_duration = float(sl.get("duration", 0.0))
		caster.get_tree().current_scene.add_child(proj)

static func _wave(caster: Node, spell: Dictionary, stats: Stats, center: Vector2, serial: int) -> void:
	if serial != VFX.map_serial() or not is_instance_valid(caster) or not caster.is_inside_tree() or stats.is_dead:
		return
	var radius := float(spell.get("radius", 64.0))
	VFX.spawn("arrow_rain", center, {"radius": radius})
	var delay := float(spell.get("impact_delay", 0.35))
	var t := caster.get_tree().create_timer(delay, false)
	t.timeout.connect(_impact.bind(caster, spell, stats, center, radius, serial))

static func _impact(caster: Node, spell: Dictionary, stats: Stats, center: Vector2, radius: float, serial: int) -> void:
	if serial != VFX.map_serial() or not is_instance_valid(caster) or not caster.is_inside_tree() or stats.is_dead:
		return
	for e in U.enemies_in_radius(caster.get_tree(), center, radius):
		U.hit(caster, stats, e, U.damage(caster, spell, stats))
		var sl: Dictionary = spell.get("slow", {})
		if not sl.is_empty():
			U.slow(e, float(sl.get("factor", 0.6)), float(sl.get("duration", 1.5)))
