extends "res://tools/check_menu_v8.gd"
## Godot --headless --path . --script res://tools/check_player_motion.gd -- --save-path=<pasta temporária>/
const DIRS := [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT]

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	await _new_game("knight")
	var v := _player().get_node("Visual")
	v.set_process(false)
	var pose = load("res://scripts/visual/held_pose.gd")
	for kit in [{"weapon":"iron_sword","shield":"iron_shield"}, {"weapon":"short_bow"},
				{"weapon":"oak_staff","gloves":"iron_gauntlets"}, {"weapon":"swamp_trident"},
				{"weapon":"iron_mace","shield":"grove_totem"}]:
		v.set_equipment(kit)
		for row in [0,1,2,3,1,0]:
			v._row = row
			for f in 9:
				v._frame = f
				v._apply_frame()
				var held := 0
				var body := -1
				for l in v._layers:
					if l.part == "plb_base":
						body = l.sprite.get_index()
				for l in v._layers:
					if not l.has("held") or not l.sprite.visible:
						continue
					held += 1
					var off: bool = l.held in ["bow","shield","focus"]
					var near: bool = row == 2 or (row == 1 and off) or (row == 3 and not off)
					_check((l.sprite.get_index() > body) == near, "profundidade %s linha %d" % [l.part,row])
					var spr: Sprite2D = l.sprite
					if not off:
						var p: Vector2 = spr.transform * (pose.MAIN_PIVOT[row] + pose.HALF)
						_check(p.is_equal_approx(pose.MAIN[row][f]+pose.HALF), "punho em %d/%d" % [row,f])
					if l.held == "bow":
						_check(is_equal_approx(absf(spr.rotation), PI/2), "arco horizontal em repouso")
				_check(held == (2 if kit.has("shield") else 1), "um desenho por item")
	v._frame = 0
	var eq := _player().get_node("Equipment")
	eq.slots["weapon"] = "short_bow"
	v.set_equipment(eq.slots)
	var target := Node2D.new()
	_main.add_child(target)
	var caster := _player().get_node("SpellCaster")
	for dir in DIRS + [Vector2(1,-1).normalized()]:
		target.global_position = _player().global_position + dir * 150
		_player()._set_lock_target(target)
		for spell in ["arrow_basic", "arrow_shot", "holy_arrow", "triple_shot", "archer_multishot"]:
			_player().get_node("Stats").stamina = 9999
			_player().get_node("Stats").mana = 9999
			_check(caster._cast_spell(spell) >= 0, "disparo: " + spell)
			var shots := get_nodes_in_group("projectile")
			_check(shots.size() == int(_g("SpellDB").get_spell(spell).get("count",1)), "quantidade: " + spell)
			for arrow in shots:
				var start: Vector2 = v.bow_release_point(dir)
				_check(start.distance_to(_player().global_position) > 7 and arrow.global_position.distance_to(start) < .1, "saída do arco: " + spell)
				_check(arrow.get_node("CollisionShape2D").global_position.distance_to(_player().global_position) < .1, "colisão desde a origem")
				arrow._physics_process(.04)
				var expected: Vector2 = _player().global_position + arrow.direction * arrow.speed * .04
				_check(arrow.get_node("CollisionShape2D").global_position.distance_to(expected) < .1, "trajetória: " + spell)
				arrow.free()
	_player().release_target_lock()
	await _wait(2)
	_check(v._anim == "shoot", "disparo múltiplo preserva a pose de tiro")
	v.morph("bat")
	_check(v._hands == null, "sem equipamento na forma animal")
	v.unmorph()
	_check(v._hands != null, "equipamento restaurado")
	_main.queue_free()
	await _wait(5)
	print("check_player_motion: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)
