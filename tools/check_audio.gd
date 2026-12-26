extends "res://tools/check_save_menu.gd"
## Godot --headless --path . --script res://tools/check_audio.gd -- --save-path=<pasta temporária>/
var capture := AudioEffectCapture.new()

func _peak(ms: int) -> float:
	# O driver mistura em tempo real mesmo quando o teste usa --fixed-fps.
	capture.clear_buffer()
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if DisplayServer.get_name() == "headless":
			OS.delay_msec(4)
		await process_frame
	var peak := 0.0
	for frame in capture.get_buffer(capture.get_frames_available()):
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	return peak

func _run() -> void:
	if not _prepare():
		return
	var audio := root.get_node("GameAudio")
	audio.playback_enabled = true
	var options := root.get_node("GameOptions")
	options.path = saves.save_path.get_basename() + "_options.cfg"
	options.load_preferences()
	capture.buffer_length = 1
	AudioServer.add_bus_effect(0, capture)
	change_scene_to_file("res://scenes/ui/start_menu.tscn")
	await _wait_frames(35)
	_check(audio._landscape == "forest" and audio._layers.forest.stream.loop, "ambiente em loop no título")
	await _click("Áudio")
	await _shot("audio")
	for down in [true, false]:
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_A
		button.pressed = down
		root.push_input(button)
		await process_frame
	_check(options.volumes.master == 75, "ajuste de volume com o controle")
	await _click("More_master")
	await _click("Less_effects")
	await _click("More_interface")
	await _click("Less_ambience")
	options.volumes = options.DEFAULT_VOLUMES.duplicate()
	options.load_preferences()
	_check(options.volumes.effects == 80 and options.volumes.interface == 70 and options.volumes.ambience == 55, "níveis salvos")
	options.volumes.master = 0
	options.changed.emit()
	await _peak(140)
	audio.play_fx("fire")
	var silent := await _peak(160)
	_check(silent < .0001, "volume geral zero: %f" % silent)
	options.volumes.master = 80
	options.changed.emit()
	audio.ui("accept")
	var peak := await _peak(250)
	_check(peak > .001 and peak < 1, "áudio do menu: %f" % peak)
	await _key(KEY_ESCAPE)
	await _key(KEY_ENTER)
	await _wait_frames()
	current_scene.get_node("ClassSelect")._on_chosen("knight")
	await _wait_frames(85)
	_check(audio._landscape == "village" and audio._outdoors == "forest", "cidade inicial")
	var db := root.get_node("SpellDB")
	for id in db.all_ids():
		_check(audio._casts.has(id) and audio._clip(audio._casts[id]) is AudioStreamWAV, "som de " + str(id))
	var loops := {}
	for region in root.get_node("WorldRegions").regions:
		var id: String = audio.environment(region)
		if loops.has(id):
			continue
		var loop := load("res://assets/audio/ambience/%s.ogg" % id) as AudioStreamOggVorbis
		_check(loop != null and loop.get_length() >= 25.0, "ambiente: " + id)
		loops[id] = true
	_check(loops.size() == 17, "todos os ambientes acessíveis")
	var player := current_scene.get_node("Player")
	root.get_node("EventBus").spell_cast.emit("fire_bolt", player)
	_check(audio._last.has("fire"), "magia pelo evento de conjuração")
	audio.at("hit", player.global_position + Vector2(999,0))
	_check(not audio._last.has("at_hit"), "ignora golpes distantes")
	audio.at("hit", player.global_position)
	_check(audio._last.has("at_hit"), "golpe próximo")
	var combat := await _peak(200)
	_check(combat > .01 and combat < 1, "combate na saída: %f" % combat)
	root.get_node("WorldManager").load_map_now("dg_mina")
	await _wait_frames(4)
	_check(audio._landscape == "mine" and audio._layers.size() > 1, "transição com sobreposição")
	await _wait_frames(110)
	_check(audio._layers.size() == 1 and audio._layers.has("mine"), "liberou ambientes anteriores")
	root.get_node("WorldManager").load_map_now("dg_farol")
	await _wait_frames(5)
	_check(audio._landscape == "lighthouse", "troca entre masmorras")
	audio.stop_all()
	await _peak(220)
	AudioServer.remove_bus_effect(0, 0)
	print("check_audio: %d magias, %d ambientes, picos %.4f/%.4f/%.4f, %d falha(s)" % [db.all_ids().size(), loops.size(), silent, peak, combat, failures])
	quit(0 if failures == 0 else 1)
