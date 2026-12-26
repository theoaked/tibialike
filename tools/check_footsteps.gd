extends "res://tools/check_menu_v8.gd"
## Godot --headless --path . --script res://tools/check_footsteps.gd -- --save-path=<pasta temporária>/

var _fx: Node
var _steps: Script

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	await _new_game("knight")
	_steps = load("res://scripts/audio/player_footsteps.gd")
	_fx = _g("GameAudio")
	_fx.playback_enabled = true
	var expected := {
		"paving_0": "stone", "wood_1": "wood", "dock_wood_0": "wood", "road_dirt_1": "dirt",
		"snow_path": "snow", "ice_0": "ice", "forest_floor_0": "leaves", "grass_2": "grass",
		"ash_0": "ash", "desert_sand_2": "sand", "sandstone_floor": "stone", "shallow_water": "water",
	}
	var wm := _g("WorldManager")
	var ground: TileMapLayer = wm.get_current_map().get_ground()
	var player := _player()
	var spawn := player.global_position
	var visual := player.get_node("Visual")
	for cell in ground.get_used_cells():
		var tile: String = ground.get_cell_tile_data(cell).get_custom_data("name")
		if not expected.has(tile):
			continue
		# Deixa a célula lógica do player no spawn, movendo só os pés.
		player.global_position = ground.to_global(ground.map_to_local(cell))
		var surface: String = expected[tile]
		_check(_steps.surface_at(player.global_position) == surface, tile + " no mundo")
		_cycle(visual, Vector2.RIGHT, "step_" + surface)
		expected.erase(tile)
		if expected.is_empty():
			break
	_check(expected.is_empty(), "todos os pisos no mapa: %s" % [expected.keys()])
	_check(_steps.surface("door_open") == "wood", "soleira de madeira em mapas antigos")
	player.global_position = spawn
	for direction in [Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		_cycle(visual, direction, "step_stone")
	var transmute := load("res://scripts/abilities/transmutation.gd")
	var forms := {
		"raven_form": "wings", "wolf_form": "paws", "bear_form": "bear",
		"fire_form": "cinders", "gargoyle_form": "stomp", "shadow_form": "silent",
	}
	for id in forms:
		transmute.cast(player, _g("SpellDB").get_spell(id), player.get_node("Stats"), Vector2.ZERO, spawn)
		var form := player.get_node_or_null("Transmutation")
		_check(form != null, "ativou " + id)
		if form:
			_cycle(visual, Vector2.RIGHT, "gait_" + forms[id])
			form.end()
	_cycle(visual, Vector2.RIGHT, "step_stone")
	_check(_steps.gait("mimic", "spider") == "scuttle", "imitação de aranha")
	_check(_steps.gait("mimic", "slime") == "ooze", "imitação de slime")
	_check(_steps.gait("mimic", "skeleton") == "bones", "imitação de esqueleto")
	for id in ["gait_scuttle", "gait_ooze", "gait_bones"]:
		_check(_fx._clip(id) is AudioStreamWAV, "clipe de " + id)
	_fx.stop_all()
	# O driver mistura em tempo real mesmo com --fixed-fps.
	for i in 30:
		OS.delay_msec(5)
		await process_frame
	_main.queue_free()
	await _wait(3)
	print("check_footsteps: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _cycle(visual: Node, direction: Vector2, cue: String) -> void:
	visual.set_motion(Vector2.ZERO)
	_fx._last.clear()
	visual._tick_lpc(.11)
	_check(_fx._last.is_empty(), "silêncio em repouso")
	visual.set_motion(direction * 140)
	var contacts := []
	for i in 8:
		_fx._last.clear()
		for voice in _fx._voices:
			voice.stop()
		visual._tick_lpc(.101)
		if _fx._last.has(cue):
			contacts.append(visual._frame)
			_check(_fx._clip(cue) is AudioStreamWAV, "clipe de " + cue)
		if cue in ["gait_wings", "gait_cinders", "gait_silent"]:
			_check(_fx._last.is_empty() or _fx._last.keys() == [cue], cue + " sem passos humanos")
	match cue:
		"gait_wings": _check(contacts == [2, 6], "batidas de asas")
		"gait_silent": _check(contacts.is_empty(), "silêncio em forma de sombra")
		_: _check(contacts == [1, 5], cue + " sincronizado com os apoios")
