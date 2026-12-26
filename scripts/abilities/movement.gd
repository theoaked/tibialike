extends RefCounted
## v9 (T1) — Deslocamentos na grade: investida, salto, piscar, passo
## sombrio e rolamento. Sempre terminam no CENTRO de um tile em que dá pra
## entrar (`Grid.can_enter`/`can_step`/`nearest_free`), nunca dentro de
## parede ou de outra criatura.
##
## spells/physical.json → `"mode"`:
##  - "charge": anda em linha reta (8 direções da mira) até `tiles` tiles,
##    parando antes de parede/criatura; acerta e atordoa (`stun` s) quem
##    estiver no tile à frente no fim (dano × poder).
##  - "roll": igual à investida, sem dano (esquiva); usa `self_buff`.
##  - "leap": salta por cima de obstáculos até o ponto mirado (≤ `range`),
##    cai no tile livre mais perto e causa dano em área (`radius`) + `slow`.
##  - "blink": teleporte curto até o ponto mirado (≤ `range` + passivo
##    `blink_range` tiles) com linha de visão; sem tile livre lá, recua na
##    linha até achar.
##  - "shadowstep": aparece nas costas do inimigo mais perto da mira
##    (≤ `range`); sem inimigo, vira "blink". Dá `self_buff` (ex.: golpe pelas
##    costas) por `buff_duration`.
## Opcionais: `self_buff` {mods} + `buff_duration` (s).

const U := preload("res://scripts/abilities/ability_util.gd")

static func cast(caster: Node, spell: Dictionary, stats: Stats, dir: Vector2, target: Vector2) -> void:
	var body := caster as Node2D
	var start := Grid.cell_of(body)
	var start_pos := Grid.cell_to_world(start)
	var mode := String(spell.get("mode", "blink"))
	var end_cell := start
	match mode:
		"charge", "roll":
			var step := Grid.move_dir(dir)
			if step == Vector2i.ZERO:
				step = Vector2i(0, 1)
			var cells := U.line_cells(start, step, int(spell.get("tiles", 4)), caster)
			if not cells.is_empty():
				end_cell = cells[-1]
			for c in cells:
				VFX.spawn("dash_dust", Grid.cell_to_world(c), {"dir": -Vector2(step)})
			U.move_to_cell(body, end_cell)
			if mode == "charge":
				var front: Array[Vector2i] = [end_cell + step]
				var hit_any := false
				for e in U.enemies_in_cells(caster.get_tree(), front):
					U.hit(caster, stats, e, U.damage(caster, spell, stats))
					U.stun(e, float(spell.get("stun", 1.0)))
					hit_any = true
				if hit_any:
					VFX.spawn("charge_impact", Grid.cell_to_world(end_cell + step))
					U.play(caster, "play_attack", Vector2(step))
		"leap":
			var max_r := float(spell.get("range", 4 * U.TILE))
			var aim := start_pos + (target - start_pos).limit_length(max_r)
			var want := Grid.world_to_cell(aim)
			var land := Grid.nearest_free(want, caster, 2)
			if Grid.can_enter(land, caster):
				end_cell = land
			VFX.spawn("dash_dust", start_pos)
			U.move_to_cell(body, end_cell)
			var radius := float(spell.get("radius", 48.0))
			var center := Grid.cell_to_world(end_cell)
			for e in U.enemies_in_radius(caster.get_tree(), center, radius):
				U.hit(caster, stats, e, U.damage(caster, spell, stats))
				var sl: Dictionary = spell.get("slow", {})
				if not sl.is_empty():
					U.slow(e, float(sl.get("factor", 0.5)), float(sl.get("duration", 2.0)))
			VFX.spawn("ground_slam", center, {"radius": radius})
		"blink":
			end_cell = _blink_cell(caster, spell, stats, start, target)
			VFX.spawn("blink_flash", start_pos)
			U.move_to_cell(body, end_cell)
			VFX.spawn("blink_flash", Grid.cell_to_world(end_cell))
		"shadowstep":
			var reach := float(spell.get("range", 5 * U.TILE)) + U.mod(stats, "blink_range") * U.TILE
			var enemy := U.nearest_enemy(caster.get_tree(), target, 2.5 * U.TILE)
			if enemy and enemy.global_position.distance_to(start_pos) <= reach + U.TILE:
				var ec := Grid.cell_of(enemy)
				var behind := ec + Grid.dir8(enemy.global_position - start_pos)
				if not Grid.can_enter(behind, caster):
					behind = start
					var best := INF
					for d in Grid.DIRS8:
						var c: Vector2i = ec + d
						if Grid.can_enter(c, caster):
							var dist := Vector2(c - start).length()
							# Prefere o lado oposto ao conjurador.
							if -dist < best:
								best = -dist
								behind = c
				end_cell = behind
			else:
				end_cell = _blink_cell(caster, spell, stats, start, target)
			VFX.spawn("blink_flash", start_pos, {"color": [0.6, 0.3, 1.0, 1.0]})
			U.move_to_cell(body, end_cell)
			VFX.spawn("shadow_step", Grid.cell_to_world(end_cell))
			# Próximo Golpe pelas Costas conta como "pelas costas".
			U.set_flag(caster, "v9_backstab", float(spell.get("buff_duration", 3.0)))
			if enemy:
				U.play(caster, "face", enemy.global_position - body.global_position)
	var buff: Dictionary = spell.get("self_buff", {})
	if not buff.is_empty():
		var bd := float(spell.get("buff_duration", 3.0))
		stats.add_timed_modifier(buff, bd)
		VFX.spawn(String(spell.get("buff_vfx", "")), body.global_position, {"target": caster, "duration": bd, "mods": buff})

## Tile do piscar: o mais longe possível na linha até o ponto mirado, com
## linha de visão a partir do início e livre para entrar.
static func _blink_cell(caster: Node, spell: Dictionary, stats: Stats, start: Vector2i, target: Vector2) -> Vector2i:
	var start_pos := Grid.cell_to_world(start)
	var reach := float(spell.get("range", 5 * U.TILE)) + U.mod(stats, "blink_range") * U.TILE
	var aim := start_pos + (target - start_pos).limit_length(reach)
	var n := int(ceil(start_pos.distance_to(aim) / (U.TILE * 0.5)))
	for i in range(n, 0, -1):
		var c := Grid.world_to_cell(start_pos.lerp(aim, float(i) / float(n)))
		if c == start:
			continue
		if Grid.can_enter(c, caster) and Grid.has_line_of_sight(start, c):
			return c
	return start
