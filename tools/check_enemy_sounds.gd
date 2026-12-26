extends "res://tools/check_save_menu.gd"
## Godot --headless --path . --script res://tools/check_enemy_sounds.gd -- --save-path=<pasta temporária>/
var capture := AudioEffectCapture.new()

func _energy(ms: int) -> Vector2:
	capture.clear_buffer()
	var stop := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < stop:
		if DisplayServer.get_name() == "headless":
			OS.delay_msec(4)
		await process_frame
	var level := Vector2.ZERO
	for frame in capture.get_buffer(capture.get_frames_available()):
		level += frame * frame
	return level

func _run() -> void:
	if not _prepare():
		return
	var audio := root.get_node("GameAudio")
	var voice = load("res://scripts/enemies/enemy_voice.gd")
	var mobs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mobs.json"))
	var families := {}
	for id in mobs:
		var name: String = voice.family(id)
		_check(not name.is_empty(), id + " tem voz")
		families[name] = true
		for tail in ["", "_down"]:
			var clip: AudioStreamWAV = audio._clip("enemy/" + name + tail)
			_check(clip and clip.get_length() > .15 and not clip.stereo, id + " possui efeito mono " + tail)
	change_scene_to_file("res://scenes/main.tscn")
	await _wait_frames()
	current_scene.get_node("ClassSelect")._on_chosen("knight")
	await _wait_frames(12)
	var player := current_scene.get_node("Player") as Node2D
	var options := root.get_node("GameOptions")
	options.volumes.master = 80
	options.volumes.effects = 85
	options.changed.emit()
	audio.playback_enabled = true
	var bus := AudioServer.get_bus_index(audio.BUSES.effects)
	capture.buffer_length = 1
	AudioServer.add_bus_effect(bus, capture)
	await _energy(420)
	var skeleton = load("res://scenes/enemies/enemy.tscn").instantiate()
	skeleton.enemy_id = "skeleton"
	skeleton.position = player.global_position + Vector2(-160, 0)
	current_scene.add_child(skeleton)
	skeleton.set_physics_process(false)
	skeleton._mover.sync()
	skeleton._think(0.0)
	_check(audio._last.has("at_enemy/bones"), "esqueleto chocalha ao perceber o jogador")
	# O som dura 610 ms antes da variação de tom. Deixe o mixer esvaziar
	# a cauda do lado esquerdo antes de medir o canal direito isoladamente.
	var left := await _energy(820)
	_check(left.x > .01 and left.x > left.y * 1.1, "esqueleto à esquerda %s" % left)
	audio.at("enemy/bones", player.global_position + Vector2(160,0), -1)
	var right := await _energy(560)
	_check(right.y > .01 and right.y > right.x * 1.1, "esqueleto à direita %s" % right)
	var last: int = audio._last.get("at_enemy/bones", -1)
	skeleton._try_attack(Vector2.RIGHT)
	_check(last == audio._last.get("at_enemy/bones", -1), "não sobrepõe ataque ao alerta")
	skeleton.stats.take_damage(999999, player)
	_check(audio._last.has("at_enemy/bones_down"), "queda do esqueleto")
	await _energy(190)
	var wolf = voice.new("wolf", false)
	wolf.play(player.global_position, voice.Cue.ALERT)
	_check(audio._last.has("at_enemy/howl"), "lobo uiva ao alertar")
	var packmate = voice.new("wolf", false)
	packmate.play(player.global_position, voice.Cue.ATTACK)
	_check(not audio._last.has("at_enemy/wolf"), "sem coro simultâneo de alcateia")
	wolf.play(player.global_position, voice.Cue.DEATH)
	_check(audio._last.has("at_enemy/wolf_down"), "morte imediata ainda tem som")
	var gone = voice.new("rat", false)
	gone.play(player.global_position, voice.Cue.DEATH)
	_check(not audio._last.has("at_enemy/rat_down"), "evita acúmulo de vozes em abates simultâneos")
	var distant = voice.new("wyrm_branco", true)
	distant.play(player.global_position + Vector2(720,0), voice.Cue.ALERT)
	_check(not audio._last.has("at_enemy/dragon"), "inimigo distante inaudível")
	distant.play(player.global_position + Vector2(90,0), voice.Cue.ATTACK)
	_check(audio._last.has("at_enemy/dragon"), "ataque de chefe próximo")
	audio.stop_all()
	await _energy(235)
	AudioServer.remove_bus_effect(bus, 0)
	print("check_enemy_sounds: %d inimigos, %d famílias, L %s, R %s, %d falha(s)" % [mobs.size(), families.size(), left, right, failures])
	quit(0 if failures == 0 else 1)
