extends "res://tools/check_menu_v8.gd"
## Godot --headless --path . --script res://tools/check_town_models.gd -- --save-path=<pasta temporária>/

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	_g("GameAudio").playback_enabled = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.trim_prefix("--shots=")
	await _new_game("knight")
	var grid := _g("Grid")
	var ground: TileMapLayer = get_first_node_in_group("overworld_relief").ground
	_check(ground.get_used_cells_by_id(0, Vector2i(7,4)).is_empty(), "sem portões na camada do chão")
	var cells := [Vector2i(-1,-11), Vector2i(0,-11), Vector2i(-1,10), Vector2i(0,10), Vector2i(19,-1), Vector2i(19,0)]
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	for town in layout.settlements:
		if town.type not in ["city", "port"] or town.id == "bastiao":
			continue
		var center := Vector2i(town.cell[0], town.cell[1])
		for side in [-1, 1]:
			for lane in [-1, 0, 1]:
				cells.append(center + Vector2i(18*side, lane))
				cells.append(center + Vector2i(lane, 14*side))
	for cell in cells:
		var key: String = ground.get_cell_tile_data(cell).get_custom_data("name")
		_check(grid.is_walkable(cell) and (key.begins_with("dirt") or key.begins_with("road") or key in ["sandstone_floor","snow_path","dock_wood"]), "entrada %s: %s" % [cell, key])
	if not _shots.is_empty() and DisplayServer.get_name() != "headless":
		_player().global_position = grid.cell_to_world(Vector2i(0,9))
		await _wait(8)
		root.get_camera_2d().reset_smoothing()
		await _shot("passagem.png")
		_player().global_position = grid.cell_to_world(Vector2i(0,0))
		await _wait(6)
		root.get_camera_2d().reset_smoothing()
		var view := _player().get_node("Visual")
		view.set_process(false)
		view.set_equipment({"weapon":"dune_scimitar","helmet":"raider_horned_helm"})
		for row in 4:
			view._row = row
			view._apply_frame()
			await _shot("cimitarra_%d.png" % row)
		var index := 0
		for id in ["storm_totem","spectral_blades"]:
			var ally = load("res://scripts/allies/ally.gd").new()
			ally.setup(_g("SpellDB").get_spell(id).summon, _player())
			ally.position = _player().global_position + Vector2(64,0) * (1 if index else -1)
			_main.add_child(ally)
			index += 1
		await _shot("invocacoes.png")
	_main.queue_free()
	await _wait(3)
	print("check_town_models: %d ok, %d falhas" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)
